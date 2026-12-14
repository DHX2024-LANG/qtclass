package content

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// 夹具目录：合成测试数据（不含线上内容；字段形状照契约）。
func fixtureDir(t *testing.T) string {
	t.Helper()
	dir := filepath.Join("..", "..", "..", "..", "tests", "fixtures", "sample-content")
	if _, err := os.Stat(filepath.Join(dir, "course", "lessons.json")); err != nil {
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

	body, err := src.Content()
	if err != nil {
		t.Fatalf("Content: %v", err)
	}
	for _, want := range []string{`"version":1`, `"courses":`, `"cohorts":`, `"examples":`, `"lessons":`, `"tasks":`} {
		if !strings.Contains(string(body), want) {
			t.Fatalf("content 载荷缺 %s", want)
		}
	}
}

// 目录直读：改文件立刻生效——这是「内容不进二进制」的可测面。
func TestDirSourceReadsFresh(t *testing.T) {
	dir := t.TempDir()
	for _, key := range []string{
		"course/courses.json", "course/lite-courses.json", "course/examples.json",
		"course/lessons.json", "learn/cohorts.json", "crowd/tasks.json",
	} {
		path := filepath.Join(dir, filepath.FromSlash(key))
		if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(path, []byte(`[{"id":"x"}]`), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	src := NewDirSource(dir)
	if _, err := src.Content(); err != nil {
		t.Fatalf("Content: %v", err)
	}
	// 改文件后不重启再读，就是新值
	if err := os.WriteFile(filepath.Join(dir, "course", "lessons.json"), []byte(`[{"id":"y"}]`), 0o644); err != nil {
		t.Fatal(err)
	}
	body, err := src.Content()
	if err != nil {
		t.Fatalf("Content: %v", err)
	}
	if !strings.Contains(string(body), `"y"`) {
		t.Fatalf("内容没有跟着文件走: %.200s", body)
	}
}

// 缺文件整体报错，不给半份载荷。
func TestDirSourceMissingFileFails(t *testing.T) {
	dir := t.TempDir()
	if err := os.MkdirAll(filepath.Join(dir, "course"), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dir, "course", "courses.json"), []byte(`[]`), 0o644); err != nil {
		t.Fatal(err)
	}
	src := NewDirSource(dir)
	if _, err := src.Courses(); err != nil {
		t.Fatalf("Courses: %v", err)
	}
	if _, err := src.Content(); err == nil {
		t.Fatal("Content 应该报错（缺五份里的其余四份）")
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
