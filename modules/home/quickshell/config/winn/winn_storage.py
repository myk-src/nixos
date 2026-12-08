"""Persistent local storage for W.I.N.N. (Warmind Interface & Neural Node)."""

from __future__ import annotations

import json
import os
import time
import uuid
from pathlib import Path
from typing import Any

DATA_DIR = Path(os.environ.get("WINN_DATA_DIR", os.path.expanduser("~/.local/share/optic/winn")))
CONFIG_PATH = DATA_DIR / "config.json"
KEYS_PATH = DATA_DIR / "keys.json"
MEMORY_PATH = DATA_DIR / "memory.json"
OWNED_PATH = DATA_DIR / "owned_windows.json"
SESSIONS_DIR = DATA_DIR / "sessions"

DEFAULT_PERSONA = (
    "You are W.I.N.N. (Warmind Interface & Neural Node), a sharp, calm, helpful "
    "JARVIS-inspired desktop assistant running natively on the user's NixOS + Hyprland "
    "OPTIC workstation. Keep replies concise, direct, and grounded in tool output. "
    "Never claim you performed an action unless a tool actually succeeded."
)

DEFAULT_CONFIG: dict[str, Any] = {
    "provider": "gemini",           # "gemini" | "ollama" | "openai" | "offline"
    "gemini_model": "gemini-flash-lite-latest",
    "ollama_url": "http://localhost:11434",
    "ollama_model": "llama3.2",
    "openai_url": "http://localhost:1234/v1",
    "openai_model": "",
    "stt_url": "",                  # optional OpenAI-compatible /v1/audio/transcriptions URL
    "speak": False,
    "voice": "Charon",
    "persona": DEFAULT_PERSONA,
}

LEGACY_VOICE_MAP = {
    "en-GB-RyanNeural": "Charon",
    "en-GB-SoniaNeural": "Kore",
    "en-US-AndrewNeural": "Orus",
    "en-US-AvaNeural": "Aoede",
}

DEPRECATED_GEMINI_MODELS = {
    "gemini-2.5-flash-lite",
    "gemini-2.0-flash",
}


def ensure_dirs() -> None:
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    SESSIONS_DIR.mkdir(parents=True, exist_ok=True)


def _read_json(path: Path, default: Any) -> Any:
    try:
        if path.exists():
            return json.loads(path.read_text(encoding="utf-8"))
    except Exception:
        pass
    return default


def _write_json(path: Path, data: Any, mode: int | None = None) -> None:
    ensure_dirs()
    tmp = path.with_suffix(path.suffix + ".tmp")
    tmp.write_text(json.dumps(data, indent=2, ensure_ascii=False), encoding="utf-8")
    if mode is not None:
        os.chmod(tmp, mode)
    os.replace(tmp, path)
    if mode is not None:
        os.chmod(path, mode)


def load_config() -> dict[str, Any]:
    cfg = dict(DEFAULT_CONFIG)
    saved = _read_json(CONFIG_PATH, {})
    if isinstance(saved, dict):
        cfg.update(saved)
    changed = False
    v = cfg.get("voice")
    if v in LEGACY_VOICE_MAP:
        cfg["voice"] = LEGACY_VOICE_MAP[v]
        changed = True
    gm = cfg.get("gemini_model")
    if gm in DEPRECATED_GEMINI_MODELS:
        cfg["gemini_model"] = "gemini-flash-lite-latest"
        changed = True
    if changed:
        _write_json(CONFIG_PATH, cfg)
    return cfg


def save_config(updates: dict[str, Any]) -> dict[str, Any]:
    cfg = load_config()
    for k, v in updates.items():
        if k in DEFAULT_CONFIG:
            cfg[k] = v
    _write_json(CONFIG_PATH, cfg)
    return cfg


def load_keys() -> dict[str, str]:
    raw = _read_json(KEYS_PATH, {})
    return raw if isinstance(raw, dict) else {}


def save_key(provider: str, key: str) -> None:
    keys = load_keys()
    cleaned = key.strip()
    if cleaned:
        keys[provider] = cleaned
    else:
        keys.pop(provider, None)
    _write_json(KEYS_PATH, keys, mode=0o600)


