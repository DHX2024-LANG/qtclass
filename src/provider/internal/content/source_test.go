package content

import (
	"context"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

// 夹具目录：合成测试数据（不含线上内容；字段形状照契约）。
func fixtureDir(t *testing.T) string {
	t.Helper()
	dir := filepath.Join("..", "..", "..", "..", "tests", "fixtures", "sample-content")
	if _, err := os.Stat(filepath.Join(dir, "course", "course-meta.json")); err != nil {
		t.Fatalf("合成夹具缺失 %s: %v", dir, err)
	}
	return dir
}

func TestDirSourceServesThreeEndpoints(t *testing.T) {
	src := NewDirSource(fixtureDir(t))

	courses, err := src.Courses()
	if err != nil {
		t.Fatalf("Courses: %v", err)
	}
	if !strings.Contains(string(courses), `"sample-studio-course"`) {
		t.Fatalf("courses 缺课程 id: %.200s", courses)
	}

	cohorts, err := src.Cohorts()
	if err != nil {
		t.Fatalf("Cohorts: %v", err)
	}
	if !strings.Contains(string(cohorts), "demo-programming-1") {
		t.Fatalf("cohorts 缺班级: %.200s", cohorts)
	}

	tasks, err := src.Tasks()
	if err != nil {
		t.Fatalf("Tasks: %v", err)
	}
	if !strings.Contains(string(tasks), `"sample-task-1"`) || !strings.Contains(string(tasks), `"tasks":[`) {
		t.Fatalf("tasks 缺任务: %.200s", tasks)
	}

	body, err := src.Content()
	if err != nil {
		t.Fatalf("Content: %v", err)
	}
	for _, want := range []string{
		`"version":3`, `"courses":`, `"cohorts":`, `"examples":`, `"lessons":`,
		`"tasks":`, `"taskProgress":`, `"sourceCourseId":"demo-create"`, `"sourceLessonId":"create-01-one"`,
		`"content":{"id":"create-01-one","courseId":"demo-create","title":"示例创意第一课","description":"示例创意第一课描述","status":"published","criteria":["create-01-one-c1"]}`,
		`"scenes":[{`, `"criteria":[{`,
		`"tasks":[{"slug":"sample-task-1","title":"示例任务一","description":"示例任务一摘要","detail":`,
		`"taskProgress":[{"taskSlug":"sample-task-1","status":"todo"}`,
	} {
		if !strings.Contains(string(body), want) {
			t.Fatalf("content 载荷缺 %s", want)
		}
	}
}

// writeFixture 写一组最小可用的侧车 + 课程云导出文件。
func writeFixture(t *testing.T, dir string) {
	t.Helper()
	files := map[string]string{
		"course/course-meta.json":    `[{"key":"c1","icon":"📁","track":"通识","level":"入门"}]`,
		"course/lesson-display.json": `[{"lessonId":"l1","course":"c1","name":"l1","title":"课时一","description":"课时描述"}]`,
		"course/examples.json":       `[]`,
		"learn/cohorts.json":         `[]`,
		"crowd/tasks.json":           `[{"slug":"t1","title":"任务一","description":"摘要","status":"doing","detail":{"business":"b","status":"s","background":"bg","content":[],"inputs":[],"deliverable":"d","acceptance":[],"notes":[]}}]`,
		"cloud/courses.json":         `[{"id":"c1","title":"课程一","name":"c1","level":"通识","description":"简介","online":true}]`,
		"cloud/lessons.json":         `[{"title":"课时一","id":"l1","courseId":"c1","content":"","status":"published"}]`,
		"cloud/scenes.json":          `[{"id":"s1","lessonId":"l1","title":"场景一","slug":"s1","body":"场景正文","choices":[],"sortOrder":1}]`,
		"cloud/criteria.json":        `[{"id":"c1","lessonId":"l1","title":"完成","description":"完成课时"}]`,
	}
	for rel, body := range files {
		path := filepath.Join(dir, filepath.FromSlash(rel))
		if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(path, []byte(body), 0o644); err != nil {
			t.Fatal(err)
		}
	}
}

// 目录直读：改文件立刻生效——这是「内容不进二进制」的可测面。
func TestDirSourceReadsFresh(t *testing.T) {
	dir := t.TempDir()
	writeFixture(t, dir)
	src := NewDirSource(dir)
	body, err := src.Content()
	if err != nil {
		t.Fatalf("Content: %v", err)
	}
	if !strings.Contains(string(body), `"l1"`) {
		t.Fatalf("内容缺课时: %.200s", body)
	}
	// 改展示投影后不重启再读，就是新值
	path := filepath.Join(dir, "course", "lesson-display.json")
	fresh := `[{"lessonId":"l1","course":"c1","name":"l1-new","title":"课时一","description":"课时描述"}]`
	if err := os.WriteFile(path, []byte(fresh), 0o644); err != nil {
		t.Fatal(err)
	}
	body, err = src.Content()
	if err != nil {
		t.Fatalf("Content: %v", err)
	}
	if !strings.Contains(string(body), `"l1-new"`) {
		t.Fatalf("内容没有跟着文件走: %.200s", body)
	}
}

// 缺侧车整体报错，不给半份载荷。
func TestDirSourceMissingFileFails(t *testing.T) {
	dir := t.TempDir()
	writeFixture(t, dir)
	src := NewDirSource(dir)
	if _, err := src.Courses(); err != nil {
		t.Fatalf("Courses: %v", err)
	}
	if err := os.Remove(filepath.Join(dir, "learn", "cohorts.json")); err != nil {
		t.Fatal(err)
	}
	if _, err := src.Content(); err == nil {
		t.Fatal("Content 应该报错（缺 cohorts）")
	}
}

// 内容实体取自课程云：改课程云标题，输出跟着走（侧车不存标题）。
func TestAggregate_EntitiesFromCloud(t *testing.T) {
	dir := t.TempDir()
	writeFixture(t, dir)
	path := filepath.Join(dir, "cloud", "courses.json")
	newCloud := `[{"id":"c1","title":"云上标题","name":"c1","level":"通识","description":"简介","online":true}]`
	if err := os.WriteFile(path, []byte(newCloud), 0o644); err != nil {
		t.Fatal(err)
	}
	src := NewDirSource(dir)
	studio, err := src.Courses()
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(string(studio), `"云上标题"`) {
		t.Fatalf("Studio 目录未取课程云标题: %.200s", studio)
	}
	lite, err := src.Content()
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(string(lite), `"云上标题"`) {
		t.Fatalf("Lite 载荷未取课程云标题: %.200s", lite)
	}
}

func TestCohortLookupFromSource(t *testing.T) {
	lookup := NewCohortLookup(NewDirSource(fixtureDir(t)))
	status, ok, err := lookup("demo-programming-1")
	if err != nil || !ok || status == "" {
		t.Fatalf("lookup = (%q, %v, %v)", status, ok, err)
	}
	if _, ok, err := lookup("no-such-cohort"); err != nil || ok {
		t.Fatalf("未知班应 ok=false 且无错，got ok=%v err=%v", ok, err)
	}
}

// 课程云不可用：有上一份好的则陈旧降级；从没拉到过则报错（上层 503）。
func TestHTTPCloud_StaleFallback(t *testing.T) {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /courses", func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte(`[{"id":"c1","title":"课","name":"c1","level":"通识"}]`))
	})
	mux.HandleFunc("GET /lessons", func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte(`[{"title":"课1","id":"l1","courseId":"c1","content":""}]`))
	})
	srv := httptest.NewServer(mux)
	cloud := NewHTTPCloud(srv.URL)

	courses, lessons, err := cloud.Load(context.Background())
	if err != nil || len(courses) != 1 || len(lessons) != 1 {
		t.Fatalf("Load = (%d, %d, %v)", len(courses), len(lessons), err)
	}

	// 过期 + 上游挂了 → 用上一份好的
	srv.Close()
	cloud.fetchedAt = time.Now().Add(-2 * cloudCacheTTL)
	courses, lessons, err = cloud.Load(context.Background())
	if err != nil || len(courses) != 1 || len(lessons) != 1 {
		t.Fatalf("stale Load = (%d, %d, %v)", len(courses), len(lessons), err)
	}

	// 从没成功过 + 上游挂了 → 报错
	dead := NewHTTPCloud("http://127.0.0.1:1")
	if _, _, err := dead.Load(context.Background()); err == nil {
		t.Fatal("无缓存时上游不可用应报错")
	}
}

