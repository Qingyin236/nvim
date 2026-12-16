-- Shortcut functions
local map = vim.keymap.set

-- Map 'jk' to Esc in insert mode
map('i', 'jk', '<Esc>', { noremap = true, silent = true, desc = "Exit insert mode" })

-- Map Ctrl + a to select all in normal mode
map('n', '<C-a>', function()
  vim.cmd('normal! ggVG')
end, { noremap = true, silent = true, desc = "Select all text" })

-- Use uppercase Y to copy to system clipboard in normal mode
map('n', 'Y', '"+yy', { noremap = true, silent = true, desc = "Yank line to system clipboard" })

-- Use uppercase Y to copy to system clipboard in visual mode
map('v', 'Y', '"+y', { noremap = true, silent = true, desc = "Yank selection to system clipboard" })

-- Plugin key mappings
-- nvim-tree file explorer
map("n", "<leader>e", "<cmd>NvimTreeToggle<CR>", { desc = "Toggle File Explorer (nvim-tree)" })

-- BufferLine tab navigation & safe buffer close
map("n", "H", "<cmd>BufferLineCyclePrev<CR>", { desc = "Previous buffer" })
map("n", "L", "<cmd>BufferLineCycleNext<CR>", { desc = "Next buffer" })

local function safe_close_current_buffer()
  local cur = vim.api.nvim_get_current_buf()
  if vim.bo[cur].modified then
    vim.notify("当前缓冲区有未保存修改，请先保存或使用 :bd!", vim.log.levels.WARN)
    return
  end
  local listed = vim.tbl_filter(function(b)
    return b.bufnr ~= cur and vim.api.nvim_buf_is_valid(b.bufnr)
  end, vim.fn.getbufinfo({ buflisted = 1 }))

  if #listed > 0 then
    table.sort(listed, function(a, b)
      return (a.lastused or 0) > (b.lastused or 0)
    end)
    vim.api.nvim_win_set_buf(0, listed[1].bufnr)
  else
    vim.cmd("enew")
  end
  pcall(vim.api.nvim_buf_delete, cur, { force = false })
end

map("n", "<leader>qd", safe_close_current_buffer, { desc = "Close Current Buffer (Keep Layout)" })
map("n", "<leader>qo", "<cmd>BufferLineCloseOthers<CR>", { desc = "Close Other Buffers" })

-- Window navigation with Ctrl + arrow keys
map("n", "<C-h>", "<C-w>h", { noremap = true, silent = true, desc = "Navigate left window" })
map("n", "<C-j>", "<C-w>j", { noremap = true, silent = true, desc = "Navigate down window" })
map("n", "<C-k>", "<C-w>k", { noremap = true, silent = true, desc = "Navigate up window" })
map("n", "<C-l>", "<C-w>l", { noremap = true, silent = true, desc = "Navigate right window" })

-- LSP key mappings
-- 清理 Neovim 0.11+ 默认的 gr* 映射，避免与自定义 gr 查找引用产生 300ms 前缀等待
for _, lhs in ipairs({ "grn", "gra", "grr", "gri", "grt", "grx" }) do
  pcall(vim.keymap.del, "n", lhs)
end
pcall(vim.keymap.del, "x", "gra")
pcall(vim.keymap.del, "v", "gra")

local function lsp_telescope_or_buf(picker, fallback)
  return function()
    local ok, builtin = pcall(require, "telescope.builtin")
    if ok and type(builtin[picker]) == "function" then
      builtin[picker]()
    else
      fallback()
    end
  end
end

-- Code navigation（单结果直跳，多结果使用 Telescope 预览列表）
map("n", "gd", lsp_telescope_or_buf("lsp_definitions", vim.lsp.buf.definition), { desc = "Goto Definition" })
map("n", "gD", function() vim.lsp.buf.declaration() end, { desc = "Goto Declaration" })
map("n", "gt", lsp_telescope_or_buf("lsp_type_definitions", vim.lsp.buf.type_definition), { desc = "Goto Type Definition" })
map("n", "gi", lsp_telescope_or_buf("lsp_implementations", vim.lsp.buf.implementation), { desc = "Goto Implementation" })
map("n", "gr", lsp_telescope_or_buf("lsp_references", vim.lsp.buf.references), { desc = "Find References" })

