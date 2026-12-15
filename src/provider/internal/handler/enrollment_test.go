package handler

import (
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"strings"
	"testing"

	"github.com/quanttide/qtclass-provider/internal/store"
	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
)

// newEnrollServer 起一个身份云 mock + 报名处理器，班级表用两条：一条招生中，一条已开班。
func newEnrollServer(t *testing.T, authStatus int) (http.Handler, func() []store.Enrollment) {
	t.Helper()
	return newEnrollServerWithBody(t, authStatus, "")
}

// newEnrollServerWithBody 同上，但可指定身份云 401 的响应体（验证三码分支用）。
func newEnrollServerWithBody(t *testing.T, authStatus int, authBody string) (http.Handler, func() []store.Enrollment) {
	t.Helper()

	auth := http.NewServeMux()
	auth.HandleFunc("GET /userinfo", func(w http.ResponseWriter, r *http.Request) {
		if authStatus != http.StatusOK {
			w.WriteHeader(authStatus)
			_, _ = w.Write([]byte(authBody))
			return
		}
		_, _ = w.Write([]byte(`{"sub":"sub-1","username":"zhangsan","nickname":"张三"}`))
	})
	up := httptest.NewServer(auth)
	t.Cleanup(up.Close)

	st, err := store.New(store.Config{Driver: "file", Path: filepath.Join(t.TempDir(), "enrollments.json")})
	if err != nil {
		t.Fatal(err)
	}
	statuses := map[string]string{"demo-cohort-1": "recruiting", "demo-cohort-3": "running"}
	h := NewEnrollmentHandler(
		identity.New(up.URL),
		st,
		func(id string) (string, bool, error) {
			s, ok := statuses[id]
			return s, ok, nil
		},
	)

	mux := http.NewServeMux()
	mux.HandleFunc("POST /enroll", h.Enroll)
	mux.HandleFunc("GET /enrollments", h.List)
	return mux, func() []store.Enrollment {
		rows, err := st.BySubject("sub-1")
		if err != nil {
			t.Fatalf("BySubject: %v", err)
		}
		return rows
	}
}

func doEnroll(t *testing.T, h http.Handler, cohortID, authorization string) *httptest.ResponseRecorder {
	t.Helper()
	body := `{"cohortId":"` + cohortID + `"}`
	req := httptest.NewRequest(http.MethodPost, "/enroll", strings.NewReader(body))
	if authorization != "" {
		req.Header.Set("Authorization", authorization)
	}
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	return rec
}

func TestEnrollCreatesRecord(t *testing.T) {
	h, rows := newEnrollServer(t, http.StatusOK)

	rec := doEnroll(t, h, "demo-cohort-1", "Bearer jwt-1")
	if rec.Code != http.StatusCreated {
		t.Fatalf("status = %d, body = %s", rec.Code, rec.Body.String())
	}

	var resp enrollResponse
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatal(err)
	}
	if !resp.Created || resp.Enrollment.Subject != "sub-1" || resp.Enrollment.CohortID != "demo-cohort-1" {
		t.Fatalf("resp = %+v", resp)
	}
	if got := rows(); len(got) != 1 {
		t.Fatalf("落库记录 = %+v", got)
	}
}

func TestEnrollTwiceReturnsExisting(t *testing.T) {
	h, rows := newEnrollServer(t, http.StatusOK)

	doEnroll(t, h, "demo-cohort-1", "Bearer jwt-1")
	rec := doEnroll(t, h, "demo-cohort-1", "Bearer jwt-1")

	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d, want 200（幂等）", rec.Code)
	}
	var resp enrollResponse
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatal(err)
	}
	if resp.Created {
		t.Fatal("重复报名 created = true")
	}
	if got := rows(); len(got) != 1 {
		t.Fatalf("记录数 = %d, want 1", len(got))
	}
}

func TestEnrollRequiresAuthorization(t *testing.T) {
	h, rows := newEnrollServer(t, http.StatusOK)

	rec := doEnroll(t, h, "demo-cohort-1", "")
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("status = %d, want 401", rec.Code)
	}
	if got := rows(); len(got) != 0 {
		t.Fatalf("无凭据却落了记录：%+v", got)
	}
}

func TestEnrollRejectsInvalidToken(t *testing.T) {
	h, _ := newEnrollServer(t, http.StatusUnauthorized)

	rec := doEnroll(t, h, "demo-cohort-1", "Bearer bad")
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("status = %d, want 401", rec.Code)
	}
}

