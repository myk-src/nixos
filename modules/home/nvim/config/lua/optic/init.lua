-- OPTIC // NVIM entry point (pure native Lua, zero LazyVim)

vim.g.mapleader = " "
vim.g.maplocalleader = " "

require("optic.options")
vim.cmd.colorscheme("optic")

require("optic.autocmds")
require("optic.keymaps")
require("optic.ui")
require("optic.navigation")
require("optic.lsp")
require("optic.coding")
