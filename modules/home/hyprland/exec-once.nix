{ lib, host, ... }:
{
  wayland.windowManager.hyprland.settings.exec-once = [
    # "hash dbus-update-activation-environment 2>/dev/null"
    "dbus-update-activation-environment --all --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP"
    "systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP"

    # Start GNOME Keyring before hyprlock so pam_gnome_keyring unlocks the login keyring
    # when you unlock on boot, then launch keyring-dependent apps (Chrome, nm-applet) afterward.
    "sh -c 'eval \"$(gnome-keyring-daemon --start --components=pkcs11,secrets,ssh 2>/dev/null)\" || true; export GNOME_KEYRING_CONTROL SSH_AUTH_SOCK; dbus-update-activation-environment --systemd GNOME_KEYRING_CONTROL SSH_AUTH_SOCK 2>/dev/null || true; hyprlock && (hyprctl dispatch exec \"[workspace 1 silent] google-chrome\"; hyprctl dispatch exec \"nm-applet\")'"

    "poweralertd &"
    "wl-clip-persist --clipboard both &"
    "wl-paste --watch cliphist store &"
    "quickshell &"
    "udiskie --automount --notify --smart-tray &"
    "hyprctl setcursor Bibata-Modern-Ice 24 &"
    "init-wallpaper &"

    # only start monitor watching screen on laptop
    "${if (host == "p14s" || host == "laptop") then "monitor-watcher &" else ""}"

    "ghostty --gtk-single-instance=true --quit-after-last-window-closed=false --initial-window=false"
    "[workspace 2 silent] ghostty -e zsh -ic 'fetch; exec zsh'"
  ];
}
