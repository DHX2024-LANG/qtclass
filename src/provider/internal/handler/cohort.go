package handler

import (
	"encoding/json"
	"errors"
	"log"
	"net/http"
	"strings"

	"github.com/quanttide/qtclass-provider/internal/content"
	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
)

// CohortHandler 班级写回：更新与状态迁移落学习云 Class，响应合并侧车展示字段。
// 写操作需身份云 role=admin；状态三态只进不退、逐级迁移由服务端守卫。
type CohortHandler struct {
	Auth    *identity.Client
	Content content.Source
}

func NewCohortHandler(auth *identity.Client, src content.Source) *CohortHandler {
	return &CohortHandler{Auth: auth, Content: src}
}

// Update PUT /admin/cohorts/{id}：局部更新一个班级。
// body 里出现的字段才改，其余（signup / note / sections 等）原样保留。
func (h *CohortHandler) Update(w http.ResponseWriter, r *http.Request) {
	user, err := h.Auth.UserInfo(r.Context(), r.Header.Get("Authorization"))
	if err != nil {
		writeAuthError(w, err)
		return
	}
	if !isAdmin(user) {
		writeJSON(w, http.StatusForbidden, map[string]string{"error": "admin required"})
		return
	}

	id := r.PathValue("id")
	if strings.TrimSpace(id) == "" {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "cohort id required"})
		return
	}

	var patch content.CohortPatch
	dec := json.NewDecoder(r.Body)
	dec.DisallowUnknownFields()
	if err := dec.Decode(&patch); err != nil {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid body"})
		return
	}

	var updated map[string]any
	if updater, ok := h.Content.(content.CloudCohortUpdater); ok {
		updated, err = updater.UpdateCohortFromCloud(r.Context(), id, patch, r.Header.Get("Authorization"))
	} else {
		updated, err = h.Content.UpdateCohort(id, patch)
	}
	if err != nil {
		var transitionErr *content.CohortTransitionError
		switch {
		case errors.Is(err, content.ErrCohortNotFound):
			writeJSON(w, http.StatusNotFound, map[string]string{"error": "cohort not found"})
		case errors.Is(err, content.ErrInvalidStatus):
			writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid status"})
		case errors.Is(err, content.ErrInvalidPatch):
			writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid body"})
		case errors.As(err, &transitionErr):
			writeJSON(w, http.StatusConflict, map[string]string{
				"error":  "invalid status transition",
				"status": transitionErr.From,
			})
		case errors.Is(err, content.ErrCohortSave):
			log.Printf("handler: %v", err)
			writeJSON(w, http.StatusInternalServerError, map[string]string{"error": "cohort not saved"})
		default:
			log.Printf("handler: %v", err)
			writeJSON(w, http.StatusServiceUnavailable, map[string]string{"error": "content unavailable"})
		}
		return
	}
	writeJSON(w, http.StatusOK, updated)
}
