// Package pay 是 qtclass 对支付云服务端（qtcloud-pay provider）的最小客户端。
//
// 客户端只依赖 qtclass provider，由 provider 以 qtcloud-auth 服务账号的短期服务
// JWT（client_credentials）代理钱包、订单、支付与发券；身份键仍以身份云 sub 为准，
// 映射到 pay 的 customer_id。传输骨架用 core 的 upstream.Client；本包保留 DTO、
// 令牌来源与 401 强制刷新重试。
package pay

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/upstream"
)

// ErrUnavailable 表示支付云未配置或不可达。
var ErrUnavailable = errors.New("pay unavailable")

// Account 是支付云账户的最小投影（钱包查建用）。
type Account struct {
	ID         string `json:"id"`
	CustomerID string `json:"customer_id"`
}

// Money 是支付云结构化金额（整数分 + 币种）。
type Money struct {
	Amount   int64  `json:"amount"`
	Currency string `json:"currency"`
}

// Product 是支付云商品目录条目（权威定价）。
type Product struct {
	ID     string `json:"id"`
	Name   string `json:"name,omitempty"`
	Scope  string `json:"scope"`
	Amount Money  `json:"amount"`
	Active bool   `json:"active"`
}

// APIError 是支付云返回的非 2xx 响应。
type APIError struct {
	StatusCode int
	Code       string
	Body       []byte
}

func (e *APIError) Error() string {
	return fmt.Sprintf("pay api: HTTP %d: %s", e.StatusCode, e.Code)
}

// Response 是支付云原始响应（代理层按原样转发）。
type Response struct {
	StatusCode int
	Body       []byte
}

// Client 是支付云 HTTP 客户端。
// 服务 token 由 TokenSource 提供并通过 Authorization: Bearer 传递；
// 钱包/订单不缓存，避免展示过期余额或订单状态。
type Client struct {
	BaseURL string
	Tokens  *TokenSource
	HTTP    *http.Client
	up      *upstream.Client
}

// New 创建支付云客户端。baseURL 为 <API_BASE>/qtcloud-pay。
func New(baseURL string, tokens *TokenSource) *Client {
	base := strings.TrimRight(strings.TrimSpace(baseURL), "/")
	httpClient := &http.Client{Timeout: 5 * time.Second}
	return &Client{
		BaseURL: base,
		Tokens:  tokens,
		HTTP:    httpClient,
		up:      upstream.New(upstream.Config{BaseURL: base, HTTP: httpClient}),
	}
}

// EnsureAccount 按 customer_id 幂等查建账户，返回账户投影与原始响应体。
func (c *Client) EnsureAccount(ctx context.Context, customerID string) (*Account, []byte, error) {
	customerID = strings.TrimSpace(customerID)
	if customerID == "" {
		return nil, nil, errors.New("pay: customer id required")
	}
	path := "/customers/" + url.PathEscape(customerID) + "/account"
	resp, err := c.Do(ctx, http.MethodPost, path, nil)
	if err != nil {
		return nil, nil, err
	}
	var acc Account
	if err := json.Unmarshal(resp.Body, &acc); err != nil || acc.ID == "" {
		return nil, nil, fmt.Errorf("pay: invalid account response")
	}
	return &acc, resp.Body, nil
}

// GetProduct 查询商品目录（课堂消费定价）。
func (c *Client) GetProduct(ctx context.Context, productID string) (*Product, []byte, error) {
	productID = strings.TrimSpace(productID)
	if productID == "" {
		return nil, nil, errors.New("pay: product id required")
	}
	resp, err := c.Do(ctx, http.MethodGet, "/products/"+url.PathEscape(productID), nil)
	if err != nil {
		return nil, nil, err
	}
	var product Product
	if err := json.Unmarshal(resp.Body, &product); err != nil || product.ID == "" {
		return nil, nil, fmt.Errorf("pay: invalid product response")
	}
	return &product, resp.Body, nil
}

// Do 向支付云发起请求；2xx 返回原始响应，非 2xx 返回 *APIError。
// 收到 401 时刷新服务 token 并重试一次。
func (c *Client) Do(ctx context.Context, method, path string, body []byte) (*Response, error) {
	if c == nil || c.BaseURL == "" || c.Tokens == nil {
		return nil, ErrUnavailable
	}
	token, err := c.Tokens.Token(ctx, false)
	if err != nil {
		return nil, err
	}
	resp, err := c.doOnce(ctx, method, path, body, token)
	var apiErr *APIError
	if err != nil && errors.As(err, &apiErr) && apiErr.StatusCode == http.StatusUnauthorized {
		fresh, tokenErr := c.Tokens.Token(ctx, true)
		if tokenErr != nil {
			return nil, tokenErr
		}
		return c.doOnce(ctx, method, path, body, fresh)
	}
	return resp, err
}

func (c *Client) doOnce(ctx context.Context, method, path string, body []byte, token string) (*Response, error) {
	resp, err := c.up.DoRaw(ctx, upstream.Request{
		Method:  method,
		Path:    path,
		RawBody: body,
		Header:  http.Header{"Authorization": {"Bearer " + token}},
	})
	if err != nil {
		return nil, mapAPIError(err)
	}
	defer resp.Body.Close()
	raw, err := io.ReadAll(io.LimitReader(resp.Body, 4<<20))
	if err != nil {
		return nil, err
	}
	return &Response{StatusCode: resp.StatusCode, Body: raw}, nil
}

// mapAPIError 把 core upstream.APIError 转成支付云口径的 APIError。
func mapAPIError(err error) error {
	var upErr *upstream.APIError
	if !errors.As(err, &upErr) {
		return err
	}
	code := upErr.Code
	var payload struct {
		Error string `json:"error"`
	}
	if json.Unmarshal(upErr.Body, &payload) == nil && payload.Error != "" {
		code = payload.Error
	}
	if code == "" {
		code = strings.TrimSpace(string(upErr.Body))
	}
	if code == "" {
		code = "pay request failed"
	}
	return &APIError{StatusCode: upErr.StatusCode, Code: code, Body: upErr.Body}
}

// errorCode 从错误响应体取错误码：优先 {"error":"..."}，否则取原始文本。
func errorCode(body []byte) string {
	var payload struct {
		Error string `json:"error"`
	}
	if json.Unmarshal(body, &payload) == nil && payload.Error != "" {
		return payload.Error
	}
	if text := strings.TrimSpace(string(body)); text != "" {
		return text
	}
	return "pay request failed"
}
