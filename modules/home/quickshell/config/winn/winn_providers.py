"""Unified zero-dependency LLM providers for W.I.N.N. (Gemini, Homelab Ollama, OpenAI-compatible)."""

from __future__ import annotations

import base64
import json
import time
import urllib.error
import urllib.request
from datetime import datetime
from typing import Any, Callable

from winn_storage import DEFAULT_PERSONA, get_api_key, load_memory
from winn_tools import TOOL_SPECS, execute_tool


def build_system_prompt(cfg: dict[str, Any]) -> str:
    persona = (cfg.get("persona") or DEFAULT_PERSONA).strip()
    now_str = datetime.now().strftime("%A, %B %d, %Y %H:%M")
    mem_items = load_memory()
    mem_block = ""
    if mem_items:
        lines = "\n".join(f"- {m.get('text', '')}" for m in mem_items[-25:])
        mem_block = f"\n\nPersistent user memories:\n{lines}"
    return (
        f"{persona}\n\n"
        f"Current local date & time: {now_str}.\n"
        f"You have tools to control this NixOS + Hyprland + OPTIC workstation. "
        f"Use them when asked to perform actions, check live status, search the web, "
        f"set timers, or inspect files in the user's home folder. "
        f"Be concise (1–4 short sentences unless detail is requested)."
        f"{mem_block}"
    )


def _http_json(
    url: str,
    payload: dict[str, Any] | None = None,
    headers: dict[str, str] | None = None,
    timeout: float = 60.0,
) -> tuple[int, dict[str, Any] | None, str]:
    req_headers = {"Content-Type": "application/json", "User-Agent": "OPTIC-WINN/1.0"}
    if headers:
        req_headers.update(headers)
    data = json.dumps(payload).encode("utf-8") if payload is not None else None
    req = urllib.request.Request(url, data=data, headers=req_headers, method="POST" if data is not None else "GET")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            body = resp.read().decode("utf-8", errors="replace")
            return resp.status, json.loads(body), ""
    except urllib.error.HTTPError as err:
        raw = ""
        try:
            raw = err.read().decode("utf-8", errors="replace")
        except Exception:
            pass
        try:
            parsed = json.loads(raw)
            msg = (parsed.get("error") or {}).get("message") if isinstance(parsed.get("error"), dict) else parsed.get("error")
            if msg:
                return err.code, parsed, str(msg)
        except Exception:
            pass
        return err.code, None, raw[:300] or f"HTTP {err.code}"
    except urllib.error.URLError as err:
        return 0, None, f"Connection failed: {err.reason}"
    except Exception as exc:
        return 0, None, str(exc)


# --- Gemini Cloud Provider (Free tier supported) ---

def _gemini_tools() -> list[dict[str, Any]]:
    return [{"functionDeclarations": TOOL_SPECS}]


_CACHED_TTS_MODEL: str | None = None


def _discover_gemini_models(api_key: str) -> list[str]:
    url = f"https://generativelanguage.googleapis.com/v1beta/models?key={api_key}"
    status, data, _ = _http_json(url, timeout=10.0)
    if status != 200 or not data:
        return []
    out = []
    for m in data.get("models") or []:
        methods = m.get("supportedGenerationMethods") or []
        name = str(m.get("name", "")).removeprefix("models/")
        if "generateContent" in methods and "gemini" in name.lower():
            out.append(name)
    return out


