{ ... }:
{
  wayland.windowManager.hyprland.settings = {
    "$mod" = "SUPER";

    input = {
      kb_layout = "us,fr";
      kb_options = "grp:alt_caps_toggle";

      repeat_delay = 300;
      numlock_by_default = true;

      follow_mouse = 0;
      mouse_refocus = 0;
      float_switch_override_focus = 0;

      touchpad = {
        disable_while_typing = false;
        natural_scroll = true;
      };
    };

    general = {
      layout = "dwindle";

      gaps_in = 6;
      gaps_out = 12;
      border_size = 1;

      # OPTIC Prism hairline framing (synced live with Quickshell palette)
      "col.active_border" = "rgba(72c8f8dd) rgba(edf2f7cc) rgba(f29cc0dd) 45deg";
      "col.inactive_border" = "rgba(edf2f71a)";
    };

    misc = {
      disable_hyprland_logo = true;
      disable_splash_rendering = true;
      force_default_wallpaper = 0;

      # Prevent NVIDIA 595 intermittent black-frame flashes on G-SYNC / high-Hz DP monitors
      vrr = 0;

      allow_session_lock_restore = true;
      key_press_enables_dpms = true;
      mouse_move_enables_dpms = true;

      focus_on_activate = true;
      middle_click_paste = false;

      disable_autoreload = false;
    };

    render = {
      # Disable direct scanout to avoid NVIDIA 595 + Hyprland fullscreen/video black flashes
      direct_scanout = 0;
    };

    cursor = {
      # Software cursors avoid NVIDIA multi-monitor (144Hz + 60Hz) plane commit glitches
      no_hardware_cursors = 1;
    };

    opengl = {
      nvidia_anti_flicker = true;
    };

    dwindle = {
      force_split = 2;
      preserve_split = true;
      use_active_for_splits = true;
    };

    master = {
      new_status = "master";
    };

    decoration = {
      rounding = 10;
      rounding_power = 2.0;

      blur = {
        enabled = true;

        size = 6;
        noise = 0.015;
        passes = 3;
        contrast = 1.05;
        brightness = 0.88;

        xray = false;
      };

      shadow = {
        enabled = true;

        range = 24;
        render_power = 3;

        offset = "0 4";
        color = "rgba(05070a88)";
      };
    };

    animations = {
      enabled = true;

      bezier = [
        "opticWhip,   0.05, 0.9, 0.1, 1.0"
        "opticExpo,   0.16, 1, 0.3, 1"
        "opticDecel,  0.22, 1, 0.36, 1"
        "linear,      0, 0, 1, 1"
      ];

      animation = [
        # name, enable, speed, curve, style

        # Windows — holographic snap-in & precision glide
        "windowsIn,   1, 3.2, opticWhip,  popin 84%"
        "windowsOut,  1, 2.2, opticDecel, popin 88%"
        "windowsMove, 1, 3.0, opticWhip,  slide"

        # Layers (Quickshell overlays / Director / Radial Wheel / Calendar)
        "layersIn,    1, 2.6, opticExpo,  fade"
        "layersOut,   1, 2.0, opticDecel, fade"

        # Optical Borders — subtle orbiting gradient shimmer around active window
        "border,      1, 4,   opticExpo"
        "borderangle, 1, 65,  linear,     loop"

        # Fade & Workspaces — kinetic parallax slide-fade
        "fadeIn,      1, 2.6, opticExpo"
        "fadeOut,     1, 2.2, opticDecel"
        "fadeSwitch,  1, 2.5, opticExpo"
        "fadeShadow,  1, 6,   opticExpo"
        "fadeDim,     1, 3,   opticDecel"
        "workspaces,  1, 3.6, opticWhip,  slidefade 16%"
      ];
    };

    xwayland = {
      force_zero_scaling = true;
    };
  };
}
