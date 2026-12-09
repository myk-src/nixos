-- OPTIC // Hybrid FUI Chrome: Alpha Dashboard, Lualine Telemetry, Bufferline, IBL, Which-Key

-- 1. Custom OPTIC // NVIM Warmind Dashboard (alpha-nvim)
local ok_alpha, alpha = pcall(require, "alpha")
if ok_alpha then
  local dashboard = require("alpha.themes.dashboard")

  local banner = {
    "                                                      ",
    "           ◈   O P T I C   //   N V I M   ◈           ",
    "   ────────────────────────────────────────────────   ",
    "     ██████╗ ██████╗ ████████╗██╗ ██████╗             ",
    "    ██╔═══██╗██╔══██╗╚══██╔══╝██║██╔════╝             ",
    "    ██║   ██║██████╔╝   ██║   ██║██║                  ",
    "    ██║   ██║██╔═══╝    ██║   ██║██║                  ",
    "    ╚██████╔╝██║        ██║   ██║╚██████╗             ",
    "     ╚═════╝ ╚═╝        ╚═╝   ╚═╝ ╚═════╝             ",
    "   ────────────────────────────────────────────────   ",
    "        PRISM OBSIDIAN  ·  NATIVE NIXOS LUA           ",
  }

  dashboard.section.header.val = banner
  dashboard.section.header.opts.hl = {
    { { "OpticDashMuted", 0, -1 } },
    { { "OpticBannerMid", 0, -1 } },
    { { "OpticDashMuted", 0, -1 } },
    { { "OpticBannerTop", 0, -1 } },
    { { "OpticBannerTop", 0, -1 } },
    { { "OpticBannerMid", 0, -1 } },
    { { "OpticBannerMid", 0, -1 } },
    { { "OpticBannerBot", 0, -1 } },
    { { "OpticBannerBot", 0, -1 } },
    { { "OpticDashMuted", 0, -1 } },
    { { "OpticDashMuted", 0, -1 } },
  }

  local function btn(sc, txt, cmd)
    local b = dashboard.button(sc, txt, cmd)
    b.opts.hl = "OpticDashText"
    b.opts.hl_shortcut = "OpticDashKey"
    b.opts.width = 48
    return b
  end

  dashboard.section.buttons.val = {
    btn("f", "◈  Find File",          "<cmd>Telescope find_files<cr>"),
    btn("g", "◈  Live Grep",          "<cmd>Telescope live_grep<cr>"),
    btn("r", "◈  Recent Files",       "<cmd>Telescope oldfiles<cr>"),
    btn("e", "◈  File Explorer",      "<cmd>Neotree toggle<cr>"),
    btn("o", "◈  Oil Directory",      "<cmd>Oil<cr>"),
    btn("n", "◈  New Buffer",         "<cmd>ene | startinsert<cr>"),
    btn("q", "◈  Quit",               "<cmd>qa<cr>"),
  }

  local v = vim.version()
  dashboard.section.footer.val = string.format(
    "NVIM v%d.%d.%d  //  PURE NIXOS  //  ZERO LAZYVIM",
    v.major, v.minor, v.patch
  )
  dashboard.section.footer.opts.hl = "OpticDashMuted"

  dashboard.opts.layout = {
    { type = "padding", val = 3 },
    dashboard.section.header,
    { type = "padding", val = 2 },
    dashboard.section.buttons,
    { type = "padding", val = 2 },
    dashboard.section.footer,
  }

  alpha.setup(dashboard.opts)
end

