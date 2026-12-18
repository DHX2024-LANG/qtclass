// Package content 是内容数据的聚合与装配层。
//
// 内容实体（Course / Lesson）从课程云读；qtclass 侧只留展示侧车：
// 课程展示元数据、课时展示投影、班级、示例、任务。
// 事实源在 OSS（桶 qtclass-provider 的 content/ 前缀），开发与测试用 QTCLASS_CONTENT_DIR 目录直读。
package content

import (
	"context"
	"encoding/json"
	"fmt"
	"sync"

	"github.com/quanttide/qtclass-provider/internal/learn"
	course "github.com/quanttide/quanttide-course-toolkit/packages/go/pkg"
)

// ContentVersion 内容载荷契约版本。
// Lite 按它判断自己能否渲染：版本不认识时页面给提示，不猜字段。
const ContentVersion = 3

// lessonStatusPublished 是课程云课时上架状态；只有该状态才进课堂。
const lessonStatusPublished = "published"

// Source 是对外下发的契约入口（Studio 目录 / 班级 / 任务 / Lite 载荷）
// 与班级写回面（管理员工写入侧车 learn/cohorts.json）。
type Source interface {
	Courses() ([]byte, error) // GET /courses 的课程目录（Studio 契约）
	Cohorts() ([]byte, error) // GET /cohorts 的班级载荷
	Tasks() ([]byte, error)   // GET /tasks 的众包任务定义（不含学员进度）
	Content() ([]byte, error) // GET /content 的五类装配载荷

	// UpdateCohort 按 id 局部更新一个班级并写回侧车（仅本地目录开发模式使用；
	// 生产配置了学习云时走 CloudCohortUpdater，不写侧车核心字段）。
	UpdateCohort(id string, patch CohortPatch) (map[string]any, error)
}

// ── 侧车模型（应用侧展示元数据）──

type StageMeta struct {
	ID        string   `json:"id"`
	Name      string   `json:"name"`
	LessonIDs []string `json:"lessonIds"`
}

type LessonMeta struct {
	Duration string `json:"duration,omitempty"`
	Type     string `json:"type,omitempty"`
}

// CourseMeta 是课程的展示/编排元数据：内容实体（标题/描述/段位/课时）来自课程云，
// 这里只放应用侧侧车字段（图标/徽标/课程卡文案/难度/阶段编排/课时元数据）。
type CourseMeta struct {
	Key        string                `json:"key"`
	Icon       string                `json:"icon,omitempty"`
	Badge      string                `json:"badge,omitempty"`
	BadgeClass string                `json:"badgeClass,omitempty"`
	Meta       map[string]any        `json:"meta,omitempty"`
	Track      string                `json:"track,omitempty"` // 段：通识/学科/领域/职业（映射课程云 Course.level）
	Level      string                `json:"level,omitempty"` // 难度：入门/实训/进阶
	Audience   string                `json:"audience,omitempty"`
	Summary    string                `json:"summary,omitempty"`
	Modules    []string              `json:"modules,omitempty"`
	Stages     []StageMeta           `json:"stages,omitempty"`
	LessonMeta map[string]LessonMeta `json:"lessonMeta,omitempty"`
}

// LessonDisplay 是课时的展示投影（Lite 页面形态）：
// 课时实体（标题/归属/顺序）来自课程云，这里放块结构等展示字段。
type LessonDisplay struct {
	LessonID    string          `json:"lessonId,omitempty"`
	Course      string          `json:"course,omitempty"`
	Name        string          `json:"name"`
	Title       string          `json:"title,omitempty"`
	Description string          `json:"description,omitempty"`
	Kicker      string          `json:"kicker,omitempty"`
	Phase       string          `json:"phase,omitempty"`
	Lede        string          `json:"lede,omitempty"`
	Steps       json.RawMessage `json:"steps,omitempty"`
	Tip         string          `json:"tip,omitempty"`
	Foot        string          `json:"foot,omitempty"`
}

// ── 下发契约模型 ──

