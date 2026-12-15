package content

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
)

// TestSampleContent_KeyConsistency 合成夹具的键一致性守卫：
// 同键必同名，lessons / cohorts / examples 的 course 必在 lite-courses 键集内。
// 真实内容快照的同一组约束见父仓 scripts/check-content.py。
func TestSampleContent_KeyConsistency(t *testing.T) {
	base := filepath.Join("..", "..", "..", "..", "tests", "fixtures", "sample-content")
	read := func(rel string, out any) {
		t.Helper()
		raw, err := os.ReadFile(filepath.Join(base, rel))
		if err != nil {
			t.Fatalf("read %s: %v", rel, err)
		}
		if err := json.Unmarshal(raw, out); err != nil {
			t.Fatalf("parse %s: %v", rel, err)
		}
	}

	var liteCourses []struct {
		Slug string `json:"slug"`
		Name string `json:"name"`
	}
	read("course/lite-courses.json", &liteCourses)
	bySlug := make(map[string]string, len(liteCourses))
	for _, c := range liteCourses {
		bySlug[c.Slug] = c.Name
	}

	var studio struct {
		Courses []struct {
			ID   string `json:"id"`
			Name string `json:"name"`
		} `json:"courses"`
	}
	read("course/courses.json", &studio)
	for _, c := range studio.Courses {
		if name, ok := bySlug[c.ID]; ok && name != c.Name {
			t.Fatalf("同键异名 %s: courses.json=%s lite-courses.json=%s", c.ID, c.Name, name)
		}
	}

	var lessons []struct {
		Course string `json:"course"`
	}
	read("course/lessons.json", &lessons)
	var cohorts []struct {
		Course string `json:"course"`
	}
	read("learn/cohorts.json", &cohorts)
	var examples []struct {
		Course string `json:"course"`
	}
	read("course/examples.json", &examples)

	for i, l := range lessons {
		if _, ok := bySlug[l.Course]; !ok {
			t.Fatalf("lessons[%d] course=%q 不在 lite-courses 键集", i, l.Course)
		}
	}
	for i, c := range cohorts {
		if _, ok := bySlug[c.Course]; !ok {
			t.Fatalf("cohorts[%d] course=%q 不在 lite-courses 键集", i, c.Course)
		}
	}
	for i, e := range examples {
		if _, ok := bySlug[e.Course]; !ok {
			t.Fatalf("examples[%d] course=%q 不在 lite-courses 键集", i, e.Course)
		}
	}
}
