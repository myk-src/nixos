{ pkgs, ... }:
let
  opticScanApps = pkgs.writeScriptBin "optic-scan-apps" ''
    #!${pkgs.python3}/bin/python3
    import glob
    import json
    import os
    import re

    dirs = []
    for p in os.environ.get("XDG_DATA_DIRS", "").split(":"):
        if p:
            dirs.append(os.path.join(p, "applications"))

    home = os.path.expanduser("~")
    user = os.environ.get("USER", "")
    extra = [
        os.path.join(home, ".local/share/applications"),
        os.path.join(home, ".nix-profile/share/applications"),
        f"/etc/profiles/per-user/{user}/share/applications",
        "/run/current-system/sw/share/applications",
        "/var/lib/flatpak/exports/share/applications",
        os.path.join(home, ".local/share/flatpak/exports/share/applications"),
    ]
    for d in extra:
        if d not in dirs:
            dirs.append(d)

    seen = {}
    for d in dirs:
        if not os.path.isdir(d):
            continue
        for path in glob.glob(os.path.join(d, "*.desktop")):
            try:
                in_entry = False
                data = {}
                with open(path, "r", errors="ignore") as f:
                    for line in f:
                        s = line.strip()
                        if not s or s.startswith("#"):
                            continue
                        if s.startswith("["):
                            in_entry = (s == "[Desktop Entry]")
                            continue
                        if not in_entry or "=" not in s:
                            continue
                        k, v = s.split("=", 1)
                        if k not in data:
                            data[k] = v
                if data.get("Type") != "Application":
                    continue
                if data.get("NoDisplay", "").lower() == "true":
                    continue
                if data.get("Hidden", "").lower() == "true":
                    continue
                name = data.get("Name", "").strip()
                ex = data.get("Exec", "").strip()
                if not name or not ex:
                    continue
                ex_clean = re.sub(r"%[fFuUdDnNickvm]", "", ex).strip()
                key = name.lower()
                if key not in seen:
                    seen[key] = {
                        "name": name,
                        "sub": data.get("GenericName") or data.get("Comment") or "",
                        "icon": data.get("Icon", ""),
                        "execCmd": ex_clean,
                        "terminal": data.get("Terminal", "").lower() == "true",
                        "keywords": data.get("Keywords", ""),
                        "desktopId": os.path.basename(path)[:-8],
                    }
            except Exception:
                pass

    print(json.dumps(sorted(seen.values(), key=lambda x: x["name"].lower())))
  '';

  opticKillActive = pkgs.writeShellScriptBin "optic-killactive" ''
    # Guard Super+Q so it never kills Quickshell or closes windows behind an open OPTIC overlay.
    if ${pkgs.procps}/bin/pgrep -x quickshell >/dev/null 2>&1 || ${pkgs.procps}/bin/pgrep -f '[.]quickshell-wrapped' >/dev/null 2>&1; then
      overlay_open="$(${pkgs.coreutils}/bin/timeout 0.25 ${pkgs.quickshell}/bin/qs ipc call optic isOverlayOpen 2>/dev/null | ${pkgs.coreutils}/bin/tr -d '[:space:]' || true)"
      if [ "$overlay_open" = "true" ]; then
        exit 0
      fi
    fi

    active_json="$(hyprctl activewindow -j 2>/dev/null || true)"
    if [ -z "$active_json" ]; then
      exit 0
    fi

    addr="$(printf '%s' "$active_json" | ${pkgs.jq}/bin/jq -r '.address // ""' 2>/dev/null || true)"
    if [ -z "$addr" ] || [ "$addr" = "null" ]; then
      exit 0
    fi

    win_meta="$(printf '%s' "$active_json" | ${pkgs.jq}/bin/jq -r '(.class // "") + "|" + (.initialClass // "") + "|" + (.title // "")' 2>/dev/null || true)"
    case "''${win_meta,,}" in
      *w.i.n.n.*)
        exec ${pkgs.quickshell}/bin/qs ipc call optic closeWinn
        ;;
      *quickshell*|*optic-*)
        exit 0
        ;;
    esac

    # Close ONLY the verified non-Quickshell toplevel window by exact address so Hyprland
    # never routes killactive to a layer-shell surface.
    exec hyprctl dispatch closewindow "address:$addr"
  '';

  winnPython = pkgs.python3.withPackages (ps: [ ps.edge-tts ]);

  winnBrain = pkgs.writeShellScriptBin "winn-brain" ''
    export PATH="${pkgs.lib.makeBinPath [
      pkgs.python3Packages.edge-tts
      pkgs.mpv
      pkgs.espeak-ng
      pkgs.libqalculate
      pkgs.pipewire
      pkgs.ffmpeg
      pkgs.playerctl
      pkgs.pamixer
      pkgs.libnotify
      pkgs.fd
      pkgs.gtrash
    ]}:$PATH"
    exec ${winnPython}/bin/python3 -B "$HOME/.config/quickshell/winn/winn_core.py" "$@"
  '';

  opticCavaStream = pkgs.writeShellScriptBin "optic-cava-stream" ''
    cfg="''${XDG_RUNTIME_DIR:-/tmp}/optic-cava-raw.conf"
    cat > "$cfg" <<'EOF'
[general]
framerate = 30
bars = 24
autosens = 1
sleep_timer = 0

[output]
method = raw
raw_target = /dev/stdout
data_format = ascii
ascii_max_range = 100
bar_delimiter = 59
frame_delimiter = 10

[smoothing]
monstercat = 1
waves = 0
noise_reduction = 55
EOF
    exec ${pkgs.cava}/bin/cava -p "$cfg" 2>/dev/null
  '';

  opticListWallpapers = pkgs.writeScriptBin "optic-list-wallpapers" ''
    #!${pkgs.python3}/bin/python3
    import json
    import os

    home = os.path.expanduser("~")
    wp_dir = os.path.join(home, "Pictures", "wallpapers", "optic")
    if not os.path.isdir(wp_dir):
        wp_dir = os.path.join(home, "Pictures", "wallpapers", "others")

    cur_link = os.path.join(home, "Pictures", "wallpapers", "wallpaper")
    active_real = os.path.realpath(cur_link) if os.path.exists(cur_link) else ""

    exts = (".png", ".jpg", ".jpeg", ".webp")
    items = []
    if os.path.isdir(wp_dir):
        for fname in sorted(os.listdir(wp_dir)):
            if not fname.lower().endswith(exts):
                continue
            full = os.path.join(wp_dir, fname)
            if not os.path.isfile(full):
                continue
            stem = os.path.splitext(fname)[0]
            label = stem.replace("_", " ").replace("-", " ").upper()
            items.append({
                "name": fname,
                "label": label,
                "path": full,
                "active": os.path.realpath(full) == active_real,
            })

    print(json.dumps(items))
  '';
in
{
  home.packages = with pkgs; [
    quickshell
    qt6.qtwayland
    qt6.qtsvg
    libqalculate
    espeak-ng
    python3Packages.edge-tts
    opticScanApps
    opticKillActive
    opticCavaStream
    opticListWallpapers
    winnBrain
  ];

  # Deploy the OPTIC Hybrid FUI Quickshell configuration to ~/.config/quickshell
  xdg.configFile."quickshell" = {
    source = ./config;
    recursive = true;
  };

  # Deploy curated renamed OPTIC wallpaper collection to ~/Pictures/wallpapers/optic
  home.file."Pictures/wallpapers/optic" = {
    source = ../../../wallpapers/optic;
    recursive = true;
  };
}
