{ pkgs, ... }:
{
  programs.neovim = {
    enable = true;
    viAlias = true;
    vimAlias = true;
    vimdiffAlias = true;

    # Pure NixOS declarative plugin set (no LazyVim, no lazy.nvim, no Mason)
    plugins = with pkgs.vimPlugins; [
      # Syntax & Treesitter (all grammars pre-compiled by Nix)
      nvim-treesitter.withAllGrammars

      # LSP & Modern Completion
      nvim-lspconfig
      blink-cmp
      friendly-snippets
      conform-nvim
      fidget-nvim

      # Navigation & Fuzzy Finding
      plenary-nvim
      telescope-nvim
      telescope-fzf-native-nvim
      oil-nvim
      neo-tree-nvim
      nui-nvim

      # OPTIC // Hybrid FUI Chrome & Visual Polish
      nvim-web-devicons
      lualine-nvim
      bufferline-nvim
      alpha-nvim
      which-key-nvim
      indent-blankline-nvim
      todo-comments-nvim
      nvim-colorizer-lua

      # Git & Editing Ergonomics
      gitsigns-nvim
      nvim-autopairs
      nvim-surround
    ];

    # Language servers & formatters exposed directly to Neovim's PATH
    extraPackages = with pkgs; [
      lua-language-server
      basedpyright
      ruff
      stylua
      bash-language-server
      verible
      nixfmt
      ripgrep
      fd
    ];

    extraLuaConfig = ''
      require("optic")
    '';
  };

  # Deploy bespoke OPTIC // PRISM colorscheme and modular native Lua config
  xdg.configFile."nvim/colors" = {
    source = ./config/colors;
    recursive = true;
  };

  xdg.configFile."nvim/lua" = {
    source = ./config/lua;
    recursive = true;
  };
}
