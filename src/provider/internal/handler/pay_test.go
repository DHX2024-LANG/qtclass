package handler

import (
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/quanttide/qtclass-provider/internal/pay"
	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
)

func newPayMux(t *testing.T, enabled bool) (http.Handler, *capturePay) {
	t.Helper()
	auth := http.NewServeMux()
	auth.HandleFunc("POST /oauth/token", func(w http.ResponseWriter, r *http.Request) {
		if r.FormValue("grant_type") != "client_credentials" || r.FormValue("client_id") != "client-id" || r.FormValue("client_secret") != "client-secret" {
			w.WriteHeader(http.StatusUnauthorized)
			_, _ = w.Write([]byte(`{"error":"invalid_client"}`))
			return
		}
		_, _ = w.Write([]byte(`{"access_token":"service-jwt","token_type":"Bearer","expires_in":900}`))
	})
	auth.HandleFunc("GET /userinfo", func(w http.ResponseWriter, r *http.Request) {
		switch strings.TrimPrefix(r.Header.Get("Authorization"), "Bearer ") {
		case "admin-token":
			_, _ = w.Write([]byte(`{"sub":"sub-admin","username":"admin","role":"admin"}`))
		case "user-token":
			_, _ = w.Write([]byte(`{"sub":"sub-user","username":"alice"}`))
		default:
			w.WriteHeader(http.StatusUnauthorized)
			_, _ = w.Write([]byte(`{"error":"invalid_token"}`))
		}
	})
	authUp := httptest.NewServer(auth)
	t.Cleanup(authUp.Close)

	cap := &capturePay{}
	payMux := http.NewServeMux()
	payMux.HandleFunc("POST /customers/{customer_id}/account", func(w http.ResponseWriter, r *http.Request) {
		cap.serviceToken = r.Header.Get("Authorization")
		cap.legacyServiceToken = r.Header.Get("X-Service-Token")
		customer := r.PathValue("customer_id")
		w.WriteHeader(http.StatusCreated)
		_, _ = w.Write([]byte(`{"id":"acc_` + customer + `","customer_id":"` + customer + `","balance":0}`))
	})
	payMux.HandleFunc("GET /accounts/{id}/transactions", func(w http.ResponseWriter, r *http.Request) {
		_, _ = w.Write([]byte(`{"account_id":"` + r.PathValue("id") + `","transactions":[],"limit":"` + r.URL.Query().Get("limit") + `"}`))
	})
	payMux.HandleFunc("GET /accounts/{id}/coupons", func(w http.ResponseWriter, r *http.Request) {
		_, _ = w.Write([]byte(`{"account_id":"` + r.PathValue("id") + `","coupons":[]}`))
	})
	payMux.HandleFunc("GET /accounts/{id}/vouchers", func(w http.ResponseWriter, r *http.Request) {
		_, _ = w.Write([]byte(`{"account_id":"` + r.PathValue("id") + `","vouchers":[]}`))
	})
	payMux.HandleFunc("POST /orders", func(w http.ResponseWriter, r *http.Request) {
		cap.lastBody, _ = io.ReadAll(r.Body)
		w.WriteHeader(http.StatusCreated)
		_, _ = w.Write([]byte(`{"id":"O-1","status":"settled"}`))
	})
	payMux.HandleFunc("GET /orders/{id}", func(w http.ResponseWriter, r *http.Request) {
		if r.PathValue("id") == "O-2" {
			_, _ = w.Write([]byte(`{"id":"O-2","account_id":"acc_other","customer_id":"other"}`))
			return
		}
		_, _ = w.Write([]byte(`{"id":"O-1","account_id":"acc_sub-user","customer_id":"sub-user"}`))
	})
	payMux.HandleFunc("POST /pay", func(w http.ResponseWriter, r *http.Request) {
		raw, _ := io.ReadAll(r.Body)
		cap.lastBody = raw
		_, _ = w.Write([]byte(`{"pay_url":"https://pay.example.com/O-1"}`))
	})
	payMux.HandleFunc("GET /query/{order_id}", func(w http.ResponseWriter, r *http.Request) {
		_, _ = w.Write([]byte(`{"order_id":"` + r.PathValue("order_id") + `","status":"success"}`))
	})
	payMux.HandleFunc("POST /accounts/{id}/coupons", func(w http.ResponseWriter, r *http.Request) {
		raw, _ := io.ReadAll(r.Body)
		cap.lastBody = raw
		_, _ = w.Write([]byte(`{"account_id":"` + r.PathValue("id") + `","batch_no":"b1","count":1}`))
	})
	payUp := httptest.NewServer(payMux)
	t.Cleanup(payUp.Close)

	var client *pay.Client
	if enabled {
		client = pay.New(payUp.URL, pay.NewTokenSource(authUp.URL, "client-id", "client-secret"))
	}
	h := NewPayHandler(identity.New(authUp.URL), client)
	mux := http.NewServeMux()
	mux.HandleFunc("GET /wallet", h.Wallet)
	mux.HandleFunc("GET /wallet/transactions", h.WalletTransactions)
	mux.HandleFunc("GET /wallet/coupons", h.WalletCoupons)
	mux.HandleFunc("GET /wallet/vouchers", h.WalletVouchers)
	mux.HandleFunc("POST /orders", h.CreateOrder)
	mux.HandleFunc("GET /orders/{id}", h.GetOrder)
	mux.HandleFunc("POST /pay", h.Pay)
	mux.HandleFunc("GET /pay/query/{id}", h.PayQuery)
	mux.HandleFunc("POST /admin/wallet/coupons", h.AdminIssueCoupon)
	mux.HandleFunc("POST /admin/wallet/vouchers", h.AdminIssueVoucher)
	return mux, cap
}

