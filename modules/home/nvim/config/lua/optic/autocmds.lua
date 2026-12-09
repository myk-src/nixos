-- OPTIC // NVIM autocmds, native Treesitter activation, and floating terminal HUD

local M = {}

local augroup = vim.api.nvim_create_augroup("optic_nvim", { clear = true })

-- Ensure SystemVerilog & Verilog extensions (.sv, .svh, .v, .vh) always resolve cleanly
-- (prevents .v from being misdetected as Coq, and maps verilog -> systemverilog TS parser)
vim.filetype.add({
  extension = {
    sv = "systemverilog",
    svh = "systemverilog",
    svp = "systemverilog",
    v = "verilog",
    vh = "verilog",
  },
})
pcall(vim.treesitter.language.register, "systemverilog", "verilog")

-- 1. Enable native Neovim 0.12 Treesitter highlighting on every supported FileType
vim.api.nvim_create_autocmd("FileType", {
  group = augroup,
  callback = function(args)
    pcall(vim.treesitter.start, args.buf)
  end,
})

-- 2. Brief Prism highlight flash on yank
vim.api.nvim_create_autocmd("TextYankPost", {
  group = augroup,
  callback = function()
    vim.highlight.on_yank({ higroup = "IncSearch", timeout = 160 })
  end,
})

-- 3. Restore last cursor position when reopening files
vim.api.nvim_create_autocmd("BufReadPost", {
  group = augroup,
  callback = function(args)
    local mark = vim.api.nvim_buf_get_mark(args.buf, '"')
    local lines = vim.api.nvim_buf_line_count(args.buf)
    if mark[1] > 0 and mark[1] <= lines then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- 4. Close utility/help buffers cleanly with 'q'
vim.api.nvim_create_autocmd("FileType", {
  group = augroup,
  pattern = { "help", "qf", "man", "checkhealth", "notify", "lspinfo" },
  callback = function(event)
    vim.bo[event.buf].buflisted = false
    vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = event.buf, silent = true })
  end,
})

-- 5. Keep splits balanced when Ghostty resizes
vim.api.nvim_create_autocmd("VimResized", {
  group = augroup,
  callback = function()
    vim.cmd("tabdo wincmd =")
  end,
})

-- 6. Zero-bloat Floating HUD Terminal (powers <C-\> shell & <leader>gg Lazygit)
local float_state = {}

function M.toggle_float_term(id, cmd, title)
  local st = float_state[id] or {}
  if st.win and vim.api.nvim_win_is_valid(st.win) then
    vim.api.nvim_win_close(st.win, true)
    st.win = nil
    float_state[id] = st
    return
  end

  local width = math.floor(vim.o.columns * 0.86)
  local height = math.floor(vim.o.lines * 0.82)
  local col = math.floor((vim.o.columns - width) / 2)
  local row = math.floor((vim.o.lines - height) / 2) - 1

  if not (st.buf and vim.api.nvim_buf_is_valid(st.buf)) then
    st.buf = vim.api.nvim_create_buf(false, true)
    st.started = false
  end

  st.win = vim.api.nvim_open_win(st.buf, true, {
    relative = "editor",
    width = width,
    height = height,
    col = col,
    row = math.max(1, row),
    style = "minimal",
    border = "rounded",
    title = " ◈ " .. (title or "OPTIC // TERMINAL") .. " ",
    title_pos = "center",
  })

  if not st.started then
    st.started = true
    vim.fn.termopen(cmd or vim.o.shell, {
      on_exit = function()
        if st.win and vim.api.nvim_win_is_valid(st.win) then
          vim.api.nvim_win_close(st.win, true)
        end
        if st.buf and vim.api.nvim_buf_is_valid(st.buf) then
          pcall(vim.api.nvim_buf_delete, st.buf, { force = true })
        end
        float_state[id] = nil
      end,
    })
  end

  float_state[id] = st
  vim.cmd("startinsert")
end

return M
