pragma Singleton
import QtQuick

QtObject {
    id: theme

    // Toggleable live via Director or `qs ipc call optic toggleAccent`
    // "cyan" = Optical Ice-Cyan | "amber" = Warm Tungsten Amber
    property string accentMode: "cyan"

    // Surface palette — Monochrome Optical obsidian glass
    readonly property color bgVoid: "#080A0D"
    readonly property color bgGlass: "#C80A0D12"
    readonly property color bgGlassHeavy: "#E6090C11"
    readonly property color bgCard: "#B80F141C"
    readonly property color bgCardHover: "#D9171F2B"
    readonly property color bgOverlay: "#DC07090D"

    // Hairlines & optical grid ticks
    readonly property color borderHairline: "#28E2E8F0"
    readonly property color borderSubtle: "#16E2E8F0"
    readonly property color borderActive: "#8AE2E8F0"
    readonly property color tickDim: "#22E2E8F0"

    // Typography ink
    readonly property color textPrimary: "#EDF2F7"
    readonly property color textSecondary: "#8B98A8"
    readonly property color textMuted: "#526071"

    // Single semantic accent + status tones
    readonly property color accent: accentMode === "amber" ? "#E8B96A" : "#7DD3FC"
    readonly property color accentSoft: accentMode === "amber" ? "#30E8B96A" : "#307DD3FC"
    readonly property color accentGlow: accentMode === "amber" ? "#55E8B96A" : "#557DD3FC"
    readonly property color accentBorder: accentMode === "amber" ? "#AAE8B96A" : "#AA7DD3FC"

    readonly property color warn: "#F59E0B"
    readonly property color crit: "#F43F5E"
    readonly property color ok: "#6EE7B7"

    // Fonts (preinstalled in modules/core/fonts.nix)
    readonly property string fontDisplay: "Public Sans"
    readonly property string fontMono: "Maple Mono"

    // Architectural corner radii (matches Hyprland rounding = 10)
    readonly property int radiusSm: 6
    readonly property int radiusMd: 10
    readonly property int radiusLg: 14

    // Timing curves
    readonly property int animFast: 130
    readonly property int animMed: 210
    readonly property int animSlow: 320

    // Roman numerals for workspace nodes (1-10)
    readonly property var romanNumerals: ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]

    function workspaceLabel(id) {
        if (id >= 1 && id <= romanNumerals.length) {
            return romanNumerals[id - 1];
        }
        return String(id);
    }

    function toggleAccent() {
        accentMode = (accentMode === "cyan") ? "amber" : "cyan";
    }
}