type capturePay struct {
	serviceToken       string
	legacyServiceToken string
	lastBody           []byte
}

func doPayReq(t *testing.T, h http.Handler, method, path, token, body string) *httptest.ResponseRecorder {
	t.Helper()
	req := httptest.NewRequest(method, path, strings.NewReader(body))
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	if body != "" {
		req.Header.Set("Content-Type", "application/json")
	}
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	return rec
}

func TestPayUnavailableAndUnauthorized(t *testing.T) {
	h, _ := newPayMux(t, false)
	assertHTTPStatus(t, doPayReq(t, h, http.MethodGet, "/wallet", "", ""), 401)
	assertHTTPStatus(t, doPayReq(t, h, http.MethodGet, "/wallet", "user-token", ""), 503)
}

func TestWalletAndWalletLists(t *testing.T) {
	h, cap := newPayMux(t, true)
	rec := doPayReq(t, h, http.MethodGet, "/wallet", "user-token", "")
	assertHTTPStatus(t, rec, 200)
	if !strings.Contains(rec.Body.String(), `"id":"acc_sub-user"`) {
		t.Fatalf("wallet body = %s", rec.Body.String())
	}
	if cap.serviceToken != "Bearer service-jwt" {
		t.Fatalf("authorization = %q", cap.serviceToken)
	}
	if cap.legacyServiceToken != "" {
		t.Fatalf("legacy X-Service-Token = %q", cap.legacyServiceToken)
	}

	rec = doPayReq(t, h, http.MethodGet, "/wallet/transactions?limit=5&offset=0", "user-token", "")
	assertHTTPStatus(t, rec, 200)
	if !strings.Contains(rec.Body.String(), `"limit":"5"`) || !strings.Contains(rec.Body.String(), `"account_id":"acc_sub-user"`) {
		t.Fatalf("transactions body = %s", rec.Body.String())
	}
	for _, path := range []string{"/wallet/coupons", "/wallet/vouchers"} {
		rec = doPayReq(t, h, http.MethodGet, path, "user-token", "")
		assertHTTPStatus(t, rec, 200)
		if !strings.Contains(rec.Body.String(), `"acc_sub-user"`) {
			t.Fatalf("%s body = %s", path, rec.Body.String())
		}
	}
}

