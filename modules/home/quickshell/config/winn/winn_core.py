#!/usr/bin/env python3
"""W.I.N.N. (Warmind Interface & Neural Node) persistent JSON-lines brain daemon."""

from __future__ import annotations

import json
import os
import sys
import threading
import time
from typing import Any

# Ensure sibling modules are importable regardless of cwd
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from winn_providers import run_llm_chat, test_and_list_models
from winn_router import handle_slash, run_instant
from winn_storage import (
    add_memory,
    create_session,
    delete_session,
    ensure_dirs,
    list_sessions,
    load_config,
    load_memory,
    load_session,
    public_config,
    remove_memory,
    save_config,
    save_key,
    save_session,
)
from winn_tools import list_active_timers, set_timer_callback
from winn_voice import VoiceEngine


class WinnDaemon:
    def __init__(self) -> None:
        ensure_dirs()
        self._out_lock = threading.Lock()
        self._state_lock = threading.Lock()
        self._cancel_event = threading.Event()
        self._busy = False
        self._voice = VoiceEngine(self.emit)

        sessions = list_sessions(limit=1)
        if sessions:
            loaded = load_session(sessions[0]["id"])
            self._session = loaded if loaded else create_session()
        else:
            self._session = create_session()

        set_timer_callback(self._on_timer_fired)

    def emit(self, payload: dict[str, Any]) -> None:
        line = json.dumps(payload, ensure_ascii=False)
        with self._out_lock:
            sys.stdout.write(line + "\n")
            sys.stdout.flush()

    def _on_timer_fired(self, entry: dict[str, Any]) -> None:
        label = entry.get("label", "Timer complete")
        self.emit({"type": "timer_fired", "label": label, "timers": list_active_timers()})
        cfg = load_config()
        if cfg.get("speak"):
            self._voice.speak(f"Timer complete: {label}", cfg)

    def _emit_bootstrap(self) -> None:
        self.emit({
            "type": "ready",
            "config": public_config(),
            "session": self._session,
            "sessions": list_sessions(),
            "memory": load_memory(),
            "timers": list_active_timers(),
        })

    def _new_session(self) -> None:
        self._session = create_session()
        self.emit({"type": "session", "session": self._session})
        self.emit({"type": "sessions", "sessions": list_sessions()})

    def _handle_send(self, text: str) -> None:
        cleaned = text.strip()
        if not cleaned:
            return
        with self._state_lock:
            if self._busy:
                self._cancel_event.set()
            self._busy = True
            self._cancel_event.clear()

        def worker() -> None:
            try:
                self._voice.stop_tts()
                cfg = load_config()

                # 1. Slash commands (not appended as raw API key if /key!)
                if cleaned.startswith("/"):
                    handled, reply = handle_slash(
                        cleaned,
                        self.emit,
                        self._new_session,
                        lambda: test_and_list_models(load_config()),
                    )
                    if handled:
                        is_secret = cleaned.lower().startswith("/key ")
                        user_msg = {"role": "user", "text": "/key ••••••••" if is_secret else cleaned, "ts": int(time.time())}
                        bot_msg = {"role": "assistant", "text": reply, "tools": [], "ts": int(time.time()), "route": "COMMAND"}
                        if not cleaned.lower().startswith(("/new", "/clear")):
                            self._session["messages"].append(user_msg)
                            self._session["messages"].append(bot_msg)
                            save_session(self._session)
                            self.emit({"type": "message", "message": bot_msg})
                        else:
                            self.emit({"type": "message", "message": bot_msg})
                        self.emit({"type": "state", "state": "idle", "detail": "STANDBY"})
                        self.emit({"type": "sessions", "sessions": list_sessions()})
                        return

                user_msg = {"role": "user", "text": cleaned, "ts": int(time.time())}
                self._session["messages"].append(user_msg)
                save_session(self._session)

                # 2. Tier 1 Instant Deterministic Router (<50ms)
                matched, instant_reply, instant_tools = run_instant(cleaned, self.emit)
                if matched:
                    bot_msg = {
                        "role": "assistant",
                        "text": instant_reply,
                        "tools": instant_tools,
                        "ts": int(time.time()),
                        "route": "INSTANT",
                    }
                    self._session["messages"].append(bot_msg)
                    save_session(self._session)
                    self.emit({"type": "message", "message": bot_msg})
                    self.emit({"type": "memory", "memory": load_memory()})
                    self.emit({"type": "timers", "timers": list_active_timers()})
                    self.emit({"type": "sessions", "sessions": list_sessions()})
                    if cfg.get("speak"):
                        self._voice.speak(instant_reply, cfg)
                    else:
                        self.emit({"type": "state", "state": "idle", "detail": "STANDBY"})
                    return

                # 3. Tier 2 LLM Brain (Gemini / Mac Mini Ollama / OpenAI-compatible)
                reply, tool_log = run_llm_chat(
                    cfg,
                    self._session["messages"],
                    self.emit,
                    lambda: self._cancel_event.is_set(),
                )
                bot_msg = {
                    "role": "assistant",
                    "text": reply,
                    "tools": tool_log,
                    "ts": int(time.time()),
                    "route": str(cfg.get("provider", "gemini")).upper(),
                }
                self._session["messages"].append(bot_msg)
                save_session(self._session)
                self.emit({"type": "message", "message": bot_msg})
                self.emit({"type": "memory", "memory": load_memory()})
                self.emit({"type": "timers", "timers": list_active_timers()})
                self.emit({"type": "sessions", "sessions": list_sessions()})
                if cfg.get("speak") and not self._cancel_event.is_set():
                    self._voice.speak(reply, cfg)
                else:
                    self.emit({"type": "state", "state": "idle", "detail": "STANDBY"})
            except Exception as exc:
                self.emit({"type": "error", "message": str(exc)})
                self.emit({"type": "state", "state": "idle", "detail": "STANDBY"})
            finally:
                with self._state_lock:
                    self._busy = False

        threading.Thread(target=worker, daemon=True).start()

    def _handle_voice_toggle(self) -> None:
        if self._voice.is_recording:
            def finish() -> None:
                cfg = load_config()
                transcript, err_msg = self._voice.stop_recording_and_transcribe(cfg)
                if transcript:
                    self.emit({"type": "voice_transcript", "text": transcript})
                    self._handle_send(transcript)
                else:
                    hint = err_msg or (
                        "Couldn't transcribe speech. For voice input, add a free Gemini API key "
                        "(or configure a Mac Mini Whisper STT URL in Neural Link)."
                    )
                    self.emit({"type": "error", "message": hint})
                    self.emit({"type": "state", "state": "idle", "detail": "STANDBY"})

            threading.Thread(target=finish, daemon=True).start()
        else:
            self._voice.start_recording()

    def handle_command(self, cmd: dict[str, Any]) -> None:
        op = str(cmd.get("op", ""))

        if op == "init":
            self._emit_bootstrap()
        elif op == "send":
            self._handle_send(str(cmd.get("text", "")))
        elif op == "stop":
            self._cancel_event.set()
            self._voice.stop_tts()
            self.emit({"type": "state", "state": "idle", "detail": "STANDBY"})
        elif op == "voice_toggle":
            self._handle_voice_toggle()
        elif op == "new_session":
            self._new_session()
        elif op == "load_session":
            sid = str(cmd.get("id", ""))
            loaded = load_session(sid)
            if loaded:
                self._session = loaded
                self.emit({"type": "session", "session": self._session})
        elif op == "delete_session":
            sid = str(cmd.get("id", ""))
            delete_session(sid)
            if self._session.get("id") == sid:
                self._new_session()
            else:
                self.emit({"type": "sessions", "sessions": list_sessions()})
        elif op == "set_config":
            updates = cmd.get("updates")
            if isinstance(updates, dict):
                save_config(updates)
                self.emit({"type": "config", "config": public_config()})
        elif op == "set_key":
            prov = str(cmd.get("provider", "gemini"))
            key = str(cmd.get("key", ""))
            save_key(prov, key)
            self.emit({"type": "config", "config": public_config()})
        elif op == "test_connection":
            def tester() -> None:
                res = test_and_list_models(load_config())
                self.emit({"type": "test_result", **res})
            threading.Thread(target=tester, daemon=True).start()
        elif op == "add_memory":
            txt = str(cmd.get("text", "")).strip()
            if txt:
                add_memory(txt)
                self.emit({"type": "memory", "memory": load_memory()})
        elif op == "remove_memory":
            q = str(cmd.get("id") or cmd.get("text") or "").strip()
            if q:
                remove_memory(q)
                self.emit({"type": "memory", "memory": load_memory()})
        elif op == "speak_test":
            cfg = load_config()
            self._voice.speak("Warmind Interface and Neural Node online. All OPTIC systems nominal.", cfg)

    def run(self) -> None:
        self._emit_bootstrap()
        for raw_line in sys.stdin:
            line = raw_line.strip()
            if not line:
                continue
            try:
                cmd = json.loads(line)
                if isinstance(cmd, dict):
                    self.handle_command(cmd)
            except Exception as exc:
                self.emit({"type": "error", "message": f"Invalid command: {exc}"})


if __name__ == "__main__":
    WinnDaemon().run()
