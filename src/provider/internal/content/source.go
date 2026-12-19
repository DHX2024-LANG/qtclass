package content

import (
	"bytes"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"sync"
	"time"

	"github.com/aliyun/aliyun-oss-go-sdk/oss"
)

// Sidecar 是应用侧展示元数据/班级/示例的读取面：
// 课程实体来自课程云（见 Cloud），任务定义来自众包云（见 Crowd）。
type Sidecar interface {
	Read(key string) ([]byte, error)
	Write(key string, data []byte) error
}

// 逻辑键 → 对象路径/本地相对路径（两侧永远同名同路径）。
// 课程内容实体与展示投影归课程云，任务定义归众包云，qtclass 侧只留侧车：示例、班级展示投影。
var sidecarKeys = map[string]string{
	"examples": "course/examples.json",
	"cohorts":  "learn/cohorts.json",
}

// ── 本地目录（QTCLASS_CONTENT_DIR）：开发与 e2e ──

type dirSidecar struct{ dir string }

// NewDirSidecar 目录直读侧车，每次请求读盘——改文件立刻生效。
func NewDirSidecar(dir string) Sidecar { return &dirSidecar{dir: dir} }

func (s *dirSidecar) Read(key string) ([]byte, error) {
	rel, ok := sidecarKeys[key]
	if !ok {
		return nil, fmt.Errorf("content: 未知侧车键 %q", key)
	}
	path := filepath.Join(s.dir, filepath.FromSlash(rel))
	b, err := os.ReadFile(path)
	if err != nil {
		return nil, fmt.Errorf("content: 读 %s: %w", rel, err)
	}
	if len(b) == 0 {
		return nil, fmt.Errorf("content: %s 是空的", rel)
	}
	return b, nil
}

// Write 原子替换侧车文件：临时文件写完再 rename，并发读不会看到半份 JSON。
func (s *dirSidecar) Write(key string, data []byte) error {
	rel, ok := sidecarKeys[key]
	if !ok {
		return fmt.Errorf("content: 未知侧车键 %q", key)
	}
	path := filepath.Join(s.dir, filepath.FromSlash(rel))
	dir := filepath.Dir(path)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return fmt.Errorf("content: 创建目录 %s: %w", dir, err)
	}
	tmp, err := os.CreateTemp(dir, ".sidecar-*")
	if err != nil {
		return fmt.Errorf("content: 写 %s: %w", rel, err)
	}
	tmpName := tmp.Name()
	cleanup := func() {
		_ = tmp.Close()
		_ = os.Remove(tmpName)
	}
	if _, err := tmp.Write(data); err != nil {
		cleanup()
		return fmt.Errorf("content: 写 %s: %w", rel, err)
	}
	if err := tmp.Chmod(0o644); err != nil {
		cleanup()
		return fmt.Errorf("content: 写 %s: %w", rel, err)
	}
	if err := tmp.Close(); err != nil {
		_ = os.Remove(tmpName)
		return fmt.Errorf("content: 写 %s: %w", rel, err)
	}
	if err := os.Rename(tmpName, path); err != nil {
		_ = os.Remove(tmpName)
		return fmt.Errorf("content: 写 %s: %w", rel, err)
	}
	return nil
}

// NewDirSource 本地目录聚合源：侧车读 dir，课程云实体读 dir/cloud（courses.json + lessons.json），
// 众包任务读出本地合成的 dir/crowd/tasks.json。
func NewDirSource(dir string) Source {
	return NewDirSourceWithCourse(dir, filepath.Join(dir, "cloud"))
}

// NewDirSourceWithCourse 本地目录聚合源：侧车与课程云导出可分开指定；
// 众包任务固定读 contentDir/crowd/tasks.json（仅本地开发与测试夹具，生产走 qtcloud-crowd）。
func NewDirSourceWithCourse(contentDir, courseDir string) Source {
	return NewAggregateWithCrowd(
		NewDirSidecar(contentDir), NewDirCloud(courseDir),
		NewDirCrowd(filepath.Join(contentDir, "crowd")),
	)
}

// ── OSS（生产侧车，按云分组：course/ learn/）──

const ossTTL = 60 * time.Second // 读缓存：改 OSS 后最多 60 秒生效

type ossSidecar struct {
	bucket *oss.Bucket
	ttl    time.Duration

	mu    sync.Mutex
	files map[string]ossFile // 逻辑键 → 最近一次成功读到的字节
}

type ossFile struct {
	data      []byte
	fetchedAt time.Time
}

