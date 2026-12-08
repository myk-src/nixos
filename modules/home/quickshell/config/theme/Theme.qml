pragma Singleton
import QtQuick

QtObject {
    id: theme

    // Curated Monochrome Optical palettes — toggleable live in Director or `qs ipc call optic toggleAccent`
    // Modes: "cyan" | "amber" | "bi" | "trans" | "emerald" | "crimson"
    property string accentMode: "trans"

    readonly property var palettes: ({
        "cyan": {
            label: "CYAN",
            primary: "#7DD3FC",
            mid: "#BAE6FD",
            end: "#CBD5E1",
            soft: "#287DD3FC",
            glow: "#487DD3FC",
            border: "#997DD3FC",
            isGradient: false,
            hyprBorder: "rgba(7dd3fccc) rgba(edf2f744) 45deg"
        },
        "amber": {
            label: "TUNGSTEN",
            primary: "#E8B96A",
            mid: "#F0CFA0",
            end: "#CBD5E1",
            soft: "#28E8B96A",
            glow: "#48E8B96A",
            border: "#99E8B96A",
            isGradient: false,
            hyprBorder: "rgba(e8b96acc) rgba(f3dfc144) 45deg"
        },
        "bi": {
            label: "DUSK",
            // Editorial muted twilight magenta -> lavender -> optical sapphire blue
            primary: "#E05A9E",
            mid: "#9B72CF",
            end: "#4F86F7",
            soft: "#2A9B72CF",
            glow: "#44E05A9E",
            border: "#AA9B72CF",
            isGradient: true,
            hyprBorder: "rgba(e05a9edd) rgba(9b72cfcc) rgba(4f86f7dd) 45deg"
        },
        "trans": {
            label: "PRISM",
            // Optical glass prism refraction: glacial blue -> pearl white -> quartz pink
            primary: "#72C8F8",
            mid: "#EDF2F7",
            end: "#F29CC0",
            soft: "#2672C8F8",
            glow: "#44F29CC0",
            border: "#AAF29CC0",
            isGradient: true,
            hyprBorder: "rgba(72c8f8dd) rgba(edf2f7cc) rgba(f29cc0dd) 45deg"
        },
        "emerald": {
            label: "PHOSPHOR",
            primary: "#6EE7B7",
            mid: "#5EEAD4",
            end: "#CBD5E1",
            soft: "#286EE7B7",
            glow: "#486EE7B7",
            border: "#996EE7B7",
            isGradient: false,
            hyprBorder: "rgba(6ee7b7cc) rgba(5eead444) 45deg"
        },
        "crimson": {
            label: "SIGNAL",
            primary: "#F4607A",
            mid: "#C8B6C0",
            end: "#94A3B8",
            soft: "#28F4607A",
            glow: "#48F4607A",
            border: "#99F4607A",
            isGradient: false,
            hyprBorder: "rgba(f4607acc) rgba(edf2f744) 45deg"
        }
    })

    readonly property var paletteOrder: ["cyan", "amber", "bi", "trans", "emerald", "crimson"]
    readonly property var currentPalette: palettes[accentMode] || palettes["cyan"]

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

    // Active semantic accent + gradient stops
    readonly property color accent: currentPalette.primary
    readonly property color accentMid: currentPalette.mid
    readonly property color accentEnd: currentPalette.end
    readonly property color accentSoft: currentPalette.soft
    readonly property color accentGlow: currentPalette.glow
    readonly property color accentBorder: currentPalette.border
    readonly property bool isGradient: currentPalette.isGradient
    readonly property string accentLabel: currentPalette.label
    readonly property string hyprBorderSpec: currentPalette.hyprBorder

    readonly property color warn: "#F59E0B"
    readonly property color crit: "#F43F5E"
    readonly property color ok: "#6EE7B7"

    // Fonts (preinstalled in modules/core/fonts.nix)
    readonly property string fontDisplay: "Space Grotesk"
    readonly property string fontMono: "CommitMono"

    // Architectural corner radii (matches Hyprland rounding = 10)
    readonly property int radiusSm: 6
    readonly property int radiusMd: 10
    readonly property int radiusLg: 14

    // Timing curves
    readonly property int animFast: 140
    readonly property int animMed: 230
    readonly property int animSlow: 340

    // Roman numerals for workspace nodes (1-10)
    readonly property var romanNumerals: ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]

    function workspaceLabel(id) {
        if (id >= 1 && id <= romanNumerals.length) {
            return romanNumerals[id - 1];
        }
        return String(id);
    }

    // Smoothly interpolate across the 3-stop palette for t in [0..1]
    function gradientAt(t) {
        var clamped = Math.max(0, Math.min(1, t));
        if (!isGradient) return accent;
        if (clamped <= 0.5) {
            var k1 = clamped * 2.0;
            return Qt.rgba(
                accent.r + (accentMid.r - accent.r) * k1,
                accent.g + (accentMid.g - accent.g) * k1,
                accent.b + (accentMid.b - accent.b) * k1,
                1.0
            );
        } else {
            var k2 = (clamped - 0.5) * 2.0;
            return Qt.rgba(
                accentMid.r + (accentEnd.r - accentMid.r) * k2,
                accentMid.g + (accentEnd.g - accentMid.g) * k2,
                accentMid.b + (accentEnd.b - accentMid.b) * k2,
                1.0
            );
        }
    }

    function setAccent(mode) {
        if (palettes[mode]) {
            accentMode = mode;
        }
    }

    function toggleAccent() {
        var idx = paletteOrder.indexOf(accentMode);
        accentMode = paletteOrder[(idx + 1) % paletteOrder.length];
    }
}
