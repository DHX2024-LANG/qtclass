#!/usr/bin/env python3
"""把 qtclass 侧车里的班级核心字段与报名迁移到学习云。

默认 dry-run（只打印动作）；加 --apply 才写入。执行前请先备份 qtclass OSS 的
learn/cohorts.json 与 learn/enrollments/。脚本幂等，可重复运行核对。
"""
import argparse
import json
import os
import sys
import urllib.error
import urllib.request

CORE_REQUIRED = ("id", "course", "name", "status")
CORE_OPTIONAL = ("start", "quota", "window", "apply")


def load_token(args):
    if args.token:
        return args.token
    env = os.environ.get("QTCLASS_ADMIN_TOKEN")
    if env:
        return env
    path = os.path.expanduser("~/.config/quanttide/credentials.json")
    if os.path.exists(path):
        data = json.load(open(path))
        key = args.api_base.rstrip("/") + "/qtcloud-auth"
        if key in data:
            return data[key]["token"]
        for value in data.values():
            if isinstance(value, dict) and "token" in value:
                return value["token"]
    raise SystemExit("未提供管理员 token：用 --token、QTCLASS_ADMIN_TOKEN 或 ~/.config/quanttide/credentials.json")


def request_json(method, url, token=None, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    if data is not None:
        req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", "Bearer " + token)
    try:
        with urllib.request.urlopen(req, timeout=20) as resp:
            raw = resp.read().decode()
            return resp.status, (json.loads(raw) if raw.strip() else None)
    except urllib.error.HTTPError as exc:
        raw = exc.read().decode()
        raise RuntimeError(f"{method} {url} -> HTTP {exc.code}: {raw[:300]}")


def load_json_source(file_path, url, token=None):
    if file_path:
        return json.load(open(file_path))
    _, data = request_json("GET", url, token)
    return data


def core_of(row):
    out = {}
    for key in CORE_REQUIRED:
        value = row.get(key)
        if not isinstance(value, str) or not value.strip():
            raise SystemExit(f"班级 {row.get('id')!r} 缺必填字段 {key}")
        out[key] = value
    for key in CORE_OPTIONAL:
        value = row.get(key)
        if isinstance(value, str) and value.strip():
            out[key] = value
    return out


def core_diff(current, desired):
    return {
        key: desired.get(key, "")
        for key in CORE_REQUIRED + CORE_OPTIONAL
        if key != "id" and current.get(key, "") != desired.get(key, "")
    }


def normalize_enrollments(raw):
    if isinstance(raw, dict):
        return raw.get("enrollments", []), raw.get("counts", {})
    if isinstance(raw, list):
        return raw, {}
    raise SystemExit("报名数据必须是数组或 {enrollments, counts} 对象")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--apply", action="store_true", help="写入学习云（默认 dry-run）")
    parser.add_argument("--api-base", default="https://api.quanttide.com")
    parser.add_argument("--qtclass-base", default="https://api.quanttide.com/qtclass")
    parser.add_argument("--token", default="")
    parser.add_argument("--cohorts-file", default="")
    parser.add_argument("--enrollments-file", default="")
    args = parser.parse_args()

    token = load_token(args)
    learn_base = args.api_base.rstrip("/") + "/qtcloud-learn"
    qtclass_base = args.qtclass_base.rstrip("/")

    cohorts = load_json_source(
        args.cohorts_file, qtclass_base + "/cohorts"
    )
    if not isinstance(cohorts, list):
        raise SystemExit("班级数据必须是数组")

    _, cloud_classes = request_json("GET", learn_base + "/classes")
    existing = {row["id"]: row for row in cloud_classes or []}

    created = updated = unchanged = 0
    for row in cohorts:
        desired = core_of(row)
        current = existing.get(desired["id"])
        if current is None:
            created += 1
            print(f"create class {desired['id']}")
            if args.apply:
                _, saved = request_json("POST", learn_base + "/classes", token, desired)
                existing[saved["id"]] = saved
            continue
        diff = core_diff(current, desired)
        if not diff:
            unchanged += 1
            continue
        updated += 1
        print(f"update class {desired['id']}: {json.dumps(diff, ensure_ascii=False)}")
        if args.apply:
            _, saved = request_json(
                "PUT", learn_base + "/classes/" + desired["id"], token, diff
            )
            existing[saved["id"]] = saved

    if args.apply:
        _, after = request_json("GET", learn_base + "/classes")
        after_by_id = {row["id"]: row for row in after or []}
        for row in cohorts:
            desired = core_of(row)
            current = after_by_id.get(desired["id"])
            if current is None or core_diff(current, desired):
                raise SystemExit(f"班级核对失败：{desired['id']}")
        print(f"classes verified: {len(cohorts)}")

    raw_enrollments = load_json_source(
        args.enrollments_file, qtclass_base + "/admin/enrollments", token
    )
    src_rows, src_counts = normalize_enrollments(raw_enrollments)
    if not src_counts:
        for row in src_rows:
            cid = row["cohortId"]
            src_counts[cid] = src_counts.get(cid, 0) + 1

    _, cloud_enrollments = request_json("GET", learn_base + "/enrollments", token)
    learn_rows = (cloud_enrollments or {}).get("enrollments", [])
    learn_counts = (cloud_enrollments or {}).get("counts", {})
    _, learners = request_json("GET", learn_base + "/learners")
    sub_by_learner = {row["id"]: row.get("user_id", "") for row in learners or []}
    existing_pairs = {
        (row["class_id"], sub_by_learner.get(row["learner_id"], ""))
        for row in learn_rows
    }

    imported = skipped = 0
    for row in src_rows:
        cohort_id = row.get("cohortId") or row.get("cohort_id")
        user_id = row.get("subject") or row.get("user_id")
        if not cohort_id or not user_id:
            raise SystemExit(f"报名记录缺 cohortId/subject: {row!r}")
        key = (cohort_id, user_id)
        if key in existing_pairs:
            skipped += 1
            continue
        imported += 1
        print(f"import enrollment {cohort_id} <- {user_id} ({row.get('username', '')})")
        if args.apply:
            request_json(
                "POST",
                learn_base + "/admin/enrollments",
                token,
                {
                    "class_id": cohort_id,
                    "user_id": user_id,
                    "username": row.get("username", ""),
                },
            )
            existing_pairs.add(key)

    if args.apply:
        _, cloud_after = request_json("GET", learn_base + "/enrollments", token)
        after_rows = (cloud_after or {}).get("enrollments", [])
        after_counts = (cloud_after or {}).get("counts", {})
        _, learners_after = request_json("GET", learn_base + "/learners")
        after_map = {
            row["id"]: row.get("user_id", "") for row in learners_after or []
        }
        after_pairs = {
            (row["class_id"], after_map.get(row["learner_id"], ""))
            for row in after_rows
        }
        for row in src_rows:
            cohort_id = row.get("cohortId") or row.get("cohort_id")
            user_id = row.get("subject") or row.get("user_id")
            if (cohort_id, user_id) not in after_pairs:
                raise SystemExit(f"报名核对失败：{cohort_id}/{user_id}")
        for cohort_id, count in src_counts.items():
            if after_counts.get(cohort_id, 0) != count:
                raise SystemExit(
                    f"报名计数不一致：{cohort_id} 学习云 {after_counts.get(cohort_id, 0)} != 侧车 {count}"
                )
        print(f"enrollments verified: {len(src_rows)}")

    mode = "apply" if args.apply else "dry-run"
    print(
        f"summary ({mode}): classes create={created} update={updated} unchanged={unchanged}; "
        f"enrollments import={imported} skip={skipped}"
    )


if __name__ == "__main__":
    try:
        main()
    except RuntimeError as exc:
        print(str(exc), file=sys.stderr)
        sys.exit(1)