func TestEnrollReportsAuthUpstreamFailure(t *testing.T) {
	h, _ := newEnrollServer(t, http.StatusInternalServerError)

	rec := doEnroll(t, h, "demo-cohort-1", "Bearer jwt-1")
	if rec.Code != http.StatusBadGateway {
		t.Fatalf("status = %d, want 502（身份云不可用不自行放行）", rec.Code)
	}
}

func TestEnrollUnknownCohort(t *testing.T) {
	h, _ := newEnrollServer(t, http.StatusOK)

	rec := doEnroll(t, h, "no-such-cohort", "Bearer jwt-1")
	if rec.Code != http.StatusNotFound {
		t.Fatalf("status = %d, want 404", rec.Code)
	}
}

func TestEnrollClosedCohortConflicts(t *testing.T) {
	h, _ := newEnrollServer(t, http.StatusOK)

	rec := doEnroll(t, h, "demo-cohort-3", "Bearer jwt-1")
	if rec.Code != http.StatusConflict {
		t.Fatalf("status = %d, want 409", rec.Code)
	}
	if !strings.Contains(rec.Body.String(), `"status":"running"`) {
		t.Fatalf("响应应带上实际状态：%s", rec.Body.String())
	}
}

func TestEnrollRejectsEmptyBody(t *testing.T) {
	h, _ := newEnrollServer(t, http.StatusOK)

	req := httptest.NewRequest(http.MethodPost, "/enroll", strings.NewReader(`{}`))
	req.Header.Set("Authorization", "Bearer jwt-1")
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)

	if rec.Code != http.StatusBadRequest {
		t.Fatalf("status = %d, want 400", rec.Code)
	}
}

func TestListEnrollments(t *testing.T) {
	h, _ := newEnrollServer(t, http.StatusOK)
	doEnroll(t, h, "demo-cohort-1", "Bearer jwt-1")

	req := httptest.NewRequest(http.MethodGet, "/enrollments", nil)
	req.Header.Set("Authorization", "Bearer jwt-1")
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d", rec.Code)
	}
	var resp listResponse
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatal(err)
	}
	if len(resp.Enrollments) != 1 || resp.Enrollments[0].CohortID != "demo-cohort-1" {
		t.Fatalf("resp = %+v", resp)
	}
}

func TestListEnrollmentsEmptyIsArray(t *testing.T) {
	h, _ := newEnrollServer(t, http.StatusOK)

	req := httptest.NewRequest(http.MethodGet, "/enrollments", nil)
	req.Header.Set("Authorization", "Bearer jwt-1")
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)

	if !strings.Contains(rec.Body.String(), `"enrollments":[]`) {
		t.Fatalf("空列表应是 []，不是 null：%s", rec.Body.String())
	}
}

// ── 后台报名视图（管理员） ──

// newAdminServer 起一个带角色的身份云 mock：两个账号，一个 admin、一个普通用户。
func newAdminServer(t *testing.T) (http.Handler, func() []store.Enrollment) {
	t.Helper()

	// 一个 handler 按凭据分角色：两个账号，一个管理员、一个普通用户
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

	st, err := store.New(store.Config{Driver: "file", Path: filepath.Join(t.TempDir(), "enrollments.json")})
	if err != nil {
		t.Fatal(err)
	}
	h := NewEnrollmentHandler(
		identity.New(up.URL),
		st,
		func(id string) (string, bool, error) {
			if id == "demo-cohort-1" || id == "demo-cohort-2" {
				return "recruiting", true, nil
			}
			return "", false, nil
		},
	)
	mux := http.NewServeMux()
	mux.HandleFunc("POST /enroll", h.Enroll)
	mux.HandleFunc("GET /admin/enrollments", h.AdminList)
	return mux, func() []store.Enrollment {
		rows, err := st.All("")
		if err != nil {
			t.Fatalf("All: %v", err)
		}
		return rows
	}
}

func doAdminCall(t *testing.T, h http.Handler, path, authorization string) *httptest.ResponseRecorder {
	t.Helper()
	req := httptest.NewRequest(http.MethodGet, path, nil)
	if authorization != "" {
		req.Header.Set("Authorization", authorization)
	}
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	return rec
}