func TestCreateOrderInjectsIdentityAndIdempotency(t *testing.T) {
	h, cap := newPayMux(t, true)
	body := `{"order_id":"O-1","account_id":"acc_evil","customer_id":"evil","scope":"course","amount":99.99}`
	rec := doPayReq(t, h, http.MethodPost, "/orders", "user-token", body)
	assertHTTPStatus(t, rec, 201)
	var forward map[string]any
	if err := json.Unmarshal(cap.lastBody, &forward); err != nil {
		t.Fatal(err)
	}
	if forward["account_id"] != "acc_sub-user" || forward["customer_id"] != "sub-user" || forward["order_id"] != "O-1" {
		t.Fatalf("forwarded body = %s", cap.lastBody)
	}

	// 无 order_id 时取 Idempotency-Key 请求头
	req := httptest.NewRequest(http.MethodPost, "/orders", strings.NewReader(`{"scope":"course","amount":1}`))
	req.Header.Set("Authorization", "Bearer user-token")
	req.Header.Set("Idempotency-Key", "order-from-header")
	rec = httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	assertHTTPStatus(t, rec, 201)
	if err := json.Unmarshal(cap.lastBody, &forward); err != nil || forward["order_id"] != "order-from-header" {
		t.Fatalf("forwarded body = %s", cap.lastBody)
	}

	// 两者都没有 → 400
	rec = doPayReq(t, h, http.MethodPost, "/orders", "user-token", `{"scope":"course","amount":1}`)
	assertHTTPStatus(t, rec, 400)
}

func TestGetOrderOwnership(t *testing.T) {
	h, _ := newPayMux(t, true)
	assertHTTPStatus(t, doPayReq(t, h, http.MethodGet, "/orders/O-1", "user-token", ""), 200)
	assertHTTPStatus(t, doPayReq(t, h, http.MethodGet, "/orders/O-2", "user-token", ""), 404)
	assertHTTPStatus(t, doPayReq(t, h, http.MethodGet, "/orders/O-1", "", ""), 401)
}

func TestPayAndQuery(t *testing.T) {
	h, cap := newPayMux(t, true)
	rec := doPayReq(t, h, http.MethodPost, "/pay", "user-token", `{"order_id":"O-1","amount":99.99,"subject":"课程"}`)
	assertHTTPStatus(t, rec, 200)
	if !strings.Contains(string(cap.lastBody), `"order_id":"O-1"`) {
		t.Fatalf("pay body = %s", cap.lastBody)
	}
	rec = doPayReq(t, h, http.MethodPost, "/pay", "user-token", `{"amount":99.99}`)
	assertHTTPStatus(t, rec, 400)

	rec = doPayReq(t, h, http.MethodGet, "/pay/query/O-1", "user-token", "")
	assertHTTPStatus(t, rec, 200)
	if !strings.Contains(rec.Body.String(), `"order_id":"O-1"`) {
		t.Fatalf("query body = %s", rec.Body.String())
	}
}

func TestAdminIssueCouponRequiresAdmin(t *testing.T) {
	h, cap := newPayMux(t, true)
	body := `{"customer_id":"target","type":"discount","rate":90,"scope":"course","expires_at":"2026-12-31T00:00:00Z","count":1,"batch_no":"b1"}`
	assertHTTPStatus(t, doPayReq(t, h, http.MethodPost, "/admin/wallet/coupons", "user-token", body), 403)
	rec := doPayReq(t, h, http.MethodPost, "/admin/wallet/coupons", "admin-token", body)
	assertHTTPStatus(t, rec, 200)
	if !strings.Contains(rec.Body.String(), `"acc_target"`) {
		t.Fatalf("issue body = %s", rec.Body.String())
	}
	if strings.Contains(string(cap.lastBody), `"customer_id"`) {
		t.Fatalf("customer_id should be stripped: %s", cap.lastBody)
	}
}