-- Code hints and information
map("n", "K", function() vim.lsp.buf.hover() end, { desc = "Hover Documentation" })
-- 避免与 <C-k> 向上切窗口冲突，将函数签名帮助改绑到 gK 和 <leader>cs
map("n", "gK", function() vim.lsp.buf.signature_help() end, { desc = "Signature Documentation" })
map("n", "<leader>cs", function() vim.lsp.buf.signature_help() end, { desc = "LSP Signature Help" })

-- Code actions
map("n", "<leader>ca", function() vim.lsp.buf.code_action() end, { desc = "Code Action" })
map("n", "<leader>rn", function() vim.lsp.buf.rename() end, { desc = "Rename Symbol" })
map("n", "<leader>cf", function() vim.lsp.buf.format({ async = true }) end, { desc = "Format Code" })
map("n", "<leader>co", function()
  vim.lsp.buf.code_action({ context = { only = { "source.organizeImports" } }, apply = true })
end, { desc = "Organize Imports" })
map("n", "<leader>uh", function()
  local enabled = vim.lsp.inlay_hint.is_enabled({ bufnr = 0 })
  vim.lsp.inlay_hint.enable(not enabled, { bufnr = 0 })
  vim.notify("LSP Inlay Hints: " .. (not enabled and "ON" or "OFF"), vim.log.levels.INFO, { title = "LSP", timeout = 2000 })
end, { desc = "Toggle LSP Inlay Hints" })

-- Diagnostic errors（使用 Neovim 0.12 新 API，避免与 DAP 的 <leader>dl/<leader>df 冲突）
map("n", "[d", function() vim.diagnostic.jump({ count = -1, float = true }) end, { desc = "Previous Diagnostic" })
map("n", "]d", function() vim.diagnostic.jump({ count = 1, float = true }) end, { desc = "Next Diagnostic" })
map("n", "<leader>cd", function() vim.diagnostic.open_float() end, { desc = "Line Diagnostics (Float)" })
map("n", "<leader>xl", function() vim.diagnostic.setloclist() end, { desc = "Diagnostics Location List" })
map("n", "<leader>xq", function() vim.diagnostic.setqflist() end, { desc = "Diagnostics Quickfix List (Replaces QF)" })

-- 项目级构建、测试、ESP-IDF 烧录与串口监视（独立 <leader>R 分组）
require("config.project_tasks").setup_commands()
map("n", "<leader>Rb", function() require("config.project_tasks").build() end, { desc = "Project: Build (ESP-IDF/CMake/Make)" })
map("n", "<leader>Rt", function() require("config.project_tasks").test() end, { desc = "Project: Run Tests (CTest/Make)" })
map("n", "<leader>Rf", function() require("config.project_tasks").flash() end, { desc = "ESP-IDF: Flash" })
map("n", "<leader>Rm", function() require("config.project_tasks").monitor() end, { desc = "ESP-IDF: Serial Monitor" })
map("n", "<leader>Rl", function() require("config.project_tasks").show_log() end, { desc = "Project: Show Build/Test Log" })

-- AI coding assistant
map("n", "<leader>a", "<cmd>CodeCompanionChat<CR>", { desc = "Open Code Companion Chat" })

-- File manager（改绑至 <leader>rf，避免与 <leader>rc / <leader>rn 前缀重叠）
map("n", "<leader>rf", function()
  require("ranger-nvim").open(true)
end, {
  noremap = true,
  silent = true,
  desc = "Open File Manager (Ranger)",
})

-- CompetiTest
map('n', '<leader>cr', ':CompetiTest run<CR>', {
  noremap = true,
  silent = true,
  desc = "Run test cases"
})

map('n', '<leader>cp', ':CompetiTest receive problem<CR>', {
  noremap = true,
  silent = true,
  desc = "Receive problem"
})

-- FlutterTree
map('n', '<leader>fo', '<cmd>FlutterOutlineToggle<CR>', { desc = 'Toggle Flutter Outline' })

-- nvim-dap debugging
-- Basic debugging control
map("n", "<F5>", function() require("dap").continue() end,
  { desc = "DAP: Start/continue debugging" })
map("n", "<F10>", function() require("dap").step_over() end,
  { desc = "DAP: Step over" })