// 课堂白名单：云上课时有展示投影但 status=draft → 不下发（课程云开关）。
func TestAggregate_DraftLessonHidden(t *testing.T) {
	dir := t.TempDir()
	writeFixture(t, dir)
	path := filepath.Join(dir, "cloud", "lessons.json")
	fresh := `[{"title":"课时一","id":"l1","courseId":"c1","content":"","status":"draft"}]`
	if err := os.WriteFile(path, []byte(fresh), 0o644); err != nil {
		t.Fatal(err)
	}
	body, err := NewDirSource(dir).Content()
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(string(body), `"l1"`) {
		t.Fatalf("draft 课时不应下发: %.200s", body)
	}
}

// 课程云未上架（online=false）的课程不进课堂，也不进 Studio 目录。
func TestAggregate_OfflineCourseHiddenFromBoth(t *testing.T) {
	dir := t.TempDir()
	writeFixture(t, dir)
	path := filepath.Join(dir, "cloud", "courses.json")
	fresh := `[{"id":"c1","title":"课程一","name":"c1","level":"通识","description":"简介","online":false}]`
	if err := os.WriteFile(path, []byte(fresh), 0o644); err != nil {
		t.Fatal(err)
	}
	src := NewDirSource(dir)
	lite, err := src.Content()
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(string(lite), `"slug":"c1"`) || strings.Contains(string(lite), `"name":"课程一"`) {
		t.Fatalf("online=false 课程不应下发到课堂: %.200s", lite)
	}
	studio, err := src.Courses()
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(string(studio), `"id":"c1"`) || strings.Contains(string(studio), `"name":"课程一"`) {
		t.Fatalf("online=false 课程不应下发到 Studio 目录: %.200s", studio)
	}
}