func TestAdminListRequiresAuth(t *testing.T) {
	h, _ := newAdminServer(t)

	if rec := doAdminCall(t, h, "/admin/enrollments", ""); rec.Code != http.StatusUnauthorized {
		t.Fatalf("status = %d, want 401", rec.Code)
	}
}

func TestAdminListRejectsNonAdmin(t *testing.T) {
	h, _ := newAdminServer(t)

	rec := doAdminCall(t, h, "/admin/enrollments", "Bearer user-token")
	if rec.Code != http.StatusForbidden {
		t.Fatalf("status = %d, want 403（普通账号不能看全量报名）", rec.Code)
	}
	if !strings.Contains(rec.Body.String(), "admin required") {
		t.Fatalf("body = %s", rec.Body.String())
	}
}

func TestAdminListReturnsRowsAndCounts(t *testing.T) {
	h, _ := newAdminServer(t)
	// 两个人都报示例班一，其中一人再报示例班二
	doEnroll(t, h, "demo-cohort-1", "Bearer admin-token")
	doEnroll(t, h, "demo-cohort-1", "Bearer user-token")
	doEnroll(t, h, "demo-cohort-2", "Bearer user-token")

	rec := doAdminCall(t, h, "/admin/enrollments", "Bearer admin-token")
	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d, body = %s", rec.Code, rec.Body.String())
	}
	var resp adminListResponse
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatal(err)
	}
	if len(resp.Enrollments) != 3 {
		t.Fatalf("记录数 = %d, want 3", len(resp.Enrollments))
	}
	if resp.Counts["demo-cohort-1"] != 2 || resp.Counts["demo-cohort-2"] != 1 {
		t.Fatalf("counts = %+v", resp.Counts)
	}
}

func TestAdminListFiltersByCohortButKeepsCounts(t *testing.T) {
	h, _ := newAdminServer(t)
	doEnroll(t, h, "demo-cohort-1", "Bearer admin-token")
	doEnroll(t, h, "demo-cohort-2", "Bearer admin-token")

	rec := doAdminCall(t, h, "/admin/enrollments?cohortId=demo-cohort-2", "Bearer admin-token")
	var resp adminListResponse
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatal(err)
	}
	if len(resp.Enrollments) != 1 || resp.Enrollments[0].CohortID != "demo-cohort-2" {
		t.Fatalf("过滤后记录 = %+v", resp.Enrollments)
	}
	// 计数不过滤：后台看的是全班量，不是当前筛选结果的量
	if resp.Counts["demo-cohort-1"] != 1 {
		t.Fatalf("counts 应保留全量：%+v", resp.Counts)
	}
}

func TestAdminListEmptyIsArrayAndObject(t *testing.T) {
	h, _ := newAdminServer(t)

	rec := doAdminCall(t, h, "/admin/enrollments", "Bearer admin-token")
	body := rec.Body.String()
	if !strings.Contains(body, `"enrollments":[]`) || !strings.Contains(body, `"counts":{}`) {
		t.Fatalf("空数据形态不对：%s", body)
	}
}

// 三种令牌码给不同提示：撤销与过期都引导重建令牌，但文案要能分辨。
func TestEnrollDistinguishesTokenCodes(t *testing.T) {
	cases := []struct {
		upstreamBody  string
		wantError     string
		wantChallenge string
	}{
		{`{"error":"token_revoked","error_description":"令牌已撤销"}`, "token_revoked", identity.ChallengeRevoked},
		{`{"error":"token_expired","error_description":"令牌已过期"}`, "token_expired", identity.ChallengeExpired},
		{`{"error":"invalid_token"}`, "authorization_required", identity.ChallengeInvalidToken},
	}
	for _, tc := range cases {
		t.Run(tc.wantError, func(t *testing.T) {
			h, rows := newEnrollServerWithBody(t, http.StatusUnauthorized, tc.upstreamBody)

			rec := doEnroll(t, h, "demo-cohort-1", "Bearer pat-or-jwt")
			if rec.Code != http.StatusUnauthorized {
				t.Fatalf("status = %d, want 401", rec.Code)
			}
			var body map[string]string
			if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
				t.Fatal(err)
			}
			if body["error"] != tc.wantError {
				t.Fatalf("error = %q, want %q", body["error"], tc.wantError)
			}
			if got := rec.Header().Get("WWW-Authenticate"); got != tc.wantChallenge {
				t.Fatalf("WWW-Authenticate = %q, want %q", got, tc.wantChallenge)
			}
			if got := rows(); len(got) != 0 {
				t.Fatalf("鉴权失败却落了记录：%+v", got)
			}
		})
	}
}

