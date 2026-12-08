"""Safe, curated OPTIC + Hyprland + desktop tool suite for W.I.N.N."""

from __future__ import annotations

import ast
import html
import json
import math
import operator
import os
import re
import shutil
import subprocess
import threading
import time
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any, Callable

from winn_storage import (
    add_memory,
    load_memory,
    load_owned_windows,
    remove_memory,
    save_owned_windows,
)

HOME = Path.home().resolve()

# Friendly application aliases for quick launch
APP_ALIASES: dict[str, list[str]] = {
    "terminal": ["ghostty"],
    "ghostty": ["ghostty"],
    "kitty": ["kitty"],
    "browser": ["google-chrome"],
    "chrome": ["google-chrome"],
    "google chrome": ["google-chrome"],
    "files": ["nemo"],
    "file manager": ["nemo"],
    "nemo": ["nemo"],
    "discord": ["vesktop", "--enable-features=UseOzonePlatform", "--ozone-platform=wayland"],
    "vesktop": ["vesktop", "--enable-features=UseOzonePlatform", "--ozone-platform=wayland"],
    "code": ["codium"],
    "vscode": ["codium"],
    "vscodium": ["codium"],
    "codium": ["codium"],
    "spotify": ["spotify"],
    "music": ["spotify"],
    "obsidian": ["obsidian"],
    "notes": ["obsidian"],
    "system monitor": ["missioncenter"],
    "monitor": ["missioncenter"],
    "btop": ["ghostty", "-e", "btop"],
    "waypaper": ["waypaper"],
    "pavucontrol": ["pavucontrol"],
    "volume": ["pavucontrol"],
}

PROTECTED_CLASSES = ("quickshell", "optic-", "w.i.n.n.")


def _run(argv: list[str], timeout: float = 8.0) -> tuple[int, str]:
    try:
        proc = subprocess.run(
            argv,
            capture_output=True,
            text=True,
            timeout=timeout,
        )
        out = (proc.stdout or proc.stderr or "").strip()
        return proc.returncode, out
    except FileNotFoundError:
        return 127, f"command not found: {argv[0]}"
    except subprocess.TimeoutExpired:
        return 124, f"timed out: {' '.join(argv)}"
    except Exception as exc:
        return 1, str(exc)


def _hypr(*args: str) -> tuple[int, str]:
    return _run(["hyprctl", *args])


def _qs_optic(*args: str) -> tuple[int, str]:
    return _run(["qs", "ipc", "call", "optic", *args], timeout=3.0)


def _clients() -> list[dict[str, Any]]:
    rc, out = _hypr("clients", "-j")
    if rc != 0 or not out:
        return []
    try:
        data = json.loads(out)
        return data if isinstance(data, list) else []
    except Exception:
        return []


def _is_protected(win: dict[str, Any]) -> bool:
    meta = f"{win.get('class', '')}|{win.get('initialClass', '')}|{win.get('title', '')}".lower()
    return any(tok in meta for tok in PROTECTED_CLASSES)


def _claim_new_window(before_addrs: set[str]) -> None:
    """Background watcher: record windows spawned by W.I.N.N. for safe 'close it'."""
    def worker() -> None:
        for _ in range(12):
            time.sleep(0.25)
            cur = _clients()
            fresh = [
                c for c in cur
                if c.get("address") and c["address"] not in before_addrs and not _is_protected(c)
            ]
            if fresh:
                owned = load_owned_windows()
                existing = {r.get("address") for r in owned}
                for c in fresh:
                    addr = c["address"]
                    if addr not in existing:
                        owned.append({
                            "address": addr,
                            "class": str(c.get("class", "")),
                            "title": str(c.get("title", "")),
                        })
                save_owned_windows(owned)
                return

    threading.Thread(target=worker, daemon=True).start()


def _safe_home_path(raw: str) -> Path | None:
    if not raw:
        return HOME
    expanded = Path(os.path.expanduser(raw))
    if not expanded.is_absolute():
        expanded = HOME / expanded
    try:
        resolved = expanded.resolve()
        resolved.relative_to(HOME)
        return resolved
    except Exception:
        return None


# --- Safe AST math evaluator ---

_OPS = {
    ast.Add: operator.add,
    ast.Sub: operator.sub,
    ast.Mult: operator.mul,
    ast.Div: operator.truediv,
    ast.FloorDiv: operator.floordiv,
    ast.Mod: operator.mod,
    ast.Pow: operator.pow,
    ast.USub: operator.neg,
    ast.UAdd: operator.pos,
}

