{ ... }:
{
  imports = [
    ./aseprite/aseprite.nix           # pixel art editor
    ./audacious/audacious.nix         # music player
    ./bat.nix                         # better cat command
    ./browser.nix                     # firefox based browser
    ./btop.nix                        # resouces monitor 
    ./cava.nix                        # audio visualizer
    ./direnv.nix
    ./discord.nix                     # discord
    ./fastfetch/fastfetch.nix         # fetch tool
    ./fzf.nix                         # fuzzy finder
    ./gaming.nix                      # packages related to gaming
    ./ghostty/ghostty.nix             # terminal
    ./git.nix                         # version control
    ./gnome.nix                       # gnome apps
    ./gtk.nix                         # gtk theme
    ./hyprland                        # window manager
    ./kitty.nix                       # terminal
    ./lazygit.nix
    ./micro.nix                       # nano replacement
    ./nemo.nix                        # file manager
    ./nvim                            # OPTIC neovim editor (pure Nix + native Lua)
    ./obsidian.nix
    ./p10k/p10k.nix
    ./packages                        # other packages
    ./pomo/pomo.nix                   # TUI Pomodoro timer
    ./quickshell                      # OPTIC Hybrid FUI shell (replaces waybar, swaync, swayosd, app launcher)
    ./retroarch.nix
    ./rofi/rofi.nix                   # fallback dmenu for cliphist & wallpaper-picker
    ./../../scripts/scripts.nix       # personal scripts
    ./ssh.nix                         # ssh config
    ./spicetify.nix                   # spotify client
    ./superfile/superfile.nix         # terminal file manager
    ./swaylock.nix                    # lock screen
    # Replaced by ./quickshell (kept in repo for reference):
    # ./swayosd.nix
    # ./swaync/swaync.nix
    ./vscodium                        # vscode fork
    # ./waybar
    ./waypaper.nix                    # GUI wallpaper picker
    ./xdg-mimes.nix                   # xdg config
    ./zsh                             # shell
  ];
}
