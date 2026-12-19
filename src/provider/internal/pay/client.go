// Package pay 是 qtclass 对支付云服务端（qtcloud-pay provider）的最小客户端。
//
// 客户端只依赖 qtclass provider，由 provider 用服务凭据（QTPAY_SERVICE_TOKEN）
// 代理钱包、订单、支付与发券；身份键仍以身份云 sub 为准，映射到 pay 的 customer_id。
package pay

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"time"
)

// ErrUnavailable 表示支付云未配置或不可达。
var ErrUnavailable = errors.New("pay unavailable")

// Account 是支付云账户的最小投影（钱包查建用）。
type Account struct {
	ID         string `json:"id"`
	CustomerID string `json:"customer_id"`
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
// 服务凭据通过 X-Service-Token 传递；钱包/订单不缓存，避免展示过期余额或订单状态。
type Client struct {
	BaseURL string
	Token   string
	HTTP    *http.Client
}

// New 创建支付云客户端。baseURL 为 <API_BASE>/qtcloud-pay。
func New(baseURL, token string) *Client {
	return &Client{
		BaseURL: strings.TrimRight(strings.TrimSpace(baseURL), "/"),
		Token:   strings.TrimSpace(token),
		HTTP:    &http.Client{Timeout: 5 * time.Second},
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

// Do 向支付云发起请求；2xx 返回原始响应，非 2xx 返回 *APIError。
func (c *Client) Do(ctx context.Context, method, path string, body []byte) (*Response, error) {
	if c == nil || c.BaseURL == "" || c.Token == "" {
		return nil, ErrUnavailable
	}
	var reader io.Reader
	if body != nil {
		reader = bytes.NewReader(body)
	}
	req, err := http.NewRequestWithContext(ctx, method, c.BaseURL+path, reader)
	if err != nil {
		return nil, err
	}
	req.Header.Set("X-Service-Token", c.Token)
	if body != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	resp, err := c.HTTP.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close() //nolint:errcheck
	raw, err := io.ReadAll(io.LimitReader(resp.Body, 4<<20))
	if err != nil {
		return nil, err
	}
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return nil, &APIError{StatusCode: resp.StatusCode, Code: errorCode(raw), Body: raw}
	}
	return &Response{StatusCode: resp.StatusCode, Body: raw}, nil
}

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
