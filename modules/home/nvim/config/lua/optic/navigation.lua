-- OPTIC // NVIM navigation: Telescope HUD, Oil buffer-explorer, Neo-tree sidebar

local map = vim.keymap.set

-- 1. Telescope Fuzzy Finder (with native fzf sorter)
local ok_tel, telescope = pcall(require, "telescope")
if ok_tel then
  local actions = require("telescope.actions")
  telescope.setup({
    defaults = {
      prompt_prefix = " ◈ ",
      selection_caret = " ▸ ",
      entry_prefix = "   ",
      sorting_strategy = "ascending",
      layout_strategy = "horizontal",
      layout_config = {
        horizontal = {
          prompt_position = "top",
          preview_width = 0.55,
        },
        width = 0.88,
        height = 0.82,
      },
      file_ignore_patterns = { "^%.git/", "node_modules/", "target/", "__pycache__/" },
      mappings = {
        i = {
          ["<C-j>"] = actions.move_selection_next,
          ["<C-k>"] = actions.move_selection_previous,
          ["<Esc>"] = actions.close,
        },
      },
    },
  })
  pcall(telescope.load_extension, "fzf")

  local builtin = require("telescope.builtin")
  map("n", "<leader>ff", builtin.find_files,            { desc = "Find files" })
  map("n", "<leader>fg", builtin.live_grep,             { desc = "Live grep" })
  map("n", "<leader>fb", builtin.buffers,               { desc = "Open buffers" })
  map("n", "<leader>fr", builtin.oldfiles,              { desc = "Recent files" })
  map("n", "<leader>fh", builtin.help_tags,             { desc = "Help tags" })
  map("n", "<leader>fd", builtin.diagnostics,           { desc = "Workspace diagnostics" })
  map("n", "<leader>fs", builtin.lsp_document_symbols,  { desc = "Document symbols" })
  map("n", "<leader><leader>", builtin.find_files,      { desc = "Find files" })
end

-- 2. Oil.nvim — edit filesystem like a Vim buffer (press '-')
local ok_oil, oil = pcall(require, "oil")
if ok_oil then
  oil.setup({
    default_file_explorer = false,
    view_options = { show_hidden = true },
    float = {
      padding = 2,
      max_width = 96,
      max_height = 36,
      border = "rounded",
    },
  })
  map("n", "-", "<cmd>Oil<cr>", { desc = "Open parent dir (Oil)" })
end

-- 3. Neo-tree — toggleable OPTIC sidebar tree (<leader>e)
local ok_nt, neotree = pcall(require, "neo-tree")
if ok_nt then
  neotree.setup({
    close_if_last_window = true,
    popup_border_style = "rounded",
    filesystem = {
      follow_current_file = { enabled = true },
      filtered_items = {
        hide_dotfiles = false,
        hide_gitignored = false,
        hide_by_name = { ".git" },
      },
    },
    window = {
      width = 32,
      mappings = {
        ["<space>"] = "none",
      },
    },
    default_component_configs = {
      indent = {
        indent_marker = "│",
        last_indent_marker = "└",
      },
      git_status = {
        symbols = {
          added     = "+",
          modified  = "~",
          deleted   = "✕",
          renamed   = "→",
          untracked = "?",
          ignored   = "·",
          unstaged  = "○",
          staged    = "●",
          conflict  = "!",
        },
      },
    },
  })
  map("n", "<leader>e", "<cmd>Neotree toggle<cr>", { desc = "Toggle file tree" })
end
