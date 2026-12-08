pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// W.I.N.N. (Warmind Interface & Neural Node) persistent daemon client
Scope {
    id: winn

    property bool ready: false
    property string orbState: "idle"          // "idle" | "listening" | "thinking" | "executing" | "speaking"
    property string stateDetail: "WARMIND READY"
    property real audioLevel: 0.0
    property bool busy: orbState === "thinking" || orbState === "executing"
    property bool listening: orbState === "listening"
    property bool speaking: orbState === "speaking"

    property var config: ({
        provider: "gemini",
        gemini_model: "gemini-2.5-flash-lite",
        ollama_url: "http://localhost:11434",
        ollama_model: "llama3.2",
        openai_url: "http://localhost:1234/v1",
        openai_model: "",
        stt_url: "",
        speak: false,
        voice: "en-GB-RyanNeural",
        persona: "",
        has_gemini_key: false,
        has_openai_key: false
    })

    property string activeSessionId: ""
    property string activeSessionTitle: "NEW SESSION"
    property var messages: []
    property var sessions: []
    property var memory: []
    property var timers: []
    property var liveTools: []

    property var availableModels: []
    property bool testingConnection: false
    property var testStatus: ({ ok: false, message: "", error: "", latency_ms: 0 })
    property string errorBanner: ""
    property string lastUserPrompt: ""

    readonly property var lastAssistantMessage: {
        for (var i = messages.length - 1; i >= 0; i--) {
            if (messages[i] && messages[i].role === "assistant") {
                return messages[i];
            }
        }
        return null;
    }

    readonly property string activeBrainSummary: {
        var p = (config.provider || "gemini").toLowerCase();
        if (p === "gemini") return "GEMINI // " + (config.gemini_model || "flash-lite");
        if (p === "ollama") return "OLLAMA // " + (config.ollama_model || "local");
        if (p === "openai") return "HOMELAB // " + (config.openai_model || "openai-api");
        return "OFFLINE // INSTANT";
    }

    function _sendRpc(obj) {
        if (!brainProc.running) {
            brainProc.running = true;
            return;
        }
        brainProc.write(JSON.stringify(obj) + "\n");
    }

    function sendMessage(rawText) {
        var txt = (rawText || "").trim();
        if (txt.length === 0) return;

        errorBanner = "";
        liveTools = [];
        lastUserPrompt = txt;

        var isSlashReset = txt.toLowerCase().indexOf("/new") === 0 || txt.toLowerCase().indexOf("/clear") === 0;
        var isSecret = txt.toLowerCase().indexOf("/key ") === 0;
        if (!isSlashReset) {
            var next = messages.slice();
            next.push({
                role: "user",
                text: isSecret ? "/key ••••••••" : txt,
                ts: Math.floor(Date.now() / 1000)
            });
            messages = next;
        }

        _sendRpc({ op: "send", text: txt });
    }

    function stop() {
        _sendRpc({ op: "stop" });
    }

    function toggleVoice() {
        errorBanner = "";
        _sendRpc({ op: "voice_toggle" });
    }

    function newSession() {
        errorBanner = "";
        liveTools = [];
        _sendRpc({ op: "new_session" });
    }

    function loadSession(id) {
        errorBanner = "";
        liveTools = [];
        _sendRpc({ op: "load_session", id: id });
    }

    function deleteSession(id) {
        _sendRpc({ op: "delete_session", id: id });
    }

    function updateConfig(updates) {
        _sendRpc({ op: "set_config", updates: updates });
    }

    function saveApiKey(provider, key) {
        _sendRpc({ op: "set_key", provider: provider, key: key });
    }

    function testConnection() {
        testingConnection = true;
        errorBanner = "";
        _sendRpc({ op: "test_connection" });
    }

    function addMemory(text) {
        _sendRpc({ op: "add_memory", text: text });
    }

    function removeMemory(idOrText) {
        _sendRpc({ op: "remove_memory", id: idOrText });
    }

    function testSpeech() {
        _sendRpc({ op: "speak_test" });
    }

    function _handleEvent(ev) {
        var t = ev.type;
        if (t === "ready") {
            ready = true;
            if (ev.config) config = ev.config;
            if (ev.session) {
                activeSessionId = ev.session.id || "";
                activeSessionTitle = ev.session.title || "NEW SESSION";
                messages = ev.session.messages || [];
            }
            if (ev.sessions) sessions = ev.sessions;
            if (ev.memory) memory = ev.memory;
            if (ev.timers) timers = ev.timers;
            orbState = "idle";
            stateDetail = "WARMIND READY";
        } else if (t === "state") {
            orbState = ev.state || "idle";
            stateDetail = ev.detail || (orbState === "idle" ? "WARMIND READY" : orbState.toUpperCase());
        } else if (t === "audio_level") {
            audioLevel = Math.max(0.0, Math.min(1.0, Number(ev.level) || 0.0));
        } else if (t === "voice_transcript") {
            if (ev.text) {
                var arr = messages.slice();
                arr.push({
                    role: "user",
                    text: ev.text,
                    ts: Math.floor(Date.now() / 1000)
                });
                messages = arr;
            }
        } else if (t === "tool_start") {
            var lt = liveTools.slice();
            lt.push({ name: ev.name || "tool", done: false, ok: true, summary: "running..." });
            liveTools = lt;
        } else if (t === "tool_done") {
            var lt2 = liveTools.slice();
            var updated = false;
            for (var i = lt2.length - 1; i >= 0; i--) {
                if (lt2[i].name === ev.name && !lt2[i].done) {
                    lt2[i] = { name: ev.name, done: true, ok: !!ev.ok, summary: ev.summary || "" };
                    updated = true;
                    break;
                }
            }
            if (!updated) {
                lt2.push({ name: ev.name || "tool", done: true, ok: !!ev.ok, summary: ev.summary || "" });
            }
            liveTools = lt2;
        } else if (t === "message") {
            if (ev.message) {
                var mlist = messages.slice();
                mlist.push(ev.message);
                messages = mlist;
            }
            liveTools = [];
        } else if (t === "session") {
            if (ev.session) {
                activeSessionId = ev.session.id || "";
                activeSessionTitle = ev.session.title || "NEW SESSION";
                messages = ev.session.messages || [];
            }
            liveTools = [];
        } else if (t === "sessions") {
            sessions = ev.sessions || [];
        } else if (t === "config") {
            if (ev.config) config = ev.config;
        } else if (t === "memory") {
            memory = ev.memory || [];
        } else if (t === "timers" || t === "timer_fired") {
            timers = ev.timers || [];
        } else if (t === "test_result") {
            testingConnection = false;
            availableModels = ev.models || [];
            testStatus = {
                ok: !!ev.ok,
                message: ev.message || "",
                error: ev.error || "",
                latency_ms: ev.latency_ms || 0
            };
        } else if (t === "error") {
            errorBanner = ev.message || "Unknown W.I.N.N. error";
            testingConnection = false;
        }
    }

    // Countdown tick for displayed active timers
    Timer {
        interval: 1000
        running: winn.timers && winn.timers.length > 0
        repeat: true
        onTriggered: {
            var next = [];
            for (var i = 0; i < winn.timers.length; i++) {
                var tm = winn.timers[i];
                var rem = (tm.remaining_s || 0) - 1;
                if (rem > 0) {
                    next.push({ id: tm.id, label: tm.label, remaining_s: rem });
                }
            }
            winn.timers = next;
        }
    }

    Process {
        id: brainProc
        command: ["winn-brain"]
        running: true
        stdinEnabled: true

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => {
                var line = (data || "").trim();
                if (!line) return;
                try {
                    var ev = JSON.parse(line);
                    winn._handleEvent(ev);
                } catch (e) {}
            }
        }

        onExited: (code, status) => {
            winn.ready = false;
            winn.orbState = "idle";
            restartTimer.restart();
        }
    }

    Timer {
        id: restartTimer
        interval: 2000
        repeat: false
        onTriggered: {
            if (!brainProc.running) {
                brainProc.running = true;
            }
        }
    }
}
