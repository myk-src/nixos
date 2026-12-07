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

      # Monochrome Optical hairline framing
      "col.active_border" = "rgba(7dd3fccc) rgba(edf2f744) 45deg";
      "col.inactive_border" = "rgba(edf2f71a)";
    };

    misc = {
      disable_hyprland_logo = true;
      disable_splash_rendering = false;

      focus_on_activate = true;
      middle_click_paste = false;

      disable_autoreload = false;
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
        "opticSnap,   0.16, 1, 0.3, 1"
        "opticDecel,  0, 0.2, 0.4, 1"
        "easeOutCirc, 0, 0.55, 0.45, 1"
        "fade_curve,  0, 0.55, 0.45, 1"
      ];

      animation = [
        # name, enable, speed, curve, style

        # Windows
        "windowsIn,   1, 3, opticSnap,  popin 92%"
        "windowsOut,  1, 2, opticDecel, popin 92%"
        "windowsMove, 1, 3, opticSnap,  slide"

        # Layers (Quickshell overlays / Director / Radial Wheel)
        "layersIn,    1, 2.5, opticSnap, fade"
        "layersOut,   1, 2,   opticDecel, fade"

        # Fade
        "fadeIn,      1, 2.5, fade_curve"
        "fadeOut,     1, 2.5, fade_curve"
        "fadeSwitch,  1, 2,   easeOutCirc"
        "fadeShadow,  1, 6,   easeOutCirc"
        "fadeDim,     1, 3,   opticDecel"
        "border,      1, 3,   opticSnap"
        "workspaces,  1, 3.5, opticSnap, slidefade 12%"
      ];
    };

    xwayland = {
      force_zero_scaling = true;
    };
  };
}
