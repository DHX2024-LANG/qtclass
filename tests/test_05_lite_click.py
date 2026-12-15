"""场景 05 · 前端点按钮。

前面几个场景都在 curl 层，这一格把最后一格补上：浏览器里真人点「报名这个班」。
用同一份 token 注入 localStorage 进登录态，让页面自己点按钮，再看两处结果：
  1. 页面变成「已报名」
  2. provider 的落盘记录里多出这条班
另跑一遍未登录访客，断言只给「登录后报名」——未登录就有报名按钮才是 bug。

无 chrome 时跳过（不算失败）：渲染这一步在 CI 里常常没有浏览器。
"""

from __future__ import annotations

import re
import shutil
import subprocess
from pathlib import Path

import pytest
import requests

from conftest import User, load_store
from stack import QTCLASS_ROOT

pytestmark = pytest.mark.browser

CLICK_HTML = """<!doctype html><meta charset="utf-8"><title>pending</title>
<script>localStorage.setItem('quanttide-auth-jwt', '{token}')</script>
<iframe id="f" src="/courses/{slug}" style="width:1200px;height:1600px"></iframe>
<script>
const f = document.getElementById('f')
f.onload = () => setTimeout(() => {{
  const d = f.contentDocument
  const text = d.body.innerText
  const before = (text.match(/报名这个班|已报名|登录后报名/) || ['无按钮'])[0]
  const btn = [...d.querySelectorAll('button')].find(b => b.textContent.includes('报名这个班'))
  if (!btn) {{ document.title = 'NO_BUTTON | ' + before; return }}
  btn.click()
  setTimeout(() => {{
    const after = f.contentDocument.body.innerText
    document.title = (after.includes('已报名') ? 'ENROLLED' : 'NOT_ENROLLED') + ' | 点前:' + before
  }}, 3000)
}}, 3500)
</script>
"""

ANON_HTML = """<!doctype html><meta charset="utf-8"><title>pending</title>
<iframe id="f" src="/courses/{slug}" style="width:1200px;height:1600px"></iframe>
<script>
document.getElementById('f').onload = () => setTimeout(() => {{
  const text = document.getElementById('f').contentDocument.body.innerText
  const seen = (text.match(/报名这个班|已报名|登录后报名/) || ['无按钮'])[0]
  const hasButton = [...document.getElementById('f').contentDocument.querySelectorAll('button')]
    .some(b => b.textContent.includes('报名这个班'))
  document.title = 'ANON:' + seen + '|可点:' + hasButton
}}, 3500)
</script>
"""


def _chrome() -> str | None:
    for candidate in ("google-chrome", "chromium", "chromium-browser"):
        if shutil.which(candidate):
            return candidate
    return None


def _dump_title(chrome: str, url: str, budget_ms: int) -> str:
    out = subprocess.run(
        [
            chrome,
            "--headless=new",
            "--disable-gpu",
            "--no-sandbox",
            f"--virtual-time-budget={budget_ms}",
            "--dump-dom",
            url,
        ],
        capture_output=True,
        text=True,
        timeout=180,
    ).stdout
    match = re.search(r"<title>([^<]*)</title>", out)
    return match.group(1) if match else ""


def _pick_target(content: dict, enrolled: set[str]) -> tuple[str, str] | None:
    """挑一条「招生中、未报名、且课程有 slug」的班，避免「已报名」短路掉点击。"""
    by_name = {c.get("name"): c.get("slug") for c in content["courses"]}
    by_slug = {c.get("slug"): c.get("slug") for c in content["courses"]}
    for cohort in content["cohorts"]:
        if cohort.get("status") != "recruiting" or cohort["id"] in enrolled:
            continue
        course = cohort.get("course")
        slug = by_name.get(course) or by_slug.get(course)
        if slug:
            return cohort["id"], slug
    return None


def test_visitor_sees_login_prompt_only(
    stack, lite: str, content: dict, store_rows: list[dict]
) -> None:
    """未登录访客只给登录入口，没有可点的报名按钮。"""
    chrome = _chrome()
    if chrome is None:
        pytest.skip("未装 chrome，浏览器场景跳过")

    enrolled = {r["cohortId"] for r in store_rows}
    target = _pick_target(content, enrolled)
    if target is None:
        pytest.skip("没有「招生中且未报名」的班可点")
    _, slug = target

    stack.start_lite()
    dist = QTCLASS_ROOT / "src" / "lite" / "dist"
    harness = dist / "_e2e-anon.html"
    harness.write_text(ANON_HTML.format(slug=slug))
    try:
        title = _dump_title(chrome, f"{lite}/_e2e-anon.html", 25000)
    finally:
        harness.unlink(missing_ok=True)

    assert "登录后报名" in title and "可点:false" in title, (
        f"未登录访客的按钮状态不对：{title}"
    )


def test_clicking_enroll_updates_page_and_store(
    stack, lite: str, content: dict, user: User, store_rows: list[dict]
) -> None:
    """点「报名这个班」→ 页面变「已报名」，且 provider 落盘里多出这条班。"""
    chrome = _chrome()
    if chrome is None:
        pytest.skip("未装 chrome，浏览器场景跳过")

    enrolled = {r["cohortId"] for r in store_rows}
    target = _pick_target(content, enrolled)
    if target is None:
        pytest.skip("没有「招生中且未报名」的班可点")
    cohort_id, slug = target

    stack.start_lite()
    dist = QTCLASS_ROOT / "src" / "lite" / "dist"
    harness = dist / "_e2e-click.html"
    harness.write_text(CLICK_HTML.format(token=user.token, slug=slug))
    try:
        title = _dump_title(chrome, f"{lite}/_e2e-click.html", 30000)
    finally:
        harness.unlink(missing_ok=True)

    assert "ENROLLED" in title and "点前:报名这个班" in title, (
        f"点击没把页面切到已报名：{title}"
    )

    # 点击之后才落盘，所以这里重读——setup 时的快照看不到这次写入
    landed = [r for r in load_store(stack.store_path) if r["cohortId"] == cohort_id]
    assert landed, f"provider 落盘记录里没有 {cohort_id}（前端可能只是改了界面）"