type studioLesson struct {
	ID       string `json:"id"`
	Title    string `json:"title"`
	Duration string `json:"duration,omitempty"`
	Type     string `json:"type,omitempty"`
}

type studioStage struct {
	ID      string         `json:"id"`
	Name    string         `json:"name"`
	Lessons []studioLesson `json:"lessons"`
}

type studioCourse struct {
	ID         string         `json:"id"`
	Name       string         `json:"name"`
	Online     bool           `json:"online"`
	Icon       string         `json:"icon,omitempty"`
	Badge      string         `json:"badge,omitempty"`
	BadgeClass string         `json:"badgeClass,omitempty"`
	Desc       string         `json:"desc,omitempty"`
	Meta       map[string]any `json:"meta,omitempty"`
	Stages     []studioStage  `json:"stages"`
}

type studioPayload struct {
	Courses []studioCourse `json:"courses"`
}

type liteCoursePayload struct {
	ID             string   `json:"id"`
	SourceCourseID string   `json:"sourceCourseId,omitempty"`
	Name           string   `json:"name"`
	Slug           string   `json:"slug"`
	Track          string   `json:"track"`
	Level          string   `json:"level"`
	Audience       string   `json:"audience"`
	Description    string   `json:"description"`
	Summary        string   `json:"summary"` // 兼容旧 Lite 的别名，值与 Description 相同
	Modules        []string `json:"modules"`
	Online         bool     `json:"online"`
}

type liteLessonPayload struct {
	ID             string             `json:"id"`
	SourceLessonID string             `json:"sourceLessonId,omitempty"`
	Name           string             `json:"name"`
	Course         string             `json:"course"`
	Status         string             `json:"status"`
	Kicker         string             `json:"kicker,omitempty"`
	Phase          string             `json:"phase,omitempty"`
	Lede           string             `json:"lede,omitempty"`
	Tip            string             `json:"tip,omitempty"`
	Foot           string             `json:"foot,omitempty"`
	Content        liteLessonContent  `json:"content"`
	Scenes         []course.Scene     `json:"scenes"`
	Criteria       []course.Criterion `json:"criteria"`
	Steps          json.RawMessage    `json:"steps,omitempty"`
}

type liteLessonContent struct {
	ID          string   `json:"id"`
	CourseID    string   `json:"courseId"`
	Title       string   `json:"title"`
	Description string   `json:"description,omitempty"`
	Status      string   `json:"status,omitempty"`
	Criteria    []string `json:"criteria,omitempty"`
}

type liteTask struct {
	Slug        string          `json:"slug"`
	Title       string          `json:"title"`
	Description string          `json:"description"`
	Detail      json.RawMessage `json:"detail"`
}

type liteTaskProgress struct {
	TaskSlug string `json:"taskSlug"`
	Status   string `json:"status"`
}

type rawTask struct {
	Slug        string          `json:"slug"`
	Title       string          `json:"title"`
	Description string          `json:"description"`
	Status      string          `json:"status"`
	Detail      json.RawMessage `json:"detail"`
}

type litePayload struct {
	Version      int                 `json:"version"`
	Courses      []liteCoursePayload `json:"courses"`
	Cohorts      json.RawMessage     `json:"cohorts"`
	Examples     json.RawMessage     `json:"examples"`
	Lessons      []liteLessonPayload `json:"lessons"`
	Tasks        []liteTask          `json:"tasks"`
	TaskProgress []liteTaskProgress  `json:"taskProgress"`
}

// ── 聚合实现 ──

// Learning 是学习云班级读写面（生产由 internal/learn 客户端实现）。
type Learning interface {
	ListClasses(ctx context.Context) ([]learn.Class, error)
	UpdateClass(ctx context.Context, id string, patch learn.ClassPatch, authorization string) (learn.Class, error)
}

type aggregate struct {
	sidecar  Sidecar
	cloud    Cloud
	learning Learning

	// writeMu 串行化班级侧车的读改写，避免同进程并发写互相覆盖。
	writeMu sync.Mutex
}

