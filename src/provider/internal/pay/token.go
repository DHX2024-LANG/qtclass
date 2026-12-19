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
	"sync"
	"time"
)

const tokenExpirySkew = 30 * time.Second

// TokenSource 通过 qtcloud-auth 的 client_credentials 授权获取并缓存短期服务 token。
// 令牌过期前自动刷新；缓存只在本进程内有效，不落盘。
type TokenSource struct {
	AuthBaseURL  string
	ClientID     string
	ClientSecret string
	HTTP         *http.Client
	now          func() time.Time

	mu        sync.Mutex
	token     string
	expiresAt time.Time
}

// NewTokenSource 创建服务 token 来源。authBaseURL 为 <API_BASE>/qtcloud-auth。
func NewTokenSource(authBaseURL, clientID, clientSecret string) *TokenSource {
	return &TokenSource{
		AuthBaseURL:  strings.TrimRight(strings.TrimSpace(authBaseURL), "/"),
		ClientID:     strings.TrimSpace(clientID),
		ClientSecret: strings.TrimSpace(clientSecret),
		HTTP:         &http.Client{Timeout: 5 * time.Second},
		now:          time.Now,
	}
}

// Token 返回缓存的服务 token；force 为 true 时强制向 auth 重新换取。
func (s *TokenSource) Token(ctx context.Context, force bool) (string, error) {
	if s == nil || s.AuthBaseURL == "" || s.ClientID == "" || s.ClientSecret == "" {
		return "", ErrUnavailable
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.now == nil {
		s.now = time.Now
	}
	now := s.now()
	if !force && s.token != "" && now.Before(s.expiresAt) {
		return s.token, nil
	}
	token, ttl, err := s.fetch(ctx)
	if err != nil {
		return "", err
	}
	s.token = token
	s.expiresAt = now.Add(ttl)
	return token, nil
}

func (s *TokenSource) fetch(ctx context.Context) (string, time.Duration, error) {
	client := s.HTTP
	if client == nil {
		client = &http.Client{Timeout: 5 * time.Second}
	}
	form := url.Values{}
	form.Set("grant_type", "client_credentials")
	form.Set("client_id", s.ClientID)
	form.Set("client_secret", s.ClientSecret)

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, s.AuthBaseURL+"/oauth/token", strings.NewReader(form.Encode()))
	if err != nil {
		return "", 0, err
	}
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	resp, err := client.Do(req)
	if err != nil {
		return "", 0, err
	}
	defer resp.Body.Close() //nolint:errcheck
	raw, readErr := io.ReadAll(io.LimitReader(resp.Body, 1<<20))
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		if readErr != nil {
			return "", 0, readErr
		}
		return "", 0, fmt.Errorf("auth token: HTTP %d: %s", resp.StatusCode, errorCode(raw))
	}
	if readErr != nil {
		return "", 0, readErr
	}
	var payload struct {
		AccessToken string `json:"access_token"`
		ExpiresIn   int64  `json:"expires_in"`
	}
	if err := json.Unmarshal(raw, &payload); err != nil || strings.TrimSpace(payload.AccessToken) == "" {
		return "", 0, errors.New("auth token: invalid response")
	}
	if payload.ExpiresIn <= 0 {
		payload.ExpiresIn = 60
	}
	ttl := time.Duration(payload.ExpiresIn) * time.Second
	if ttl > 2*tokenExpirySkew {
		ttl -= tokenExpirySkew
	} else {
		ttl /= 2
	}
	return payload.AccessToken, ttl, nil
}
