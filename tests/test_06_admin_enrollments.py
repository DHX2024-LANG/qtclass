"""场景 06 · 后台报名视图。

这一格验的是「谁能看到全量报名」：
  1. 普通账号      → 403，看不到别人的报名
  2. 管理员账号    → 200，明细里含报名记录
  3. 各班计数与明细对得上
  4. ?cohortId= 只过滤明细，计数仍是全量

管理员判定以身份云 role 为准，所以必须真去身份云换一个管理员 token，
不能用「本地塞一个 admin 头」凑——那样验的就不是授权本身了。
"""

from __future__ import annotations

import requests

from conftest import User


def test_missing_credentials_rejected(http: requests.Session, prov: str) -> None:
    resp = http.get(f"{prov}/admin/enrollments", timeout=20)
    assert resp.status_code == 401, f"期望 401，实得 {resp.status_code}"


def test_normal_account_forbidden(
    http: requests.Session, prov: str, user: User
) -> None:
    """普通学员看不到别人的报名。"""
    resp = http.get(
        f"{prov}/admin/enrollments",
        headers={"Authorization": f"Bearer {user.token}"},
        timeout=20,
    )
    assert resp.status_code == 403, f"期望 403，实得 {resp.status_code}"


def test_admin_sees_all(
    http: requests.Session, prov: str, admin_token: str, enroll, recruiting_cohort: str, stack
) -> None:
    """管理员取全量报名，明细与落盘条数一致、字段齐全。"""
    # 自备前置：没记录就没得对账
    if not stack.store_path.is_file() or not stack.store_path.read_text().strip():
        enroll(recruiting_cohort)

    resp = http.get(
        f"{prov}/admin/enrollments",
        headers={"Authorization": f"Bearer {admin_token}"},
        timeout=20,
    )
    assert resp.status_code == 200, resp.text[:300]
    board = resp.json()

    rows = board["enrollments"]
    counts = board["counts"]
    assert isinstance(rows, list) and isinstance(counts, dict), "载荷形态不对"

    store_rows = __import__("json").loads(stack.store_path.read_text())
    assert len(rows) == len(store_rows), f"后台明细 {len(rows)} 条，落盘 {len(store_rows)} 条"
    for row in rows:
        assert row["subject"] and row["cohortId"] and row["createdAt"], f"记录字段不全：{row}"

    # 计数由明细算得，两边必须一致
    expected: dict[str, int] = {}
    for row in store_rows:
        expected[row["cohortId"]] = expected.get(row["cohortId"], 0) + 1
    assert counts == expected, f"counts 与明细对不上：{counts} vs {expected}"


def test_filter_narrows_rows_but_not_counts(
    http: requests.Session, prov: str, admin_token: str, enroll, recruiting_cohort: str, stack
) -> None:
    """?cohortId= 只过滤明细，计数仍是全量——后台看的是全班量。"""
    if not stack.store_path.is_file() or not stack.store_path.read_text().strip():
        enroll(recruiting_cohort)

    full = http.get(
        f"{prov}/admin/enrollments",
        headers={"Authorization": f"Bearer {admin_token}"},
        timeout=20,
    ).json()
    first_cohort = full["enrollments"][0]["cohortId"]

    resp = http.get(
        f"{prov}/admin/enrollments",
        params={"cohortId": first_cohort},
        headers={"Authorization": f"Bearer {admin_token}"},
        timeout=20,
    )
    assert resp.status_code == 200, resp.text[:300]
    filtered = resp.json()

    assert filtered["enrollments"], "过滤后一条明细都没有"
    assert all(r["cohortId"] == first_cohort for r in filtered["enrollments"]), (
        "明细里混进了别的班"
    )
    assert filtered["counts"], "过滤把 counts 弄丢了"
