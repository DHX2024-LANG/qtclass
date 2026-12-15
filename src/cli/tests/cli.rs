use std::io::{BufRead, BufReader, Write};
use std::net::TcpListener;
use std::process::Command;
use std::thread;

fn cli_binary() -> Command {
    Command::new(env!("CARGO_BIN_EXE_qtclass"))
}

fn start_mock_provider(body: String) -> String {
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let port = listener.local_addr().unwrap().port();
    thread::spawn(move || {
        if let Ok((mut stream, _)) = listener.accept() {
            let mut reader = BufReader::new(stream.try_clone().unwrap());
            let mut request_line = String::new();
            let _ = reader.read_line(&mut request_line);
            loop {
                let mut header = String::new();
                if reader.read_line(&mut header).unwrap_or(0) == 0 || header.trim().is_empty() {
                    break;
                }
            }
            let response = format!(
                "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{}",
                body.len(),
                body
            );
            let _ = stream.write_all(response.as_bytes());
        }
    });
    format!("http://127.0.0.1:{}", port)
}

fn valid_payload() -> String {
    serde_json::json!({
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
    .to_string()
}

#[test]
fn help_lists_content_command() {
    let output = cli_binary().arg("--help").output().unwrap();
    let stdout = String::from_utf8_lossy(&output.stdout);
    assert!(stdout.contains("content"), "help 应包含 content");
    assert!(stdout.contains("skills"), "help 应包含 skills");
}

#[test]
fn content_validate_accepts_valid_payload() {
    let base_url = start_mock_provider(valid_payload());
    let output = cli_binary()
        .args(["content", "validate", "--base-url", &base_url])
        .output()
        .unwrap();
    assert!(
        output.status.success(),
        "校验应通过: {}",
        String::from_utf8_lossy(&output.stderr)
    );
    let stdout = String::from_utf8_lossy(&output.stdout);
    assert!(stdout.contains("契约通过"));
    assert!(stdout.contains("v3"));
}

#[test]
fn content_validate_rejects_bad_payload_with_findings_exit_code() {
    let mut payload: serde_json::Value = serde_json::from_str(&valid_payload()).unwrap();
    payload["version"] = serde_json::json!(2);
    let base_url = start_mock_provider(payload.to_string());
    let output = cli_binary()
        .args(["content", "validate", "--base-url", &base_url])
        .output()
        .unwrap();
    assert_eq!(
        output.status.code(),
        Some(1),
        "校验失败应返回 FINDINGS 退出码"
    );
    let stderr = String::from_utf8_lossy(&output.stderr);
    assert!(stderr.contains("版本 2"));
}
