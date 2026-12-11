-- utf8（Neovim 默认内部编码即为 utf-8，此处仅确保全局 fileencoding）
vim.api.nvim_set_option_value("fileencoding", "utf-8", { scope = "global" })

-- jkhl 移动时光标周围保留 8 行
vim.opt.scrolloff = 8
vim.opt.sidescrolloff = 8

-- 使用相对行号（使用 vim.opt 确保全局生效，新建分屏/标签页不丢失）
vim.opt.number = true
vim.opt.relativenumber = true

-- 高亮所在行
vim.opt.cursorline = true

-- 显示左侧图标指示列
vim.opt.signcolumn = "yes"

-- 缩进 2 个空格等于一个 Tab
vim.opt.tabstop = 2
vim.opt.softtabstop = 2
vim.opt.shiftround = true

-- >> << 时移动长度
vim.opt.shiftwidth = 2

-- 空格替代 Tab
vim.opt.expandtab = true

-- 新行对齐当前行
vim.opt.autoindent = true
vim.opt.smartindent = true

-- 搜索大小写不敏感，除非包含大写
vim.opt.ignorecase = true
vim.opt.smartcase = true

-- 搜索不要高亮
vim.opt.hlsearch = false

-- 边输入边搜索
vim.opt.incsearch = true

-- 命令行高为 1，节省底部编辑空间
vim.opt.cmdheight = 1

-- 当文件被外部程序修改时，自动加载
vim.opt.autoread = true

-- 禁止折行
vim.opt.wrap = false

-- 光标在行首尾时 <Left><Right> 可以跳到下一行
vim.opt.whichwrap = "<,>,[,]"

-- 允许隐藏被修改过的 buffer
vim.opt.hidden = true

-- 鼠标支持
vim.opt.mouse = "a"

-- 禁止创建备份文件
vim.opt.backup = false
vim.opt.writebackup = false
vim.opt.swapfile = false

-- 更灵敏的 CursorHold / 诊断 / Git 状态响应
vim.opt.updatetime = 250

-- 缩短按键组合等待时间，减少插入模式输入 j 时的停顿感
vim.opt.timeoutlen = 300

-- split window 从下边和右边出现
vim.opt.splitbelow = true
vim.opt.splitright = true

-- 自动补全不自动选中
vim.opt.completeopt = "menu,menuone,noselect,noinsert"

-- 样式
vim.opt.termguicolors = true

-- 补全增强
vim.opt.wildmenu = true

-- Don't pass messages to |ins-completion-menu|
vim.opt.shortmess:append("c")

-- 补全最多显示 10 行
vim.opt.pumheight = 10

-- 永远显示 tabline
vim.opt.showtabline = 2

-- 使用增强状态栏插件后不再需要 vim 的模式提示
vim.opt.showmode = false

-- 持久化撤销（确保目录存在）
local undodir = vim.fn.stdpath("data") .. "/undo"
if vim.fn.isdirectory(undodir) == 0 then
  vim.fn.mkdir(undodir, "p")
end
vim.opt.undofile = true
vim.opt.undodir = undodir

-- 保存缓冲区确认
vim.opt.confirm = true


-- neovide
if vim.g.neovide then
  vim.keymap.set("n", "<C-=>", function()
    vim.g.neovide_scale_factor = vim.g.neovide_scale_factor + 0.1
  end)

  vim.keymap.set("n", "<C-->", function()
    vim.g.neovide_scale_factor = vim.g.neovide_scale_factor - 0.1
  end)

  vim.keymap.set("n", "<C-0>", function()
    vim.g.neovide_scale_factor = 1.0
  end)
end