-- 2. OPTIC Telemetry Statusline (lualine.nvim)
local ok_lualine, lualine = pcall(require, "lualine")
if ok_lualine then
  local c = {
    void    = "#080A0D",
    card    = "#101620",
    fg      = "#EDF2F7",
    dim     = "#8B98A8",
    cyan    = "#72C8F8",
    pink    = "#F29CC0",
    mint    = "#6EE7B7",
    amber   = "#E8B96A",
    crimson = "#F43F5E",
  }

  local optic_theme = {
    normal   = { a = { fg = c.void, bg = c.cyan,    gui = "bold" }, b = { fg = c.fg, bg = c.card }, c = { fg = c.dim, bg = "NONE" } },
    insert   = { a = { fg = c.void, bg = c.mint,    gui = "bold" }, b = { fg = c.fg, bg = c.card }, c = { fg = c.dim, bg = "NONE" } },
    visual   = { a = { fg = c.void, bg = c.pink,    gui = "bold" }, b = { fg = c.fg, bg = c.card }, c = { fg = c.dim, bg = "NONE" } },
    replace  = { a = { fg = c.void, bg = c.crimson, gui = "bold" }, b = { fg = c.fg, bg = c.card }, c = { fg = c.dim, bg = "NONE" } },
    command  = { a = { fg = c.void, bg = c.amber,   gui = "bold" }, b = { fg = c.fg, bg = c.card }, c = { fg = c.dim, bg = "NONE" } },
    inactive = { a = { fg = c.dim,  bg = c.card },                  b = { fg = c.dim, bg = c.card }, c = { fg = c.dim, bg = "NONE" } },
  }

  local function lsp_clients()
    local clients = vim.lsp.get_clients({ bufnr = 0 })
    if #clients == 0 then return "" end
    local names = {}
    for _, cl in ipairs(clients) do
      table.insert(names, cl.name)
    end
    return "◈ " .. table.concat(names, ",")
  end

  lualine.setup({
    options = {
      theme = optic_theme,
      globalstatus = true,
      section_separators = { left = "", right = "" },
      component_separators = { left = "│", right = "│" },
      disabled_filetypes = { statusline = { "alpha" } },
    },
    sections = {
      lualine_a = { { "mode", fmt = function(s) return "◈ " .. s end } },
      lualine_b = {
        { "branch", icon = "" },
        { "diff", symbols = { added = "+", modified = "~", removed = "-" } },
      },
      lualine_c = {
        { "filename", path = 1, symbols = { modified = " ●", readonly = " ", unnamed = "[SCRATCH]" } },
      },
      lualine_x = {
        { "diagnostics", symbols = { error = "◆ ", warn = "▲ ", info = "● ", hint = "◈ " } },
        { lsp_clients, color = { fg = c.cyan } },
        { "filetype", icon_only = false },
      },
      lualine_y = { "progress" },
      lualine_z = { "location" },
    },
  })
end

-- 3. Minimal Hairline Buffer Tabs (bufferline.nvim)
local ok_bl, bufferline = pcall(require, "bufferline")
if ok_bl then
  bufferline.setup({
    options = {
      diagnostics = "nvim_lsp",
      separator_style = "thin",
      show_buffer_close_icons = false,
      show_close_icon = false,
      indicator = { icon = "▎", style = "icon" },
      offsets = {
        {
          filetype = "neo-tree",
          text = "OPTIC // FILES",
          highlight = "Directory",
          text_align = "left",
          separator = true,
        },
      },
    },
  })
end

-- 4. Drafting Indent Hairlines + Prism Scope (indent-blankline v3)
local ok_ibl, ibl = pcall(require, "ibl")
if ok_ibl then
  ibl.setup({
    indent = { char = "│", highlight = "IblIndent" },
    scope = { enabled = true, char = "│", show_start = false, show_end = false, highlight = "IblScope" },
    exclude = { filetypes = { "alpha", "help", "neo-tree", "oil", "Trouble" } },
  })
end

-- 5. Floating Keybind Cheat-Sheet HUD (which-key v3)
local ok_wk, wk = pcall(require, "which-key")
if ok_wk then
  wk.setup({
    preset = "helix",
    delay = 350,
    win = { border = "rounded" },
  })
  wk.add({
    { "<leader>f", group = "find (telescope)" },
    { "<leader>g", group = "git" },
    { "<leader>c", group = "code / lsp" },
    { "<leader>b", group = "buffers" },
    { "<leader>t", group = "terminal" },
    { "<leader>u", group = "toggles" },
    { "<leader>q", group = "session" },
  })
end

-- 6. Corner LSP Telemetry (fidget.nvim)
local ok_fidget, fidget = pcall(require, "fidget")
if ok_fidget then
  fidget.setup({
    notification = {
      window = {
        winblend = 0,
        border = "none",
      },
    },
  })
end

-- 7. Live Hex/RGB Color Preview & TODO Highlighting
local ok_col, colorizer = pcall(require, "colorizer")
if ok_col then
  colorizer.setup({ "*" }, { names = false, css = true })
end

local ok_todo, todo = pcall(require, "todo-comments")
if ok_todo then
  todo.setup({ signs = false })
end