// Studio 目录只按上架状态筛选：已上架课程即使侧车没有展示元数据也进目录，未上架课程不进。
func TestAggregate_StudioOnlyOnlineCourses(t *testing.T) {
	dir := t.TempDir()
	writeFixture(t, dir)
	cloud := filepath.Join(dir, "cloud", "courses.json")
	all := `[{"id":"c1","title":"课程一","name":"c1","level":"通识","description":"简介","online":true},` +
		`{"id":"c2","title":"课程二","name":"c2","level":"通识","description":"未上架","online":false},` +
		`{"id":"c3","title":"课程三","name":"c3","level":"通识","description":"无侧车元数据","online":true}]`
	if err := os.WriteFile(cloud, []byte(all), 0o644); err != nil {
		t.Fatal(err)
	}
	studio, err := NewDirSource(dir).Courses()
	if err != nil {
		t.Fatal(err)
	}
	for _, want := range []string{`"id":"c1"`, `"id":"c3"`, `"online":true`, `"stages":[]`} {
		if !strings.Contains(string(studio), want) {
			t.Fatalf("Studio 目录应包含已上架课程并带 %s: %.300s", want, studio)
		}
	}
	if strings.Contains(string(studio), `"id":"c2"`) {
		t.Fatalf("Studio 目录不应包含未上架课程: %.300s", studio)
	}
}

// 课堂上架白名单：云上有课时但侧车无展示投影 → 不下发。
func TestAggregate_UnlistedLessonHidden(t *testing.T) {
	dir := t.TempDir()
	writeFixture(t, dir)
	// 再加一条云课时，但不给它写 lesson-display
	cloud := filepath.Join(dir, "cloud", "lessons.json")
	if err := os.WriteFile(cloud, []byte(`[{"title":"课时一","id":"l1","courseId":"c1","content":"","status":"published"},{"title":"未上架课时","id":"l2","courseId":"c1","content":"","status":"published"}]`), 0o644); err != nil {
		t.Fatal(err)
	}
	body, err := NewDirSource(dir).Content()
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(string(body), `"l2"`) {
		t.Fatalf("无展示投影的课时不应下发: %.200s", body)
	}
}

// 解析校验：侧车不是合法 JSON 时不静默吞掉。
func TestAggregate_InvalidSidecar(t *testing.T) {
	dir := t.TempDir()
	writeFixture(t, dir)
	if err := os.WriteFile(filepath.Join(dir, "course", "course-meta.json"), []byte(`{`), 0o644); err != nil {
		t.Fatal(err)
	}
	if _, err := NewDirSource(dir).Courses(); err == nil {
		t.Fatal("非法侧车 JSON 应报错")
	}
}
