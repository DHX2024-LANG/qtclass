//! 课堂内容载荷（qtclass provider `GET /content`）的契约校验。
//!
//! 课堂侧字段由本模块校验；课时内嵌的课程云内容用标准库
//! `quanttide_course::{LessonContent, Scene, Criterion}` 解析与校验。

use std::collections::HashSet;

use quanttide_course::{Criterion, LessonContent, Scene};
use serde::Deserialize;
use serde_json::Value;

/// 当前支持的 `/content` 契约版本（对齐 qtclass-provider `content.ContentVersion`）。
pub const SUPPORTED_CONTENT_VERSION: u64 = 3;

const COLLECTIONS: [&str; 6] = [
    "courses",
    "cohorts",
    "examples",
    "lessons",
    "tasks",
    "taskProgress",
];

/// 校验通过后的载荷摘要。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Summary {
    pub version: u64,
    pub courses: usize,
    pub lessons: usize,
    pub scenes: usize,
    pub criteria: usize,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct ClassroomCourse {
    id: String,
    slug: String,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct ClassroomLesson {
    id: String,
    #[serde(default)]
    source_lesson_id: Option<String>,
    name: String,
    course: String,
    content: LessonContent,
    scenes: Vec<Scene>,
    criteria: Vec<Criterion>,
}

/// 从 provider 拉取 `/content` 原文。
pub fn fetch_content(base_url: &str) -> Result<String, String> {
    let url = format!("{}/content", base_url.trim_end_matches('/'));
    let resp = ureq::get(&url).call().map_err(|e| match e {
        ureq::Error::Status(code, _) => format!("请求 {} 失败（HTTP {}）", url, code),
        other => format!("请求 {} 失败：{}", url, other),
    })?;
    resp.into_string()
        .map_err(|e| format!("读取 {} 响应失败：{}", url, e))
}

/// 解析并校验 `/content` 载荷原文。
pub fn validate_content(raw: &str) -> Result<Summary, Vec<String>> {
    let value: Value =
        serde_json::from_str(raw).map_err(|e| vec![format!("内容载荷不是合法 JSON：{}", e)])?;
    validate_value(&value)
}

/// 校验已解析的 `/content` 载荷。
pub fn validate_value(value: &Value) -> Result<Summary, Vec<String>> {
    let Some(root) = value.as_object() else {
        return Err(vec!["内容载荷应为 JSON 对象".to_string()]);
    };
    let mut errors = Vec::new();

    let version = match root.get("version") {
        Some(v) => match v.as_u64() {
            Some(v) if v == SUPPORTED_CONTENT_VERSION => v,
            Some(v) => {
                errors.push(format!(
                    "不支持的 /content 版本 {}（当前支持 {}）",
                    v, SUPPORTED_CONTENT_VERSION
                ));
                0
            }
            None => {
                errors.push("内容载荷字段不合法：version 应为数字".to_string());
                0
            }
        },
        None => {
            errors.push("内容载荷缺 version 字段".to_string());
            0
        }
    };

    for key in COLLECTIONS {
        match root.get(key) {
            Some(v) if v.is_array() => {}
            Some(_) => errors.push(format!("内容载荷字段不合法：{} 应为数组", key)),
            None => errors.push(format!("内容载荷缺集合 {}", key)),
        }
    }

    let course_items = root
        .get("courses")
        .and_then(Value::as_array)
        .map(Vec::as_slice)
        .unwrap_or(&[]);
    let course_slugs = validate_courses(course_items, &mut errors);

    let mut lessons = 0;
    let mut scenes = 0;
    let mut criteria = 0;
    if let Some(items) = root.get("lessons").and_then(Value::as_array) {
        for (index, raw) in items.iter().enumerate() {
            match serde_json::from_value::<ClassroomLesson>(raw.clone()) {
                Ok(lesson) => {
                    lessons += 1;
                    scenes += lesson.scenes.len();
                    criteria += lesson.criteria.len();
                    validate_lesson(&lesson, index, &course_slugs, &mut errors);
                }
                Err(e) => errors.push(format!(
                    "内容载荷字段不合法：lessons[{}] 不符合课堂内容契约（{}）",
                    index, e
                )),
            }
        }
    }

    if errors.is_empty() {
        Ok(Summary {
            version,
            courses: course_items.len(),
            lessons,
            scenes,
            criteria,
        })
    } else {
        Err(errors)
    }
}

fn validate_courses(items: &[Value], errors: &mut Vec<String>) -> HashSet<String> {
    let mut slugs = HashSet::new();
    for (index, raw) in items.iter().enumerate() {
        match serde_json::from_value::<ClassroomCourse>(raw.clone()) {
            Ok(course) => {
                if course.id.is_empty() {
                    errors.push(format!(
                        "内容载荷字段不合法：courses[{}].id 不应为空",
                        index
                    ));
                }
                if course.slug.is_empty() {
                    errors.push(format!(
                        "内容载荷字段不合法：courses[{}].slug 不应为空",
                        index
                    ));
                }
                slugs.insert(course.slug);
            }
            Err(e) => errors.push(format!(
                "内容载荷字段不合法：courses[{}] 不符合课堂课程契约（{}）",
                index, e
            )),
        }
    }
    slugs
}

fn validate_lesson(
    lesson: &ClassroomLesson,
    index: usize,
    course_slugs: &HashSet<String>,
    errors: &mut Vec<String>,
) {
    let path = format!("lessons[{}]", index);
    if lesson.id.is_empty() {
        errors.push(format!("内容载荷字段不合法：{}.id 不应为空", path));
    }
    if lesson.name.is_empty() {
        errors.push(format!("内容载荷字段不合法：{}.name 不应为空", path));
    }
    if lesson.course.is_empty() {
        errors.push(format!("内容载荷字段不合法：{}.course 不应为空", path));
    } else if !course_slugs.contains(&lesson.course) {
        errors.push(format!(
            "{} 的 course {} 不在 courses 中",
            path, lesson.course
        ));
    }
    if let Some(source) = &lesson.source_lesson_id {
        if *source != lesson.content.id {
            errors.push(format!(
                "{}.sourceLessonId（{}）与 content.id（{}）不一致",
                path, source, lesson.content.id
            ));
        }
    }

    let mut scene_ids = HashSet::new();
    for (scene_index, scene) in lesson.scenes.iter().enumerate() {
        if scene.id.is_empty() {
            errors.push(format!(
                "内容载荷字段不合法：{}.scenes[{}].id 不应为空",
                path, scene_index
            ));
        }
        if scene.lesson_id != lesson.content.id {
            errors.push(format!(
                "{}.scenes[{}].lessonId（{}）与 content.id（{}）不一致",
                path, scene_index, scene.lesson_id, lesson.content.id
            ));
        }
        scene_ids.insert(scene.id.as_str());
    }

    let mut criterion_ids = HashSet::new();
    for (criterion_index, criterion) in lesson.criteria.iter().enumerate() {
        if criterion.id.is_empty() {
            errors.push(format!(
                "内容载荷字段不合法：{}.criteria[{}].id 不应为空",
                path, criterion_index
            ));
        }
        if criterion.lesson_id != lesson.content.id {
            errors.push(format!(
                "{}.criteria[{}].lessonId（{}）与 content.id（{}）不一致",
                path, criterion_index, criterion.lesson_id, lesson.content.id
            ));
        }
        if let Some(scene_id) = &criterion.scene_id {
            if !scene_ids.contains(scene_id.as_str()) {
                errors.push(format!(
                    "{}.criteria[{}].sceneId（{}）不在 scenes 中",
                    path, criterion_index, scene_id
                ));
            }
        }
        criterion_ids.insert(criterion.id.as_str());
    }

    for (criterion_index, criterion_id) in lesson.content.criteria.iter().enumerate() {
        if !criterion_ids.contains(criterion_id.as_str()) {
            errors.push(format!(
                "{}.content.criteria[{}]（{}）不在 lessons[{}].criteria 中",
                path, criterion_index, criterion_id, index
            ));
        }
    }
    for (scene_index, scene) in lesson.scenes.iter().enumerate() {
        for (criterion_index, criterion_id) in scene.criteria.iter().enumerate() {
            if !criterion_ids.contains(criterion_id.as_str()) {
                errors.push(format!(
                    "{}.scenes[{}].criteria[{}]（{}）不在 lessons[{}].criteria 中",
                    path, scene_index, criterion_index, criterion_id, index
                ));
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn valid_payload() -> Value {
        json!({
            "version": 3,
            "courses": [{"id": "prod", "slug": "prod"}],
            "cohorts": [],
            "examples": [],
            "lessons": [{
                "id": "lesson-1",
                "sourceLessonId": "less-1",
                "name": "lesson-1",
                "course": "prod",
                "content": {
                    "id": "less-1",
                    "courseId": "cour-1",
                    "title": "课时",
                    "criteria": ["cri-1"]
                },
                "scenes": [{
                    "id": "scen-1",
                    "lessonId": "less-1",
                    "slug": "open",
                    "body": "正文",
                    "choices": [],
                    "criteria": ["cri-1"]
                }],
                "criteria": [{
                    "id": "cri-1",
                    "lessonId": "less-1",
                    "sceneId": "scen-1",
                    "title": "标准",
                    "description": "判定"
                }]
            }],
            "tasks": [],
            "taskProgress": []
        })
    }

    #[test]
    fn accepts_valid_payload() {
        let summary = validate_value(&valid_payload()).unwrap();
        assert_eq!(
            summary,
            Summary {
                version: 3,
                courses: 1,
                lessons: 1,
                scenes: 1,
                criteria: 1,
            }
        );
    }

    #[test]
    fn rejects_unsupported_version() {
        let mut payload = valid_payload();
        payload["version"] = json!(2);
        let errors = validate_value(&payload).unwrap_err();
        assert!(errors.iter().any(|e| e.contains("版本 2")));
    }

    #[test]
    fn rejects_missing_collection() {
        let mut payload = valid_payload();
        payload.as_object_mut().unwrap().remove("tasks");
        let errors = validate_value(&payload).unwrap_err();
        assert!(errors.iter().any(|e| e.contains("缺集合 tasks")));
    }

    #[test]
    fn rejects_malformed_scene() {
        let mut payload = valid_payload();
        payload["lessons"][0]["scenes"][0]
            .as_object_mut()
            .unwrap()
            .remove("slug");
        let errors = validate_value(&payload).unwrap_err();
        assert!(errors.iter().any(|e| e.contains("lessons[0]")));
    }

    #[test]
    fn rejects_dangling_criterion_reference() {
        let mut payload = valid_payload();
        payload["lessons"][0]["content"]["criteria"] = json!(["cri-missing"]);
        let errors = validate_value(&payload).unwrap_err();
        assert!(errors.iter().any(|e| e.contains("cri-missing")));
    }
}