_MATH_FUNCS = {
    "sqrt": math.sqrt,
    "sin": math.sin,
    "cos": math.cos,
    "tan": math.tan,
    "log": math.log10,
    "ln": math.log,
    "abs": abs,
    "round": round,
    "pi": math.pi,
    "e": math.e,
}


def _eval_math(expr: str) -> str | None:
    cleaned = expr.strip().replace("^", "**")
    cleaned = re.sub(r"(\d+(?:\.\d+)?)\s*%\s*of\s*(\d+(?:\.\d+)?)", r"(\1/100)*\2", cleaned, flags=re.I)

    def _node(n: ast.AST) -> float:
        if isinstance(n, ast.Expression):
            return _node(n.body)
        if isinstance(n, ast.Constant) and isinstance(n.value, (int, float)):
            return float(n.value)
        if isinstance(n, ast.UnaryOp) and type(n.op) in _OPS:
            return _OPS[type(n.op)](_node(n.operand))
        if isinstance(n, ast.BinOp) and type(n.op) in _OPS:
            left, right = _node(n.left), _node(n.right)
            if isinstance(n.op, ast.Pow) and abs(right) > 200:
                raise ValueError("exponent too large")
            return _OPS[type(n.op)](left, right)
        if isinstance(n, ast.Name) and n.id in _MATH_FUNCS and isinstance(_MATH_FUNCS[n.id], float):
            return _MATH_FUNCS[n.id]
        if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id in _MATH_FUNCS:
            fn = _MATH_FUNCS[n.func.id]
            if callable(fn):
                return float(fn(*[_node(a) for a in n.args]))
        raise ValueError("unsupported expression")

    try:
        tree = ast.parse(cleaned, mode="eval")
        val = _node(tree)
        if abs(val - round(val)) < 1e-9:
            return str(int(round(val)))
        return f"{val:.6g}"
    except Exception:
        return None


# --- Active Timers Registry ---

_TIMERS: list[dict[str, Any]] = []
_TIMERS_LOCK = threading.Lock()
_TIMER_CALLBACK: Callable[[dict[str, Any]], None] | None = None


def set_timer_callback(cb: Callable[[dict[str, Any]], None]) -> None:
    global _TIMER_CALLBACK
    _TIMER_CALLBACK = cb


def list_active_timers() -> list[dict[str, Any]]:
    now = time.time()
    with _TIMERS_LOCK:
        alive = [t for t in _TIMERS if t["ends_at"] > now]
        _TIMERS[:] = alive
        return [
            {
                "id": t["id"],
                "label": t["label"],
                "remaining_s": max(0, int(round(t["ends_at"] - now))),
            }
            for t in alive
        ]


# --- Tool Implementations ---

