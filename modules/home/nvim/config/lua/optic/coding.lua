-- OPTIC // NVIM formatting (Conform), GitSigns, Autopairs, Surround

local map = vim.keymap.set

-- 1. Formatting with Conform (toggle auto-format with <leader>uf, manual <leader>cf)
vim.g.optic_autoformat = true

local ok_conf, conform = pcall(require, "conform")
if ok_conf then
  conform.setup({
    formatters_by_ft = {
      nix           = { "nixfmt" },
      lua           = { "stylua" },
      python        = { "ruff_format", "ruff_organize_imports" },
      c             = { "clang-format" },
      cpp           = { "clang-format" },
      sh            = { "shfmt" },
      bash          = { "shfmt" },
      systemverilog = { "verible" },
      verilog       = { "verible" },
    },
    format_on_save = function()
      if not vim.g.optic_autoformat then
        return nil
      end
      return { timeout_ms = 1200, lsp_format = "fallback" }
    end,
  })

  map({ "n", "v" }, "<leader>cf", function()
    conform.format({ async = true, lsp_format = "fallback" })
  end, { desc = "Format buffer" })

  map("n", "<leader>uf", function()
    vim.g.optic_autoformat = not vim.g.optic_autoformat
    vim.notify("Auto-format on save: " .. (vim.g.optic_autoformat and "ON" or "OFF"), vim.log.levels.INFO)
  end, { desc = "Toggle format on save" })
end

-- 2. GitSigns (hairline optical gutter markers + hunk actions)
local ok_gs, gitsigns = pcall(require, "gitsigns")
if ok_gs then
  gitsigns.setup({
    signs = {
      add          = { text = "▎" },
      change       = { text = "▎" },
      delete       = { text = "▁" },
      topdelete    = { text = "▔" },
      changedelete = { text = "▎" },
      untracked    = { text = "┆" },
    },
    on_attach = function(bufnr)
      local gs = package.loaded.gitsigns
      local bmap = function(mode, l, r, desc)
        vim.keymap.set(mode, l, r, { buffer = bufnr, desc = desc })
      end
      bmap("n", "]h", function() gs.nav_hunk("next") end, "Next git hunk")
      bmap("n", "[h", function() gs.nav_hunk("prev") end, "Prev git hunk")
      bmap("n", "<leader>gp", gs.preview_hunk,            "Preview hunk")
      bmap("n", "<leader>gs", gs.stage_hunk,              "Stage hunk")
      bmap("n", "<leader>gr", gs.reset_hunk,              "Reset hunk")
      bmap("n", "<leader>gb", gs.blame_line,              "Blame line")
    end,
  })
end

-- 3. Autopairs & Surround
local ok_ap, autopairs = pcall(require, "nvim-autopairs")
if ok_ap then
  autopairs.setup({ check_ts = true })
end

local ok_sur, surround = pcall(require, "nvim-surround")
if ok_sur then
  surround.setup({})
end
