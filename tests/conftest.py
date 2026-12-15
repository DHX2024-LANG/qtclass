"""共享夹具：栈的生命周期与各场景的前置产物。

原 shell 版靠 ``$E2E_WORK`` 里的文件在场景之间传递 token / subject / content；
这里改成 fixtures 自备前置——每个场景拿到自己需要的东西，不依赖执行顺序，
单跑（``-k``）也不会因为缺前置产物而退化成 exit 2。
"""

from __future__ import annotations

import json
import os
import tempfile
import uuid
from dataclasses import dataclass
from pathlib import Path

import pytest
import requests

from stack import ADMIN_PASSWORD, AUTH_URL, GW_URL, LITE_URL, PROV_URL, Stack


@pytest.fixture(scope="session", autouse=True)
def work_dir() -> Path:
    path = Path(tempfile.mkdtemp(prefix="qtclass-e2e-"))
    yield path
    if os.environ.get("E2E_KEEP") == "1":
        print(f"\n栈与工作目录保留：{path}")
    else:
        import shutil

        shutil.rmtree(path, ignore_errors=True)


@pytest.fixture(scope="session")
def stack(work_dir: Path) -> Stack:
    """起完整本地栈（身份云 + 网关 + provider），会话结束收尾。"""
    svc = Stack(work_dir)
    svc.start()
    yield svc
    svc.stop_all()


@pytest.fixture(scope="session")
def http(stack: Stack) -> requests.Session:
    """禁用环境代理——原 shell 版每个 curl 都带 ``--noproxy '*'``。

    依赖 ``stack`` 是有意的：所有会打网络的夹具都从这里出发，
    栈必然先起，否则夹具拿到的只是一个没起服务的 URL 字符串。
    """
    session = requests.Session()
    session.trust_env = False
    yield session
    session.close()


@pytest.fixture(scope="session")
def prov() -> str:
    return PROV_URL


@pytest.fixture(scope="session")
def auth() -> str:
    """身份云在网关后的前缀。"""
    return f"{GW_URL}/qtcloud-auth"


@pytest.fixture(scope="session")
def gateway() -> str:
    return GW_URL


@pytest.fixture(scope="session")
def lite() -> str:
    return LITE_URL


@dataclass(frozen=True)
class User:
    username: str
    password: str
    token: str
    subject: str


@pytest.fixture(scope="session")
def user(http: requests.Session, auth: str) -> User:
    """注册一个真账号并换取身份——只注册一次，各场景共用。"""
    username = f"e2e-student-{uuid.uuid4().hex[:12]}"
    password = "secret123"

    resp = http.post(
        f"{auth}/oauth/register",
        json={"username": username, "password": password},
        timeout=20,
    )
    assert resp.status_code == 200, f"注册失败 {resp.status_code}: {resp.text[:300]}"
    token = resp.json()["access_token"]

    info = http.get(f"{auth}/userinfo", headers={"Authorization": f"Bearer {token}"}, timeout=20)
    assert info.status_code == 200, f"/userinfo 失败 {info.status_code}"
    subject = info.json().get("sub")
    assert subject, "身份云没回 sub"

    return User(username=username, password=password, token=token, subject=subject)


@pytest.fixture(scope="session")
def admin_token(http: requests.Session, auth: str) -> str:
    """身份云种子管理员（admin / E2E_ADMIN_PASSWORD）——授权以身份云 role 为准。"""
    resp = http.post(
        f"{auth}/oauth/token",
        data={"grant_type": "password", "username": "admin", "password": ADMIN_PASSWORD},
        timeout=20,
    )
    assert resp.status_code == 200, f"管理员登录失败 {resp.status_code}: {resp.text[:300]}"
    token = resp.json().get("access_token")
    assert token, "管理员登录没拿到 token"
    return token


@pytest.fixture(scope="session")
def content(http: requests.Session, prov: str) -> dict:
    """匿名可取的内容载荷。"""
    resp = http.get(f"{prov}/content", timeout=20)
    assert resp.status_code == 200, f"/content 失败 {resp.status_code}"
    return resp.json()


@pytest.fixture(scope="session")
def recruiting_cohort(content: dict) -> str:
    """一条招生中的班——报名场景的前提。"""
    for cohort in content["cohorts"]:
        if cohort.get("status") == "recruiting":
            return cohort["id"]
    pytest.skip("内容里没有招生中的班，报名场景无从谈起")


@pytest.fixture
def enroll(http: requests.Session, prov: str, user: User):
    """报名一个班的可复用动作。"""

    def _enroll(cohort_id: str) -> requests.Response:
        return http.post(
            f"{prov}/enroll",
            json={"cohortId": cohort_id},
            headers={"Authorization": f"Bearer {user.token}"},
            timeout=20,
        )

    return _enroll


@pytest.fixture
def store_rows(stack: Stack) -> list[dict]:
    """provider 落盘的报名记录。每次重读——落盘是被测对象，缓存等于自欺。"""
    return load_store(stack.store_path)


def load_store(path: Path) -> list[dict]:
    if not path.is_file():
        return []
    return json.loads(path.read_text())
