"""场景 01 · 注册与身份自证。

验的是「身份这条路真的通」，不是「接口返回 200」：
注册拿到 RS256 真 token → 用它打 /userinfo 得到 sub → provider 的 /me 也认得同一个 token。
"""

from __future__ import annotations

import requests

from conftest import User


def test_register_issues_token(http: requests.Session, auth: str, user: User) -> None:
    """注册真账号并拿到 access_token。"""
    assert user.token, "注册没返回 access_token"


def test_token_retrieves_identity(http: requests.Session, auth: str, user: User) -> None:
    """真 token 能从身份云换回身份。"""
    resp = http.get(
        f"{auth}/userinfo",
        headers={"Authorization": f"Bearer {user.token}"},
        timeout=20,
    )
    assert resp.status_code == 200, resp.text[:300]
    assert resp.json().get("sub") == user.subject, "身份云回的 sub 与注册时拿到的不一致"


def test_provider_accepts_same_token(http: requests.Session, prov: str, user: User) -> None:
    """provider /me 认同一个 token，转发的是同一个身份。"""
    resp = http.get(
        f"{prov}/me",
        headers={"Authorization": f"Bearer {user.token}"},
        timeout=20,
    )
    assert resp.status_code == 200, resp.text[:300]
    assert user.subject in resp.text, "provider 转发的不是身份云给的同一个身份"


def test_provider_rejects_missing_token(http: requests.Session, prov: str) -> None:
    """没带凭据时 /me 必须拒绝——401 只是嘴上说说就等于没有鉴权。"""
    resp = http.get(f"{prov}/me", timeout=20)
    assert resp.status_code == 401, f"期望 401，实得 {resp.status_code}"