def _chat_gemini(
    cfg: dict[str, Any],
    history: list[dict[str, Any]],
    emit: Callable[[dict[str, Any]], None],
    cancel_check: Callable[[], bool],
    audio_wav_bytes: bytes | None = None,
) -> tuple[str, list[dict[str, Any]], str]:
    """Returns (reply_text, tool_log, transcript_if_audio)."""
    api_key = get_api_key("gemini")
    if not api_key:
        return (
            "No Gemini API key configured yet. Grab a free key at https://aistudio.google.com/apikey "
            "and paste it in the Neural Link tab (or type `/key <your-key>`).",
            [],
            "",
        )

    model = (cfg.get("gemini_model") or "gemini-flash-lite-latest").strip()
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent?key={api_key}"

    contents: list[dict[str, Any]] = []
    for msg in history[-20:]:
        role = "user" if msg.get("role") == "user" else "model"
        txt = (msg.get("text") or "").strip()
        if txt:
            contents.append({"role": role, "parts": [{"text": txt}]})

    if audio_wav_bytes:
        b64 = base64.b64encode(audio_wav_bytes).decode("ascii")
        contents.append({
            "role": "user",
            "parts": [
                {"text": "Listen to the user's spoken request, execute any needed tools, and respond concisely."},
                {"inlineData": {"mimeType": "audio/wav", "data": b64}},
            ],
        })

    sys_prompt = build_system_prompt(cfg)
    tool_log: list[dict[str, Any]] = []
    retried_404 = False

    for _round in range(5):
        if cancel_check():
            return "Cancelled.", tool_log, ""

        emit({"type": "state", "state": "thinking", "detail": f"GEMINI // {model}"})
        payload = {
            "systemInstruction": {"parts": [{"text": sys_prompt}]},
            "contents": contents,
            "tools": _gemini_tools(),
            "generationConfig": {"temperature": 0.6, "maxOutputTokens": 1024},
        }
        status, data, err = _http_json(url, payload, timeout=45.0)
        if status == 404 and not retried_404:
            retried_404 = True
            fallbacks = ["gemini-flash-lite-latest", "gemini-3.5-flash-lite", "gemini-flash-latest"]
            live = _discover_gemini_models(api_key)
            for m in live:
                if "flash" in m and "tts" not in m and "image" not in m and m not in fallbacks:
                    fallbacks.append(m)
            next_model = next((m for m in fallbacks if m != model and (not live or m in live)), "gemini-flash-lite-latest")
            model = next_model
            url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent?key={api_key}"
            continue

        if status != 200 or not data:
            if status == 429:
                return f"Gemini rate limit hit ({model}). Try `gemini-flash-lite-latest` or wait a few seconds.", tool_log, ""
            return f"Gemini error ({status}): {err}", tool_log, ""

        candidates = data.get("candidates") or []
        if not candidates:
            return "Gemini returned an empty response.", tool_log, ""

        content = candidates[0].get("content") or {}
        parts = content.get("parts") or []
        contents.append({"role": "model", "parts": parts})

        fn_calls = [p["functionCall"] for p in parts if isinstance(p, dict) and "functionCall" in p]
        if fn_calls:
            resp_parts = []
            for fc in fn_calls:
                if cancel_check():
                    return "Cancelled.", tool_log, ""
                name = str(fc.get("name", ""))
                args = fc.get("args") if isinstance(fc.get("args"), dict) else {}
                emit({"type": "state", "state": "executing", "detail": name.upper()})
                emit({"type": "tool_start", "name": name, "args": args})
                res = execute_tool(name, args)
                emit({"type": "tool_done", "name": name, "ok": res.get("ok", False), "summary": res.get("summary", "")})
                tool_log.append({"name": name, "ok": res.get("ok", False), "summary": res.get("summary", "")})
                resp_parts.append({
                    "functionResponse": {
                        "name": name,
                        "response": {"ok": res.get("ok", False), "result": res.get("summary", "")},
                    }
                })
            contents.append({"role": "user", "parts": resp_parts})
            continue

        texts = [p.get("text", "") for p in parts if isinstance(p, dict) and p.get("text")]
        reply = "\n".join(t.strip() for t in texts if t.strip()).strip()
        return reply or "Done.", tool_log, ""

    return "Reached maximum tool steps.", tool_log, ""


