{ pkgs, ... }:
{
  home.packages = with pkgs; [
    fastfetch
    fetch
  ];

  xdg.configFile."fastfetch/config.jsonc".source = ./config.jsonc;
  xdg.configFile."fetch/config".source = ./fetch.conf;
}