// NewAggregate 组合侧车与课程云：内容实体来自课程云，展示与辅助数据来自侧车。
// 可选传入学习云客户端：配置后班级核心字段以学习云为准，侧车只提供展示投影。
func NewAggregate(sidecar Sidecar, cloud Cloud, learning ...Learning) Source {
	var l Learning
	if len(learning) > 0 {
		l = learning[0]
	}
	return &aggregate{sidecar: sidecar, cloud: cloud, learning: l}
}

func (a *aggregate) read(key string) ([]byte, error) {
	raw, err := a.sidecar.Read(key)
	if err != nil {
		return nil, fmt.Errorf("content: 读侧车 %s: %w", sidecarKeys[key], err)
	}
	if len(raw) == 0 {
		return nil, fmt.Errorf("content: 侧车 %s 是空的", sidecarKeys[key])
	}
	return raw, nil
}

func courseKey(c cloudCourse) string {
	if c.Name != "" {
		return c.Name
	}
	return c.ID
}

func parseCourseMeta(raw []byte) (map[string]CourseMeta, error) {
	var list []CourseMeta
	if err := json.Unmarshal(raw, &list); err != nil {
		return nil, fmt.Errorf("content: 解析课程展示元数据: %w", err)
	}
	out := make(map[string]CourseMeta, len(list))
	for _, item := range list {
		if item.Key == "" {
			return nil, fmt.Errorf("content: 课程展示元数据缺 key")
		}
		out[item.Key] = item
	}
	return out, nil
}

func parseLessonDisplay(raw []byte) ([]LessonDisplay, error) {
	var list []LessonDisplay
	if err := json.Unmarshal(raw, &list); err != nil {
		return nil, fmt.Errorf("content: 解析课时展示投影: %w", err)
	}
	return list, nil
}

func lessonsOfCourse(lessons []cloudLesson, c cloudCourse) []cloudLesson {
	key := courseKey(c)
	var out []cloudLesson
	for _, l := range lessons {
		if l.CourseID == c.ID || (key != "" && l.CourseID == key) {
			out = append(out, l)
		}
	}
	return out
}

func (a *aggregate) Cohorts() ([]byte, error) {
	return a.cohortsPayload()
}

// Tasks 下发众包任务定义：与 /content 的 tasks 同形（不含学员进度）。
func (a *aggregate) Tasks() ([]byte, error) {
	raw, err := a.read("tasks")
	if err != nil {
		return nil, err
	}
	tasks, _, err := splitTasks(raw)
	if err != nil {
		return nil, err
	}
	return json.Marshal(struct {
		Tasks []liteTask `json:"tasks"`
	}{Tasks: tasks})
}

// Courses 组装 Studio 课程目录契约：只下发课程云已上架（online=true）的课程，展示字段来自侧车。
func (a *aggregate) Courses() ([]byte, error) {
	rawMeta, err := a.read("course-meta")
	if err != nil {
		return nil, err
	}
	metas, err := parseCourseMeta(rawMeta)
	if err != nil {
		return nil, err
	}
	courses, lessons, err := a.cloud.Load(context.Background())
	if err != nil {
		return nil, err
	}
	out := make([]studioCourse, 0, len(courses))
	for _, c := range courses {
		if !c.Online {
			continue // 未上架课程不进 Studio 目录（与 Lite 学员面同一上架口径）
		}
		key := courseKey(c)
		meta := metas[key] // 展示元数据可缺省，由客户端兜底
		name := c.Title
		if name == "" {
			name = key
		}
		m := meta.Meta
		if m == nil {
			m = map[string]any{}
		}
		out = append(out, studioCourse{
			ID:         key,
			Name:       name,
			Online:     c.Online,
			Icon:       meta.Icon,
			Badge:      meta.Badge,
			BadgeClass: meta.BadgeClass,
			Desc:       c.Description,
			Meta:       m,
			Stages:     buildStages(meta, lessonsOfCourse(lessons, c)),
		})
	}
	return json.Marshal(studioPayload{Courses: out})
}

