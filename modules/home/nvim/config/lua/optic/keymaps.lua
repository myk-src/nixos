-- OPTIC // NVIM keybindings

local map = vim.keymap.set
local autocmds = require("optic.autocmds")

-- Clear search highlight with Esc
map("n", "<Esc>", "<cmd>nohlsearch<cr>", { desc = "Clear search highlight" })

-- Quick save / quit
map({ "n", "i", "v" }, "<C-s>", "<cmd>w<cr><Esc>", { desc = "Save file" })
map("n", "<leader>qq", "<cmd>qa<cr>", { desc = "Quit all" })

-- Split window navigation
map("n", "<C-h>", "<C-w>h", { desc = "Focus left split" })
map("n", "<C-j>", "<C-w>j", { desc = "Focus lower split" })
map("n", "<C-k>", "<C-w>k", { desc = "Focus upper split" })
map("n", "<C-l>", "<C-w>l", { desc = "Focus right split" })

-- Resize splits with Ctrl+Arrows
map("n", "<C-Up>", "<cmd>resize +2<cr>", { desc = "Increase split height" })
map("n", "<C-Down>", "<cmd>resize -2<cr>", { desc = "Decrease split height" })
map("n", "<C-Left>", "<cmd>vertical resize -3<cr>", { desc = "Decrease split width" })
map("n", "<C-Right>", "<cmd>vertical resize +3<cr>", { desc = "Increase split width" })

-- Buffer navigation
map("n", "<S-h>", "<cmd>BufferLineCyclePrev<cr>", { desc = "Previous buffer" })
map("n", "<S-l>", "<cmd>BufferLineCycleNext<cr>", { desc = "Next buffer" })
map("n", "<leader>bd", "<cmd>bdelete<cr>", { desc = "Close buffer" })
map("n", "<leader>bo", "<cmd>BufferLineCloseOthers<cr>", { desc = "Close other buffers" })

-- Centered vertical movement & visual line shifting
map("n", "<C-d>", "<C-d>zz", { desc = "Scroll down centered" })
map("n", "<C-u>", "<C-u>zz", { desc = "Scroll up centered" })
map("n", "n", "nzzzv", { desc = "Next search match centered" })
map("n", "N", "Nzzzv", { desc = "Prev search match centered" })
map("v", "J", ":m '>+1<cr>gv=gv", { desc = "Move selection down", silent = true })
map("v", "K", ":m '<-2<cr>gv=gv", { desc = "Move selection up", silent = true })
map("v", "<", "<gv", { desc = "Indent left" })
map("v", ">", ">gv", { desc = "Indent right" })

-- Floating Terminal & Lazygit HUD
map({ "n", "t" }, "<C-\\>", function()
  autocmds.toggle_float_term("shell", vim.o.shell, "OPTIC // SHELL")
end, { desc = "Toggle floating terminal" })

map("n", "<leader>tt", function()
  autocmds.toggle_float_term("shell", vim.o.shell, "OPTIC // SHELL")
end, { desc = "Floating terminal" })

map("n", "<leader>gg", function()
  if vim.fn.executable("lazygit") == 1 then
    autocmds.toggle_float_term("lazygit", "lazygit", "OPTIC // LAZYGIT")
  else
    vim.notify("lazygit not found on PATH", vim.log.levels.WARN)
  end
end, { desc = "Lazygit HUD" })

-- Escape terminal mode cleanly
map("t", "<Esc><Esc>", "<C-\\><C-n>", { desc = "Exit terminal mode" })

-- Diagnostics
map("n", "[d", function() vim.diagnostic.jump({ count = -1, float = true }) end, { desc = "Prev diagnostic" })
map("n", "]d", function() vim.diagnostic.jump({ count = 1, float = true }) end, { desc = "Next diagnostic" })
map("n", "<leader>cd", vim.diagnostic.open_float, { desc = "Line diagnostics" })
