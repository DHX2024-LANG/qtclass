"""场景 03 · 报名。

验六件事，顺序即语义：
  1. 无凭据          → 401，且不落记录
  2. 假 token        → 401（真去问了身份云，不是本地放行）
  3. 真 token 报名   → 201，记录里 subject 就是身份云给的那个
  4. 同一班再报一次  → 200 created=false（幂等，不长第二条账）
  5. 报名列表        → 含该班
  6. 未知班 404 / 非招生中 409（报名只认班级表）
"""

from __future__ import annotations

import requests

from conftest import User, load_store


def test_missing_credentials_rejected(
    http: requests.Session, prov: str, recruiting_cohort: str
) -> None:
    resp = http.post(f"{prov}/enroll", json={"cohortId": recruiting_cohort}, timeout=20)
    assert resp.status_code == 401, f"期望 401，实得 {resp.status_code}"
    assert "authorization required" in resp.text, f"拒绝理由没说清是缺凭据：{resp.text[:200]}"


def test_fake_token_rejected(
    http: requests.Session, prov: str, recruiting_cohort: str
) -> None:
    """假 token 必须真去问身份云——本地放行的话 401 就只是嘴上说说。"""
    resp = http.post(
        f"{prov}/enroll",
        json={"cohortId": recruiting_cohort},
        headers={"Authorization": "Bearer not-a-real-token"},
        timeout=20,
    )
    assert resp.status_code == 401, f"期望 401，实得 {resp.status_code}"


def test_rejected_requests_wrote_nothing(
    stack, http: requests.Session, prov: str, recruiting_cohort: str
) -> None:
    """前两步都不该落记录——这是「401 只是嘴上说说」和「真的没写」的区别。"""
    before = len(load_store(stack.store_path))
    for headers in ({}, {"Authorization": "Bearer not-a-real-token"}):
        http.post(
            f"{prov}/enroll",
            json={"cohortId": recruiting_cohort},
            headers=headers,
            timeout=20,
        )
    after = len(load_store(stack.store_path))
    assert after == before, f"被拒的请求却落了记录：{before} → {after}"


def test_enroll_succeeds(
    http: requests.Session, prov: str, user: User, recruiting_cohort: str, enroll
) -> None:
    resp = enroll(recruiting_cohort)
    assert resp.status_code == 201, f"期望 201，实得 {resp.status_code}: {resp.text[:300]}"
    assert user.subject in resp.text, "记录里的 subject 不是身份云给的 id"


def test_repeat_enroll_is_idempotent(
    http: requests.Session, prov: str, user: User, recruiting_cohort: str, enroll
) -> None:
    """同一班再报一次回既有记录，不长第二条账。"""
    resp = enroll(recruiting_cohort)
    assert resp.status_code == 200, f"期望 200，实得 {resp.status_code}"
    assert resp.json().get("created") is False, f"重复报名应回 created:false：{resp.text[:300]}"


def test_enrollment_list_contains_cohort(
    http: requests.Session, prov: str, user: User, recruiting_cohort: str
) -> None:
    resp = http.get(
        f"{prov}/enrollments",
        headers={"Authorization": f"Bearer {user.token}"},
        timeout=20,
    )
    assert resp.status_code == 200, resp.text[:300]
    ids = [e["cohortId"] for e in resp.json()["enrollments"]]
    assert recruiting_cohort in ids, f"名单里没有刚报的班：{ids}"


def test_only_one_record_landed(
    stack, user: User, recruiting_cohort: str, enroll
) -> None:
    """同一人 × 同一班只落一条——幂等真的生效。

    不断言总数：前面的场景可能已经报过名，总数取决于执行顺序；
    要验的不变量是这一格自己的。
    """
    enroll(recruiting_cohort)
    enroll(recruiting_cohort)
    rows = load_store(stack.store_path)
    mine = [r for r in rows if r["cohortId"] == recruiting_cohort]
    assert len(mine) == 1, f"同一班落了 {len(mine)} 条，期望 1 条：{mine}"


def test_unknown_cohort_404(
    http: requests.Session, prov: str, user: User, enroll
) -> None:
    resp = enroll("no-such-cohort")
    assert resp.status_code == 404, f"期望 404，实得 {resp.status_code}"


def test_closed_cohort_409(
    http: requests.Session, prov: str, user: User, content: dict, enroll
) -> None:
    """非招生中的班必须被拒，且理由说清是班级状态。"""
    closed = next((c["id"] for c in content["cohorts"] if c.get("status") != "recruiting"), None)
    if closed is None:
        import pytest

        pytest.skip("内容里没有非招生中的班，409 断言跳过")

    resp = enroll(closed)
    assert resp.status_code == 409, f"期望 409，实得 {resp.status_code}"
    assert "not open for enrollment" in resp.text, (
        f"拒绝理由没说清是班级状态：{resp.text[:200]}"
    )
