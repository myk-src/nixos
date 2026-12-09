-- Core Neovim editor options tuned for OPTIC // Hybrid FUI

local opt = vim.opt

-- Indentation (preserves existing 2-space preference)
opt.tabstop = 2
opt.softtabstop = 2
opt.shiftwidth = 2
opt.expandtab = true
opt.smartindent = true

-- Line numbers & optical sign gutter
opt.number = true
opt.relativenumber = true
opt.cursorline = true
opt.signcolumn = "yes"
opt.wrap = false
opt.scrolloff = 8
opt.sidescrolloff = 8

-- Glass UI & borders
opt.termguicolors = true
opt.laststatus = 3
opt.showmode = false
opt.cmdheight = 1
opt.pumheight = 12
opt.pumblend = 10
opt.winblend = 0
opt.fillchars = { eob = " ", fold = " ", diff = "╱" }

-- Neovim 0.11+ global rounded HUD borders on floating windows
pcall(function()
  opt.winborder = "rounded"
end)

-- Splits
opt.splitright = true
opt.splitbelow = true

-- Search
opt.ignorecase = true
opt.smartcase = true
opt.hlsearch = true
opt.inccommand = "split"

-- Persistence & responsiveness
opt.undofile = true
opt.swapfile = false
opt.backup = false
opt.updatetime = 200
opt.timeoutlen = 300
opt.clipboard = "unnamedplus"
opt.mouse = "a"
opt.confirm = true
opt.completeopt = { "menu", "menuone", "noselect" }
