package content

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
)

// CohortPatch 是班级局部更新载荷：nil 表示不改该字段；
// 可选字段（start / quota / window / apply）传空串表示清空并从侧车删键。
type CohortPatch struct {
	Course *string `json:"course"`
	Name   *string `json:"name"`
	Status *string `json:"status"`
	Start  *string `json:"start"`
	Quota  *string `json:"quota"`
	Window *string `json:"window"`
	Apply  *string `json:"apply"`
}

var (
	// ErrCohortNotFound 班不在班级表里（handler 回 404）。
	ErrCohortNotFound = errors.New("cohort not found")
	// ErrInvalidStatus 状态不在 recruiting / running / closed 三值内（handler 回 400）。
	ErrInvalidStatus = errors.New("invalid status")
	// ErrInvalidPatch 必填字段传空等非法载荷（handler 回 400）。
	ErrInvalidPatch = errors.New("invalid body")
	// ErrCohortSave 侧车写回失败（handler 回 500，不把写失败伪装成成功）。
	ErrCohortSave = errors.New("cohort not saved")
)

// CohortTransitionError 状态迁移非法（回退或跳级）；From 是侧车当前状态。
type CohortTransitionError struct {
	From string
	To   string
}

func (e *CohortTransitionError) Error() string {
	return fmt.Sprintf("invalid status transition: %s -> %s", e.From, e.To)
}

var cohortStatusOrder = map[string]int{
	"recruiting": 0,
	"running":    1,
	"closed":     2,
}

// UpdateCohort 局部更新一个班级并写回侧车。
// 只改请求里出现的字段，其余字段（signup / note / sections 等）原样保留；
// 状态三态只进不退、逐级迁移由本服务守卫，不靠客户端自觉。
func (a *aggregate) UpdateCohort(id string, patch CohortPatch) (map[string]any, error) {
	if strings.TrimSpace(id) == "" {
		return nil, ErrCohortNotFound
	}
	if patch.Course != nil && strings.TrimSpace(*patch.Course) == "" {
		return nil, ErrInvalidPatch
	}
	if patch.Name != nil && strings.TrimSpace(*patch.Name) == "" {
		return nil, ErrInvalidPatch
	}

	a.writeMu.Lock()
	defer a.writeMu.Unlock()

	raw, err := a.read("cohorts")
	if err != nil {
		return nil, err
	}
	var rows []map[string]any
	dec := json.NewDecoder(bytes.NewReader(raw))
	dec.UseNumber()
	if err := dec.Decode(&rows); err != nil {
		return nil, fmt.Errorf("content: 解析班级表: %w", err)
	}

	idx := -1
	for i := range rows {
		if rowID, ok := rows[i]["id"].(string); ok && rowID == id {
			idx = i
			break
		}
	}
	if idx < 0 {
		return nil, fmt.Errorf("%w: %s", ErrCohortNotFound, id)
	}
	row := rows[idx]

	if patch.Status != nil {
		next := *patch.Status
		nextRank, ok := cohortStatusOrder[next]
		if !ok {
			return nil, fmt.Errorf("%w: %s", ErrInvalidStatus, next)
		}
		current, _ := row["status"].(string)
		if currentRank, ok := cohortStatusOrder[current]; ok {
			if nextRank < currentRank || nextRank > currentRank+1 {
				return nil, &CohortTransitionError{From: current, To: next}
			}
		}
		row["status"] = next
	}
	if patch.Course != nil {
		row["course"] = *patch.Course
	}
	if patch.Name != nil {
		row["name"] = *patch.Name
	}
	setOptional := func(key string, value *string) {
		if value == nil {
			return
		}
		if *value == "" {
			delete(row, key)
			return
		}
		row[key] = *value
	}
	setOptional("start", patch.Start)
	setOptional("quota", patch.Quota)
	setOptional("window", patch.Window)
	setOptional("apply", patch.Apply)

	out, err := json.MarshalIndent(rows, "", "  ")
	if err != nil {
		return nil, fmt.Errorf("content: 序列化班级表: %w", err)
	}
	out = append(out, '\n')
	if err := a.sidecar.Write("cohorts", out); err != nil {
		return nil, fmt.Errorf("%w: %v", ErrCohortSave, err)
	}
	return row, nil
}
