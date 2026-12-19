package handler

import (
	"net/http"

	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/httpx"
)

// MeHandler GET /me：返回当前登录人的账号信息。
// 身份判定不本地化，一律以身份云为准（回查 /userinfo，走 toolkit 的 pkg/identity）。
type MeHandler struct {
	Auth *identity.Client
}

func NewMeHandler(auth *identity.Client) *MeHandler { return &MeHandler{Auth: auth} }

func (h *MeHandler) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	user, err := h.Auth.UserInfo(r.Context(), r.Header.Get("Authorization"))
	if err != nil {
		writeAuthError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, user)
}

// writeAuthError 是本服务对外的失败口径：状态码、错误码与挑战头都归 toolkit，
// 响应体保持本服务的一层形状 {"error":"<code>"}。
func writeAuthError(w http.ResponseWriter, err error) {
	status, code, _ := identity.HTTPError(err)
	if challenge := identity.WWWAuthenticate(err); challenge != "" {
		w.Header().Set("WWW-Authenticate", challenge)
	}
	httpx.WriteJSON(w, status, map[string]string{"error": code})
}

// isAdmin 管理员判定只看身份云给的角色，本服务不维护管理员名单。
func isAdmin(user identity.User) bool { return user.Role == "admin" }