func studioLessonOf(l cloudLesson, metas map[string]LessonMeta) studioLesson {
	lm := metas[l.ID]
	return studioLesson{ID: l.ID, Title: l.Title, Duration: lm.Duration, Type: lm.Type}
}

func buildStages(meta CourseMeta, lessons []cloudLesson) []studioStage {
	stages := []studioStage{}
	if len(meta.Stages) == 0 {
		if len(lessons) == 0 {
			return stages
		}
		st := studioStage{ID: "all", Name: "课时", Lessons: []studioLesson{}}
		for _, l := range lessons {
			st.Lessons = append(st.Lessons, studioLessonOf(l, meta.LessonMeta))
		}
		return append(stages, st)
	}
	byID := make(map[string]cloudLesson, len(lessons))
	for _, l := range lessons {
		byID[l.ID] = l
	}
	seen := map[string]bool{}
	for _, sm := range meta.Stages {
		st := studioStage{ID: sm.ID, Name: sm.Name, Lessons: []studioLesson{}}
		for _, id := range sm.LessonIDs {
			if l, ok := byID[id]; ok {
				st.Lessons = append(st.Lessons, studioLessonOf(l, meta.LessonMeta))
				seen[id] = true
			}
		}
		stages = append(stages, st)
	}
	rest := []studioLesson{}
	for _, l := range lessons {
		if !seen[l.ID] {
			rest = append(rest, studioLessonOf(l, meta.LessonMeta))
		}
	}
	if len(rest) > 0 {
		stages = append(stages, studioStage{ID: "other", Name: "其他", Lessons: rest})
	}
	return stages
}

