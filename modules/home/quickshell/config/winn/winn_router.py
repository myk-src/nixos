"""Instant deterministic command router & slash commands for W.I.N.N."""

from __future__ import annotations

import re
from typing import Any, Callable

from winn_storage import (
    DEFAULT_PERSONA,
    load_config,
    public_config,
    save_config,
    save_key,
)
from winn_tools import execute_tool


def handle_slash(
    text: str,
    emit: Callable[[dict[str, Any]], None],
    on_new_session: Callable[[], None],
    on_list_models: Callable[[], dict[str, Any]],
) -> tuple[bool, str]:
    """Handle /commands locally. Returns (handled, reply_text)."""
    s = text.strip()
    if not s.startswith("/"):
        return False, ""

    parts = s.split(None, 1)
    cmd = parts[0].lower()
    arg = parts[1].strip() if len(parts) > 1 else ""

    if cmd == "/help":
        return True, (
            "W.I.N.N. COMMANDS:\n"
            "• /new — start a fresh session\n"
            "• /gemini (or /cloud) — switch to free Gemini cloud brain\n"
            "• /ollama [url] — switch to homelab Ollama (e.g. /ollama http://192.168.1.50:11434)\n"
            "• /openai [url] — switch to OpenAI-compatible homelab (LM Studio / MLX / llama.cpp)\n"
            "• /offline — deterministic instant commands only\n"
            "• /key <api-key> — save API key for active cloud provider (stored chmod 600)\n"
            "• /model <name> — select model for active provider\n"
            "• /models — test connection & fetch available models\n"
            "• /speak on|off — toggle neural voice output\n"
            "• /persona <text|reset> — customize W.I.N.N.'s voice/style\n"
            "• Instant offline actions: volume 40, next song, workspace 3, open chrome, theme prism, random wallpaper, timer 5m, weather, calc 15% of 240, remember ..."
        )

    if cmd in ("/new", "/clear"):
        on_new_session()
        return True, "Fresh neural session initialized."

    if cmd in ("/gemini", "/cloud"):
        save_config({"provider": "gemini"})
        emit({"type": "config", "config": public_config()})
        has_key = public_config().get("has_gemini_key")
        if not has_key:
            return True, "Switched to Gemini Cloud. Add your free key from aistudio.google.com/apikey using `/key <key>` or the Neural Link tab."
        return True, f"Neural link switched to Gemini Cloud ({load_config()['gemini_model']})."

    if cmd == "/ollama":
        upd: dict[str, Any] = {"provider": "ollama"}
        if arg:
            upd["ollama_url"] = arg.rstrip("/")
        save_config(upd)
        cfg = public_config()
        emit({"type": "config", "config": cfg})
        return True, f"Neural link switched to Homelab Ollama ({cfg['ollama_url']} · {cfg['ollama_model']})."

    if cmd == "/openai":
        upd = {"provider": "openai"}
        if arg:
            upd["openai_url"] = arg.rstrip("/")
        save_config(upd)
        cfg = public_config()
        emit({"type": "config", "config": cfg})
        return True, f"Neural link switched to OpenAI-compatible endpoint ({cfg['openai_url']})."

    if cmd == "/offline":
        save_config({"provider": "offline"})
        emit({"type": "config", "config": public_config()})
        return True, "Switched to Offline Deterministic mode (instant local actions only)."

    if cmd == "/key":
        if not arg:
            return True, "Usage: `/key <your-api-key>` (or paste it securely in the Neural Link tab)."
        cfg = load_config()
        target = "openai" if cfg.get("provider") == "openai" else "gemini"
        save_key(target, arg)
        emit({"type": "config", "config": public_config()})
        return True, f"Saved {target.upper()} API key locally (mode 600)."

    if cmd == "/url":
        if not arg:
            return True, "Usage: `/url http://<mac-mini-ip>:11434`"
        cfg = load_config()
        prov = cfg.get("provider")
        field = "openai_url" if prov == "openai" else "ollama_url"
        save_config({field: arg.rstrip("/")})
        emit({"type": "config", "config": public_config()})
        return True, f"Updated {field} to {arg.rstrip('/')}."

    if cmd == "/model":
        if not arg:
            return True, "Usage: `/model <model-name>`"
        cfg = load_config()
        prov = cfg.get("provider", "gemini")
        field = {"gemini": "gemini_model", "ollama": "ollama_model", "openai": "openai_model"}.get(prov, "gemini_model")
        save_config({field: arg})
        emit({"type": "config", "config": public_config()})
        return True, f"Active {prov.upper()} model set to `{arg}`."

    if cmd == "/models":
        res = on_list_models()
        if res.get("ok"):
            models = res.get("models", [])
            preview = ", ".join(models[:12]) if models else "none returned"
            return True, f"Connected ({res.get('latency_ms', 0)} ms). Available models: {preview}"
        return True, f"Could not fetch models: {res.get('error', 'unknown error')}"

    if cmd == "/speak":
        val = arg.lower()
        if val in ("on", "true", "1"):
            save_config({"speak": True})
            emit({"type": "config", "config": public_config()})
            return True, "Voice output enabled."
        if val in ("off", "false", "0"):
            save_config({"speak": False})
            emit({"type": "config", "config": public_config()})
            return True, "Voice output muted."
        cur = not load_config().get("speak", False)
        save_config({"speak": cur})
        emit({"type": "config", "config": public_config()})
        return True, "Voice output enabled." if cur else "Voice output muted."

    if cmd == "/persona":
        if not arg or arg.lower() == "reset":
            save_config({"persona": DEFAULT_PERSONA})
            emit({"type": "config", "config": public_config()})
            return True, "Persona reset to default W.I.N.N. Warmind profile."
        save_config({"persona": arg})
        emit({"type": "config", "config": public_config()})
        return True, "Updated W.I.N.N. persona."

    return True, f"Unknown command `{cmd}`. Type `/help` to list available commands."


