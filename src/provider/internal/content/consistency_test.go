package content

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
)

// TestSampleContent_KeyConsistency 合成夹具的键一致性守卫：
// 内容实体只在 cloud/（课程云导出）；侧车 course-meta / lesson-display / examples / cohorts
// 引用的课程键必须都在课程云键集内，课时展示必须绑定到存在的课时。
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

	var courses []struct {
		ID   string `json:"id"`
		Name string `json:"name"`
	}
	read("cloud/courses.json", &courses)
	courseKeys := make(map[string]bool, len(courses))
	for _, c := range courses {
		key := c.Name
		if key == "" {
			key = c.ID
		}
		if key == "" || c.ID == "" {
			t.Fatalf("课程缺键: %+v", c)
		}
		if courseKeys[key] {
			t.Fatalf("课程键重复: %s", key)
		}
		courseKeys[key] = true
	}

	var lessons []struct {
		ID       string `json:"id"`
		CourseID string `json:"courseId"`
	}
	read("cloud/lessons.json", &lessons)
	lessonCourse := make(map[string]string, len(lessons))
	for i, l := range lessons {
		if l.ID == "" {
			t.Fatalf("lessons[%d] 缺 id", i)
		}
		if _, ok := courseKeys[l.CourseID]; !ok {
			t.Fatalf("lessons[%d] courseId=%q 不在课程云键集", i, l.CourseID)
		}
		if _, dup := lessonCourse[l.ID]; dup {
			t.Fatalf("课时 ID 重复: %s", l.ID)
		}
		lessonCourse[l.ID] = l.CourseID
	}

	var metas []struct {
		Key string `json:"key"`
	}
	read("course/course-meta.json", &metas)
	seenMeta := make(map[string]bool, len(metas))
	for i, m := range metas {
		if _, ok := courseKeys[m.Key]; !ok {
			t.Fatalf("course-meta[%d] key=%q 不在课程云键集", i, m.Key)
		}
		if seenMeta[m.Key] {
			t.Fatalf("course-meta key 重复: %s", m.Key)
		}
		seenMeta[m.Key] = true
	}

	var displays []struct {
		LessonID string `json:"lessonId"`
		Course   string `json:"course"`
	}
	read("course/lesson-display.json", &displays)
	for i, d := range displays {
		if d.LessonID == "" {
			t.Fatalf("lesson-display[%d] 缺 lessonId", i)
		}
		courseID, ok := lessonCourse[d.LessonID]
		if !ok {
			t.Fatalf("lesson-display[%d] lessonId=%q 不在课程云课时集", i, d.LessonID)
		}
		if d.Course == "" {
			t.Fatalf("lesson-display[%d] 缺 course", i)
		}
		if _, ok := courseKeys[d.Course]; !ok {
			t.Fatalf("lesson-display[%d] course=%q 不在课程云键集", i, d.Course)
		}
		if d.Course != courseID {
			t.Fatalf("lesson-display[%d] course=%q 与课时 courseId=%q 不一致", i, d.Course, courseID)
		}
	}

	var scenes []struct {
		ID       string `json:"id"`
		LessonID string `json:"lessonId"`
	}
	read("cloud/scenes.json", &scenes)
	for i, sc := range scenes {
		if sc.ID == "" {
			t.Fatalf("scenes[%d] 缺 id", i)
		}
		if _, ok := lessonCourse[sc.LessonID]; !ok {
			t.Fatalf("scenes[%d] lessonId=%q 不在课程云课时集", i, sc.LessonID)
		}
	}
	var criteria []struct {
		ID       string `json:"id"`
		LessonID string `json:"lessonId"`
	}
	read("cloud/criteria.json", &criteria)
	for i, cr := range criteria {
		if cr.ID == "" {
			t.Fatalf("criteria[%d] 缺 id", i)
		}
		if _, ok := lessonCourse[cr.LessonID]; !ok {
			t.Fatalf("criteria[%d] lessonId=%q 不在课程云课时集", i, cr.LessonID)
		}
	}

	for _, rel := range []string{"course/examples.json", "learn/cohorts.json"} {
		var list []struct {
			Course string `json:"course"`
		}
		read(rel, &list)
		for i, row := range list {
			if _, ok := courseKeys[row.Course]; !ok {
				t.Fatalf("%s[%d] course=%q 不在课程云键集", rel, i, row.Course)
			}
		}
	}
}