def transcribe_audio_gemini(cfg: dict[str, Any], wav_bytes: bytes) -> tuple[str | None, str]:
    """Fast speech-to-text using Gemini multimodal audio. Returns (transcript, error)."""
    api_key = get_api_key("gemini")
    if not api_key:
        return None, "No Gemini API key saved (paste a free key in Neural Link or set a Whisper STT URL)."

    primary = (cfg.get("gemini_model") or "gemini-flash-lite-latest").strip()
    candidates_models: list[str] = []
    for m in (primary, "gemini-flash-lite-latest", "gemini-3.5-flash-lite", "gemini-flash-latest"):
        if m and m not in candidates_models and "tts" not in m.lower() and "image" not in m.lower():
            candidates_models.append(m)

    b64 = base64.b64encode(wav_bytes).decode("ascii")
    payload = {
        "contents": [{
            "role": "user",
            "parts": [
                {
                    "text": (
                        "Listen to this audio clip and transcribe the exact spoken words. "
                        "Return ONLY the transcript text with no quotes or labels. "
                        "If there is only silence or background noise, return SILENCE."
                    )
                },
                {"inlineData": {"mimeType": "audio/wav", "data": b64}},
            ],
        }],
        "generationConfig": {"temperature": 0.0, "maxOutputTokens": 256},
    }

    last_err = ""
    for model in candidates_models:
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent?key={api_key}"
        status, data, err = _http_json(url, payload, timeout=25.0)
        if status != 200 or not data:
            last_err = f"Gemini STT ({model}) HTTP {status}: {err}"
            if status in (400, 404, 429):
                continue
            return None, last_err
        try:
            cands = data.get("candidates") or []
            if not cands:
                last_err = f"Gemini STT ({model}) returned no candidates."
                continue
            parts = (cands[0].get("content") or {}).get("parts") or []
            text = " ".join(p.get("text", "") for p in parts if isinstance(p, dict)).strip()
            if not text or text.upper() in ("SILENCE", "[SILENCE]", "(SILENCE)"):
                return None, "Heard silence — speak a bit louder or check your default PipeWire mic."
            return text, ""
        except Exception as exc:
            last_err = f"Gemini STT parse error: {exc}"

    return None, last_err or "Speech transcription failed."


def synthesize_speech_gemini(text: str, voice_name: str = "Charon") -> tuple[bytes | None, str, str]:
    """Generate natural neural speech via Gemini Native TTS. Returns (audio_bytes, mime_type, error)."""
    global _CACHED_TTS_MODEL
    api_key = get_api_key("gemini")
    if not api_key:
        return None, "", "No Gemini API key set — add a free key in Neural Link for natural neural voices."

    models_to_try: list[str] = []
    if _CACHED_TTS_MODEL:
        models_to_try.append(_CACHED_TTS_MODEL)
    for m in (
        "gemini-3.8-flash-lite-tts",
        "gemini-3.8-flash-tts",
        "gemini-3.1-flash-tts-preview",
        "gemini-2.5-flash-preview-tts",
    ):
        if m not in models_to_try:
            models_to_try.append(m)

    payload = {
        "contents": [{
            "role": "user",
            "parts": [{"text": text}],
        }],
        "generationConfig": {
            "responseModalities": ["AUDIO"],
            "speechConfig": {
                "voiceConfig": {
                    "prebuiltVoiceConfig": {
                        "voiceName": voice_name,
                    }
                }
            },
        },
    }

    last_err = ""
    tried_discovery = False
    idx = 0
    while idx < len(models_to_try):
        model = models_to_try[idx]
        idx += 1
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent?key={api_key}"
        status, data, err = _http_json(url, payload, timeout=30.0)
        if status == 404 and not tried_discovery:
            tried_discovery = True
            for live_m in _discover_gemini_models(api_key):
                if "tts" in live_m.lower() and live_m not in models_to_try:
                    models_to_try.append(live_m)
            last_err = f"Gemini TTS ({model}) HTTP 404: {err}"
            continue
        if status != 200 or not data:
            last_err = f"Gemini TTS ({model}) HTTP {status}: {err}"
            continue
        try:
            parts = data["candidates"][0]["content"]["parts"]
            for part in parts:
                inline = part.get("inlineData") if isinstance(part, dict) else None
                if inline and inline.get("data"):
                    _CACHED_TTS_MODEL = model
                    raw = base64.b64decode(inline["data"])
                    mime = str(inline.get("mimeType") or "audio/L16;codec=pcm;rate=24000")
                    return raw, mime, ""
            last_err = f"Gemini TTS ({model}) returned no audio payload."
        except Exception as exc:
            last_err = f"Gemini TTS decode error: {exc}"

    return None, "", last_err or "Gemini TTS failed."


