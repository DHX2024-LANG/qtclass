package pay

import (
	"context"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"sync/atomic"
	"testing"
	"time"
)

type authServerCapture struct {
	calls       int32
	lastForm    url.Values
	accessToken func(call int32) string
}

func newAuthTokenServer(t *testing.T, capture *authServerCapture) *httptest.Server {
	t.Helper()
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost || r.URL.Path != "/oauth/token" {
			http.NotFound(w, r)
			return
		}
		if err := r.ParseForm(); err != nil {
			w.WriteHeader(http.StatusBadRequest)
			return
		}
		call := atomic.AddInt32(&capture.calls, 1)
		capture.lastForm = r.PostForm
		token := "service-jwt"
		if capture.accessToken != nil {
			token = capture.accessToken(call)
		}
		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(map[string]any{
			"access_token": token,
			"token_type":   "Bearer",
			"expires_in":   900,
		})
	}))
	t.Cleanup(srv.Close)
	return srv
}

func TestEnsureAccountUsesServiceTokenAndCaches(t *testing.T) {
	capture := &authServerCapture{}
	authUp := newAuthTokenServer(t, capture)

	var gotMethod, gotPath, gotAuthHeader, gotLegacyHeader string
	up := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath = r.Method, r.URL.Path
		gotAuthHeader = r.Header.Get("Authorization")
		gotLegacyHeader = r.Header.Get("X-Service-Token")
		w.WriteHeader(http.StatusCreated)
		_, _ = w.Write([]byte(`{"id":"acc_1","customer_id":"sub-1","balance":0}`))
	}))
	t.Cleanup(up.Close)

	c := New(up.URL, NewTokenSource(authUp.URL, "client-id", "client-secret"))
	acc, raw, err := c.EnsureAccount(context.Background(), "sub-1")
	if err != nil {
		t.Fatalf("EnsureAccount: %v", err)
	}
	if gotMethod != http.MethodPost || gotPath != "/customers/sub-1/account" || gotAuthHeader != "Bearer service-jwt" {
		t.Fatalf("request = %s %s auth=%q", gotMethod, gotPath, gotAuthHeader)
	}
	if gotLegacyHeader != "" {
		t.Fatalf("X-Service-Token must not be sent: %q", gotLegacyHeader)
	}
	if acc.ID != "acc_1" || acc.CustomerID != "sub-1" || len(raw) == 0 {
		t.Fatalf("acc = %+v raw=%s", acc, raw)
	}
	if capture.lastForm.Get("grant_type") != "client_credentials" ||
		capture.lastForm.Get("client_id") != "client-id" ||
		capture.lastForm.Get("client_secret") != "client-secret" {
		t.Fatalf("token form = %v", capture.lastForm)
	}

	// 第二次调用复用 token，不重复向 auth 换取。
	if _, _, err := c.EnsureAccount(context.Background(), "sub-2"); err != nil {
		t.Fatalf("second EnsureAccount: %v", err)
	}
	if got := atomic.LoadInt32(&capture.calls); got != 1 {
		t.Fatalf("token calls = %d, want 1", got)
	}
}

func TestTokenRefreshesAfterExpiry(t *testing.T) {
	capture := &authServerCapture{}
	authUp := newAuthTokenServer(t, capture)
	up := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write([]byte(`{}`))
	}))
	t.Cleanup(up.Close)

	source := NewTokenSource(authUp.URL, "client-id", "client-secret")
	current := time.Now()
	source.now = func() time.Time { return current }
	c := New(up.URL, source)
	if _, err := c.Do(context.Background(), http.MethodGet, "/wallet", nil); err != nil {
		t.Fatal(err)
	}
	current = current.Add(16 * time.Minute)
	if _, err := c.Do(context.Background(), http.MethodGet, "/wallet", nil); err != nil {
		t.Fatal(err)
	}
	if got := atomic.LoadInt32(&capture.calls); got != 2 {
		t.Fatalf("token calls = %d, want 2", got)
	}
}

func TestDoRefreshesTokenOn401(t *testing.T) {
	capture := &authServerCapture{accessToken: func(call int32) string {
		if call == 1 {
			return "token-1"
		}
		return "token-2"
	}}
	authUp := newAuthTokenServer(t, capture)

	var payCalls int32
	var seenAuth []string
	up := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		n := atomic.AddInt32(&payCalls, 1)
		seenAuth = append(seenAuth, r.Header.Get("Authorization"))
		if n == 1 {
			w.WriteHeader(http.StatusUnauthorized)
			_, _ = w.Write([]byte(`{"error":"unauthorized"}`))
			return
		}
		_, _ = w.Write([]byte(`{"ok":true}`))
	}))
	t.Cleanup(up.Close)

	c := New(up.URL, NewTokenSource(authUp.URL, "client-id", "client-secret"))
	resp, err := c.Do(context.Background(), http.MethodPost, "/orders", []byte(`{}`))
	if err != nil {
		t.Fatalf("Do: %v", err)
	}
	if resp.StatusCode != http.StatusOK || !strings.Contains(string(resp.Body), `"ok":true`) {
		t.Fatalf("resp = %+v", resp)
	}
	if got := atomic.LoadInt32(&capture.calls); got != 2 {
		t.Fatalf("token calls = %d, want 2", got)
	}
	if len(seenAuth) != 2 || seenAuth[0] != "Bearer token-1" || seenAuth[1] != "Bearer token-2" {
		t.Fatalf("pay auth headers = %v", seenAuth)
	}
}

func TestDoMapsAPIError(t *testing.T) {
	capture := &authServerCapture{}
	authUp := newAuthTokenServer(t, capture)
	up := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusUnprocessableEntity)
		_, _ = w.Write([]byte(`{"error":"Unprocessable Entity"}`))
	}))
	t.Cleanup(up.Close)

	c := New(up.URL, NewTokenSource(authUp.URL, "client-id", "client-secret"))
	_, err := c.Do(context.Background(), http.MethodPost, "/orders", []byte(`{}`))
	var apiErr *APIError
	if !errors.As(err, &apiErr) || apiErr.StatusCode != http.StatusUnprocessableEntity || apiErr.Code != "Unprocessable Entity" {
		t.Fatalf("err = %v", err)
	}
}

func TestDoUnavailable(t *testing.T) {
	if _, err := New("", nil).Do(context.Background(), http.MethodGet, "/wallet", nil); !errors.Is(err, ErrUnavailable) {
		t.Fatalf("err = %v, want ErrUnavailable", err)
	}
	if _, err := New("http://pay", NewTokenSource("", "id", "secret")).Do(context.Background(), http.MethodGet, "/wallet", nil); !errors.Is(err, ErrUnavailable) {
		t.Fatalf("err = %v, want ErrUnavailable", err)
	}
}

func TestTokenFetchError(t *testing.T) {
	authUp := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusUnauthorized)
		_, _ = w.Write([]byte(`{"error":"invalid_client"}`))
	}))
	t.Cleanup(authUp.Close)
	up := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		t.Fatal("pay must not be called when token fetch fails")
	}))
	t.Cleanup(up.Close)

	c := New(up.URL, NewTokenSource(authUp.URL, "client-id", "wrong"))
	_, err := c.Do(context.Background(), http.MethodGet, "/wallet", nil)
	if err == nil || !strings.Contains(err.Error(), "401") {
		t.Fatalf("err = %v, want token fetch error", err)
	}
}

var _ = io.Discard
