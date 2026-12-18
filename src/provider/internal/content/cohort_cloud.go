package content

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"strings"

	"github.com/quanttide/qtclass-provider/internal/learn"
)

var cohortCoreKeys = map[string]bool{
	"id":         true,
	"course":     true,
	"name":       true,
	"status":     true,
	"start":      true,
	"quota":      true,
	"window":     true,
	"apply":      true,
	"created_at": true,
	"updated_at": true,
}

// CloudCohortUpdater 是学习云驱动的班级写回面；aggregate 在配置了学习云时实现。
type CloudCohortUpdater interface {
	UpdateCohortFromCloud(ctx context.Context, id string, patch CohortPatch, authorization string) (map[string]any, error)
}

func cohortCoreFields(c learn.Class) map[string]any {
	m := map[string]any{
		"id":     c.ID,
		"course": c.Course,
		"name":   c.Name,
		"status": c.Status,
	}
	if c.Start != "" {
		m["start"] = c.Start
	}
	if c.Quota != "" {
		m["quota"] = c.Quota
	}
	if c.Window != "" {
		m["window"] = c.Window
	}
	if c.Apply != "" {
		m["apply"] = c.Apply
	}
	if c.CreatedAt != "" {
		m["created_at"] = c.CreatedAt
	}
	if c.UpdatedAt != "" {
		m["updated_at"] = c.UpdatedAt
	}
	return m
}

// mergeCohorts 把学习云 Class 核心字段与侧车展示投影（signup / note / sections 等）按 id 合并。
// 输出顺序沿用侧车顺序，学习云新增而侧车没有的班级追加在后面。
func mergeCohorts(classes []learn.Class, sidecarRaw []byte) ([]byte, error) {
	var sidecarRows []map[string]any
	dec := json.NewDecoder(bytes.NewReader(sidecarRaw))
	dec.UseNumber()
	if err := dec.Decode(&sidecarRows); err != nil {
		return nil, fmt.Errorf("content: 解析班级表: %w", err)
	}
	byID := make(map[string]learn.Class, len(classes))
	for _, c := range classes {
		byID[c.ID] = c
	}
	out := make([]map[string]any, 0, len(classes))
	seen := make(map[string]bool, len(classes))
	for _, row := range sidecarRows {
		id, _ := row["id"].(string)
		class, ok := byID[id]
		if !ok {
			continue
		}
		merged := map[string]any{}
		for k, v := range row {
			if !cohortCoreKeys[k] {
				merged[k] = v
			}
		}
		for k, v := range cohortCoreFields(class) {
			merged[k] = v
		}
		out = append(out, merged)
		seen[id] = true
	}
	for _, class := range classes {
		if !seen[class.ID] {
			out = append(out, cohortCoreFields(class))
		}
	}
	return json.Marshal(out)
}

func (a *aggregate) cohortsPayload() ([]byte, error) {
	if a.learning == nil {
		return a.read("cohorts")
	}
	classes, err := a.learning.ListClasses(context.Background())
	if err != nil {
		return nil, err
	}
	raw, err := a.read("cohorts")
	if err != nil {
		return nil, err
	}
	return mergeCohorts(classes, raw)
}

// UpdateCohortFromCloud 管理员局部更新学习云班级，并合并侧车展示字段作为响应。
func (a *aggregate) UpdateCohortFromCloud(ctx context.Context, id string, patch CohortPatch, authorization string) (map[string]any, error) {
	if strings.TrimSpace(id) == "" {
		return nil, ErrCohortNotFound
	}
	if patch.Course != nil && strings.TrimSpace(*patch.Course) == "" {
		return nil, ErrInvalidPatch
	}
	if patch.Name != nil && strings.TrimSpace(*patch.Name) == "" {
		return nil, ErrInvalidPatch
	}
	if a.learning == nil {
		return a.UpdateCohort(id, patch)
	}
	updated, err := a.learning.UpdateClass(ctx, id, learn.ClassPatch{
		Course: patch.Course,
		Name:   patch.Name,
		Status: patch.Status,
		Start:  patch.Start,
		Quota:  patch.Quota,
		Window: patch.Window,
		Apply:  patch.Apply,
	}, authorization)
	if err != nil {
		return nil, mapLearnError(err, patch.Status)
	}
	merged := cohortCoreFields(updated)
	if raw, err := a.read("cohorts"); err == nil {
		var rows []map[string]any
		dec := json.NewDecoder(bytes.NewReader(raw))
		dec.UseNumber()
		if dec.Decode(&rows) == nil {
			for _, row := range rows {
				if rid, _ := row["id"].(string); rid == id {
					for k, v := range row {
						if !cohortCoreKeys[k] {
							merged[k] = v
						}
					}
					break
				}
			}
		}
	}
	return merged, nil
}

func mapLearnError(err error, requestedStatus *string) error {
	var apiErr *learn.APIError
	if errors.As(err, &apiErr) {
		switch apiErr.StatusCode {
		case http.StatusNotFound:
			return ErrCohortNotFound
		case http.StatusConflict:
			to := ""
			if requestedStatus != nil {
				to = *requestedStatus
			}
			return &CohortTransitionError{From: apiErr.ClassStatus, To: to}
		case http.StatusBadRequest:
			if strings.Contains(apiErr.Code, "status") {
				return ErrInvalidStatus
			}
			return ErrInvalidPatch
		default:
			return fmt.Errorf("%w: %v", ErrCohortSave, err)
		}
	}
	return err
}
