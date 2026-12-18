package handler

import (
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/quanttide/qtclass-provider/internal/content"
	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
)

func newCohortServer(t *testing.T, cohorts string) (http.Handler, string) {
	t.Helper()
	dir := t.TempDir()
	files := map[string]string{
		"course/course-meta.json":    `[]`,
		"course/lesson-display.json": `[]`,
		"course/examples.json":       `[]`,
		"learn/cohorts.json":         cohorts,
		"crowd/tasks.json":           `[]`,
		"cloud/courses.json":         `[]`,
		"cloud/lessons.json":         `[]`,
		"cloud/scenes.json":          `[]`,
		"cloud/criteria.json":        `[]`,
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

	roles := map[string]string{"admin-token": "admin", "user-token": ""}
	auth := http.NewServeMux()
	auth.HandleFunc("GET /userinfo", func(w http.ResponseWriter, r *http.Request) {
		token := strings.TrimPrefix(r.Header.Get("Authorization"), "Bearer ")
		role, ok := roles[token]
		if !ok {
			w.WriteHeader(http.StatusUnauthorized)
			return
		}
		_, _ = w.Write([]byte(`{"sub":"sub-` + token + `","username":"` + token + `","role":"` + role + `"}`))
	})
	up := httptest.NewServer(auth)
	t.Cleanup(up.Close)

	h := NewCohortHandler(identity.New(up.URL), content.NewDirSource(dir))
	mux := http.NewServeMux()
	mux.HandleFunc("PUT /admin/cohorts/{id}", h.Update)
	return mux, filepath.Join(dir, "learn", "cohorts.json")
}

const handlerCohorts = `[
  {
    "id": "demo-a",
    "course": "c1",
    "name": "首期",
    "status": "recruiting",
    "start": "旧日期",
    "quota": "免费 3 名",
    "signup": {"label": "发邮件"}
  }
]`

func doCohortPut(t *testing.T, h http.Handler, path, authorization, body string) *httptest.ResponseRecorder {
	t.Helper()
	req := httptest.NewRequest(http.MethodPut, path, strings.NewReader(body))
	if authorization != "" {
		req.Header.Set("Authorization", authorization)
	}
	req.Header.Set("Content-Type", "application/json")
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	return rec
}

func TestCohortUpdateRequiresAdmin(t *testing.T) {
	h, _ := newCohortServer(t, handlerCohorts)

	if rec := doCohortPut(t, h, "/admin/cohorts/demo-a", "", `{"quota":"x"}`); rec.Code != http.StatusUnauthorized {
		t.Fatalf("status = %d, want 401", rec.Code)
	}
	if rec := doCohortPut(t, h, "/admin/cohorts/demo-a", "Bearer user-token", `{"quota":"x"}`); rec.Code != http.StatusForbidden {
		t.Fatalf("status = %d, want 403", rec.Code)
	}
}

func TestCohortUpdateWritesBack(t *testing.T) {
	h, path := newCohortServer(t, handlerCohorts)

	rec := doCohortPut(t, h, "/admin/cohorts/demo-a", "Bearer admin-token",
		`{"status":"running","quota":"免费 5 名","start":""}`)
	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d, body = %s", rec.Code, rec.Body.String())
	}
	var row map[string]any
	if err := json.Unmarshal(rec.Body.Bytes(), &row); err != nil {
		t.Fatal(err)
	}
	if row["status"] != "running" || row["quota"] != "免费 5 名" {
		t.Fatalf("row = %+v", row)
	}
	if _, ok := row["start"]; ok {
		t.Fatalf("空串应清空 start: %+v", row)
	}

	raw, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(string(raw), `"quota": "免费 5 名"`) || !strings.Contains(string(raw), `"signup"`) {
		t.Fatalf("落盘内容不对: %s", raw)
	}
}

func TestCohortUpdateErrors(t *testing.T) {
	h, _ := newCohortServer(t, handlerCohorts)

	cases := []struct {
		name   string
		path   string
		body   string
		status int
		want   string
	}{
		{"未知字段", "/admin/cohorts/demo-a", `{"unknown":"x"}`, http.StatusBadRequest, "invalid body"},
		{"非法状态", "/admin/cohorts/demo-a", `{"status":"paused"}`, http.StatusBadRequest, "invalid status"},
		{"回退", "/admin/cohorts/demo-a", `{"status":"closed"}`, http.StatusConflict, "invalid status transition"},
		{"不存在", "/admin/cohorts/no-such", `{"quota":"x"}`, http.StatusNotFound, "cohort not found"},
		{"空课程键", "/admin/cohorts/demo-a", `{"course":""}`, http.StatusBadRequest, "invalid body"},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			rec := doCohortPut(t, h, tc.path, "Bearer admin-token", tc.body)
			if rec.Code != tc.status {
				t.Fatalf("status = %d, want %d, body = %s", rec.Code, tc.status, rec.Body.String())
			}
			body, _ := io.ReadAll(rec.Body)
			if !strings.Contains(string(body), tc.want) {
				t.Fatalf("body = %s, want %q", body, tc.want)
			}
		})
	}
}
