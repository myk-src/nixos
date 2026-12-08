"""Voice input (Push-to-Talk STT) and neural speech output (TTS) for W.I.N.N."""

from __future__ import annotations

import math
import os
import re
import shutil
import struct
import subprocess
import tempfile
import threading
import time
import urllib.request
from pathlib import Path
from typing import Any, Callable

from winn_providers import transcribe_audio_gemini
from winn_storage import get_api_key


def _clean_for_speech(text: str) -> str:
    s = re.sub(r"```[\s\S]*?```", " code snippet. ", text)
    s = re.sub(r"`([^`]+)`", r"\1", s)
    s = re.sub(r"https?://\S+", "link", s)
    s = re.sub(r"[*_#>~|•]+", " ", s)
    s = re.sub(r"\s+", " ", s).strip()
    return s[:650]


class VoiceEngine:
    """Manages Push-to-Talk microphone capture and TTS playback with orb telemetry."""

    def __init__(self, emit: Callable[[dict[str, Any]], None]) -> None:
        self._emit = emit
        self._rec_proc: subprocess.Popen[bytes] | None = None
        self._rec_path: Path | None = None
        self._rec_stop = threading.Event()
        self._tts_proc: subprocess.Popen[bytes] | None = None
        self._tts_stop = threading.Event()
        self._lock = threading.Lock()

    @property
    def is_recording(self) -> bool:
        with self._lock:
            return self._rec_proc is not None and self._rec_proc.poll() is None

    def stop_tts(self) -> None:
        self._tts_stop.set()
        with self._lock:
            proc = self._tts_proc
            self._tts_proc = None
        if proc and proc.poll() is None:
            try:
                proc.terminate()
            except Exception:
                pass
        self._emit({"type": "audio_level", "level": 0.0})

    def speak(self, text: str, cfg: dict[str, Any]) -> None:
        cleaned = _clean_for_speech(text)
        if not cleaned:
            return
        self.stop_tts()
        self._tts_stop.clear()

        def worker() -> None:
            tmp_mp3: Path | None = None
            try:
                self._emit({"type": "state", "state": "speaking", "detail": "VOCALIZING"})
                voice = str(cfg.get("voice") or "en-GB-RyanNeural")

                use_edge = voice != "espeak-ng" and shutil.which("edge-tts") and shutil.which("mpv")
                if use_edge:
                    fd, raw_path = tempfile.mkstemp(prefix="winn-tts-", suffix=".mp3")
                    os.close(fd)
                    tmp_mp3 = Path(raw_path)
                    gen = subprocess.run(
                        ["edge-tts", "--voice", voice, "--text", cleaned, "--write-media", str(tmp_mp3)],
                        capture_output=True,
                        timeout=15,
                    )
                    if gen.returncode == 0 and tmp_mp3.exists() and tmp_mp3.stat().st_size > 200 and not self._tts_stop.is_set():
                        proc = subprocess.Popen(
                            ["mpv", "--no-video", "--really-quiet", "--no-terminal", str(tmp_mp3)],
                            stdout=subprocess.DEVNULL,
                            stderr=subprocess.DEVNULL,
                        )
                        with self._lock:
                            self._tts_proc = proc
                        self._drive_speech_envelope(proc)
                        return

                # Offline fallback via espeak-ng
                if shutil.which("espeak-ng") and not self._tts_stop.is_set():
                    proc = subprocess.Popen(
                        ["espeak-ng", "-s", "168", "-p", "44", cleaned],
                        stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL,
                    )
                    with self._lock:
                        self._tts_proc = proc
                    self._drive_speech_envelope(proc)
            except Exception:
                pass
            finally:
                with self._lock:
                    self._tts_proc = None
                if tmp_mp3 and tmp_mp3.exists():
                    try:
                        tmp_mp3.unlink()
                    except Exception:
                        pass
                self._emit({"type": "audio_level", "level": 0.0})
                self._emit({"type": "state", "state": "idle", "detail": "STANDBY"})

        threading.Thread(target=worker, daemon=True).start()

    def _drive_speech_envelope(self, proc: subprocess.Popen[bytes]) -> None:
        t0 = time.monotonic()
        while proc.poll() is None and not self._tts_stop.is_set():
            dt = time.monotonic() - t0
            # Natural cadence envelope while speech plays
            lvl = 0.35 + 0.30 * abs(math.sin(dt * 8.5)) + 0.22 * abs(math.sin(dt * 14.3 + 0.7))
            self._emit({"type": "audio_level", "level": min(1.0, round(lvl, 3))})
            time.sleep(0.05)

    def start_recording(self) -> bool:
        self.stop_tts()
        with self._lock:
            if self._rec_proc is not None and self._rec_proc.poll() is None:
                return False

        fd, wav_raw = tempfile.mkstemp(prefix="winn-ptt-", suffix=".wav")
        os.close(fd)
        wav_path = Path(wav_raw)

        if shutil.which("pw-record"):
            cmd = ["pw-record", "--rate", "16000", "--channels", "1", "--format", "s16", str(wav_path)]
        elif shutil.which("ffmpeg"):
            cmd = ["ffmpeg", "-y", "-f", "pulse", "-i", "default", "-ar", "16000", "-ac", "1", "-c:a", "pcm_s16le", str(wav_path)]
        else:
            self._emit({"type": "error", "message": "No audio recorder found (need pw-record or ffmpeg)."})
            return False

        try:
            proc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except Exception as exc:
            self._emit({"type": "error", "message": f"Mic capture failed: {exc}"})
            return False

        self._rec_stop.clear()
        with self._lock:
            self._rec_proc = proc
            self._rec_path = wav_path

        self._emit({"type": "state", "state": "listening", "detail": "AUDIO LINK OPEN"})
        threading.Thread(target=self._meter_wav_loop, args=(wav_path, proc), daemon=True).start()
        return True

    def _meter_wav_loop(self, wav_path: Path, proc: subprocess.Popen[bytes]) -> None:
        """Tail PCM frames from the growing WAV file to compute live mic RMS level."""
        last_pos = 44
        while proc.poll() is None and not self._rec_stop.is_set():
            try:
                sz = wav_path.stat().st_size
                if sz > last_pos + 320:
                    with open(wav_path, "rb") as f:
                        f.seek(max(44, sz - 1600))
                        chunk = f.read(1600)
                    last_pos = sz
                    n = len(chunk) // 2
                    if n > 0:
                        samples = struct.unpack(f"<{n}h", chunk[: n * 2])
                        rms = math.sqrt(sum(s * s for s in samples) / n) / 32768.0
                        lvl = min(1.0, rms * 7.5)
                        self._emit({"type": "audio_level", "level": round(lvl, 3)})
            except Exception:
                pass
            time.sleep(0.05)

    def stop_recording_and_transcribe(self, cfg: dict[str, Any]) -> str | None:
        self._rec_stop.set()
        with self._lock:
            proc = self._rec_proc
            wav_path = self._rec_path
            self._rec_proc = None
            self._rec_path = None

        self._emit({"type": "audio_level", "level": 0.0})
        if proc and proc.poll() is None:
            try:
                proc.terminate()
                proc.wait(timeout=2.0)
            except Exception:
                try:
                    proc.kill()
                except Exception:
                    pass

        if not wav_path or not wav_path.exists():
            return None

        try:
            wav_bytes = wav_path.read_bytes()
        finally:
            try:
                wav_path.unlink()
            except Exception:
                pass

        if len(wav_bytes) < 2000:
            return None

        self._emit({"type": "state", "state": "thinking", "detail": "TRANSCRIBING VOICE"})

        # 1. Optional custom OpenAI-compatible Whisper endpoint (e.g. Mac Mini homelab)
        stt_url = (cfg.get("stt_url") or "").strip()
        if stt_url:
            text = _transcribe_whisper_http(stt_url, wav_bytes, get_api_key("openai"))
            if text:
                return text

        # 2. Gemini native multimodal audio transcription (zero local model needed!)
        text = transcribe_audio_gemini(cfg, wav_bytes)
        if text:
            return text

        return None


def _transcribe_whisper_http(url: str, wav_bytes: bytes, api_key: str) -> str | None:
    """Multipart upload to an OpenAI-compatible /v1/audio/transcriptions server."""
    boundary = "----WINNAudioBoundary7e9a"
    body = (
        f"--{boundary}\r\n"
        f'Content-Disposition: form-data; name="model"\r\n\r\n'
        f"whisper-1\r\n"
        f"--{boundary}\r\n"
        f'Content-Disposition: form-data; name="file"; filename="voice.wav"\r\n'
        f"Content-Type: audio/wav\r\n\r\n"
    ).encode("utf-8") + wav_bytes + f"\r\n--{boundary}--\r\n".encode("utf-8")

    headers = {"Content-Type": f"multipart/form-data; boundary={boundary}"}
    if api_key:
        headers["Authorization"] = f"Bearer {api_key}"

    req = urllib.request.Request(url, data=body, headers=headers, method="POST")
    try:
        import json
        with urllib.request.urlopen(req, timeout=25) as resp:
            data = json.loads(resp.read().decode("utf-8", errors="replace"))
        return str(data.get("text", "")).strip() or None
    except Exception:
        return None
