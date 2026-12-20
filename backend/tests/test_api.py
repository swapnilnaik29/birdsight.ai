"""Comprehensive backend tests for birdsight.ai FastAPI server."""

from __future__ import annotations

import sys
from pathlib import Path
from unittest.mock import patch

import pytest
import yaml
from fastapi.testclient import TestClient

BACKEND_ROOT = Path(__file__).resolve().parents[1]
REPO_ROOT = BACKEND_ROOT.parent
if str(BACKEND_ROOT) not in sys.path:
    sys.path.insert(0, str(BACKEND_ROOT))

from app import config, database, main  # noqa: E402
from app.species_catalog import load_species_catalog  # noqa: E402


@pytest.fixture()
def client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch):
    db_file = tmp_path / "test_birdsight.db"
    monkeypatch.setattr(database, "get_db_path", lambda override=None: override or db_file)
    load_species_catalog.cache_clear()
    database.init_db(db_file)
    with TestClient(main.app) as c:
        yield c


def _signup_and_headers(client: TestClient, email: str, name: str = "Asha Birder") -> dict:
    resp = client.post(
        "/api/v1/auth/signup",
        json={"display_name": name, "email": email, "password": "strongpassword123"},
    )
    assert resp.status_code == 201, resp.text
    token = resp.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}


def test_health_and_ml_status(client: TestClient):
    resp = client.get("/health")
    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "ok"
    assert body["species_count"] == 25
    assert "image" in body["ml"] and "audio" in body["ml"]


def test_species_catalog_matches_ml_yaml_exactly(client: TestClient):
    yaml_path = REPO_ROOT / "ml" / "configs" / "species.yaml"
    with yaml_path.open("r", encoding="utf-8") as fh:
        expected = yaml.safe_load(fh)["species"]

    resp = client.get("/api/v1/species")
    assert resp.status_code == 200
    data = resp.json()
    assert data["total"] == 25
    assert len(data["species"]) == 25

    for idx, (actual, exp) in enumerate(zip(data["species"], expected, strict=True)):
        assert actual["model_index"] == idx
        assert actual["species_code"] == exp["species_code"]
        assert actual["common_name"] == exp["common_name"]
        assert actual["scientific_name"] == exp["scientific_name"]
        assert actual["sensitive"] == bool(exp["sensitive"])

    sensitive_codes = {s["species_code"] for s in data["species"] if s["sensitive"]}
    assert sensitive_codes == {"spoon_biled_sandpiper", "indian_bustard", "indian_vulture"}

    image_only = {s["species_code"] for s in data["species"] if not s["audio_supported"]}
    assert image_only == {"lesser_adjutant", "indian_bustard"}


def test_auth_signup_login_logout_and_no_password_leak(client: TestClient):
    resp = client.post(
        "/api/v1/auth/signup",
        json={"display_name": "Rohan", "email": "rohan@example.com", "password": "Password123!"},
    )
    assert resp.status_code == 201
    data = resp.json()
    assert "password" not in data["user"]
    assert "password_hash" not in data["user"]
    token = data["access_token"]

    # Duplicate email rejected
    dup = client.post(
        "/api/v1/auth/signup",
        json={"display_name": "Rohan 2", "email": "ROHAN@example.com", "password": "Password123!"},
    )
    assert dup.status_code == 409

    # Wrong password rejected
    bad_login = client.post(
        "/api/v1/auth/login",
        json={"email": "rohan@example.com", "password": "wrong"},
    )
    assert bad_login.status_code == 401

    # Valid login works
    good_login = client.post(
        "/api/v1/auth/login",
        json={"email": "rohan@example.com", "password": "Password123!"},
    )
    assert good_login.status_code == 200

    # /me and /logout work
    headers = {"Authorization": f"Bearer {token}"}
    me = client.get("/api/v1/auth/me", headers=headers)
    assert me.status_code == 200
    assert me.json()["email"] == "rohan@example.com"

    out = client.post("/api/v1/auth/logout", headers=headers)
    assert out.status_code == 200


