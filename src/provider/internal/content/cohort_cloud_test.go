package content

import (
	"context"
	"encoding/json"
	"errors"
	"testing"

	"github.com/quanttide/qtclass-provider/internal/learn"
)

type fakeLearning struct {
	classes  []learn.Class
	updated  learn.Class
	err      error
	gotID    string
	gotAuth  string
	gotPatch learn.ClassPatch
}

func (f *fakeLearning) ListClasses(context.Context) ([]learn.Class, error) {
	return f.classes, nil
}

func (f *fakeLearning) UpdateClass(_ context.Context, id string, patch learn.ClassPatch, auth string) (learn.Class, error) {
	f.gotID, f.gotPatch, f.gotAuth = id, patch, auth
	if f.err != nil {
		return learn.Class{}, f.err
	}
	return f.updated, nil
}

func TestCohortsMergesLearningCoreWithSidecarDisplay(t *testing.T) {
	const sidecar = `[
  {
    "id": "demo-a",
    "course": "c1",
    "name": "旧名称",
    "status": "recruiting",
    "quota": "旧额度",
    "signup": {"label": "发邮件"},
    "note": "保留备注",
    "sections": [{"label": "安排", "items": ["第 1 周"]}]
  },
  {"id": "ghost", "course": "c9", "name": "云上没有", "status": "recruiting"}
]`
	dir := writeCohortFixture(t, sidecar)
	fake := &fakeLearning{classes: []learn.Class{
		{ID: "demo-a", Course: "c1", Name: "首期", Status: "running", Quota: "免费 5 名", Start: "", CreatedAt: "2026-01-01T00:00:00Z", UpdatedAt: "2026-01-02T00:00:00Z"},
		{ID: "demo-b", Course: "c2", Name: "二期", Status: "recruiting", Quota: "免费 3 名"},
	}}
	src := NewAggregate(NewDirSidecar(dir), NewDirCloud(dir+"/cloud"), fake)

	raw, err := src.Cohorts()
	if err != nil {
		t.Fatalf("Cohorts: %v", err)
	}
	var rows []map[string]any
	if err := json.Unmarshal(raw, &rows); err != nil {
		t.Fatal(err)
	}
	if len(rows) != 2 {
		t.Fatalf("rows = %+v, want 2（ghost 应被学习云过滤）", rows)
	}
	a := rows[0]
	if a["id"] != "demo-a" || a["name"] != "首期" || a["status"] != "running" || a["quota"] != "免费 5 名" {
		t.Fatalf("demo-a core = %+v", a)
	}
	if _, ok := a["start"]; ok {
		t.Fatalf("学习云空字段不应出现: %+v", a)
	}
	if _, ok := a["signup"]; !ok {
		t.Fatalf("侧车 signup 应保留: %+v", a)
	}
	if a["note"] != "保留备注" || a["sections"] == nil {
		t.Fatalf("侧车展示字段应保留: %+v", a)
	}
	if a["created_at"] != "2026-01-01T00:00:00Z" || a["updated_at"] != "2026-01-02T00:00:00Z" {
		t.Fatalf("学习云班级时间戳应透传: %+v", a)
	}
	b := rows[1]
	if b["id"] != "demo-b" || b["name"] != "二期" || b["status"] != "recruiting" {
		t.Fatalf("demo-b = %+v", b)
	}
}

func TestUpdateCohortFromCloudMergesDisplay(t *testing.T) {
	dir := writeCohortFixture(t, sampleCohort)
	fake := &fakeLearning{updated: learn.Class{
		ID: "demo-a", Course: "c1", Name: "首期", Status: "running", Quota: "免费 5 名",
	}}
	src := NewAggregate(NewDirSidecar(dir), NewDirCloud(dir+"/cloud"), fake)

	status := "running"
	quota := "免费 5 名"
	updater := src.(CloudCohortUpdater)
	row, err := updater.UpdateCohortFromCloud(context.Background(), "demo-a", CohortPatch{Status: &status, Quota: &quota}, "Bearer admin")
	if err != nil {
		t.Fatalf("UpdateCohortFromCloud: %v", err)
	}
	if fake.gotID != "demo-a" || fake.gotAuth != "Bearer admin" || fake.gotPatch.Status == nil || *fake.gotPatch.Status != "running" {
		t.Fatalf("fake got = %+v", fake)
	}
	if row["status"] != "running" || row["quota"] != "免费 5 名" {
		t.Fatalf("row = %+v", row)
	}
	if row["signup"] == nil || row["note"] != "保留字段" || row["sections"] == nil {
		t.Fatalf("sidecar display should be merged: %+v", row)
	}
}

func TestUpdateCohortFromCloudErrorMapping(t *testing.T) {
	dir := writeCohortFixture(t, sampleCohort)
	status := "closed"
	cases := []struct {
		name string
		err  error
		want error
	}{
		{"not found", &learn.APIError{StatusCode: 404, Code: "class not found"}, ErrCohortNotFound},
		{"invalid status", &learn.APIError{StatusCode: 400, Code: "invalid status"}, ErrInvalidStatus},
		{"invalid body", &learn.APIError{StatusCode: 400, Code: "invalid body"}, ErrInvalidPatch},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			src := NewAggregate(NewDirSidecar(dir), NewDirCloud(dir+"/cloud"), &fakeLearning{err: tc.err})
			updater := src.(CloudCohortUpdater)
			_, err := updater.UpdateCohortFromCloud(context.Background(), "demo-a", CohortPatch{Status: &status}, "Bearer admin")
			if !errors.Is(err, tc.want) {
				t.Fatalf("err = %v, want %v", err, tc.want)
			}
		})
	}

	src := NewAggregate(NewDirSidecar(dir), NewDirCloud(dir+"/cloud"), &fakeLearning{
		err: &learn.APIError{StatusCode: 409, Code: "invalid status transition", ClassStatus: "recruiting"},
	})
	updater := src.(CloudCohortUpdater)
	_, err := updater.UpdateCohortFromCloud(context.Background(), "demo-a", CohortPatch{Status: &status}, "Bearer admin")
	var te *CohortTransitionError
	if !errors.As(err, &te) || te.From != "recruiting" || te.To != "closed" {
		t.Fatalf("transition err = %v", err)
	}
}
