-- OPTIC // PRISM Colorscheme for Neovim
-- Matches OPTIC Hybrid FUI (Theme.qml) + Ghostty transparent obsidian glass (#080A0D)

vim.cmd("hi clear")
if vim.fn.exists("syntax_on") == 1 then
  vim.cmd("syntax reset")
end

vim.o.termguicolors = true
vim.o.background = "dark"
vim.g.colors_name = "optic"

local p = {
  none        = "NONE",
  bg_void     = "#080A0D",
  bg_panel    = "#0D1219",
  bg_card     = "#121924",
  bg_hover    = "#1A2332",
  bg_select   = "#1E2D40",
  border      = "#253244",
  border_hi   = "#72C8F8",

  fg          = "#EDF2F7",
  fg_dim      = "#A8B5C4",
  fg_muted    = "#5A697B",
  fg_subtle   = "#313E50",

  -- OPTIC PRISM core stops (glacial cyan -> pearl -> quartz pink)
  cyan        = "#72C8F8",
  cyan_soft   = "#162A3A",
  pearl       = "#EDF2F7",
  pink        = "#F29CC0",
  pink_soft   = "#2B1A26",

  -- Semantic accents
  mint        = "#6EE7B7",
  mint_soft   = "#132924",
  amber       = "#E8B96A",
  amber_soft  = "#2B2415",
  lavender    = "#C4B5FD",
  crimson     = "#F43F5E",
  crimson_soft = "#2D141C",
  warn        = "#F59E0B",
}

local function hi(group, opts)
  vim.api.nvim_set_hl(0, group, opts)
end

-- ==================== CORE UI (TRANSPARENT OBSIDIAN GLASS) ====================
hi("Normal",          { fg = p.fg, bg = p.none })
hi("NormalNC",        { fg = p.fg_dim, bg = p.none })
hi("NormalFloat",     { fg = p.fg, bg = p.bg_panel })
hi("FloatBorder",     { fg = p.border, bg = p.bg_panel })
hi("FloatTitle",      { fg = p.cyan, bg = p.bg_panel, bold = true })
hi("SignColumn",      { fg = p.fg_muted, bg = p.none })
hi("FoldColumn",      { fg = p.fg_muted, bg = p.none })
hi("Folded",          { fg = p.fg_muted, bg = p.bg_panel, italic = true })
hi("EndOfBuffer",     { fg = p.bg_void, bg = p.none })

hi("CursorLine",      { bg = "#101721" })
hi("CursorColumn",    { bg = "#101721" })
hi("ColorColumn",     { bg = "#101721" })
hi("LineNr",          { fg = p.fg_subtle, bg = p.none })
hi("CursorLineNr",    { fg = p.cyan, bg = p.none, bold = true })
hi("WinSeparator",    { fg = p.border, bg = p.none })
hi("VertSplit",       { fg = p.border, bg = p.none })

hi("Visual",          { bg = p.bg_select })
hi("VisualNOS",       { bg = p.bg_select })
hi("Search",          { fg = p.bg_void, bg = p.amber, bold = true })
hi("IncSearch",       { fg = p.bg_void, bg = p.cyan, bold = true })
hi("CurSearch",       { fg = p.bg_void, bg = p.pink, bold = true })
hi("MatchParen",      { fg = p.pink, bg = p.pink_soft, bold = true })

hi("StatusLine",      { fg = p.fg, bg = p.none })
hi("StatusLineNC",    { fg = p.fg_muted, bg = p.none })
hi("TabLine",         { fg = p.fg_muted, bg = p.bg_panel })
hi("TabLineFill",     { bg = p.none })
hi("TabLineSel",      { fg = p.cyan, bg = p.bg_card, bold = true })

hi("Pmenu",           { fg = p.fg, bg = p.bg_panel })
hi("PmenuSel",        { fg = p.pearl, bg = p.bg_select, bold = true })
hi("PmenuSbar",       { bg = p.bg_card })
hi("PmenuThumb",      { bg = p.border })

hi("Directory",       { fg = p.cyan, bold = true })
hi("Title",           { fg = p.cyan, bold = true })
hi("ErrorMsg",        { fg = p.crimson, bold = true })
hi("WarningMsg",      { fg = p.warn, bold = true })
hi("MoreMsg",         { fg = p.mint })
hi("Question",        { fg = p.cyan })
hi("NonText",         { fg = p.fg_subtle })
hi("SpecialKey",      { fg = p.fg_subtle })
hi("Whitespace",      { fg = "#1E2938" })

-- Diffs
hi("DiffAdd",         { bg = p.mint_soft })
hi("DiffChange",      { bg = p.cyan_soft })
hi("DiffDelete",      { fg = p.crimson, bg = p.crimson_soft })
hi("DiffText",        { bg = "#20405A", bold = true })

-- ==================== SYNTAX & TREESITTER ====================
hi("Comment",         { fg = p.fg_muted, italic = true })
hi("Constant",        { fg = p.lavender })
hi("String",          { fg = p.mint })
hi("Character",       { fg = p.mint })
hi("Number",          { fg = p.lavender })
hi("Boolean",         { fg = p.pink, bold = true })
hi("Float",           { fg = p.lavender })

hi("Identifier",      { fg = p.fg })
hi("Function",        { fg = p.cyan })
hi("Statement",       { fg = p.pink })
hi("Conditional",     { fg = p.pink, italic = true })
hi("Repeat",          { fg = p.pink, italic = true })
hi("Label",           { fg = p.amber })
hi("Operator",        { fg = p.fg_dim })
hi("Keyword",         { fg = p.pink })
hi("Exception",       { fg = p.crimson })

hi("PreProc",         { fg = p.amber })
hi("Include",         { fg = p.pink })
hi("Define",          { fg = p.pink })
hi("Macro",           { fg = p.amber })
hi("Type",            { fg = p.amber })
hi("StorageClass",    { fg = p.pink })
hi("Structure",       { fg = p.amber })
hi("Typedef",         { fg = p.amber })

hi("Special",         { fg = p.cyan })
hi("SpecialChar",     { fg = p.pink })
hi("Tag",             { fg = p.cyan })
hi("Delimiter",       { fg = p.fg_muted })
hi("Underlined",      { fg = p.cyan, underline = true })
hi("Todo",            { fg = p.bg_void, bg = p.amber, bold = true })
hi("Error",           { fg = p.crimson, bold = true })

-- Treesitter captures
hi("@comment",              { link = "Comment" })
hi("@keyword",              { fg = p.pink })
hi("@keyword.return",       { fg = p.pink, italic = true })
hi("@keyword.function",     { fg = p.pink })
hi("@keyword.operator",     { fg = p.pink })
hi("@keyword.import",       { fg = p.pink })
hi("@keyword.type",         { fg = p.pink, bold = true })
hi("@keyword.modifier",     { fg = p.lavender })
hi("@keyword.conditional",  { fg = p.pink, italic = true })
hi("@keyword.repeat",       { fg = p.pink, italic = true })
hi("@keyword.directive",    { fg = p.amber, bold = true })
hi("@keyword.directive.define", { fg = p.amber, bold = true })
hi("@attribute",            { fg = p.amber, italic = true })
hi("@label",                { fg = p.cyan, italic = true })
hi("@conditional",          { fg = p.pink, italic = true })
hi("@repeat",               { fg = p.pink, italic = true })

hi("@function",             { fg = p.cyan })
hi("@function.call",        { fg = p.cyan })
hi("@function.builtin",     { fg = p.cyan, italic = true })
hi("@function.method",      { fg = p.cyan })
hi("@function.method.call", { fg = p.cyan })
hi("@constructor",          { fg = p.amber })

hi("@variable",             { fg = p.fg })
hi("@variable.builtin",     { fg = p.pink, italic = true })
hi("@variable.parameter",   { fg = "#D6E0EC" })
hi("@variable.member",      { fg = "#B9D8F2" })
hi("@property",             { fg = "#B9D8F2" })
hi("@field",                { fg = "#B9D8F2" })

hi("@type",                 { fg = p.amber })
hi("@type.builtin",         { fg = p.amber, italic = true })
hi("@type.definition",      { fg = p.amber, bold = true })
hi("@module",               { fg = p.amber })
hi("@namespace",            { fg = p.amber })

hi("@string",               { fg = p.mint })
hi("@string.escape",        { fg = p.pink })
hi("@string.special",       { fg = p.cyan })
hi("@number",               { fg = p.lavender })
hi("@boolean",              { fg = p.pink, bold = true })
hi("@constant",             { fg = p.lavender })
hi("@constant.builtin",     { fg = p.lavender, bold = true })

hi("@operator",             { fg = p.fg_dim })
hi("@punctuation.bracket",  { fg = p.fg_muted })
hi("@punctuation.delimiter", { fg = p.fg_muted })
hi("@punctuation.special",  { fg = p.cyan })

hi("@tag",                  { fg = p.pink })
hi("@tag.attribute",        { fg = p.cyan })
hi("@tag.delimiter",        { fg = p.fg_muted })

hi("@markup.heading",       { fg = p.cyan, bold = true })
hi("@markup.strong",        { fg = p.pearl, bold = true })
hi("@markup.italic",        { fg = p.fg_dim, italic = true })
hi("@markup.raw",           { fg = p.mint })
hi("@markup.link",          { fg = p.cyan, underline = true })
hi("@markup.list",          { fg = p.pink })

-- ==================== LSP & DIAGNOSTICS ====================
hi("DiagnosticError",            { fg = p.crimson })
hi("DiagnosticWarn",             { fg = p.warn })
hi("DiagnosticInfo",             { fg = p.cyan })
hi("DiagnosticHint",             { fg = p.mint })
hi("DiagnosticVirtualTextError", { fg = p.crimson, bg = p.crimson_soft, italic = true })
hi("DiagnosticVirtualTextWarn",  { fg = p.warn, bg = p.amber_soft, italic = true })
hi("DiagnosticVirtualTextInfo",  { fg = p.cyan, bg = p.cyan_soft, italic = true })
hi("DiagnosticVirtualTextHint",  { fg = p.mint, bg = p.mint_soft, italic = true })
hi("DiagnosticUnderlineError",   { undercurl = true, sp = p.crimson })
hi("DiagnosticUnderlineWarn",    { undercurl = true, sp = p.warn })
hi("DiagnosticUnderlineInfo",    { undercurl = true, sp = p.cyan })
hi("DiagnosticUnderlineHint",    { undercurl = true, sp = p.mint })
hi("LspReferenceText",           { bg = p.bg_hover })
hi("LspReferenceRead",           { bg = p.bg_hover })
hi("LspReferenceWrite",          { bg = p.bg_select, underline = true })
hi("LspInlayHint",               { fg = p.fg_muted, bg = p.bg_panel, italic = true })

-- ==================== PLUGINS ====================
-- GitSigns
hi("GitSignsAdd",                { fg = p.mint, bg = p.none })
hi("GitSignsChange",             { fg = p.cyan, bg = p.none })
hi("GitSignsDelete",             { fg = p.crimson, bg = p.none })

-- Telescope (OPTIC HUD style)
hi("TelescopeNormal",            { fg = p.fg, bg = p.bg_panel })
hi("TelescopeBorder",            { fg = p.border, bg = p.bg_panel })
hi("TelescopePromptNormal",      { fg = p.fg, bg = p.bg_card })
hi("TelescopePromptBorder",      { fg = p.cyan, bg = p.bg_card })
hi("TelescopePromptTitle",       { fg = p.bg_void, bg = p.cyan, bold = true })
hi("TelescopePromptPrefix",      { fg = p.cyan, bg = p.bg_card, bold = true })
hi("TelescopePreviewTitle",      { fg = p.bg_void, bg = p.pink, bold = true })
hi("TelescopeResultsTitle",      { fg = p.fg_dim, bg = p.bg_panel, bold = true })
hi("TelescopeSelection",         { fg = p.pearl, bg = p.bg_select, bold = true })
hi("TelescopeSelectionCaret",    { fg = p.cyan, bg = p.bg_select, bold = true })
hi("TelescopeMatching",          { fg = p.pink, bold = true })

-- Blink.cmp
hi("BlinkCmpMenu",               { fg = p.fg, bg = p.bg_panel })
hi("BlinkCmpMenuBorder",         { fg = p.border, bg = p.bg_panel })
hi("BlinkCmpMenuSelection",      { fg = p.pearl, bg = p.bg_select, bold = true })
hi("BlinkCmpDoc",                { fg = p.fg_dim, bg = p.bg_panel })
hi("BlinkCmpDocBorder",          { fg = p.border, bg = p.bg_panel })
hi("BlinkCmpLabelMatch",         { fg = p.cyan, bold = true })
hi("BlinkCmpKind",               { fg = p.pink })
hi("BlinkCmpGhostText",          { fg = p.fg_muted, italic = true })

-- Neo-tree & Oil
hi("NeoTreeNormal",              { fg = p.fg_dim, bg = p.none })
hi("NeoTreeNormalNC",            { fg = p.fg_dim, bg = p.none })
hi("NeoTreeEndOfBuffer",         { fg = p.bg_void, bg = p.none })
hi("NeoTreeWinSeparator",        { fg = p.border, bg = p.none })
hi("NeoTreeDirectoryName",       { fg = p.cyan })
hi("NeoTreeDirectoryIcon",       { fg = p.cyan })
hi("NeoTreeRootName",            { fg = p.pink, bold = true })
hi("NeoTreeGitAdded",            { fg = p.mint })
hi("NeoTreeGitModified",         { fg = p.cyan })
hi("NeoTreeGitDeleted",          { fg = p.crimson })
hi("NeoTreeGitUntracked",        { fg = p.amber })
hi("NeoTreeIndentMarker",        { fg = p.fg_subtle })

-- Indent Blankline (subtle drafting hairlines + Prism scope)
hi("IblIndent",                  { fg = "#1B2431" })
hi("IblScope",                   { fg = p.cyan })

-- Which-Key
hi("WhichKey",                   { fg = p.cyan, bold = true })
hi("WhichKeyGroup",              { fg = p.pink })
hi("WhichKeyDesc",               { fg = p.fg })
hi("WhichKeySeparator",          { fg = p.fg_muted })
hi("WhichKeyFloat",              { bg = p.bg_panel })
hi("WhichKeyBorder",             { fg = p.border, bg = p.bg_panel })

-- Alpha Dashboard (OPTIC Prism gradient bands)
hi("OpticBannerTop",             { fg = p.cyan, bold = true })
hi("OpticBannerMid",             { fg = p.pearl, bold = true })
hi("OpticBannerBot",             { fg = p.pink, bold = true })
hi("OpticDashMuted",             { fg = p.fg_muted })
hi("OpticDashKey",               { fg = p.cyan, bold = true })
hi("OpticDashText",              { fg = p.fg })
