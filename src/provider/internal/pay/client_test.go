package pay

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestEnsureAccount(t *testing.T) {
	var gotMethod, gotPath, gotToken string
	up := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath, gotToken = r.Method, r.URL.Path, r.Header.Get("X-Service-Token")
		w.WriteHeader(http.StatusCreated)
		_, _ = w.Write([]byte(`{"id":"acc_1","customer_id":"sub-1","balance":0}`))
	}))
	t.Cleanup(up.Close)

	c := New(up.URL, "svc-token")
	acc, raw, err := c.EnsureAccount(context.Background(), "sub-1")
	if err != nil {
		t.Fatalf("EnsureAccount: %v", err)
	}
	if gotMethod != http.MethodPost || gotPath != "/customers/sub-1/account" || gotToken != "svc-token" {
		t.Fatalf("request = %s %s token=%q", gotMethod, gotPath, gotToken)
	}
	if acc.ID != "acc_1" || acc.CustomerID != "sub-1" || len(raw) == 0 {
		t.Fatalf("acc = %+v raw=%s", acc, raw)
	}
}

func TestDoMapsAPIError(t *testing.T) {
	up := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusUnprocessableEntity)
		_, _ = w.Write([]byte(`{"error":"Unprocessable Entity"}`))
	}))
	t.Cleanup(up.Close)

	c := New(up.URL, "svc-token")
	_, err := c.Do(context.Background(), http.MethodPost, "/orders", []byte(`{}`))
	var apiErr *APIError
	if !errors.As(err, &apiErr) || apiErr.StatusCode != http.StatusUnprocessableEntity || apiErr.Code != "Unprocessable Entity" {
		t.Fatalf("err = %v", err)
	}
}

func TestDoUnavailable(t *testing.T) {
	c := New("", "")
	if _, err := c.Do(context.Background(), http.MethodGet, "/wallet", nil); !errors.Is(err, ErrUnavailable) {
		t.Fatalf("err = %v, want ErrUnavailable", err)
	}
}
