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
in
{
  home.packages = with pkgs; [
    quickshell
    qt6.qtwayland
    qt6.qtsvg
    opticScanApps
  ];

  # Deploy the OPTIC Hybrid FUI Quickshell configuration to ~/.config/quickshell
  xdg.configFile."quickshell" = {
    source = ./config;
    recursive = true;
  };

  # Make the Monochrome Optical orbital wallpaper immediately available to waypaper / wallpaper-picker
  home.file."Pictures/wallpapers/others/optic_orbital_horizon.jpg".source =
    ../../../wallpapers/optic/orbital_horizon.jpg;
}