map("n", "<F11>", function() require("dap").step_into() end,
  { desc = "DAP: Step into" })
map("n", "<F12>", function() require("dap").step_out() end,
  { desc = "DAP: Step out" })
map("n", "<F6>", function() require("dap").terminate() end,
  { desc = "DAP: Terminate debugging session" })
map("n", "<F9>", function() require("dap").restart() end,
  { desc = "DAP: Restart debugging" })

-- Breakpoint control
map("n", "<leader>b", function() require("dap").toggle_breakpoint() end,
  { desc = "DAP: Toggle breakpoint" })
map("n", "<leader>B", function() require("dap").set_breakpoint(vim.fn.input("Breakpoint condition: ")) end,
  { desc = "DAP: Set conditional breakpoint" })
map("n", "<leader>lp", function() require("dap").set_breakpoint(nil, nil, vim.fn.input("Log point message: ")) end,
  { desc = "DAP: Set log point" })
map("n", "<leader>cb", function() require("dap").clear_breakpoints() end,
  { desc = "DAP: Clear all breakpoints" })

-- Debugging UI
map("n", "<leader>du", function()
  require("dap")
  require("dapui").toggle()
end, { desc = "DAP: Toggle debugging UI" })
map("n", "<leader>dr", function() require("dap").repl.open() end,
  { desc = "DAP: Open REPL" })
map("n", "<leader>dl", function() require("dap").run_last() end,
  { desc = "DAP: Run last configuration" })

-- Variable inspection
map({ "n", "v" }, "<leader>dh", function() require("dap.ui.widgets").hover() end,
  { desc = "DAP: Hover inspect variable" })
map({ "n", "v" }, "<leader>dp", function() require("dap.ui.widgets").preview() end,
  { desc = "DAP: Preview variable" })
map("n", "<leader>df", function()
  local widgets = require("dap.ui.widgets")
  widgets.centered_float(widgets.frames)
end, { desc = "DAP: View call stack" })
map("n", "<leader>ds", function()
  local widgets = require("dap.ui.widgets")
  widgets.centered_float(widgets.scopes)
end, { desc = "DAP: View scopes" })

-- Dropbar navigation（惰性 require，避免启动时强制加载 dropbar）
map('n', '<Leader>;', function() require("dropbar.api").pick() end, { desc = "Dropbar: Pick element" })
map('n', '[c', function() require("dropbar.api").goto_context_start() end, { desc = "Dropbar: Go to context start" })
map('n', ']c', function() require("dropbar.api").select_next_context() end, { desc = "Dropbar: Select next context" })

-- 普通模式：<leader>cc 注释当前行，<leader>cu 取消注释
map('n', '<leader>cc', ':TComment<CR>', { desc = '取消/注释当前行' })

-- 可视模式：<leader>cc 注释选中区域，<leader>cu 取消选中区域注释
map('v', '<leader>cc', ":'<,'>TComment<CR>", { desc = '取消/注释选中区域' })


map('n', '<leader>ff', '<cmd>Telescope find_files<cr>', { desc = 'Find Files (包括隐藏文件)' })
map('n', '<leader>fF', '<cmd>Telescope find_files no_ignore=true<cr>', { desc = 'Find Files (包括忽略文件)' })

-- 内容搜索
map('n', '<leader>fg', '<cmd>Telescope live_grep<cr>', { desc = '项目内内容搜索' })
map('n', '<leader>fG', '<cmd>Telescope live_grep grep_open_files=true<cr>', { desc = '仅搜索打开的文件内容' })

-- 缓冲区相关
map('n', '<leader>fb', '<cmd>Telescope buffers<cr>', { desc = '搜索缓冲区' })
map('n', '<leader>fB', '<cmd>Telescope buffers show_all_buffers=true<cr>', { desc = '搜索所有缓冲区' })

