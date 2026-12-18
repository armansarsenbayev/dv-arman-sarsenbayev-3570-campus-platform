"""Variant behaviour: tutoring sessions theme and the 14 + symbol password policy."""

import pytest
from fastapi.testclient import TestClient

from app.config import load_settings
from app.main import create_app
from app.security import check_password

GOOD_KEY = "k" * 40


@pytest.fixture
def client(tmp_path, monkeypatch):
    monkeypatch.setenv("SECRET_KEY", GOOD_KEY)
    monkeypatch.setenv("DB_URL", "sqlite://")
    monkeypatch.setenv("BUCKET", str(tmp_path / "uploads"))
    for name in ("APP_NAME", "PASSWORD_MIN_LENGTH", "PASSWORD_REQUIRE_SYMBOL"):
        monkeypatch.delenv(name, raising=False)
    with TestClient(create_app()) as c:
        yield c


def test_defaults_are_the_variant(monkeypatch):
    monkeypatch.setenv("SECRET_KEY", GOOD_KEY)
    monkeypatch.setenv("DB_URL", "sqlite://")
    for name in ("APP_NAME", "PASSWORD_MIN_LENGTH", "PASSWORD_REQUIRE_SYMBOL"):
        monkeypatch.delenv(name, raising=False)
    s = load_settings()
    assert s.app_name == "Tutoring sessions"
    assert s.password_min_length == 14
    assert s.password_require_symbol is True


def test_tutoring_session_fields_roundtrip(client):
    body = {
        "title": "Calculus II",
        "tutor": "Aigerim N.",
        "starts_at": "2026-12-20T10:00:00+05:00",
        "location": "Room 305",
    }
    r = client.post("/api/items", json=body)
    assert r.status_code == 201
    item = r.json()
    assert item["tutor"] == "Aigerim N."
    assert item["location"] == "Room 305"
    assert item["starts_at"].startswith("2026-12-20T05:00:00")  # stored in UTC

    r = client.put(f"/api/items/{item['id']}", json={**body, "location": "https://meet.example/abc"})
    assert r.json()["location"] == "https://meet.example/abc"


def test_session_fields_are_optional(client):
    r = client.post("/api/items", json={"title": "Physics"})
    assert r.status_code == 201
    assert r.json()["tutor"] is None


@pytest.mark.parametrize(
    "weak",
    [
        "Short1!",  # too short
        "Tutoring2026Session",  # 19 chars, no symbol
        "tutoring!session2026",  # no upper case
        "TUTORING!SESSION2026",  # no lower case
        "Tutoring!Sessions",  # no digit
    ],
)
def test_weak_passwords_rejected_by_endpoint(client, weak):
    r = client.post("/api/admin/check-password", json={"password": weak}).json()
    assert r["ok"] is False
    assert r["min_length"] == 14
    assert r["require_symbol"] is True


def test_strong_password_accepted_by_endpoint(client):
    r = client.post("/api/admin/check-password", json={"password": "Tutor!ng-Sess10n"}).json()
    assert r["ok"] is True


def test_symbol_rule_can_be_switched_off():
    assert check_password("Tutoring2026Session", 14, require_symbol=False)["ok"] is True
    assert check_password("Tutoring2026Session", 14, require_symbol=True)["ok"] is False
