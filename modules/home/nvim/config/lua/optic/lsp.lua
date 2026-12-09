-- OPTIC // NVIM native Neovim 0.12 LSP & Blink.cmp completion

-- 1. Blink.cmp (fast Rust completion engine with OPTIC HUD menu)
local capabilities = vim.lsp.protocol.make_client_capabilities()
local ok_blink, blink = pcall(require, "blink.cmp")
if ok_blink then
  blink.setup({
    keymap = {
      preset = "enter",
      ["<Tab>"] = { "select_next", "snippet_forward", "fallback" },
      ["<S-Tab>"] = { "select_prev", "snippet_backward", "fallback" },
      ["<C-Space>"] = { "show", "show_documentation", "hide_documentation" },
    },
    appearance = {
      nerd_font_variant = "mono",
    },
    completion = {
      menu = {
        border = "rounded",
        draw = {
          columns = { { "kind_icon" }, { "label", "label_description", gap = 1 }, { "kind" } },
        },
      },
      documentation = {
        auto_show = true,
        auto_show_delay_ms = 180,
        window = { border = "rounded" },
      },
      ghost_text = { enabled = true },
    },
    signature = {
      enabled = true,
      window = { border = "rounded" },
    },
    sources = {
      default = { "lsp", "path", "snippets", "buffer" },
    },
  })
  capabilities = blink.get_lsp_capabilities(capabilities)
end

-- 2. Crisp OPTIC Diagnostics
vim.diagnostic.config({
  severity_sort = true,
  underline = true,
  update_in_insert = false,
  virtual_text = {
    spacing = 3,
    prefix = "◈",
  },
  float = {
    border = "rounded",
    source = "if_many",
  },
  signs = {
    text = {
      [vim.diagnostic.severity.ERROR] = "◆",
      [vim.diagnostic.severity.WARN]  = "▲",
      [vim.diagnostic.severity.INFO]  = "●",
      [vim.diagnostic.severity.HINT]  = "◈",
    },
  },
})

-- 3. Native Neovim 0.12 LSP Setup (uses nvim-lspconfig server definitions without deprecated APIs)
vim.lsp.config("*", {
  capabilities = capabilities,
})

vim.lsp.config("lua_ls", {
  settings = {
    Lua = {
      runtime = { version = "LuaJIT" },
      diagnostics = { globals = { "vim" } },
      workspace = { checkThirdParty = false },
      telemetry = { enable = false },
    },
  },
})

vim.lsp.config("nixd", {
  settings = {
    nixd = {
      formatting = { command = { "nixfmt" } },
    },
  },
})

-- Enable only servers whose executable exists on PATH (zero startup noise)
local servers = {
  { name = "nixd",         bin = "nixd" },
  { name = "clangd",       bin = "clangd" },
  { name = "basedpyright", bin = "basedpyright-langserver" },
  { name = "ruff",         bin = "ruff" },
  { name = "lua_ls",       bin = "lua-language-server" },
  { name = "bashls",       bin = "bash-language-server" },
  { name = "verible",      bin = "verible-verilog-ls" },
  { name = "qmlls",        bin = "qmlls" },
}

for _, srv in ipairs(servers) do
  if vim.fn.executable(srv.bin) == 1 then
    vim.lsp.enable(srv.name)
  end
end

-- 4. Buffer-local LSP keymaps on attach
vim.api.nvim_create_autocmd("LspAttach", {
  group = vim.api.nvim_create_augroup("optic_lsp_keys", { clear = true }),
  callback = function(event)
    local buf = event.buf
    local bmap = function(mode, lhs, rhs, desc)
      vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = desc })
    end
    bmap("n", "gd", vim.lsp.buf.definition,      "Go to definition")
    bmap("n", "gD", vim.lsp.buf.declaration,     "Go to declaration")
    bmap("n", "gr", vim.lsp.buf.references,      "References")
    bmap("n", "gi", vim.lsp.buf.implementation,  "Implementation")
    bmap("n", "K",  vim.lsp.buf.hover,           "Hover docs")
    bmap("n", "<leader>cr", vim.lsp.buf.rename,  "Rename symbol")
    bmap({ "n", "v" }, "<leader>ca", vim.lsp.buf.code_action, "Code action")
  end,
})
