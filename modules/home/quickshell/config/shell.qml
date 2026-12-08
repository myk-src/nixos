//@ pragma IconTheme Papirus-Dark
import QtQuick
import Quickshell
import Quickshell.Io
import "theme"
import "services"
import "modules"

// OPTIC // Hybrid FUI Shell
// Destiny restraint + JARVIS optical telemetry + Tactical AR radial wheel
ShellRoot {
    id: root

    // Per-monitor ambient top telemetry rail
    Variants {
        model: Quickshell.screens
        HudBar {
            required property var modelData
            screen: modelData
        }
    }

    // Per-monitor click-through optical edge tick-rulers
    Variants {
        model: Quickshell.screens
        EdgeRuler {
            required property var modelData
            screen: modelData
        }
    }

    // Primary interactive overlays & HUD surfaces
    DirectorOverlay {}
    RadialWheel {}
    CalendarPopup {}
    WallpaperPicker {}
    WinnWindow {}
    OpticalOsd {}
    NotificationToasts {}

    // IPC endpoints invoked by Hyprland binds (`qs ipc call optic <fn>`)
    IpcHandler {
        target: "optic"

        function toggleDirector(): void {
            SystemState.toggleDirector(false);
        }

        function openLauncher(): void {
            SystemState.toggleDirector(true);
        }

        function toggleWheel(): void {
            SystemState.toggleWheel();
        }

        function toggleCalendar(): void {
            SystemState.toggleCalendar();
        }

        function toggleWallpapers(): void {
            SystemState.toggleWallpapers();
        }

        function toggleWinn(): void {
            SystemState.toggleWinn();
        }

        function openWinn(): void {
            SystemState.openWinn();
        }

        function closeWinn(): void {
            SystemState.closeWinn();
        }

        function winnVoiceToggle(): void {
            if (!SystemState.winnOpen) {
                SystemState.openWinn();
            }
            WinnService.toggleVoice();
        }

        function toggleBar(): void {
            SystemState.barVisible = !SystemState.barVisible;
        }

        function toggleRulers(): void {
            SystemState.edgeRulersVisible = !SystemState.edgeRulersVisible;
        }

        function toggleAccent(): void {
            Theme.toggleAccent();
        }

        function setAccent(mode: string): void {
            Theme.setAccent(mode);
        }

        function toggleDnd(): void {
            NotifService.toggleDnd();
        }

        function osdVolume(delta: int): void {
            SystemState.adjustVolume(delta);
        }

        function osdMute(): void {
            SystemState.toggleMute();
        }

        function osdMicMute(): void {
            SystemState.toggleMicMute();
        }

        function osdBrightness(delta: int): void {
            SystemState.adjustBrightness(delta);
        }

        function osdBrightnessSet(pct: int): void {
            SystemState.setBrightness(pct);
        }

        function cyclePowerProfile(): void {
            SystemState.cyclePowerProfile();
        }

        function isOverlayOpen(): bool {
            return SystemState.directorOpen || SystemState.wheelOpen || SystemState.calendarOpen || SystemState.wallpaperOpen;
        }
    }
}