def test_birddex_persistence_isolation_and_badges(client: TestClient):
    h1 = _signup_and_headers(client, "user1@example.com", "User One")
    h2 = _signup_and_headers(client, "user2@example.com", "User Two")

    # Manual discovery without photo or audio is rejected
    manual_rej = client.post(
        "/api/v1/birddex/discoveries",
        json={"species_code": "demoiselle_crane", "source": "manual"},
        headers=h1,
    )
    assert manual_rej.status_code == 422

    codes = [
        "demoiselle_crane",
        "northern_shoveler",
        "ruddy_shelduck",
        "mallard_duck",
        "teal_duck",
    ]
    awarded_all: list[str] = []
    for code in codes:
        r = client.post(
            "/api/v1/birddex/discoveries",
            json={"species_code": code, "source": "image", "confidence": 0.96},
            headers=h1,
        )
        assert r.status_code == 201
        awarded_all.extend(b["code"] for b in r.json()["newly_awarded_badges"])

    assert "first_discovery" in awarded_all
    assert "feather_collector" in awarded_all
    # No duplicate awards when re-adding same species
    re_add = client.post(
        "/api/v1/birddex/discoveries",
        json={"species_code": "demoiselle_crane", "source": "image", "confidence": 0.96},
        headers=h1,
    )
    assert re_add.status_code == 201
    assert re_add.json()["newly_awarded_badges"] == []

    # Isolation: user2 has 0 discoveries
    u2_dex = client.get("/api/v1/birddex", headers=h2)
    assert u2_dex.status_code == 200
    assert u2_dex.json()["discovered_count"] == 0

    # Delete discovery
    rm = client.delete("/api/v1/birddex/discoveries/teal_duck", headers=h1)
    assert rm.status_code == 200
    assert rm.json()["discovered_count"] == 4


def test_sightings_privacy_and_sensitive_suppression(client: TestClient):
    headers = _signup_and_headers(client, "spotter@example.com", "Secret Spotter")

    # Manual sighting without image/audio is rejected
    manual_reject = client.post(
        "/api/v1/sightings",
        json={
            "species_code": "indian_roller",
            "source": "manual",
            "latitude": 18.52,
            "longitude": 73.85,
            "location_label": "Manual Spot",
        },
        headers=headers,
    )
    assert manual_reject.status_code == 422

    # Missing GPS coordinates is rejected
    no_gps = client.post(
        "/api/v1/sightings",
        json={
            "species_code": "indian_roller",
            "source": "image_ai",
            "confidence": 0.96,
            "location_label": "No GPS area",
        },
        headers=headers,
    )
    assert no_gps.status_code == 422

    # Area name is optional when approximate GPS is provided
    opt_label = client.post(
        "/api/v1/sightings",
        json={
            "species_code": "indian_roller",
            "source": "image_ai",
            "confidence": 0.96,
            "latitude": 18.52341,
            "longitude": 73.85679,
        },
        headers=headers,
    )
    assert opt_label.status_code == 201
    assert "18.52" in opt_label.json()["sighting"]["location_label"]

    # Non-sensitive image-backed sighting: visible immediately, rounded coords, anonymous spotter
    r_pub = client.post(
        "/api/v1/sightings",
        json={
            "species_code": "indian_roller",
            "source": "image_ai",
            "confidence": 0.96,
            "latitude": 18.52341,
            "longitude": 73.85679,
            "location_label": "Khadakwasla Backwaters",
            "habitat_tag": "Wetland",
        },
        headers=headers,
    )
    assert r_pub.status_code == 201
    pub_s = r_pub.json()["sighting"]
    assert pub_s["approx_latitude"] != 18.52341
    assert pub_s["approx_latitude"] == 18.5
    assert pub_s["approx_longitude"] == 73.85
    assert pub_s["location_suppressed"] is False
    assert "Secret Spotter" not in str(pub_s)
    assert "spotter@example.com" not in str(pub_s)

    # Sensitive audio-backed sighting: coordinates suppressed, delayed from public feed
    r_sens = client.post(
        "/api/v1/sightings",
        json={
            "species_code": "indian_bustard",
            "source": "audio_ai",
            "confidence": 0.72,
            "latitude": 26.9123,
            "longitude": 70.9087,
            "location_label": "Exact Secret Nest",
            "habitat_tag": "Grassland",
        },
        headers=headers,
    )
    assert r_sens.status_code == 201
    sens_s = r_sens.json()["sighting"]
    assert sens_s["is_sensitive"] is True
    assert sens_s["location_suppressed"] is True
    assert sens_s["approx_latitude"] is None
    assert sens_s["approx_longitude"] is None
    assert sens_s["is_delayed"] is True
    assert "Exact Secret Nest" not in sens_s["location_label"]

    public_feed = client.get("/api/v1/sightings").json()
    # Includes seeded Pune habitat sightings + our new non-sensitive sighting, excludes sensitive one
    assert any(s["id"] == pub_s["id"] for s in public_feed)
    assert not any(s["id"] == sens_s["id"] for s in public_feed)
    assert any("Bhigwan" in s["location_label"] for s in public_feed)

    my_feed = client.get("/api/v1/sightings/mine", headers=headers).json()
    assert len(my_feed) == 3