def try_instant_route(text: str) -> tuple[str, dict[str, Any]] | None:
    """Match clear desktop intents deterministically (<50ms, no LLM needed)."""
    raw = text.strip()
    low = re.sub(r"[?!.]+$", "", raw.lower()).strip()
    if not low:
        return None

    # Volume
    m = re.fullmatch(r"(?:set\s+)?(?:vol|volume)\s+(?:to\s+)?(\d{1,3})%?", low)
    if m:
        return "control_audio", {"action": "set", "value": int(m.group(1))}
    if low in ("volume up", "vol up", "turn it up", "louder"):
        return "control_audio", {"action": "up", "value": 8}
    if low in ("volume down", "vol down", "turn it down", "quieter", "softer"):
        return "control_audio", {"action": "down", "value": 8}
    if low in ("mute", "mute audio", "mute sound"):
        return "control_audio", {"action": "mute"}
    if low in ("unmute", "unmute audio", "unmute sound"):
        return "control_audio", {"action": "unmute"}
    if low in ("mute mic", "mic mute", "toggle mic", "unmute mic"):
        return "control_audio", {"action": "mic_mute"}

    # Media
    if low in ("play", "resume", "resume music", "play music"):
        return "control_media", {"action": "play"}
    if low in ("pause", "pause music", "pause media", "stop music"):
        return "control_media", {"action": "pause"}
    if low in ("play pause", "play/pause", "toggle music"):
        return "control_media", {"action": "toggle"}
    if low in ("next", "next song", "next track", "skip", "skip song"):
        return "control_media", {"action": "next"}
    if low in ("prev", "previous", "previous song", "previous track", "last song"):
        return "control_media", {"action": "previous"}
    if low in ("what is playing", "what's playing", "whats playing", "now playing", "current song"):
        return "control_media", {"action": "status"}

    # Brightness
    m = re.fullmatch(r"(?:set\s+)?brightness\s+(?:to\s+)?(\d{1,3})%?", low)
    if m:
        return "control_brightness", {"action": "set", "value": int(m.group(1))}
    if low in ("brightness up", "brighter"):
        return "control_brightness", {"action": "up", "value": 10}
    if low in ("brightness down", "dim", "dimmer", "dim screen"):
        return "control_brightness", {"action": "down", "value": 10}

    # Hyprland workspaces & windows
    m = re.fullmatch(r"(?:go to\s+|switch to\s+)?(?:ws|workspace)\s+(\d{1,2})", low)
    if m:
        return "hyprland_window", {"action": "workspace", "workspace": int(m.group(1))}
    m = re.fullmatch(r"move\s+(?:this|window|it)?\s*to\s+(?:ws|workspace)\s+(\d{1,2})", low)
    if m:
        return "hyprland_window", {"action": "move_to_workspace", "workspace": int(m.group(1))}
    if low in ("close it", "close that"):
        return "hyprland_window", {"action": "close_owned"}
    if low in ("list windows", "open windows", "windows"):
        return "hyprland_window", {"action": "list"}

    # Quick launch
    m = re.fullmatch(r"(?:open|launch|start)\s+([a-zA-Z0-9 ._-]{2,32})", low)
    if m:
        target = m.group(1).strip()
        if target in ("wallpapers", "wallpaper picker"):
            return "control_optic", {"action": "open_wallpapers"}
        if target in ("director", "optic director"):
            return "control_optic", {"action": "toggle_director"}
        # Avoid intercepting web URLs or multi-word sentences like "open youtube and play lofi"
        if " and " not in target and "." not in target and not target.startswith("http"):
            return "launch_app", {"app": target}

    # OPTIC shell controls
    m = re.fullmatch(r"(?:theme|accent|palette)\s+(prism|trans|cyan|amber|tungsten|dusk|bi|phosphor|emerald|mint|signal|crimson|next|cycle)", low)
    if m:
        return "control_optic", {"action": "set_accent", "value": m.group(1)}
    if low in ("random wallpaper", "next wallpaper", "change wallpaper", "shuffle wallpaper"):
        return "control_optic", {"action": "random_wallpaper"}
    if low in ("wallpapers", "wallpaper picker", "pick wallpaper"):
        return "control_optic", {"action": "open_wallpapers"}
    if low in ("toggle dnd", "do not disturb", "dnd"):
        return "control_optic", {"action": "toggle_dnd"}
    if low in ("toggle bar", "hide bar", "show bar"):
        return "control_optic", {"action": "toggle_bar"}
    if low in ("toggle rulers", "edge rulers"):
        return "control_optic", {"action": "toggle_rulers"}
    if low in ("screenshot", "take screenshot", "take a screenshot"):
        return "control_optic", {"action": "screenshot", "value": "copy"}
    if low in ("lock", "lock screen", "lock pc"):
        return "control_optic", {"action": "lock"}

    # Timers & reminders
    m = re.fullmatch(
        r"(?:set\s+a\s+|set\s+)?(?:timer|remind me)\s+(?:for\s+|in\s+)?(\d+(?:\.\d+)?)\s*(s|sec|secs|second|seconds|m|min|mins|minute|minutes|h|hr|hrs|hour|hours)(?:\s+(?:(?:to|for)\s+)?(.+))?",
        low,
    )
    if m:
        qty = float(m.group(1))
        unit = m.group(2)
        label = (m.group(3) or "Timer complete").strip()
        if unit.startswith("h"):
            return "set_timer", {"minutes": qty * 60, "label": label}
        if unit.startswith("m"):
            return "set_timer", {"minutes": qty, "label": label}
        return "set_timer", {"seconds": qty, "label": label}

    # Calculator
    m = re.fullmatch(r"(?:calc|calculate|convert)\s+(.+)", raw, flags=re.I)
    if m:
        return "calculate", {"expression": m.group(1).strip()}
    if re.fullmatch(r"[\d\s().+\-*/^%]+", raw) and any(op in raw for op in "+-*/^%"):
        return "calculate", {"expression": raw}

    # Weather
    m = re.fullmatch(r"(?:what'?s the\s+)?weather(?:\s+(?:in|for)\s+(.+))?", low)
    if m:
        return "get_weather", {"location": (m.group(1) or "").strip()}

    # System status
    if low in ("status", "system status", "telemetry", "sysinfo", "cpu", "ram", "uptime"):
        return "system_info", {}

    # Memory
    m = re.fullmatch(r"remember\s+(?:that\s+)?(.+)", raw, flags=re.I)
    if m:
        return "memory_store", {"action": "add", "text": m.group(1).strip()}
    m = re.fullmatch(r"forget\s+(?:that\s+|about\s+)?(.+)", raw, flags=re.I)
    if m:
        return "memory_store", {"action": "remove", "text": m.group(1).strip()}
    if low in ("what do you remember", "show memory", "memory", "memories"):
        return "memory_store", {"action": "list"}

    return None


def run_instant(
    text: str,
    emit: Callable[[dict[str, Any]], None],
) -> tuple[bool, str, list[dict[str, Any]]]:
    hit = try_instant_route(text)
    if not hit:
        return False, "", []
    tool_name, tool_args = hit
    emit({"type": "state", "state": "executing", "detail": tool_name})
    emit({"type": "tool_start", "name": tool_name, "args": tool_args})
    result = execute_tool(tool_name, tool_args)
    emit({"type": "tool_done", "name": tool_name, "ok": result.get("ok", False), "summary": result.get("summary", "")})
    return True, str(result.get("summary", "")), [{"name": tool_name, "ok": result.get("ok", False), "summary": result.get("summary", "")}]