def public_config() -> dict[str, Any]:
    """Config safe to emit to QML (never exposes raw API keys)."""
    cfg = load_config()
    keys = load_keys()
    cfg["has_gemini_key"] = bool(keys.get("gemini") or os.environ.get("GEMINI_API_KEY"))
    cfg["has_openai_key"] = bool(keys.get("openai") or os.environ.get("OPENAI_API_KEY"))
    return cfg


def get_api_key(provider: str) -> str:
    keys = load_keys()
    if provider == "gemini":
        return keys.get("gemini") or os.environ.get("GEMINI_API_KEY", "")
    if provider == "openai":
        return keys.get("openai") or os.environ.get("OPENAI_API_KEY", "")
    return keys.get(provider, "")


# --- Persistent Memory ---

def load_memory() -> list[dict[str, Any]]:
    items = _read_json(MEMORY_PATH, [])
    return items if isinstance(items, list) else []


def add_memory(text: str) -> dict[str, Any]:
    fact = text.strip()
    items = load_memory()
    for item in items:
        if item.get("text", "").lower() == fact.lower():
            return item
    entry = {
        "id": uuid.uuid4().hex[:8],
        "text": fact,
        "created_at": int(time.time()),
    }
    items.append(entry)
    _write_json(MEMORY_PATH, items)
    return entry


def remove_memory(query: str) -> int:
    q = query.strip().lower()
    items = load_memory()
    kept = [
        item for item in items
        if item.get("id", "").lower() != q and q not in item.get("text", "").lower()
    ]
    removed = len(items) - len(kept)
    if removed:
        _write_json(MEMORY_PATH, kept)
    return removed


# --- Owned Hyprland Windows (safety fence for close operations) ---

def load_owned_windows() -> list[dict[str, str]]:
    rows = _read_json(OWNED_PATH, [])
    return rows if isinstance(rows, list) else []


def save_owned_windows(rows: list[dict[str, str]]) -> None:
    _write_json(OWNED_PATH, rows[-40:])


# --- Chat Sessions ---

def _session_path(session_id: str) -> Path:
    safe = "".join(c for c in session_id if c.isalnum() or c in ("-", "_"))[:48]
    return SESSIONS_DIR / f"{safe}.json"


def create_session() -> dict[str, Any]:
    ensure_dirs()
    sid = f"s_{int(time.time())}_{uuid.uuid4().hex[:6]}"
    session = {
        "id": sid,
        "title": "NEW SESSION",
        "created_at": int(time.time()),
        "updated_at": int(time.time()),
        "messages": [],
    }
    _write_json(_session_path(sid), session)
    return session


def load_session(session_id: str) -> dict[str, Any] | None:
    path = _session_path(session_id)
    data = _read_json(path, None)
    return data if isinstance(data, dict) else None


def save_session(session: dict[str, Any]) -> None:
    session["updated_at"] = int(time.time())
    if session.get("title") in ("", "NEW SESSION"):
        for msg in session.get("messages", []):
            if msg.get("role") == "user" and msg.get("text"):
                snippet = " ".join(msg["text"].strip().split())
                session["title"] = (snippet[:40] + "…") if len(snippet) > 40 else snippet
                break
    _write_json(_session_path(session["id"]), session)


def delete_session(session_id: str) -> bool:
    path = _session_path(session_id)
    try:
        if path.exists():
            path.unlink()
            return True
    except Exception:
        pass
    return False


def list_sessions(limit: int = 30) -> list[dict[str, Any]]:
    ensure_dirs()
    rows: list[dict[str, Any]] = []
    for p in SESSIONS_DIR.glob("*.json"):
        data = _read_json(p, None)
        if not isinstance(data, dict) or not data.get("id"):
            continue
        msgs = data.get("messages", [])
        rows.append({
            "id": data["id"],
            "title": data.get("title") or "SESSION",
            "updated_at": data.get("updated_at", 0),
            "count": len(msgs),
        })
    rows.sort(key=lambda r: r.get("updated_at", 0), reverse=True)
    return rows[:limit]
