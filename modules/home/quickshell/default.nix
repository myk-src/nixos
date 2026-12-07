{ pkgs, ... }:
{
  home.packages = with pkgs; [
    quickshell
    qt6.qtwayland
    qt6.qtsvg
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