// /me 与报名同一套失败口径。
func TestMeFailureMapping(t *testing.T) {
	cases := []struct {
		name          string
		upstream      int
		body          string
		wantStatus    int
		wantError     string
		wantChallenge string
	}{
		{"已撤销", http.StatusUnauthorized, `{"error":"token_revoked"}`, http.StatusUnauthorized, "token_revoked", identity.ChallengeRevoked},
		{"已过期", http.StatusUnauthorized, `{"error":"token_expired"}`, http.StatusUnauthorized, "token_expired", identity.ChallengeExpired},
		{"无效", http.StatusUnauthorized, `{"error":"invalid_token"}`, http.StatusUnauthorized, "authorization_required", identity.ChallengeInvalidToken},
		{"上游挂", http.StatusInternalServerError, `boom`, http.StatusBadGateway, "auth_upstream_unavailable", ""},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			up := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
				w.WriteHeader(tc.upstream)
				_, _ = w.Write([]byte(tc.body))
			}))
			t.Cleanup(up.Close)

			h := NewMeHandler(identity.New(up.URL))
			req := httptest.NewRequest(http.MethodGet, "/me", nil)
			req.Header.Set("Authorization", "Bearer x")
			rec := httptest.NewRecorder()
			h.ServeHTTP(rec, req)

			if rec.Code != tc.wantStatus {
				t.Fatalf("status = %d, want %d", rec.Code, tc.wantStatus)
			}
			var body map[string]string
			if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
				t.Fatal(err)
			}
			if body["error"] != tc.wantError {
				t.Fatalf("error = %q, want %q", body["error"], tc.wantError)
			}
			if got := rec.Header().Get("WWW-Authenticate"); got != tc.wantChallenge {
				t.Fatalf("WWW-Authenticate = %q, want %q", got, tc.wantChallenge)
			}
		})
	}
}

// /me 成功：账号字段整份返回，role 也带上（后台据此判管理员）。
func TestMeSuccess(t *testing.T) {
	up := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte(`{"sub":"sub-9","username":"lisi","nickname":"李四","email":"l@example.com","role":"admin"}`))
	}))
	t.Cleanup(up.Close)

	h := NewMeHandler(identity.New(up.URL))
	req := httptest.NewRequest(http.MethodGet, "/me", nil)
	req.Header.Set("Authorization", "Bearer x")
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("status = %d, body = %s", rec.Code, rec.Body.String())
	}
	var user identity.User
	if err := json.Unmarshal(rec.Body.Bytes(), &user); err != nil {
		t.Fatal(err)
	}
	if user.Sub != "sub-9" || user.Role != "admin" || !isAdmin(user) {
		t.Fatalf("user = %+v", user)
	}
}

// 内容读失败时报名回 503：内容失联 ≠ 班不存在，不能拿 404 糊弄。
func TestEnrollContentUnavailable(t *testing.T) {
	auth := http.NewServeMux()
	auth.HandleFunc("GET /userinfo", func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte(`{"sub":"sub-1","username":"zhangsan","nickname":"张三"}`))
	})
	up := httptest.NewServer(auth)
	t.Cleanup(up.Close)

	st, err := store.New(store.Config{Driver: "file", Path: filepath.Join(t.TempDir(), "enrollments.json")})
	if err != nil {
		t.Fatal(err)
	}
	h := NewEnrollmentHandler(identity.New(up.URL), st, func(string) (string, bool, error) {
		return "", false, errors.New("content: 读 oss 失败")
	})
	mux := http.NewServeMux()
	mux.HandleFunc("POST /enroll", h.Enroll)

	req := httptest.NewRequest(http.MethodPost, "/enroll", strings.NewReader(`{"cohortId":"demo-cohort-1"}`))
	req.Header.Set("Authorization", "Bearer jwt-1")
	req.Header.Set("Content-Type", "application/json")
	rec := httptest.NewRecorder()
	mux.ServeHTTP(rec, req)
	if rec.Code != http.StatusServiceUnavailable {
		t.Fatalf("status = %d, want 503；body=%s", rec.Code, rec.Body.String())
	}
}
