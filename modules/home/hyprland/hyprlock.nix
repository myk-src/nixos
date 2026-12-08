{ host, ... }:
{
  programs.hyprlock = {
    enable = true;

    settings = {
      general = {
        hide_cursor = true;
        ignore_empty_input = true;
        fractional_scaling = 0;
      };

      background = [
        {
          path = "${../../../wallpapers/optic/orbital_horizon.jpg}";

          color = "rgba(8, 10, 13, 1.0)";
          blur_passes = 2;
          blur_size = 4;
          noise = 0.015;
          contrast = 1.05;
          brightness = 0.78;
          vibrancy_darkness = 0.0;
        }
      ];

      # JARVIS-inspired concentric optical wireframe reticle rings + framing lines
      shape = [
        # Outer optical reticle circle
        {
          size = "460, 460";
          rounding = -1;
          border_size = 1;
          color = "rgba(0, 0, 0, 0.0)";
          border_color = "rgba(226, 232, 240, 0.14)";
          position = "0, 70";
          halign = "center";
          valign = "center";
        }
        # Inner optical reticle circle
        {
          size = "390, 390";
          rounding = -1;
          border_size = 1;
          color = "rgba(0, 0, 0, 0.0)";
          border_color = "rgba(125, 211, 252, 0.24)";
          position = "0, 70";
          halign = "center";
          valign = "center";
        }
        # Horizontal reticle hairline left
        {
          size = "110, 1";
          rounding = 0;
          border_size = 0;
          color = "rgba(226, 232, 240, 0.22)";
          position = "-290, 70";
          halign = "center";
          valign = "center";
        }
        # Horizontal reticle hairline right
        {
          size = "110, 1";
          rounding = 0;
          border_size = 0;
          color = "rgba(226, 232, 240, 0.22)";
          position = "290, 70";
          halign = "center";
          valign = "center";
        }
        # Top telemetry header underline
        {
          size = "260, 1";
          rounding = 0;
          border_size = 0;
          color = "rgba(125, 211, 252, 0.45)";
          position = "0, -64";
          halign = "center";
          valign = "top";
        }
      ];

      label = [
        # Top system designation
        {
          text = "OPTIC // ${host} // TERMINAL LOCKED";
          font_size = 11;
          font_family = "Space Grotesk Bold";
          color = "rgba(139, 152, 168, 0.9)";
          position = "0, -38";
          halign = "center";
          valign = "top";
        }
        # Chronometer (Hours : Minutes)
        {
          text = ''cmd[update:1000] echo "$(date +'%H:%M')"'';
          font_size = 104;
          font_family = "CommitMono Bold";
          shadow_passes = 2;
          shadow_size = 6;
          shadow_color = "rgba(5, 7, 10, 0.7)";
          color = "rgba(237, 242, 247, 0.96)";
          position = "0, 96";
          halign = "center";
          valign = "center";
        }
        # Seconds micro-telemetry
        {
          text = ''cmd[update:1000] echo "SEC // $(date +'%S')"'';
          font_size = 12;
          font_family = "CommitMono";
          color = "rgba(125, 211, 252, 0.85)";
          position = "0, 16";
          halign = "center";
          valign = "center";
        }
        # Date readout
        {
          text = ''cmd[update:1000] echo "$(date +'%A  //  %d %B %Y' | tr '[:lower:]' '[:upper:]')"'';
          font_size = 12;
          font_family = "Space Grotesk";
          color = "rgba(139, 152, 168, 0.88)";
          position = "0, -14";
          halign = "center";
          valign = "center";
        }
        # Operator identity above password input
        {
          text = "OPERATOR // $USER";
          font_size = 11;
          font_family = "Space Grotesk Bold";
          color = "rgba(139, 152, 168, 0.85)";
          position = "0, 214";
          halign = "center";
          valign = "bottom";
        }
      ];

      input-field = [
        {
          size = "320, 44";
          rounding = 10;
          outline_thickness = 1;

          dots_size = 0.22;
          dots_spacing = 0.45;
          dots_center = true;

          font_color = "rgba(237, 242, 247, 0.95)";
          font_family = "CommitMono";

          outer_color = "rgba(125, 211, 252, 0.65)";
          inner_color = "rgba(10, 13, 18, 0.76)";
          check_color = "rgba(110, 231, 183, 0.95)";
          fail_color = "rgba(244, 63, 94, 0.95)";
          capslock_color = "rgba(245, 158, 11, 0.95)";
          bothlock_color = "rgba(245, 158, 11, 0.95)";

          hide_input = false;
          fade_on_empty = false;
          placeholder_text = ''<span foreground="##526071">AUTHENTICATE // PASSKEY</span>'';
          fail_text = ''<span foreground="##f43f5e">ACCESS DENIED // $ATTEMPTS</span>'';

          position = "0, 154";
          halign = "center";
          valign = "bottom";
        }
      ];

      animation = [ "inputFieldColors, 1, 2, default" ];
    };
  };
}