# --- OpenAI-Style Tool Schema (shared by Ollama & OpenAI-compatible homelab) ---

def _openai_tools() -> list[dict[str, Any]]:
    return [
        {
            "type": "function",
            "function": {
                "name": spec["name"],
                "description": spec["description"],
                "parameters": spec["parameters"],
            },
        }
        for spec in TOOL_SPECS
    ]


# --- Homelab Ollama Provider ---

def _chat_ollama(
    cfg: dict[str, Any],
    history: list[dict[str, Any]],
    emit: Callable[[dict[str, Any]], None],
    cancel_check: Callable[[], bool],
) -> tuple[str, list[dict[str, Any]]]:
    base = (cfg.get("ollama_url") or "http://localhost:11434").rstrip("/")
    model = (cfg.get("ollama_model") or "llama3.2").strip()
    url = f"{base}/api/chat"

    messages: list[dict[str, Any]] = [{"role": "system", "content": build_system_prompt(cfg)}]
    for msg in history[-16:]:
        role = "user" if msg.get("role") == "user" else "assistant"
        txt = (msg.get("text") or "").strip()
        if txt:
            messages.append({"role": role, "content": txt})

    tool_log: list[dict[str, Any]] = []
    use_tools = True

    for _round in range(5):
        if cancel_check():
            return "Cancelled.", tool_log

        emit({"type": "state", "state": "thinking", "detail": f"OLLAMA // {model}"})
        payload: dict[str, Any] = {
            "model": model,
            "messages": messages,
            "stream": False,
        }
        if use_tools:
            payload["tools"] = _openai_tools()

        status, data, err = _http_json(url, payload, timeout=120.0)
        if status == 400 and use_tools and "tool" in err.lower():
            # Smaller/older local models may not support tool calling — retry cleanly without tools
            use_tools = False
            continue

        if status != 200 or not data:
            hint = ""
            if status == 0:
                hint = " (Check Mac Mini IP and make sure Ollama was started with `OLLAMA_HOST=0.0.0.0 ollama serve`.)"
            return f"Ollama error ({status}): {err}{hint}", tool_log

        msg_obj = data.get("message") or {}
        messages.append(msg_obj)
        tool_calls = msg_obj.get("tool_calls") or []

        if tool_calls:
            for tc in tool_calls:
                if cancel_check():
                    return "Cancelled.", tool_log
                fn = tc.get("function") or {}
                name = str(fn.get("name", ""))
                raw_args = fn.get("arguments")
                if isinstance(raw_args, str):
                    try:
                        args = json.loads(raw_args)
                    except Exception:
                        args = {}
                elif isinstance(raw_args, dict):
                    args = raw_args
                else:
                    args = {}
                emit({"type": "state", "state": "executing", "detail": name.upper()})
                emit({"type": "tool_start", "name": name, "args": args})
                res = execute_tool(name, args)
                emit({"type": "tool_done", "name": name, "ok": res.get("ok", False), "summary": res.get("summary", "")})
                tool_log.append({"name": name, "ok": res.get("ok", False), "summary": res.get("summary", "")})
                messages.append({
                    "role": "tool",
                    "content": json.dumps({"ok": res.get("ok", False), "result": res.get("summary", "")}),
                })
            continue

        reply = str(msg_obj.get("content", "")).strip()
        return reply or "Done.", tool_log

    return "Reached maximum tool steps.", tool_log