def test_identify_image_mocked_and_invalid(client: TestClient):
    # Invalid extension
    bad = client.post(
        "/api/v1/identify/image",
        files={"file": ("note.txt", b"hello", "text/plain")},
    )
    assert bad.status_code == 400

    mock_result = {
        "source": "image",
        "top1": {
            "species_code": "indian_roller",
            "common_name": "Indian Roller",
            "scientific_name": "Coracias benghalensis",
            "confidence": 0.98,
            "sensitive": False,
            "in_collection": True,
        },
        "top3": [
            {
                "species_code": "indian_roller",
                "common_name": "Indian Roller",
                "scientific_name": "Coracias benghalensis",
                "confidence": 0.98,
                "sensitive": False,
                "in_collection": True,
            }
        ],
        "confidence": 0.98,
        "status": "confident",
        "confidence_tier": "confident",
        "verified": False,
        "sensitive": False,
        "model_name": "bioclip-2 + logreg",
        "latency_ms": 42.5,
        "message": None,
    }
    with patch("app.routers.identify.run_image_inference", return_value=mock_result):
        ok = client.post(
            "/api/v1/identify/image",
            files={"file": ("bird.jpg", b"\xff\xd8\xff\xe0fakejpg", "image/jpeg")},
        )
    assert ok.status_code == 200
    assert ok.json()["top1"]["species_code"] == "indian_roller"
    assert ok.json()["verified"] is False


def test_identify_audio_multi_candidates_and_dawn_listener_badge(client: TestClient):
    headers = _signup_and_headers(client, "listener@example.com", "Listener")
    mock_audio = {
        "source": "audio",
        "top1": {
            "species_code": "barn_swallow",
            "common_name": "Barn Swallow",
            "scientific_name": "Hirundo rustica",
            "confidence": 0.72,
            "sensitive": False,
            "in_collection": True,
        },
        "top3": [
            {
                "species_code": "barn_swallow",
                "common_name": "Barn Swallow",
                "scientific_name": "Hirundo rustica",
                "confidence": 0.72,
                "sensitive": False,
                "in_collection": True,
            },
            {
                "species_code": "hoopoes",
                "common_name": "Eurasian Hoopoe",
                "scientific_name": "Upupa epops",
                "confidence": 0.41,
                "sensitive": False,
                "in_collection": True,
            },
        ],
        "confidence": 0.72,
        "status": "confident",
        "confidence_tier": "confident",
        "verified": False,
        "sensitive": False,
        "model_name": "birdnet-3.0-onnx",
        "latency_ms": 115.0,
        "message": None,
        "details": {"n_windows_detected": 2, "best_window": [0.0, 3.0]},
    }
    awarded = []
    with patch("app.routers.identify.run_audio_inference", return_value=mock_audio):
        for _ in range(3):
            res = client.post(
                "/api/v1/identify/audio",
                files={"file": ("dawn.wav", b"RIFF0000WAVEfmt ", "audio/wav")},
                headers=headers,
            )
            assert res.status_code == 200
            body = res.json()
            assert len(body["candidates"]) == 2
            assert body["candidates"][0]["time_window_s"] == [0.0, 3.0]
            awarded.extend(b["code"] for b in body["newly_awarded_badges"])
    assert "dawn_listener" in awarded


def test_identify_returns_503_when_ml_unavailable(client: TestClient):
    from app.ml_service import MLUnavailableError

    with patch(
        "app.routers.identify.run_image_inference",
        side_effect=MLUnavailableError("Model not ready"),
    ):
        resp = client.post(
            "/api/v1/identify/image",
            files={"file": ("bird.jpg", b"\xff\xd8\xff\xe0fakejpg", "image/jpeg")},
        )
    assert resp.status_code == 503
    assert "Model not ready" in resp.json()["detail"]


def test_identify_audio_rejects_over_10_seconds(client: TestClient):
    with patch("app.routers.identify._probe_audio_duration_s", return_value=12.4):
        resp = client.post(
            "/api/v1/identify/audio",
            files={"file": ("long.wav", b"RIFF0000WAVEfmt ", "audio/wav")},
        )
    assert resp.status_code == 400
    assert "10 seconds" in resp.json()["detail"]
