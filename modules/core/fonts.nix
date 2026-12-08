{ pkgs, ... }:
{
  fonts = {
    fontconfig = {
      enable = true;

      defaultFonts = {
        monospace = [
          "CommitMono"
          "CommitMono Nerd Font"
          "Symbols Nerd Font Mono"
          "Maple Mono"
          "JetBrainsMono Nerd Font"
        ];
        sansSerif = [
          "Space Grotesk"
          "Public Sans"
        ];
        serif = [ "Noto Serif" ];
        emoji = [ "Noto Color Emoji" ];
      };
    };

    packages = with pkgs; [
      space-grotesk
      commit-mono
      nerd-fonts.commit-mono
      maple-mono-custom

      noto-fonts
      public-sans

      nerd-fonts.jetbrains-mono
      nerd-fonts.symbols-only

      # twemoji-color-font
      noto-fonts-color-emoji
    ];
  };
}
