{ ... }:
{
  programs.cava = {
    enable = true;

    settings = {
      color = {
        gradient = 1;
        gradient_count = 6;

        # Monochrome Optical telemetry spectrum (deep slate -> ice cyan -> tungsten white)
        gradient_color_1 = "'#1e293b'";
        gradient_color_2 = "'#334155'";
        gradient_color_3 = "'#64748b'";
        gradient_color_4 = "'#7dd3fc'";
        gradient_color_5 = "'#bae6fd'";
        gradient_color_6 = "'#edf2f7'";
      };
    };
  };
}
