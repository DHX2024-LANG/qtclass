"""场景 04 · 记录真的落盘。

只验一件事，但它决定这条路能不能算数：**重启进程后名单还在**。
不重启就断言「列表里有」，验的只是内存——容器回收后学员的报名会静静消失，
那是这个功能最坏的失败方式。
"""

from __future__ import annotations

import time

import requests

from conftest import User


def _list_cohorts(http: requests.Session, prov: str, token: str) -> list[str]:
    resp = http.get(
        f"{prov}/enrollments",
        headers={"Authorization": f"Bearer {token}"},
        timeout=20,
    )
    assert resp.status_code == 200, f"取名单失败 {resp.status_code}: {resp.text[:300]}"
    return [e["cohortId"] for e in resp.json()["enrollments"]]


def test_records_survive_provider_restart(
    stack, http: requests.Session, prov: str, user: User, recruiting_cohort: str, enroll
) -> None:
    # 自备前置：名单为空就先报一个名，单跑本场景也不缺前置
    before = _list_cohorts(http, prov, user.token)
    if not before:
        enroll(recruiting_cohort)
        before = _list_cohorts(http, prov, user.token)
    assert before, "报名名单为空，无从验证落盘"

    stack.restart_provider()

    # 端口释放有竞态，给新进程一点起来的时间
    deadline = time.time() + 20
    while time.time() < deadline:
        try:
            if http.get(f"{prov}/healthz", timeout=2).status_code == 200:
                break
        except requests.RequestException:
            pass
        time.sleep(0.3)
    else:
        raise AssertionError("重启后 provider 没恢复")

    after = _list_cohorts(http, prov, user.token)
    assert after == before, f"重启后名单变了：{before} → {after}"