def tool_control_audio(args: dict[str, Any]) -> dict[str, Any]:
    action = str(args.get("action", "status")).lower()
    value = args.get("value")

    if action == "set" and value is not None:
        pct = max(0, min(150, int(float(value))))
        if shutil.which("wpctl"):
            _run(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", f"{pct}%"])
        else:
            _run(["pamixer", "--set-volume", str(pct)])
        return {"ok": True, "summary": f"Volume set to {pct}%"}

    if action in ("up", "down"):
        step = abs(int(float(value))) if value is not None else 5
        delta = step if action == "up" else -step
        rc, _ = _qs_optic("osdVolume", str(delta))
        if rc != 0:
            flag = "-i" if delta > 0 else "-d"
            _run(["pamixer", flag, str(step)])
        return {"ok": True, "summary": f"Volume {'+' if delta > 0 else ''}{delta}%"}

    if action in ("mute", "unmute", "toggle_mute"):
        if action == "toggle_mute":
            rc, _ = _qs_optic("osdMute")
            if rc != 0:
                _run(["pamixer", "-t"])
            return {"ok": True, "summary": "Toggled output mute"}
        flag = "-m" if action == "mute" else "-u"
        _run(["pamixer", flag])
        return {"ok": True, "summary": "Muted audio" if action == "mute" else "Unmuted audio"}

    if action == "mic_mute":
        rc, _ = _qs_optic("osdMicMute")
        if rc != 0 and shutil.which("wpctl"):
            _run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"])
        return {"ok": True, "summary": "Toggled microphone mute"}

    rc, vol = _run(["pamixer", "--get-volume-human"])
    return {"ok": rc == 0, "summary": f"Volume: {vol}" if rc == 0 else vol}


def tool_control_media(args: dict[str, Any]) -> dict[str, Any]:
    action = str(args.get("action", "status")).lower()
    mapping = {
        "play": "play",
        "pause": "pause",
        "toggle": "play-pause",
        "play-pause": "play-pause",
        "next": "next",
        "previous": "previous",
        "prev": "previous",
        "stop": "stop",
    }
    if action in mapping:
        rc, out = _run(["playerctl", mapping[action]])
        if rc != 0:
            return {"ok": False, "summary": out or "No active media player"}
        time.sleep(0.12)
        _, meta = _run(["playerctl", "metadata", "--format", "{{status}}: {{title}} — {{artist}}"])
        return {"ok": True, "summary": meta or f"Media: {mapping[action]}"}

    rc, meta = _run(["playerctl", "metadata", "--format", "{{status}} | {{title}} — {{artist}} ({{playerName}})"])
    if rc != 0 or not meta:
        return {"ok": True, "summary": "No media currently playing"}
    return {"ok": True, "summary": meta}


def tool_control_brightness(args: dict[str, Any]) -> dict[str, Any]:
    action = str(args.get("action", "status")).lower()
    value = args.get("value")
    if action == "set" and value is not None:
        pct = max(5, min(100, int(float(value))))
        rc, _ = _qs_optic("osdBrightnessSet", str(pct))
        if rc != 0:
            _run(["brightnessctl", "set", f"{pct}%"])
        return {"ok": True, "summary": f"Brightness set to {pct}%"}
    if action in ("up", "down"):
        step = abs(int(float(value))) if value is not None else 10
        delta = step if action == "up" else -step
        rc, _ = _qs_optic("osdBrightness", str(delta))
        if rc != 0:
            _run(["brightnessctl", "set", f"{step}%{'+' if delta > 0 else '-'}"])
        return {"ok": True, "summary": f"Brightness {'+' if delta > 0 else ''}{delta}%"}
    rc, out = _run(["brightnessctl", "-m"])
    return {"ok": rc == 0, "summary": out or "Brightness unavailable"}


def tool_hyprland_window(args: dict[str, Any]) -> dict[str, Any]:
    action = str(args.get("action", "list")).lower()
    target = str(args.get("target", "")).strip()
    ws = args.get("workspace")

    if action == "list":
        clients = [c for c in _clients() if not _is_protected(c)]
        lines = [
            f"[WS {c.get('workspace', {}).get('id', '?')}] {c.get('class', '?')} — {c.get('title', '')[:60]} ({c.get('address', '')})"
            for c in clients[:20]
        ]
        return {"ok": True, "summary": "\n".join(lines) if lines else "No open windows."}

    if action == "workspace" and ws is not None:
        ws_id = int(ws)
        rc, out = _hypr("dispatch", "workspace", str(ws_id))
        return {"ok": rc == 0, "summary": f"Switched to workspace {ws_id}" if rc == 0 else out}

    if action == "move_to_workspace" and ws is not None:
        ws_id = int(ws)
        if target:
            matches = [c for c in _clients() if not _is_protected(c) and target.lower() in f"{c.get('class', '')} {c.get('title', '')}".lower()]
            if not matches:
                return {"ok": False, "summary": f"No window matching '{target}'"}
            addr = matches[0]["address"]
            rc, out = _hypr("dispatch", "movetoworkspacesilent", f"{ws_id},address:{addr}")
            return {"ok": rc == 0, "summary": f"Moved {matches[0].get('class')} to workspace {ws_id}" if rc == 0 else out}
        rc, out = _hypr("dispatch", "movetoworkspacesilent", str(ws_id))
        return {"ok": rc == 0, "summary": f"Moved active window to workspace {ws_id}" if rc == 0 else out}

    if action == "focus" and target:
        matches = [c for c in _clients() if not _is_protected(c) and target.lower() in f"{c.get('class', '')} {c.get('title', '')}".lower()]
        if not matches:
            return {"ok": False, "summary": f"No window matching '{target}'"}
        addr = matches[0]["address"]
        rc, out = _hypr("dispatch", "focuswindow", f"address:{addr}")
        return {"ok": rc == 0, "summary": f"Focused {matches[0].get('class')} — {matches[0].get('title', '')[:45]}" if rc == 0 else out}

    if action == "close_owned":
        owned = load_owned_windows()
        live = {c["address"]: c for c in _clients() if c.get("address") and not _is_protected(c)}
        # Filter to still-alive windows opened by W.I.N.N.
        alive_owned = [r for r in owned if r.get("address") in live]
        if target:
            cand = [r for r in alive_owned if target.lower() in f"{r.get('class', '')} {r.get('title', '')}".lower()]
        else:
            cand = alive_owned[-1:] if alive_owned else []
        if not cand:
            return {"ok": False, "summary": "No W.I.N.N.-launched window found to close (I never close windows I didn't open unless you specify)."}
        win = cand[-1]
        rc, out = _hypr("dispatch", "closewindow", f"address:{win['address']}")
        remaining = [r for r in alive_owned if r["address"] != win["address"]]
        save_owned_windows(remaining)
        return {"ok": rc == 0, "summary": f"Closed {win.get('class') or win['address']}" if rc == 0 else out}

    if action == "fullscreen":
        rc, out = _hypr("dispatch", "fullscreen", "1")
        return {"ok": rc == 0, "summary": "Toggled fullscreen" if rc == 0 else out}

    if action == "float":
        rc, out = _hypr("dispatch", "togglefloating")
        return {"ok": rc == 0, "summary": "Toggled floating mode" if rc == 0 else out}

    return {"ok": False, "summary": f"Unknown hyprland_window action: {action}"}


def tool_launch_app(args: dict[str, Any]) -> dict[str, Any]:
    app_name = str(args.get("app", "")).strip()
    if not app_name:
        return {"ok": False, "summary": "No app specified"}

    before = {c.get("address", "") for c in _clients()}
    low = app_name.lower()

    if low in APP_ALIASES:
        cmd_str = " ".join(APP_ALIASES[low])
        rc, out = _hypr("dispatch", "exec", cmd_str)
        if rc == 0:
            _claim_new_window(before)
            return {"ok": True, "summary": f"Launched {app_name}"}
        return {"ok": False, "summary": out}

    # Look up desktop entry via optic-scan-apps
    rc, raw = _run(["optic-scan-apps"], timeout=5.0)
    if rc == 0 and raw:
        try:
            apps = json.loads(raw)
            exact = [a for a in apps if a.get("name", "").lower() == low or a.get("desktopId", "").lower() == low]
            partial = [
                a for a in apps
                if low in a.get("name", "").lower()
                or low in a.get("keywords", "").lower()
                or low in a.get("desktopId", "").lower()
            ]
            hit = (exact or partial or [None])[0]
            if hit and hit.get("execCmd"):
                exec_cmd = hit["execCmd"]
                if hit.get("terminal"):
                    exec_cmd = f"ghostty -e {exec_cmd}"
                rc2, out2 = _hypr("dispatch", "exec", exec_cmd)
                if rc2 == 0:
                    _claim_new_window(before)
                    return {"ok": True, "summary": f"Launched {hit['name']}"}
                return {"ok": False, "summary": out2}
        except Exception:
            pass

    # Final fallback: check if single binary exists on PATH
    if re.fullmatch(r"[a-zA-Z0-9._-]+", app_name) and shutil.which(app_name):
        rc3, out3 = _hypr("dispatch", "exec", app_name)
        if rc3 == 0:
            _claim_new_window(before)
            return {"ok": True, "summary": f"Launched {app_name}"}
        return {"ok": False, "summary": out3}

    return {"ok": False, "summary": f"Could not find installed application '{app_name}'"}


def tool_control_optic(args: dict[str, Any]) -> dict[str, Any]:
    action = str(args.get("action", "")).lower()
    value = str(args.get("value", "")).strip().lower()

    palette_map = {
        "prism": "trans",
        "trans": "trans",
        "cyan": "cyan",
        "amber": "amber",
        "tungsten": "amber",
        "dusk": "bi",
        "bi": "bi",
        "phosphor": "emerald",
        "emerald": "emerald",
        "mint": "emerald",
        "signal": "crimson",
        "crimson": "crimson",
        "red": "crimson",
    }

    if action == "set_accent":
        if value in ("next", "cycle", "toggle", ""):
            _qs_optic("toggleAccent")
            return {"ok": True, "summary": "Cycled OPTIC accent palette"}
        mapped = palette_map.get(value)
        if not mapped:
            return {"ok": False, "summary": f"Unknown accent '{value}'. Try: prism, cyan, tungsten, dusk, phosphor, signal."}
        _qs_optic("setAccent", mapped)
        return {"ok": True, "summary": f"OPTIC palette switched to {value.upper()}"}

    if action == "random_wallpaper":
        rc, out = _run(["random-wallpaper"], timeout=8.0)
        return {"ok": rc == 0, "summary": "Applied random OPTIC wallpaper" if rc == 0 else out}

    if action == "open_wallpapers":
        _qs_optic("toggleWallpapers")
        return {"ok": True, "summary": "Opened OPTIC Wallpaper Picker"}

    if action == "set_wallpaper" and value:
        wp_dir = HOME / "Pictures" / "wallpapers" / "optic"
        if wp_dir.is_dir():
            files = sorted(wp_dir.iterdir())
            matches = [f for f in files if value in f.name.lower()]
            if matches:
                chosen = matches[0]
                rc, out = _run(["swww", "img", str(chosen), "--transition-type", "grow", "--transition-fps", "60"], timeout=6.0)
                if rc == 0:
                    link = HOME / "Pictures" / "wallpapers" / "wallpaper"
                    try:
                        if link.is_symlink() or link.exists():
                            link.unlink()
                        link.symlink_to(chosen)
                    except Exception:
                        pass
                    return {"ok": True, "summary": f"Wallpaper set to {chosen.name}"}
                return {"ok": False, "summary": out}
        return {"ok": False, "summary": f"No wallpaper matching '{value}'"}

    if action == "toggle_director":
        _qs_optic("toggleDirector")
        return {"ok": True, "summary": "Toggled OPTIC Director"}

    if action == "toggle_bar":
        _qs_optic("toggleBar")
        return {"ok": True, "summary": "Toggled OPTIC HUD bar"}

    if action == "toggle_rulers":
        _qs_optic("toggleRulers")
        return {"ok": True, "summary": "Toggled edge rulers"}

    if action == "toggle_dnd":
        _qs_optic("toggleDnd")
        return {"ok": True, "summary": "Toggled Do Not Disturb"}

    if action == "power_profile":
        _qs_optic("cyclePowerProfile")
        return {"ok": True, "summary": "Cycled power profile"}

    if action == "screenshot":
        mode = "--save" if value == "save" else "--copy"
        subprocess.Popen(["screenshot", mode], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return {"ok": True, "summary": f"Triggered screenshot ({mode})"}

    if action == "lock":
        subprocess.Popen(["hyprlock"], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return {"ok": True, "summary": "Locking workstation"}

    return {"ok": False, "summary": f"Unknown OPTIC action: {action}"}


def tool_system_info(_: dict[str, Any]) -> dict[str, Any]:
    info: dict[str, str] = {}
    try:
        load1, load5, load15 = os.getloadavg()
        info["load"] = f"{load1:.2f}, {load5:.2f}, {load15:.2f}"
    except Exception:
        pass
    try:
        with open("/proc/meminfo", encoding="utf-8") as f:
            mem = {}
            for line in f:
                parts = line.split()
                if len(parts) >= 2:
                    mem[parts[0].rstrip(":")] = int(parts[1])
            tot = mem.get("MemTotal", 0) / 1048576
            avail = mem.get("MemAvailable", 0) / 1048576
            used = max(0.0, tot - avail)
            info["ram"] = f"{used:.1f} / {tot:.1f} GiB ({(used / tot * 100) if tot else 0:.0f}%)"
    except Exception:
        pass
    try:
        with open("/proc/uptime", encoding="utf-8") as f:
            up_s = int(float(f.read().split()[0]))
            h, rem = divmod(up_s, 3600)
            m = rem // 60
            info["uptime"] = f"{h}h {m:02d}m"
    except Exception:
        pass
    try:
        du = shutil.disk_usage(HOME)
        info["disk"] = f"{du.used / (1024**3):.0f} / {du.total / (1024**3):.0f} GiB ({du.used / du.total * 100:.0f}%)"
    except Exception:
        pass
    rc, active = _hypr("activewindow", "-j")
    if rc == 0 and active:
        try:
            aw = json.loads(active)
            info["active_window"] = f"{aw.get('class', '')} — {aw.get('title', '')[:50]}"
        except Exception:
            pass
    summary = " | ".join(f"{k.upper()}: {v}" for k, v in info.items())
    return {"ok": True, "summary": summary or "System telemetry unavailable", "data": info}


def tool_set_timer(args: dict[str, Any]) -> dict[str, Any]:
    seconds = int(float(args.get("seconds", 0)))
    minutes = float(args.get("minutes", 0))
    total_s = max(1, seconds + int(round(minutes * 60)))
    label = str(args.get("label") or "W.I.N.N. Timer").strip()[:80]

    tid = f"t_{int(time.time() * 1000) % 100000}"
    ends_at = time.time() + total_s
    entry = {"id": tid, "label": label, "ends_at": ends_at, "seconds": total_s}
    with _TIMERS_LOCK:
        _TIMERS.append(entry)

    def _fire() -> None:
        _run(["notify-send", "-u", "normal", "W.I.N.N. // TIMER COMPLETE", label])
        if _TIMER_CALLBACK:
            _TIMER_CALLBACK(entry)

    timer = threading.Timer(total_s, _fire)
    timer.daemon = True
    timer.start()

    if total_s >= 60:
        m, s = divmod(total_s, 60)
        dur = f"{m}m {s}s" if s else f"{m}m"
    else:
        dur = f"{total_s}s"
    return {"ok": True, "summary": f"Timer set for {dur}: {label}", "timers": list_active_timers()}


def tool_calculate(args: dict[str, Any]) -> dict[str, Any]:
    expr = str(args.get("expression", "")).strip()
    if not expr:
        return {"ok": False, "summary": "No expression provided"}
    if shutil.which("qalc"):
        rc, out = _run(["qalc", "-t", expr], timeout=4.0)
        if rc == 0 and out:
            first_line = out.splitlines()[-1].strip()
            return {"ok": True, "summary": f"{expr} = {first_line}"}
    val = _eval_math(expr)
    if val is not None:
        return {"ok": True, "summary": f"{expr} = {val}"}
    return {"ok": False, "summary": f"Could not evaluate '{expr}'"}


def tool_get_weather(args: dict[str, Any]) -> dict[str, Any]:
    location = str(args.get("location", "")).strip()
    enc = urllib.parse.quote(location) if location else ""
    url = f"https://wttr.in/{enc}?format=j1"
    req = urllib.request.Request(url, headers={"User-Agent": "curl/8.0"})
    try:
        with urllib.request.urlopen(req, timeout=8) as resp:
            data = json.loads(resp.read().decode("utf-8", errors="ignore"))
        cur = (data.get("current_condition") or [{}])[0]
        area = (data.get("nearest_area") or [{}])[0]
        city = ((area.get("areaName") or [{}])[0]).get("value") or location or "Local"
        desc = ((cur.get("weatherDesc") or [{}])[0]).get("value", "")
        temp_f = cur.get("temp_F", "?")
        temp_c = cur.get("temp_C", "?")
        feels_f = cur.get("FeelsLikeF", "?")
        hum = cur.get("humidity", "?")
        wind = cur.get("windspeedMiles", "?")
        return {
            "ok": True,
            "summary": f"{city}: {desc}, {temp_f}°F ({temp_c}°C), feels like {feels_f}°F, humidity {hum}%, wind {wind} mph",
        }
    except Exception as exc:
        return {"ok": False, "summary": f"Weather lookup failed: {exc}"}


def tool_web_search(args: dict[str, Any]) -> dict[str, Any]:
    query = str(args.get("query", "")).strip()
    if not query:
        return {"ok": False, "summary": "Empty search query"}
    url = "https://html.duckduckgo.com/html/?q=" + urllib.parse.quote_plus(query)
    req = urllib.request.Request(
        url,
        headers={"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/126.0"},
    )
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            raw = resp.read().decode("utf-8", errors="ignore")
        results = []
        for m in re.finditer(
            r'<a[^>]+class="result__a"[^>]+href="([^"]+)"[^>]*>(.*?)</a>.*?(?:<a[^>]+class="result__snippet"[^>]*>(.*?)</a>)?',
            raw,
            flags=re.S,
        ):
            href = html.unescape(m.group(1))
            if "uddg=" in href:
                parsed = urllib.parse.parse_qs(urllib.parse.urlparse(href).query)
                href = parsed.get("uddg", [href])[0]
            title = re.sub(r"<[^>]+>", "", html.unescape(m.group(2))).strip()
            snippet = re.sub(r"<[^>]+>", "", html.unescape(m.group(3) or "")).strip()
            if title:
                results.append({"title": title, "url": href, "snippet": snippet[:220]})
            if len(results) >= 5:
                break
        if not results:
            return {"ok": True, "summary": f"No search snippets returned for '{query}'."}
        text = "\n".join(f"- {r['title']} ({r['url']}): {r['snippet']}" for r in results)
        return {"ok": True, "summary": text, "results": results}
    except Exception as exc:
        return {"ok": False, "summary": f"Web search failed: {exc}"}


def tool_files_home(args: dict[str, Any]) -> dict[str, Any]:
    action = str(args.get("action", "list")).lower()
    raw_path = str(args.get("path", "")).strip()
    query = str(args.get("query", "")).strip()

    target = _safe_home_path(raw_path)
    if target is None:
        return {"ok": False, "summary": "Blocked: file actions are strictly confined inside your home directory."}

    if action == "list":
        if not target.is_dir():
            return {"ok": False, "summary": f"Not a directory: {target}"}
        entries = sorted(target.iterdir(), key=lambda p: (not p.is_dir(), p.name.lower()))
        visible = [e for e in entries if not e.name.startswith(".")][:40]
        lines = [f"{'[DIR] ' if e.is_dir() else ''}{e.name}" for e in visible]
        return {"ok": True, "summary": "\n".join(lines) if lines else "(empty directory)"}

    if action == "find":
        if not query:
            return {"ok": False, "summary": "Provide a search query"}
        if shutil.which("fd"):
            rc, out = _run(["fd", "--max-depth", "5", "--max-results", "20", "--ignore-case", query, str(target)], timeout=6.0)
            return {"ok": rc == 0, "summary": out or f"No files matching '{query}'"}
        return {"ok": False, "summary": "fd not available"}

    if action == "read":
        if not target.is_file():
            return {"ok": False, "summary": f"File not found: {target}"}
        if target.stat().st_size > 128 * 1024:
            return {"ok": False, "summary": "File too large to read directly (>128 KB)."}
        try:
            content = target.read_text(encoding="utf-8", errors="replace")
            return {"ok": True, "summary": content[:4000]}
        except Exception as exc:
            return {"ok": False, "summary": str(exc)}

    if action == "trash":
        if not target.exists() or target == HOME:
            return {"ok": False, "summary": "Cannot trash that path."}
        if shutil.which("gtrash"):
            rc, out = _run(["gtrash", "put", str(target)], timeout=6.0)
            return {"ok": rc == 0, "summary": f"Moved to trash: {target.name}" if rc == 0 else out}
        return {"ok": False, "summary": "gtrash not installed (refusing permanent rm)"}

    return {"ok": False, "summary": f"Unknown files_home action: {action}"}


def tool_memory_store(args: dict[str, Any]) -> dict[str, Any]:
    action = str(args.get("action", "list")).lower()
    text = str(args.get("text", "")).strip()
    if action == "add" and text:
        entry = add_memory(text)
        return {"ok": True, "summary": f"Remembered: {entry['text']}"}
    if action == "remove" and text:
        n = remove_memory(text)
        return {"ok": n > 0, "summary": f"Forgot {n} memory item(s)" if n else f"Nothing matching '{text}' in memory"}
    items = load_memory()
    if not items:
        return {"ok": True, "summary": "Memory bank is empty."}
    return {"ok": True, "summary": "\n".join(f"- [{i['id']}] {i['text']}" for i in items)}


# --- Registry & Schemas ---

TOOL_MAP: dict[str, Callable[[dict[str, Any]], dict[str, Any]]] = {
    "control_audio": tool_control_audio,
    "control_media": tool_control_media,
    "control_brightness": tool_control_brightness,
    "hyprland_window": tool_hyprland_window,
    "launch_app": tool_launch_app,
    "control_optic": tool_control_optic,
    "system_info": tool_system_info,
    "set_timer": tool_set_timer,
    "calculate": tool_calculate,
    "get_weather": tool_get_weather,
    "web_search": tool_web_search,
    "files_home": tool_files_home,
    "memory_store": tool_memory_store,
}

TOOL_SPECS: list[dict[str, Any]] = [
    {
        "name": "control_audio",
        "description": "Control system volume, output mute, or microphone mute.",
        "parameters": {
            "type": "object",
            "properties": {
                "action": {"type": "string", "enum": ["set", "up", "down", "mute", "unmute", "toggle_mute", "mic_mute", "status"]},
                "value": {"type": "number", "description": "Percentage for set (0-150) or step for up/down."},
            },
            "required": ["action"],
        },
    },
    {
        "name": "control_media",
        "description": "Control music/video playback via MPRIS (play, pause, toggle, next, previous, stop, status).",
        "parameters": {
            "type": "object",
            "properties": {
                "action": {"type": "string", "enum": ["play", "pause", "toggle", "next", "previous", "stop", "status"]},
            },
            "required": ["action"],
        },
    },
    {
        "name": "control_brightness",
        "description": "Adjust or check display brightness.",
        "parameters": {
            "type": "object",
            "properties": {
                "action": {"type": "string", "enum": ["set", "up", "down", "status"]},
                "value": {"type": "number"},
            },
            "required": ["action"],
        },
    },
    {
        "name": "hyprland_window",
        "description": "Manage Hyprland workspaces and windows (list, switch workspace, focus, move_to_workspace, fullscreen, float, close_owned).",
        "parameters": {
            "type": "object",
            "properties": {
                "action": {"type": "string", "enum": ["list", "workspace", "move_to_workspace", "focus", "close_owned", "fullscreen", "float"]},
                "target": {"type": "string", "description": "App class or title substring for focus/move/close."},
                "workspace": {"type": "integer", "description": "Workspace number 1-10."},
            },
            "required": ["action"],
        },
    },
    {
        "name": "launch_app",
        "description": "Launch an installed desktop application (e.g. chrome, ghostty, discord, codium, spotify, nemo).",
        "parameters": {
            "type": "object",
            "properties": {
                "app": {"type": "string", "description": "Application name."},
            },
            "required": ["app"],
        },
    },
    {
        "name": "control_optic",
        "description": "Control OPTIC desktop shell: set_accent (prism/cyan/tungsten/dusk/phosphor/signal/next), random_wallpaper, set_wallpaper, open_wallpapers, toggle_director, toggle_bar, toggle_rulers, toggle_dnd, power_profile, screenshot, lock.",
        "parameters": {
            "type": "object",
            "properties": {
                "action": {
                    "type": "string",
                    "enum": [
                        "set_accent", "random_wallpaper", "set_wallpaper", "open_wallpapers",
                        "toggle_director", "toggle_bar", "toggle_rulers", "toggle_dnd",
                        "power_profile", "screenshot", "lock",
                    ],
                },
                "value": {"type": "string", "description": "Palette name, wallpaper substring, or screenshot mode (copy/save)."},
            },
            "required": ["action"],
        },
    },
    {
        "name": "system_info",
        "description": "Get live system telemetry: CPU load, RAM, disk usage, uptime, active window.",
        "parameters": {"type": "object", "properties": {}},
    },
    {
        "name": "set_timer",
        "description": "Set a countdown timer or reminder with desktop notification.",
        "parameters": {
            "type": "object",
            "properties": {
                "minutes": {"type": "number", "description": "Minutes to wait."},
                "seconds": {"type": "number", "description": "Seconds to wait."},
                "label": {"type": "string", "description": "Reminder message."},
            },
        },
    },
    {
        "name": "calculate",
        "description": "Evaluate math expressions or unit/currency conversions (e.g. '15% of 240', '72 F to C').",
        "parameters": {
            "type": "object",
            "properties": {
                "expression": {"type": "string"},
            },
            "required": ["expression"],
        },
    },
    {
        "name": "get_weather",
        "description": "Get current weather for a city or the local IP location.",
        "parameters": {
            "type": "object",
            "properties": {
                "location": {"type": "string", "description": "City name (optional)."},
            },
        },
    },
    {
        "name": "web_search",
        "description": "Search the web for up-to-date information and return top snippets with URLs.",
        "parameters": {
            "type": "object",
            "properties": {
                "query": {"type": "string"},
            },
            "required": ["query"],
        },
    },
    {
        "name": "files_home",
        "description": "Safely list, find, read small text files, or trash files strictly inside the user's home directory.",
        "parameters": {
            "type": "object",
            "properties": {
                "action": {"type": "string", "enum": ["list", "find", "read", "trash"]},
                "path": {"type": "string", "description": "Path relative to home or ~/..."},
                "query": {"type": "string", "description": "Filename pattern for find."},
            },
            "required": ["action"],
        },
    },
    {
        "name": "memory_store",
        "description": "Save, list, or forget persistent facts the user asked W.I.N.N. to remember.",
        "parameters": {
            "type": "object",
            "properties": {
                "action": {"type": "string", "enum": ["add", "list", "remove"]},
                "text": {"type": "string"},
            },
            "required": ["action"],
        },
    },
]


def execute_tool(name: str, args: dict[str, Any] | None = None) -> dict[str, Any]:
    fn = TOOL_MAP.get(name)
    if not fn:
        return {"ok": False, "summary": f"Unknown tool: {name}"}
    try:
        return fn(args or {})
    except Exception as exc:
        return {"ok": False, "summary": f"Tool error ({name}): {exc}"}