# --- Homelab OpenAI-Compatible Provider (LM Studio, llama.cpp, MLX-LM, vLLM, OpenRouter) ---

def _chat_openai(
    cfg: dict[str, Any],
    history: list[dict[str, Any]],
    emit: Callable[[dict[str, Any]], None],
    cancel_check: Callable[[], bool],
) -> tuple[str, list[dict[str, Any]]]:
    base = (cfg.get("openai_url") or "http://localhost:1234/v1").rstrip("/")
    model = (cfg.get("openai_model") or "").strip()
    api_key = get_api_key("openai")
    headers = {"Authorization": f"Bearer {api_key}"} if api_key else {}

    # Auto-pick first model if user left model blank
    if not model:
        disc = test_and_list_models({**cfg, "provider": "openai"})
        models = disc.get("models") or []
        if models:
            model = models[0]
        else:
            return "No OpenAI-compatible model selected. Click 'TEST & FETCH MODELS' in Neural Link.", []

    url = f"{base}/chat/completions"
    messages: list[dict[str, Any]] = [{"role": "system", "content": build_system_prompt(cfg)}]
    for msg in history[-16:]:
        role = "user" if msg.get("role") == "user" else "assistant"
        txt = (msg.get("text") or "").strip()
        if txt:
            messages.append({"role": role, "content": txt})

    tool_log: list[dict[str, Any]] = []
    use_tools = True

    for _round in range(5):
        if cancel_check():
            return "Cancelled.", tool_log

        emit({"type": "state", "state": "thinking", "detail": f"HOMELAB // {model}"})
        payload: dict[str, Any] = {
            "model": model,
            "messages": messages,
            "temperature": 0.6,
        }
        if use_tools:
            payload["tools"] = _openai_tools()

        status, data, err = _http_json(url, payload, headers=headers, timeout=120.0)
        if status == 400 and use_tools and "tool" in err.lower():
            use_tools = False
            continue

        if status != 200 or not data:
            return f"Homelab API error ({status}): {err}", tool_log

        choices = data.get("choices") or []
        if not choices:
            return "Server returned an empty response.", tool_log

        msg_obj = choices[0].get("message") or {}
        messages.append(msg_obj)
        tool_calls = msg_obj.get("tool_calls") or []

        if tool_calls:
            for tc in tool_calls:
                if cancel_check():
                    return "Cancelled.", tool_log
                fn = tc.get("function") or {}
                name = str(fn.get("name", ""))
                raw_args = fn.get("arguments")
                try:
                    args = json.loads(raw_args) if isinstance(raw_args, str) else (raw_args or {})
                except Exception:
                    args = {}
                emit({"type": "state", "state": "executing", "detail": name.upper()})
                emit({"type": "tool_start", "name": name, "args": args})
                res = execute_tool(name, args)
                emit({"type": "tool_done", "name": name, "ok": res.get("ok", False), "summary": res.get("summary", "")})
                tool_log.append({"name": name, "ok": res.get("ok", False), "summary": res.get("summary", "")})
                messages.append({
                    "role": "tool",
                    "tool_call_id": tc.get("id", name),
                    "content": json.dumps({"ok": res.get("ok", False), "result": res.get("summary", "")}),
                })
            continue

        reply = str(msg_obj.get("content", "")).strip()
        return reply or "Done.", tool_log

    return "Reached maximum tool steps.", tool_log


# --- Unified Dispatch & Discovery ---