-- 特定场景搜索（含 LSP 符号、光标词、最近文件与恢复上次检索）
map('n', '<leader>fh', '<cmd>Telescope help_tags<cr>', { desc = '搜索帮助文档' })
map('n', '<leader>fm', '<cmd>Telescope marks<cr>', { desc = '搜索标记' })
map('n', '<leader>fd', '<cmd>Telescope diagnostics<cr>', { desc = '搜索诊断信息' })
map('n', '<leader>fc', '<cmd>Telescope commands<cr>', { desc = '搜索命令' })
map('n', '<leader>fs', '<cmd>Telescope lsp_document_symbols<cr>', { desc = '当前文件符号（函数/类型）' })
map('n', '<leader>fS', '<cmd>Telescope lsp_dynamic_workspace_symbols<cr>', { desc = '工作区全局符号' })
map('n', '<leader>fw', '<cmd>Telescope grep_string<cr>', { desc = '搜索光标下词' })
map('n', '<leader>fr', '<cmd>Telescope oldfiles<cr>', { desc = '最近打开的文件' })
map('n', '<leader>fR', '<cmd>Telescope resume<cr>', { desc = '恢复上次 Telescope 搜索' })
-- internal terminal（同时兼容 Kitty / tmux 发送的 <C-/> 与 <C-_>，不占用原生 <C-t>）
map("n", "<C-/>", "<cmd>ToggleTerm<CR>", { desc = "Toggle Terminal" })
map("n", "<C-_>", "<cmd>ToggleTerm<CR>", { desc = "Toggle Terminal" })
-- resize the windows size
map("n", "<M-Up>", "<C-w>+", { noremap = true, silent = true, desc = "Increase window height" })
map("n", "<M-Down>", "<C-w>-", { noremap = true, silent = true, desc = "Decrease window height" })
map("n", "<M-Right>", "<C-w>>", { noremap = true, silent = true, desc = "Increase window width" })
map("n", "<M-Left>", "<C-w><", { noremap = true, silent = true, desc = "Decrease window width" })


-- open claude code
map('n', '<leader>cl', '<cmd>ClaudeCode<CR>', { desc = 'Toggle Claude Code' })


-- Markdown 浏览器预览（单键开关，消除 <leader>mk / <leader>mks 前缀重叠）
map('n', '<leader>mk', '<cmd>MarkdownPreviewToggle<CR>', { desc = 'Markdown: Toggle Browser Preview' })

-- 快捷键速查清单浮窗（:Keymaps 或 <Space>?）
local keymaps_win = nil
local function open_keymaps_cheatsheet()
  if keymaps_win and vim.api.nvim_win_is_valid(keymaps_win) then
    vim.api.nvim_win_close(keymaps_win, true)
    keymaps_win = nil
    return
  end

  local doc_path = vim.fn.stdpath("config") .. "/KEYMAPS.md"
  if vim.fn.filereadable(doc_path) ~= 1 then
    vim.notify("未找到快捷键清单文件: " .. doc_path, vim.log.levels.WARN)
    return
  end

  local lines = vim.fn.readfile(doc_path)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].filetype = "markdown"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].modifiable = false

  local width = math.min(math.floor(vim.o.columns * 0.84), 110)
  local height = math.floor(vim.o.lines * 0.82)
  local row = math.floor((vim.o.lines - height) / 2 - 1)
  local col = math.floor((vim.o.columns - width) / 2)

  keymaps_win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.max(row, 0),
    col = math.max(col, 0),
    style = "minimal",
    border = "rounded",
    title = "  Keymaps (q/Esc 关闭 · / 搜索 · e 编辑) ",
    title_pos = "center",
  })

  vim.wo[keymaps_win].wrap = true
  vim.wo[keymaps_win].cursorline = true

  local close = function()
    if keymaps_win and vim.api.nvim_win_is_valid(keymaps_win) then
      vim.api.nvim_win_close(keymaps_win, true)
    end
    keymaps_win = nil
  end

  vim.keymap.set("n", "q", close, { buffer = buf, silent = true, nowait = true })
  vim.keymap.set("n", "<Esc>", close, { buffer = buf, silent = true, nowait = true })
  vim.keymap.set("n", "e", function()
    close()
    vim.cmd.edit(vim.fn.fnameescape(doc_path))
  end, { buffer = buf, silent = true, nowait = true })
end

vim.api.nvim_create_user_command("Keymaps", open_keymaps_cheatsheet, {
  desc = "Open Neovim keymaps cheatsheet",
})
map("n", "<leader>?", open_keymaps_cheatsheet, { desc = "Show Keymaps Cheatsheet" })




