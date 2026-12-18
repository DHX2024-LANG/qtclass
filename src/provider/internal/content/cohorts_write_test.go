package content

import (
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func writeCohortFixture(t *testing.T, cohorts string) string {
	t.Helper()
	dir := t.TempDir()
	writeFixture(t, dir)
	path := filepath.Join(dir, "learn", "cohorts.json")
	if err := os.WriteFile(path, []byte(cohorts), 0o644); err != nil {
		t.Fatal(err)
	}
	return dir
}

const sampleCohort = `[
  {
    "id": "demo-a",
    "course": "c1",
    "name": "首期",
    "status": "recruiting",
    "start": "旧日期",
    "quota": "免费 3 名",
    "signup": {"label": "发邮件", "href": "mailto:demo@example.com"},
    "note": "保留字段",
    "sections": [{"label": "安排", "items": ["第 1 周"]}]
  }
]`

func strPtr(v string) *string { return &v }

func TestUpdateCohortPatchesFieldsAndPreservesUnknown(t *testing.T) {
	dir := writeCohortFixture(t, sampleCohort)
	src := NewDirSource(dir)

	updated, err := src.UpdateCohort("demo-a", CohortPatch{
		Status: strPtr("running"),
		Quota:  strPtr("免费 5 名"),
		Start:  strPtr(""), // 清空可选字段
	})
	if err != nil {
		t.Fatalf("UpdateCohort: %v", err)
	}
	if updated["status"] != "running" || updated["quota"] != "免费 5 名" {
		t.Fatalf("updated = %+v", updated)
	}
	if _, ok := updated["start"]; ok {
		t.Fatalf("空串应清空 start: %+v", updated)
	}
	if _, ok := updated["signup"]; !ok {
		t.Fatalf("未传的 signup 应原样保留: %+v", updated)
	}

	// 写回后读面立刻是新值（目录直读）
	raw, err := NewDirSource(dir).Cohorts()
	if err != nil {
		t.Fatal(err)
	}
	var rows []map[string]any
	if err := json.Unmarshal(raw, &rows); err != nil {
		t.Fatal(err)
	}
	if rows[0]["quota"] != "免费 5 名" || rows[0]["note"] != "保留字段" {
		t.Fatalf("持久化内容不对: %s", raw)
	}
	if strings.Contains(string(raw), `"start"`) {
		t.Fatalf("清空的 start 不应写回文件: %s", raw)
	}
}

func TestUpdateCohortStatusGuards(t *testing.T) {
	dir := writeCohortFixture(t, sampleCohort)
	src := NewDirSource(dir)

	// 跳级：recruiting -> closed 非法
	if _, err := src.UpdateCohort("demo-a", CohortPatch{Status: strPtr("closed")}); err == nil {
		t.Fatal("跳级应报错")
	} else {
		var te *CohortTransitionError
		if !errors.As(err, &te) || te.From != "recruiting" || te.To != "closed" {
			t.Fatalf("err = %v", err)
		}
	}

	// 正常逐级：recruiting -> running -> closed
	if _, err := src.UpdateCohort("demo-a", CohortPatch{Status: strPtr("running")}); err != nil {
		t.Fatal(err)
	}
	if _, err := src.UpdateCohort("demo-a", CohortPatch{Status: strPtr("closed")}); err != nil {
		t.Fatal(err)
	}

	// 回退：closed -> running 非法，且不写坏原值
	if _, err := src.UpdateCohort("demo-a", CohortPatch{Status: strPtr("running")}); err == nil {
		t.Fatal("回退应报错")
	} else {
		var te *CohortTransitionError
		if !errors.As(err, &te) || te.From != "closed" {
			t.Fatalf("err = %v", err)
		}
	}
	raw, _ := src.Cohorts()
	if !strings.Contains(string(raw), `"status": "closed"`) {
		t.Fatalf("失败的迁移不应改状态: %s", raw)
	}

	// 非法状态名
	if _, err := src.UpdateCohort("demo-a", CohortPatch{Status: strPtr("paused")}); !errors.Is(err, ErrInvalidStatus) {
		t.Fatalf("err = %v", err)
	}
}

func TestUpdateCohortErrors(t *testing.T) {
	dir := writeCohortFixture(t, sampleCohort)
	src := NewDirSource(dir)

	if _, err := src.UpdateCohort("no-such", CohortPatch{Quota: strPtr("x")}); !errors.Is(err, ErrCohortNotFound) {
		t.Fatalf("err = %v", err)
	}
	if _, err := src.UpdateCohort("demo-a", CohortPatch{Course: strPtr("")}); !errors.Is(err, ErrInvalidPatch) {
		t.Fatalf("空 course 应报 ErrInvalidPatch: %v", err)
	}
}