// NewOSSSidecar 建 OSS 侧车读取面（示例 / 班级展示投影）。凭证与 endpoint 与报名存储同一套
// （与 qtclassprovider 桶同一组配置）：endpoint 走 QTCLASS_OSS_ENDPOINT，
// 本地用 OSS_ACCESS_KEY_ID/SECRET，FC 上由函数角色注入 ALIBABA_CLOUD_*。
func NewOSSSidecar(bucketName string) (Sidecar, error) {
	if bucketName == "" {
		return nil, fmt.Errorf("content: OSS 桶名为空（QTCLASS_CONTENT_BUCKET）")
	}
	endpoint := os.Getenv("QTCLASS_OSS_ENDPOINT")
	if endpoint == "" {
		endpoint = "https://oss-cn-hangzhou.aliyuncs.com"
	}
	ak := envFirst("OSS_ACCESS_KEY_ID", "ALIBABA_CLOUD_ACCESS_KEY_ID")
	sk := envFirst("OSS_ACCESS_KEY_SECRET", "ALIBABA_CLOUD_ACCESS_KEY_SECRET")
	if ak == "" || sk == "" {
		// 启动即失败：内容读不到时页面只会白屏报错，不如起不来早暴露
		return nil, fmt.Errorf("content: OSS 凭证未配置（OSS_ACCESS_KEY_ID/SECRET 或 FC 角色注入）")
	}
	opts := []oss.ClientOption{}
	if tok := envFirst("ALIBABA_CLOUD_SECURITY_TOKEN", "ALIBABA_CLOUD_SESSION_TOKEN"); tok != "" {
		opts = append(opts, oss.SecurityToken(tok))
	}
	client, err := oss.New(endpoint, ak, sk, opts...)
	if err != nil {
		return nil, fmt.Errorf("content: 创建 OSS 客户端失败: %w", err)
	}
	bucket, err := client.Bucket(bucketName)
	if err != nil {
		return nil, fmt.Errorf("content: 获取 OSS 桶失败: %w", err)
	}
	return &ossSidecar{bucket: bucket, ttl: ossTTL, files: map[string]ossFile{}}, nil
}

func (s *ossSidecar) Read(key string) ([]byte, error) {
	rel, ok := sidecarKeys[key]
	if !ok {
		return nil, fmt.Errorf("content: 未知侧车键 %q", key)
	}
	return s.get(key, rel)
}

// Write 覆盖侧车对象并同步更新内存缓存，写完的下一次读直接看到新值。
func (s *ossSidecar) Write(key string, data []byte) error {
	rel, ok := sidecarKeys[key]
	if !ok {
		return fmt.Errorf("content: 未知侧车键 %q", key)
	}
	if err := s.bucket.PutObject(rel, bytes.NewReader(data)); err != nil {
		return fmt.Errorf("content: 写 oss://%s/%s: %w", s.bucket.BucketName, rel, err)
	}
	s.mu.Lock()
	s.files[key] = ossFile{data: append([]byte(nil), data...), fetchedAt: time.Now()}
	s.mu.Unlock()
	return nil
}

// get 读单个侧车文件：TTL 内走缓存；过期重取，取失败时给上一份好的
// （宁可旧一点也不白屏），从没读到过才报错。
func (s *ossSidecar) get(key, rel string) ([]byte, error) {
	s.mu.Lock()
	defer s.mu.Unlock()

	if f, ok := s.files[key]; ok && time.Since(f.fetchedAt) < s.ttl {
		return f.data, nil
	}
	data, err := s.fetch(rel)
	if err != nil {
		if f, ok := s.files[key]; ok {
			return f.data, nil // 陈旧但可用
		}
		return nil, err
	}
	s.files[key] = ossFile{data: data, fetchedAt: time.Now()}
	return data, nil
}

func (s *ossSidecar) fetch(rel string) ([]byte, error) {
	body, err := s.bucket.GetObject(rel)
	if err != nil {
		return nil, fmt.Errorf("content: 读 oss://%s/%s: %w", s.bucket.BucketName, rel, err)
	}
	defer body.Close()
	data, err := io.ReadAll(body)
	if err != nil {
		return nil, fmt.Errorf("content: 读 oss://%s/%s: %w", s.bucket.BucketName, rel, err)
	}
	if len(data) == 0 {
		return nil, fmt.Errorf("content: oss://%s/%s 是空的", s.bucket.BucketName, rel)
	}
	return data, nil
}

func envFirst(keys ...string) string {
	for _, k := range keys {
		if v := os.Getenv(k); v != "" {
			return v
		}
	}
	return ""
}
