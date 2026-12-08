{ ... }:
{
  wayland.windowManager.hyprland.settings = {
    windowrule = [
      "match:class ^(imv)$, float on"
      "match:class ^(mpv)$, float on"
      "match:class ^(zenity)$, float on"
      "match:class ^(waypaper)$, float on"
      "match:class ^(.sameboy-wrapped)$, float on"
      "match:class ^(org.gnome.Calculator)$, float on"
      "match:class ^(org.gnome.FileRoller)$, float on"
      "match:class ^(org.pulseaudio.pavucontrol)$, float on"

      "match:class ^(rofi)$, pin on"
      "match:class ^(waypaper)$, pin on"

      "match:class ^(Aseprite)$, tile on"

      "match:class ^(zenity)$, size 850 500"

      "match:title ^(Volume Control)$, size 700 450"
      "match:title ^(Volume Control)$, move 40 55%"

      "match:title ^(Picture-in-Picture)$, pin on"
      "match:title ^(Picture-in-Picture)$, float on"

      "match:title ^(W\\.I\\.N\\.N\\.)$, float on"
      "match:title ^(W\\.I\\.N\\.N\\.)$, center on"

      "match:class ^(zen-beta)$, workspace 1"
      "match:class ^(codium)$, workspace 3"
      "match:class ^(Gimp-2.10)$, workspace 4"
      "match:class ^(Aseprite)$, workspace 4"
      "match:class ^(Audacious)$, workspace 5"
      "match:class ^(spotify)$, workspace 5"
      "match:class ^(com.obsproject.Studio)$, workspace 8"
      "match:class ^(discord)$, workspace 10"
      "match:class ^(WebCord)$, workspace 10"
      "match:class ^(vesktop)$, workspace 10"

      "match:class ^(mpv)$, idle_inhibit focus"
      "match:class ^(zen-beta)$, match:title ^(.*YouTube.*)$, idle_inhibit focus"
      "match:class ^(zen)$, idle_inhibit fullscreen"

      "match:class ^(xdg-desktop-portal-gtk)$, dim_around on"
    ];

    layerrule = [
      "match:namespace rofi, dim_around on"
      "match:namespace optic-bar, blur on"
      "match:namespace optic-bar, ignore_alpha 0.2"
      "match:namespace optic-director, blur on"
      "match:namespace optic-director, ignore_alpha 0.1"
      "match:namespace optic-wheel, blur on"
      "match:namespace optic-wheel, ignore_alpha 0.2"
      "match:namespace optic-calendar, blur on"
      "match:namespace optic-calendar, ignore_alpha 0.2"
      "match:namespace optic-osd, blur on"
      "match:namespace optic-osd, ignore_alpha 0.2"
      "match:namespace optic-notifications, blur on"
      "match:namespace optic-notifications, ignore_alpha 0.2"
    ];
  };
}