// Content 组装 Lite 内容载荷：五类集合一次下发，version 固定 3。
func (a *aggregate) Content() ([]byte, error) {
	rawMeta, err := a.read("course-meta")
	if err != nil {
		return nil, err
	}
	rawDisplay, err := a.read("lesson-display")
	if err != nil {
		return nil, err
	}
	rawCohorts, err := a.cohortsPayload()
	if err != nil {
		return nil, err
	}
	rawExamples, err := a.read("examples")
	if err != nil {
		return nil, err
	}
	rawTasks, err := a.read("tasks")
	if err != nil {
		return nil, err
	}
	for name, raw := range map[string][]byte{
		"cohorts": rawCohorts, "examples": rawExamples, "tasks": rawTasks,
	} {
		var v any
		if err := json.Unmarshal(raw, &v); err != nil {
			return nil, fmt.Errorf("content: 解析 %s: %w", name, err)
		}
	}
	tasks, taskProgress, err := splitTasks(rawTasks)
	if err != nil {
		return nil, err
	}
	metas, err := parseCourseMeta(rawMeta)
	if err != nil {
		return nil, err
	}
	displays, err := parseLessonDisplay(rawDisplay)
	if err != nil {
		return nil, err
	}
	courses, lessons, err := a.cloud.Load(context.Background())
	if err != nil {
		return nil, err
	}

	liteCourses := []liteCoursePayload{}
	keyOfCourseID := map[string]string{}
	for _, c := range courses {
		key := courseKey(c)
		meta, ok := metas[key]
		if !ok || !c.Online || (meta.Track == "" && meta.Audience == "" && meta.Summary == "" && len(meta.Modules) == 0) {
			continue // 课程云未上架（online=false）或缺 Lite 展示元数据的课程不进课堂
		}
		keyOfCourseID[c.ID] = key
		name := c.Title
		if name == "" {
			name = key
		}
		mods := meta.Modules
		if mods == nil {
			mods = []string{}
		}
		track := meta.Track
		if track == "" {
			track = c.Level
		}
		desc := c.Description
		if desc == "" {
			desc = meta.Summary // 课程云未填简介时回退到侧车文案
		}
		liteCourses = append(liteCourses, liteCoursePayload{
			ID: key, SourceCourseID: c.ID, Name: name, Slug: key, Track: track, Level: meta.Level,
			Audience: meta.Audience, Description: desc, Summary: desc, Modules: mods, Online: c.Online,
		})
	}

	byID := map[string]LessonDisplay{}
	byCourseTitle := map[string]LessonDisplay{}
	for _, d := range displays {
		if d.LessonID != "" {
			byID[d.LessonID] = d
		}
		if d.Course != "" && d.Title != "" {
			byCourseTitle[d.Course+"\x00"+d.Title] = d
		}
	}

	liteLessons := []liteLessonPayload{}
	for _, l := range lessons {
		key, ok := keyOfCourseID[l.CourseID]
		if !ok {
			continue // 不属于已展示课程的课时不出现
		}
		disp, found := byID[l.ID]
		if !found {
			disp, found = byCourseTitle[key+"\x00"+l.Title]
		}
		if l.Status != lessonStatusPublished {
			continue // 课程云未上架（draft 等）不下发（不仅是列表隐藏，深链也取不到）
		}
		if !found {
			continue // 云上有但侧车无展示投影：渲染不出，不下发
		}
		title := l.Title
		if title == "" {
			title = disp.Title
		}
		name := disp.Name
		if name == "" {
			name = l.ID
		}
		status := l.Status
		steps := disp.Steps
		if len(steps) == 0 {
			steps = fallbackSteps(l)
		}
		scenes, criteria, err := a.cloud.LessonContent(context.Background(), l.ID)
		if err != nil {
			return nil, err
		}
		lessonCriteria := []string{}
		for _, criterion := range criteria {
			if criterion.SceneID == "" {
				lessonCriteria = append(lessonCriteria, criterion.ID)
			}
		}
		liteLessons = append(liteLessons, liteLessonPayload{
			ID: name, SourceLessonID: l.ID, Name: name, Course: key,
			Status: status, Kicker: disp.Kicker, Phase: disp.Phase, Lede: disp.Lede,
			Tip: disp.Tip, Foot: disp.Foot,
			Content: liteLessonContent{
				ID: l.ID, CourseID: l.CourseID, Title: title, Description: disp.Description,
				Status: status, Criteria: lessonCriteria,
			},
			Scenes: scenes, Criteria: criteria, Steps: steps,
		})
	}

	return json.Marshal(litePayload{
		Version:      ContentVersion,
		Courses:      liteCourses,
		Cohorts:      json.RawMessage(rawCohorts),
		Examples:     json.RawMessage(rawExamples),
		Lessons:      liteLessons,
		Tasks:        tasks,
		TaskProgress: taskProgress,
	})
}

// splitTasks 把任务定义与学员进度分开：任务定义不含 status，进度单独成 taskProgress。
// 当前进度随静态内容快照下发，后续由学习云按学员提供。
func splitTasks(raw []byte) ([]liteTask, []liteTaskProgress, error) {
	var rows []rawTask
	if err := json.Unmarshal(raw, &rows); err != nil {
		return nil, nil, fmt.Errorf("content: 解析 tasks: %w", err)
	}
	tasks := make([]liteTask, 0, len(rows))
	progress := make([]liteTaskProgress, 0, len(rows))
	for _, row := range rows {
		tasks = append(tasks, liteTask{
			Slug: row.Slug, Title: row.Title, Description: row.Description, Detail: row.Detail,
		})
		status := row.Status
		if status == "" {
			status = "todo"
		}
		progress = append(progress, liteTaskProgress{TaskSlug: row.Slug, Status: status})
	}
	return tasks, progress, nil
}

func fallbackSteps(l cloudLesson) json.RawMessage {
	line := l.Content
	if line == "" {
		line = l.Title
	}
	steps := []map[string]any{{
		"num": 1, "title": l.Title, "do": "",
		"blocks": []map[string]any{{"kind": "note", "label": "课件", "lines": []string{line}}},
	}}
	raw, _ := json.Marshal(steps)
	return raw
}
