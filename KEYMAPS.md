# Neovim 快捷键速查清单

> `<Leader>` = `Space`（空格） · `<LocalLeader>` = `\` · `<C-x>` = `Ctrl + x` · `<M-x>` = `Alt + x`
>
> 在 Neovim 中按 **`<Space>?`** 或执行 **`:Keymaps`** 可随时打开此清单（在浮窗内按 `q` 或 `Esc` 关闭，按 `/` 可搜索关键词，按 `e` 编辑）。
> 按 **`<Space>`** 后稍等片刻，`which-key` 也会自动提示当前可用键位。

---

## 1. 基础编辑与剪贴板

| 模式 | 快捷键 | 说明 |
|---|---|---|
| `i` | `jk` | 退出插入模式（等效 `<Esc>`） |
| `n` | `<C-a>` | 全选当前文件内容（注：tmux 前缀为 `C-a` 时需按两次 `C-a` 发送到 Neovim） |
| `n` / `v` | `Y` | 复制当前行 / 选中区域到系统剪贴板 |
| `n` / `v` | `<Space>cc` | 注释 / 取消注释当前行或选中区域（`tcomment`） |
| `n` | `gcc` / `gc<motion>` | 原生 / 注释插件行注释与区域注释 |
| `n` | `<C-n>` | 多光标选中当前词并向下继续匹配（`vim-visual-multi`） |
| `n` | `<CR>` / `<BS>` | 逐级扩大 / 缩小括号、引号、标签选区（`wildfire.vim`） |
| `n` | `ys` / `cs` / `ds` | 添加 / 修改 / 删除成对包裹符号（`vim-surround`） |
| `i` | `<M-e>` | 快速用括号/引号包裹后续内容（`nvim-autopairs`） |
| `i` | `<C-w>` | 删除光标前一个单词（Vim 标准） |
| `n` / `x` / `o` | `s` | Flash 屏幕内极速跳转（输入 2 字符定位任意位置） |
| `n` / `x` / `o` | `gs` | Flash Treesitter 语法节点选择/跳转（不覆盖 `vim-surround` 的可视模式 `S`） |
| `o` | `r` / `R` | Flash 远程操作（如 `yr` 远程复制）/ Treesitter 远程搜索 |
| `c` | `<C-s>` | 在 `/` 或 `?` 搜索时切换 Flash 跳转标签 |
| `n` | `<Space>?` | 打开本快捷键清单浮窗（命令 `:Keymaps`） |

---

## 2. 文件树、缓冲区与窗口管理

| 模式 | 快捷键 | 说明 |
|---|---|---|
| `n` | `<Space>e` | 打开 / 关闭左侧文件树（`nvim-tree`） |
| `n` | `<Space>rf` | 打开 Ranger 文件管理器 |
| `n` | `H` / `L` | 切换到上一个 / 下一个 Buffer 标签（`bufferline`） |
| `n` | `<Space>qd` | 安全关闭当前 Buffer（保留左侧文件树布局） |
| `n` | `<Space>qo` | 关闭除当前外的所有 Buffer |
| `n` | `<C-h>` / `<C-j>` / `<C-k>` / `<C-l>` | 切换左 / 下 / 上 / 右分屏窗口 |
| `n` | `<M-Up>` / `<M-Down>` | 增加 / 减少当前窗口高度 |
| `n` | `<M-Right>` / `<M-Left>` | 增加 / 减少当前窗口宽度 |
| `n` | `<Space>z` | 放大 / 还原当前窗口（`NeoZoom`） |

### 左侧 `nvim-tree` 窗口内常用键
| 快捷键 | 说明 |
|---|---|
| `<CR>` / `o` | 在右侧编辑区打开文件 / 展开目录 |
| `v` / `s` | 垂直分屏 / 水平分屏打开文件 |
| `a` / `d` / `r` | 新建文件或目录（以 `/` 结尾）/ 删除 / 重命名 |
| `x` / `c` / `p` | 剪切 / 复制 / 粘贴文件 |
| `H` / `I` | 切换显示隐藏文件（dotfiles）/ Git 忽略文件 |
| `R` / `q` | 刷新文件树 / 关闭文件树 |

---

## 3. 模糊搜索（Telescope）

| 模式 | 快捷键 | 说明 |
|---|---|---|
| `n` | `<Space>ff` | 查找项目文件（已自动忽略 `build/`、`.git/`、`node_modules/` 等产物目录） |
| `n` | `<Space>fF` | 查找文件（包含 `.gitignore` 忽略的文件） |
| `n` | `<Space>fg` | 全局内容搜索（Live Grep） |
| `n` | `<Space>fG` | 仅在已打开的缓冲区内搜索内容 |
| `n` | `<Space>fw` | 全局搜索光标下的词（`grep_string`） |
| `n` | `<Space>fs` / `<Space>fS` | 搜索当前文件符号（函数/类/结构体）/ 工作区全局符号 |
| `n` | `<Space>fr` / `<Space>fR` | 最近打开的文件 / 恢复上次 Telescope 搜索 |
| `n` | `<Space>fb` / `<Space>fB` | 搜索缓冲区（浮窗内 `<C-d>`/`dd` 可直接关闭）/ 所有缓冲区 |
| `n` | `<Space>fd` | 搜索诊断报错与警告 |
| `n` | `<Space>fm` | 搜索标记（Marks） |
| `n` | `<Space>fh` | 搜索 Neovim 帮助文档 |
| `n` | `<Space>fc` | 搜索可用命令 |

---

## 4. LSP 代码导航、操作与诊断

| 模式 | 快捷键 | 说明 |
|---|---|---|
| `n` | `gd` | 跳转到定义（单结果直跳，多结果用 Telescope 预览） |
| `n` | `gD` | 跳转到声明（Declaration） |
| `n` | `gt` | 跳转到类型定义（Telescope 预览） |
| `n` | `gi` | 跳转到实现（Telescope 预览） |
| `n` | `gr` | 查找所有引用（0ms 无重叠延迟，Telescope 预览） |
| `n` | `<C-t>` | 返回上一级标签栈（Neovim 原生，不再被终端映射占用） |
| `n` | `K` | 悬停查看文档（Hover） |
| `n` | `gK` / `<Space>cs` | 查看函数签名帮助（Signature Help） |
| `n` | `<Space>ca` | 代码操作 / 快速修复（Code Action） |
| `n` | `<Space>rn` | 全局重命名符号（Rename） |
| `n` | `<Space>cf` | 格式化当前代码（Format） |
| `n` | `<Space>co` | 整理导入（Organize Imports） |
| `n` | `<Space>ch` | C/C++ 头文件与源文件一键互切（`clangd` 缓冲专属） |
| `n` | `<Space>uh` | 开关 LSP 内联类型/参数提示（Inlay Hints） |
| `n` | `[d` / `]d` | 跳转到上一个 / 下一个诊断报错（自动浮窗预览） |
| `n` | `<Space>cd` | 浮窗查看当前行诊断详情 |
| `n` | `<Space>xl` | 打开 LSP 诊断 Location List（**推荐**：不覆盖构建 Quickfix） |
| `n` | `<Space>xq` | 将 LSP 诊断写入 Quickfix List（**注意：会替换当前构建 Quickfix**） |
| `n` | `[q` / `]q` | 跳转到上一个 / 下一个 Quickfix 条目（Neovim 原生 `:cprev` / `:cnext`） |

### 顶部代码面包屑导航（Dropbar）
| 模式 | 快捷键 | 说明 |
|---|---|---|
| `n` | `<Space>;` | 交互式点选顶部结构路径（Pick） |
| `n` | `[c` / `]c` | 跳转到当前上下文起始处 / 下一个上下文块 |

---

## 5. 自动补全（blink.cmp）、片段与命令行（wilder）

| 模式 | 快捷键 | 说明 |
|---|---|---|
| `i` | `<C-Space>` | 手动触发补全 / **按需打开或关闭文档浮窗** |
| `i` / `s` | `<Tab>` | 菜单打开时选下一项（最多 8 行）；LuaSnip 片段展开后跳到下一占位符 |
| `i` / `s` | `<S-Tab>` | 菜单打开时选上一项；LuaSnip 片段展开后跳到上一占位符 |
| `i` | `<C-n>` / `<C-p>` | 选中下一个 / 上一个补全项 |
| `i` | `<CR>` | 已选候选时确认补全；未选候选时正常换行 |
| `i` | `<C-e>` | 关闭补全菜单 |
| `i` | `<C-b>` / `<C-f>` | 向上 / 向下滚动补全文档 |
| `:` | `<Tab>` / `<S-Tab>` | 命令行候选列表上下切换（`wilder.nvim`） |

---

## 6. 项目构建、测试、烧录、监视与终端

### 项目级工作流（`<Space>R` 分组）
| 模式 | 快捷键 | 说明 |
|---|---|---|
| `n` | `<Space>Rb` | 构建当前项目（ESP-IDF 走 `idf.py build`，CMake 复用 `cmake-tools`，Makefile 走 `make`） |
| `n` | `<Space>Rt` | 运行当前项目测试（CMake 走匹配构建/Preset 的 `ctest`，Makefile 走 `make test`/`check`） |
| `n` | `<Space>Rf` | ESP-IDF 烧录（ToggleTerm 独立窗口，优先使用 `ESPPORT`/项目设置，缺失时再询问） |
| `n` | `<Space>Rm` | ESP-IDF 串口监视（ToggleTerm 独立窗口，允许只监视或只构建） |
| `n` | `<Space>Rl` | 打开最近一次项目构建 / 测试的完整原始输出日志（含链接/配置错误） |

### 浮动终端与 ToggleTerm
| 模式 | 快捷键 | 说明 |
|---|---|---|
| `n` / `t` | `<M-t>` / `<Space>tf` | 打开 / 隐藏居中圆角通用浮动终端（后台保活，支持运行任意命令与 TUI，命令 `:FloatTerm`） |
| `t` / `n` | `<M-d>` / `<M-x>` | 在 OpenCode / 通用浮窗内：**`Alt+d` 隐藏至后台继续运行** / **`Alt+x` 彻底退出进程** |
| `n` / `t` | `<C-/>`（或 `<C-_>`） | 打开 / 隐藏底部横屏终端（兼容 Kitty + tmux；`<C-t>` 已还给原生标签栈返回） |
| `t` | `<Esc>` | 在 ToggleTerm 内退出终端模式回到普通模式（不影响浮窗 / LazyGit / Ranger / OpenCode） |
| `n` | `<Space>rc` | 在浮动终端中编译/运行当前单文件（支持 C/C++/Python/Lua/Rust/JS/TS/Java/Dart，兼容含空格与中文路径） |

---

## 7. 调试器（nvim-dap / dap-ui）

| 模式 | 快捷键 | 说明 |
|---|---|---|
| `n` | `<F5>` | 启动 / 继续调试 |
| `n` | `<F10>` / `<F11>` / `<F12>` | 单步跳过（Over）/ 单步进入（Into）/ 单步跳出（Out） |
| `n` | `<F6>` / `<F9>` | 终止调试 / 重启调试 |
| `n` | `<Space>b` / `<Space>B` | 切换断点 / 设置条件断点 |
| `n` | `<Space>lp` / `<Space>cb` | 设置日志断点 / 清除所有断点 |
| `n` | `<Space>du` | 打开 / 关闭调试界面（DAP UI） |
| `n` | `<Space>dr` / `<Space>dl` | 打开调试 REPL / 重新运行上次调试配置 |
| `n` / `v` | `<Space>dh` / `<Space>dp` | 悬停查看变量 / 预览变量 |
| `n` | `<Space>df` / `<Space>ds` | 浮窗查看调用栈（Frames）/ 作用域（Scopes） |

---

## 8. OpenCode、Git（Gitsigns / LazyGit）、Markdown 与效率工具

### OpenCode 浮窗与代码联动（`opencode.nvim`）
| 模式 | 快捷键 | 说明 |
|---|---|---|
| `n` / `t` | `<M-o>` / `<Space>ot` | 打开 / 隐藏居中圆角 OpenCode 浮窗（后台保活，自动附着当前目录最新会话；浮窗内 `Alt+d` 隐藏、`Alt+x` 退出） |
| `n` / `x` | `<Space>oa` | 发送当前光标位置或选中代码（`@this`）向 OpenCode 提问 |
| `n` / `x` | `<Space>ob` | 发送当前文件上下文（`@buffer`）向 OpenCode 提问 |
| `n` / `x` | `<Space>od` | 发送当前缓冲区/选区 LSP（`clangd`）诊断向 OpenCode 提问 |
| `n` / `x` | `<Space>os` | 打开 OpenCode 功能菜单（内置 Prompts + Commands） |

### Git 行内操作（`gitsigns.nvim`）与 LazyGit
| 模式 | 快捷键 | 说明 |
|---|---|---|
| `n` | `<Space>lg` | 浮窗打开 LazyGit |
| `n` | `]h` / `[h` | 跳转到下一个 / 上一个 Git 改动块（Hunk） |
| `n` | `<Space>gp` | 浮窗预览当前改动块 Diff |
| `n` / `v` | `<Space>gs` / `<Space>gr` | 暂存（Stage）/ 撤销（Reset）当前或选中改动块 |
| `n` | `<Space>gS` / `<Space>gR` / `<Space>gu` | 暂存整个文件 / 重置整个文件 / 撤回上次暂存 |
| `n` | `<Space>gb` / `<Space>gB` | 浮窗查看当前行完整 Git Blame / 开关行尾实时 Blame |
| `n` | `<Space>gd` | 对当前文件打开 Git Diff 对比视图 |
| `o` / `x` | `ih` | 选中当前 Git 改动块文本对象（如 `vih` / `dih`） |

### Markdown（Obsidian 风格渲染）与其他工具
| 模式 | 快捷键 | 说明 |
|---|---|---|
| `n` | `<Space>mr` | 开关 Obsidian 风格内嵌渲染（`render-markdown.nvim`，支持 Callout / 双链 / 复选框 / `==高亮==` / YAML） |
| `n` | `<Space>mk` | 开关浏览器 Markdown 实时预览（`MarkdownPreviewToggle`） |
| `n` | `<Space>a` | 打开 CodeCompanion AI 聊天窗口 |
| `n` | `<Space>cl` / `<C-,>` | 打开 / 切换 Claude Code 终端（`<Space>cC` 继续会话，`<Space>cV` 详细模式） |
| `i` | `<C-CR>` / `<C-j>` / `<C-l>` / `<C-]>` | Supermaven：接受全部 / 接受单词 / 接受单行 / 清除建议 |
| `n` / `v` | `<Space>tw` | 翻译光标下单词 / 选中文本（`kd_translate`） |
| `n` | `<Space>un` / `<Space>nh` | 清除所有通知弹窗 / 查看通知历史（`nvim-notify`） |
| `n` | `<Space>dtu` / `<Space>dtf` | 打开数据库 UI / 查找数据库缓冲（`vim-dadbod`） |
| `n` | `<Space>cr` / `<Space>cp` | 竞赛编程运行测试 / 接收题目（`CompetiTest`） |
| `n` | `<Space>fo` | 打开 / 关闭 Flutter Outline |

---

## 9. 常用命令速查

| 命令 | 说明 |
|---|---|
| `:Keymaps` | 浮窗打开本快捷键清单 |
| `:OpencodeToggle` / `:OpencodeSession` | 打开或隐藏 OpenCode 浮窗 / 查看当前目录绑定的 OpenCode 目标会话 |
| `:FloatTerm` | 打开或隐藏后台常驻通用浮动终端 |
| `:RenderMarkdown toggle` | 开关 Obsidian 风格 Markdown 内嵌渲染 |
| `:ProjectBuild [cmake\|make\|idf]` | 构建当前项目（混合项目可显式指定构建系统） |
| `:ProjectTest [cmake\|make]` | 运行当前项目测试 |
| `:ProjectFlash` / `:ProjectMonitor` / `:ProjectSelectPort` | ESP-IDF 烧录 / 串口监视 / 重选串口 |
| `:ProjectTaskLog [run_id]` | 查看完整构建 / 测试原始日志 |
| `:CMakeGenerate` / `:CMakeBuild` / `:CMakeRun` / `:CMakeSelectConfigurePreset` | CMake 配置、编译、运行与 Preset 切换 |
| `:LspClangdSwitchSourceHeader` | C/C++ 头文件与源文件快速切换 |
| `:Lazy` / `:Mason` | 插件管理界面 / LSP 与 DAP 工具管理界面 |
| `:TSUpdate` / `:checkhealth` | 更新 Tree-sitter 解析器 / 检查 Neovim 健康状态 |