def run_llm_chat(
    cfg: dict[str, Any],
    history: list[dict[str, Any]],
    emit: Callable[[dict[str, Any]], None],
    cancel_check: Callable[[], bool],
) -> tuple[str, list[dict[str, Any]]]:
    provider = (cfg.get("provider") or "gemini").lower()
    if provider == "offline":
        return (
            "Offline deterministic mode is active. I can still run instant commands "
            "(volume, media, workspaces, apps, timers, OPTIC theme/wallpapers, math, weather, memory) "
            "— or switch to Gemini / Mac Mini Homelab in the Neural Link tab.",
            [],
        )
    if provider == "ollama":
        return _chat_ollama(cfg, history, emit, cancel_check)
    if provider == "openai":
        return _chat_openai(cfg, history, emit, cancel_check)
    reply, tool_log, _ = _chat_gemini(cfg, history, emit, cancel_check)
    return reply, tool_log


def test_and_list_models(cfg: dict[str, Any]) -> dict[str, Any]:
    provider = (cfg.get("provider") or "gemini").lower()
    t0 = time.monotonic()

    if provider == "offline":
        return {"ok": True, "provider": "offline", "latency_ms": 0, "models": [], "message": "Offline deterministic router ready."}

    if provider == "gemini":
        api_key = get_api_key("gemini")
        if not api_key:
            return {"ok": False, "provider": "gemini", "error": "Missing Gemini API key.", "models": ["gemini-flash-lite-latest", "gemini-3.5-flash-lite", "gemini-flash-latest", "gemini-3.8-flash"]}
        url = f"https://generativelanguage.googleapis.com/v1beta/models?key={api_key}"
        status, data, err = _http_json(url, timeout=12.0)
        ms = int((time.monotonic() - t0) * 1000)
        if status != 200 or not data:
            return {"ok": False, "provider": "gemini", "latency_ms": ms, "error": err, "models": []}
        models = []
        for m in data.get("models") or []:
            methods = m.get("supportedGenerationMethods") or []
            name = str(m.get("name", "")).removeprefix("models/")
            low = name.lower()
            if "generateContent" in methods and "gemini" in low and "tts" not in low and "image" not in low and "embedding" not in low:
                models.append(name)
        preferred = [
            "gemini-flash-lite-latest",
            "gemini-3.5-flash-lite",
            "gemini-flash-latest",
            "gemini-3.8-flash",
            "gemini-3.7-flash",
            "gemini-3.5-flash",
        ]
        ordered = [p for p in preferred if p in models] + [m for m in reversed(models) if m not in preferred]
        return {"ok": True, "provider": "gemini", "latency_ms": ms, "models": ordered[:20], "message": f"Connected to Gemini ({ms} ms, {len(ordered)} chat models)"}

    if provider == "ollama":
        base = (cfg.get("ollama_url") or "http://localhost:11434").rstrip("/")
        status, data, err = _http_json(f"{base}/api/tags", timeout=8.0)
        ms = int((time.monotonic() - t0) * 1000)
        if status != 200 or not data:
            return {"ok": False, "provider": "ollama", "latency_ms": ms, "error": f"{err} — On Mac Mini run: OLLAMA_HOST=0.0.0.0 ollama serve", "models": []}
        models = [str(m.get("name", "")) for m in (data.get("models") or []) if m.get("name")]
        return {"ok": True, "provider": "ollama", "latency_ms": ms, "models": models, "message": f"Connected to Ollama at {base} ({ms} ms, {len(models)} models)"}

    if provider == "openai":
        base = (cfg.get("openai_url") or "http://localhost:1234/v1").rstrip("/")
        api_key = get_api_key("openai")
        headers = {"Authorization": f"Bearer {api_key}"} if api_key else {}
        status, data, err = _http_json(f"{base}/models", headers=headers, timeout=8.0)
        ms = int((time.monotonic() - t0) * 1000)
        if status != 200 or not data:
            return {"ok": False, "provider": "openai", "latency_ms": ms, "error": err, "models": []}
        models = [str(m.get("id", "")) for m in (data.get("data") or []) if m.get("id")]
        return {"ok": True, "provider": "openai", "latency_ms": ms, "models": models, "message": f"Connected to {base} ({ms} ms, {len(models)} models)"}

    return {"ok": False, "provider": provider, "error": f"Unknown provider: {provider}", "models": []}
