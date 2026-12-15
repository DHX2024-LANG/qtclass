package content

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"

	course "github.com/quanttide/quanttide-course-toolkit/packages/go/pkg"
)

// Cloud 是课程云内容实体（Course / Lesson）的读取面。
// 内容实体归课程云，qtclass 只做聚合与展示投影。
type Cloud interface {
	Load(ctx context.Context) ([]course.Course, []course.Lesson, error)
}

// ── 本地目录（开发 / e2e）：读 courses.json 与 lessons.json ──

type dirCloud struct{ dir string }

// NewDirCloud 目录直读课程云导出文件（courses.json / lessons.json），每次读盘。
func NewDirCloud(dir string) Cloud { return &dirCloud{dir: dir} }

func (c *dirCloud) Load(_ context.Context) ([]course.Course, []course.Lesson, error) {
	read := func(name string, out any) error {
		raw, err := os.ReadFile(filepath.Join(c.dir, name))
		if err != nil {
			return fmt.Errorf("content: 读课程云 %s: %w", name, err)
		}
		if len(raw) == 0 {
			return fmt.Errorf("content: 课程云 %s 是空的", name)
		}
		if err := json.Unmarshal(raw, out); err != nil {
			return fmt.Errorf("content: 解析课程云 %s: %w", name, err)
		}
		return nil
	}
	var courses []course.Course
	if err := read("courses.json", &courses); err != nil {
		return nil, nil, err
	}
	var lessons []course.Lesson
	if err := read("lessons.json", &lessons); err != nil {
		return nil, nil, err
	}
	return courses, lessons, nil
}

// ── HTTP（生产）：课程云 provider 的 /courses 与 /lessons ──

const cloudCacheTTL = 60 * time.Second

type HTTPCloud struct {
	BaseURL string
	HTTP    *http.Client
	ttl     time.Duration

	mu        sync.Mutex
	cached    bool
	fetchedAt time.Time
	courses   []course.Course
	lessons   []course.Lesson
}

// NewHTTPCloud 对接课程云 provider。基址为 <API_BASE>/qtcloud-course。
// 请求超时 5 秒；成功结果缓存 60 秒，过期重拉；拉取失败时用上一份好的（陈旧降级），
// 从没拉到过才报错（由 handler 回 503），不把上游失联伪装成内容不存在。
func NewHTTPCloud(baseURL string) *HTTPCloud {
	return &HTTPCloud{
		BaseURL: strings.TrimRight(baseURL, "/"),
		HTTP:    &http.Client{Timeout: 5 * time.Second},
		ttl:     cloudCacheTTL,
	}
}

func (c *HTTPCloud) Load(ctx context.Context) ([]course.Course, []course.Lesson, error) {
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.cached && time.Since(c.fetchedAt) < c.ttl {
		return c.courses, c.lessons, nil
	}
	var courses []course.Course
	if err := fetchJSON(ctx, c.HTTP, c.BaseURL+course.RouteCourses, &courses); err != nil {
		return c.staleOr(err)
	}
	var lessons []course.Lesson
	if err := fetchJSON(ctx, c.HTTP, c.BaseURL+course.RouteLessons, &lessons); err != nil {
		return c.staleOr(err)
	}
	c.courses, c.lessons, c.fetchedAt, c.cached = courses, lessons, time.Now(), true
	return courses, lessons, nil
}

func (c *HTTPCloud) staleOr(err error) ([]course.Course, []course.Lesson, error) {
	if c.cached {
		return c.courses, c.lessons, nil
	}
	return nil, nil, err
}

func fetchJSON[T any](ctx context.Context, client *http.Client, url string, out *T) error {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil)
	if err != nil {
		return err
	}
	resp, err := client.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("course cloud %s: HTTP %d", url, resp.StatusCode)
	}
	return json.NewDecoder(resp.Body).Decode(out)
}
