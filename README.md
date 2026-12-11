# Neovim 配置（嵌入式 C/C++ · CMake · Makefile · 多语言开发）

一套基于 [lazy.nvim](https://github.com/folke/lazy.nvim) 与 Neovim `v0.12` 原生 LSP / Tree-sitter API 打造的个人 Neovim 配置，围绕 **ESP32-P4 / ESP-IDF、ARM 交叉编译、CMake / Presets、Makefile 以及 C/C++ 单文件练习** 进行了深度优化，同时兼顾 Lua、Python、TypeScript / Web、Rust 与 Markdown 日常开发。

> 详细工作流指南见 [USAGE.md](./USAGE.md)，完整快捷键总表见 [KEYMAPS.md](./KEYMAPS.md)（在 Neovim 内按 `<Space>?` 或执行 `:Keymaps` 可随时浮窗查阅）。

---

## 核心特性

- **目录直达分屏**：运行 `nvim .` 或 `nvim <目录>` 自动跳过欢迎页，锁定根目录并进入「左侧 30 列 `nvim-tree` 文件树 + 右侧编辑区」布局；默认显示 dotfiles（`.clangd`、`.gitignore` 等）与 Git 状态。
- **精准的 C/C++ `clangd` 支持**：
  - `--query-driver` 收紧至明确的工具链白名单（主机 GCC/G++、ARM 裸机 `arm-none-eabi`、嵌入式 Linux `arm-*linux-gnueabihf`、ESP32-P4 `riscv32-esp-elf`），避免无限制通配符与误探测错误。
  - ESP-IDF 项目自动定位顶层工程根目录（不被组件级 `CMakeLists.txt` 或外层 `.git` 干扰）；独立单文件自动启用 `-std=c23` / `-std=c++23` 回退，有真实编译数据库的项目严格遵循 `compile_commands.json`。
  - 修复 `cmake-tools.nvim` 切换 Preset / 构建目录时 `compile_commands.json` 软链接不更新的问题，并防止保存 ESP-IDF 的 `CMakeLists.txt` 误触发原生 CMake 重新生成。
- **统一的项目级构建 / 测试 / 烧录 / 监视工作流（`<Space>R` 分组）**：
  - 自动识别 **ESP-IDF / CMake / Makefile** 及混合项目，异步执行且使用独立 `cwd`（不改变 Neovim 全局工作目录）。
  - ESP-IDF 与 Makefile 构建失败时精确解析相对报错路径送入 Quickfix，完整原始日志（含无行号的链接/配置错误）保留于 `:ProjectTaskLog`（`<Space>Rl`），并防止并发旧任务覆盖新任务的 Quickfix。
  - ESP-IDF 烧录（`<Space>Rf`）与串口监视（`<Space>Rm`）拆分为独立 ToggleTerm 任务，优先继承当前终端环境与 `ESPPORT` / 项目配置，绝不在全局写死串口设备名。
- **克制流畅的补全与编辑体验**：
  - `blink.cmp` 补全菜单最多显示 8 行，不预选第一项（未选中时 `<CR>` 正常换行，选中后确认补全，C/C++ 函数不插双份括号）。
  - 文档浮窗改为 `<C-Space>` 按需开关，保留函数签名浮窗提示；`LuaSnip` 展开后支持 `<Tab>` / `<S-Tab>` 前后跳转占位符。
  - ToggleTerm 终端使用 `<C-/>`（兼容 Kitty + tmux 的 `<C-_>`）开关，恢复普通模式原生 `<C-t>` 标签栈返回；终端内 `<Esc>` 退出终端模式仅作用于 ToggleTerm，不影响 LazyGit / Ranger / Claude Code。
- **清晰可控的 LSP 与保存行为**：
  - 关闭 `mason-lspconfig` v2 默认的全局 `automatic_enable`，显式按需启用并加载自定义配置，避免未配置工具（如 `stylua`、`marksman` 等）意外附加。
  - 保留上游 `on_attach` 命令（如 `:LspEslintFixAll`、`:LspTypescriptSourceAction`、`:LspClangdSwitchSourceHeader`），为 ESLint 保存自动修复使用独立 augroup 防重复触发，`ts_ls` 关闭格式化避免冲突。

---

## 环境要求与安装

### 1. 基础环境
- **Neovim**：推荐 `v0.12+`（最低 `v0.11+`）
- **终端与字体**：支持 TrueColor 的终端（如 Kitty + tmux + zsh）及任意 Nerd Font（如 `JetBrainsMono Nerd Font Mono`）
- **常用系统工具**：`git`、`curl`、`ripgrep`（`rg`）、`fd`、`nodejs` / `npm`、`gcc` / `g++`、`cmake` / `ctest`、`make` / `ninja`、`python3`、`lazygit`、`ranger`、`tree-sitter-cli`

Ubuntu / Debian 示例安装：

```bash
sudo apt update
sudo apt install -y git curl ripgrep fd-find build-essential cmake ninja-build python3 nodejs npm ranger
```

### 2. 克隆配置并启动

```bash
# 如已有旧配置，建议先备份
mv ~/.config/nvim ~/.config/nvim.bak 2>/dev/null || true

# 克隆本配置
git clone https://github.com/Qingyin236/nvim.git ~/.config/nvim

# 首次启动：lazy.nvim 会按 lazy-lock.json 自动安装锁定版本的插件
nvim
```

### 3. 启动后检查
- `:Lazy`：查看插件安装状态（已通过 `lazy-lock.json` 锁定版本）。
- `:Mason`：查看或安装 LSP / DAP 工具（如 `clangd`、`lua-language-server`、`codelldb`、`pyright`、`typescript-language-server`、`eslint-lsp` 等）。
- `:checkhealth`：确认 Neovim、Tree-sitter 与剪贴板状态正常。

---

## 目录结构

```text
~/.config/nvim/
├── init.lua                        # 入口：启用 vim.loader、禁用 netrw、加载核心模块
├── lazy-lock.json                  # 插件版本锁（54 个插件）
├── README.md                       # 项目总览说明（本文件）
├── USAGE.md                        # 详细开发工作流使用指南
├── KEYMAPS.md                      # 完整快捷键速查表（支持 :Keymaps / <Space>? 浮窗查阅）
├── templates/                      # CompetiTest 代码模板
└── lua/
    ├── config/
    │   ├── basic.lua               # 编辑器基础选项（相对行号、2 空格缩进、持久化 undo 等）
    │   ├── lazy.lua                # lazy.nvim 引导、Leader 键与性能优化
    │   ├── keymaps.lua             # 全局快捷键映射与 :Keymaps 浮窗命令
    │   ├── project.lua             # ESP-IDF / CMake / Makefile 项目根识别与特征检测
    │   ├── project_tasks.lua       # 异步构建、测试、Quickfix 解析、日志与 ESP-IDF 烧录/监视
    │   └── lspconfig/              # 各语言 LSP 配置（clangd / lua_ls / eslint / ts / pyright / rust 等）
    ├── extra/
    │   └── copy-light.lua          # 复制文本高亮（vim.hl.on_yank）
    ├── plugins/                    # 40 个模块化插件配置
    └── snippets/                   # LuaSnip 自定义代码片段（markdown / todo / go）
```

---

## 主要开发工作流速览

### ESP32-P4 / ESP-IDF 项目
1. 先在启动 Neovim 的终端中加载 ESP-IDF 环境（例如 `source ~/toolchains/esp-idf-v5.5.4/export.sh`），再打开工程目录。
2. 执行 `idf.py set-target esp32p4` 或 `<Space>Rb` 构建后，会在 `build/compile_commands.json` 生成编译数据库。
3. 若标准 `clangd` 对 ESP32-P4 私有 `-march` 扩展报错，建议在项目根目录添加 `.clangd`：
   ```yaml
   CompileFlags:
     CompilationDatabase: build
     Remove:
       - -march=*
       - -fno-shrink-wrap
       - -fstrict-volatile-bitfields
       - -fno-tree-switch-conversion
     Add:
       - -march=rv32imafc_zicsr_zifencei
   ```
4. 使用 `<Space>Rb` 构建、`<Space>Rf` 烧录、`<Space>Rm` 串口监视、`<Space>Rl` 查看完整日志、`:ProjectSelectPort` 切换串口。

### CMake / CMake Presets 项目
- 使用 `:CMakeSelectConfigurePreset` / `:CMakeSelectBuildPreset` / `:CMakeSelectTestPreset` 选择 Preset，`:CMakeGenerate` 自动软链当前构建目录的 `compile_commands.json` 到根目录。
- `<Space>Rb` 复用 `cmake-tools` 与 Quickfix executor 构建；`<Space>Rt` 自动运行与当前 Preset / 构建目录匹配的 `ctest`。

### Makefile 项目与单文件练习
- Makefile 项目：`<Space>Rb` 异步执行 `make`，`<Space>Rt` 自动检测并运行 `make test` / `make check`；相对路径报错按 `make` 工作目录精确解析到 Quickfix。
- 单文件练习：无编译数据库的独立 C / C++ 文件自动按 C23 / C++23 解析，按 `<Space>rc` 在浮动终端编译并运行（兼容含空格和中文的路径）。

更多混合项目处理、Quickfix 与 Location List 分工及排查细节请参见 [USAGE.md](./USAGE.md)。

---

## 核心插件清单

| 分类 | 插件 | 说明 |
|---|---|---|
| 插件管理与主题 | `lazy.nvim`、`tsumugi.nvim`、`dashboard-nvim` | 插件懒加载、主配色与启动欢迎页 |
| 界面与导航 | `lualine.nvim`、`bufferline.nvim`、`dropbar.nvim`、`indent-blankline.nvim`、`colorful-winsep.nvim`、`NeoZoom.lua`、`nvim-notify`、`which-key.nvim`、`wilder.nvim`、`rainbow-delimiters.nvim` | 状态栏、标签栏、面包屑导航、缩进线、窗口缩放、通知与命令行增强 |
| 文件与搜索 | `nvim-tree.lua`、`telescope.nvim`、`ranger.nvim` | 左侧文件树、模糊搜索与 Ranger 文件管理 |
| 语法与补全 | `nvim-treesitter`（`main` 分支）、`blink.cmp`、`LuaSnip`、`friendly-snippets`、`nvim-autopairs`、`nvim-ts-autotag` | 原生 Tree-sitter 高亮/缩进、8 行补全菜单、片段跳转、自动括号与标签 |
| LSP 与调试 | `nvim-lspconfig`、`mason.nvim`、`mason-lspconfig.nvim`、`lspkind.nvim`、`nvim-dap`、`nvim-dap-ui`、`nvim-dap-virtual-text`、`mason-nvim-dap.nvim` | 多语言 LSP（默认显式启用 `clangd`/`lua_ls`/`pyright`/`ts_ls`/`eslint`/`html`/`cssls`/`rust_analyzer`）与 `codelldb` 调试 |
| 构建与终端 | `cmake-tools.nvim`、`toggleterm.nvim`、`lazygit.nvim` | CMake 管理、内置终端、单文件运行与 Git 界面 |
| 编辑增强 | `tcomment_vim`、`vim-surround`、`wildfire.vim`、`vim-visual-multi` | 快捷注释、成对包裹、智能扩选与多光标 |
| AI 与扩展工具 | `codecompanion.nvim`、`claude-code.nvim`、`supermaven-nvim`、`kd_translate.nvim`、`markdown-preview.nvim`、`vim-dadbod`（含 UI/补全）、`competitest.nvim`、`flutter-tools.nvim`、`live-server.nvim` | AI 聊天/补全、翻译、Markdown 预览、数据库、竞赛编程与前端工具（`go.nvim` 默认禁用） |

---

## 高频快捷键速览

> `<Leader>` 为空格（`<Space>`），`<LocalLeader>` 为 `\`。完整键位请查看 [KEYMAPS.md](./KEYMAPS.md) 或按 `<Space>?`。

| 分类 | 快捷键 | 模式 | 说明 |
|---|---|---|---|
| 基础与编辑 | `jk` / `<C-a>` / `Y` | `i` / `n` / `n,v` | 退出插入模式 / 全选 / 复制到系统剪贴板 |
| 注释与多光标 | `<Space>cc` / `gcb` / `<C-n>` | `n,v` / `n` / `n` | 行注释切换 / 块注释 / 启动多光标 |
| 文件与窗口 | `<Space>e` / `<Space>r` / `H` / `L` | `n` | 开关文件树 / Ranger / 切换上一/下一个 Buffer |
| 分屏与缩放 | `<C-h/j/k/l>` / `<M-方向键>` / `<Space>z` | `n` | 切分屏 / 调窗口尺寸 / NeoZoom 放大还原 |
| 模糊搜索 | `<Space>ff` / `<Space>fg` / `<Space>fb` / `<Space>fd` | `n` | 找文件 / 全局内容搜索 / 缓冲区 / 诊断 |
| LSP 导航 | `gd` / `gr` / `K` / `<C-t>` / `<Space>ca` / `<Space>rn` / `<Space>cf` | `n` | 定义 / 引用 / 悬停 / 原生标签返回 / Code Action / 重命名 / 格式化 |
| 诊断与 Quickfix | `[d` `]d` / `<Space>cd` / `<Space>xl` / `<Space>xq` / `[q` `]q` | `n` | 跳诊断 / 行诊断浮窗 / Location List（不覆盖 QF）/ Quickfix List / 浏览 QF |
| 补全与片段 | `<C-Space>` / `<Tab>` `<S-Tab>` / `<C-n>` `<C-p>` / `<CR>` | `i` / `i,s` | 触发或切换文档 / 选候选与跳占位符 / 选候选 / 确认或换行 |
| 项目工作流 | `<Space>Rb` / `<Space>Rt` / `<Space>Rf` / `<Space>Rm` / `<Space>Rl` | `n` | 项目构建 / 运行测试 / ESP-IDF 烧录 / 串口监视 / 查看完整日志 |
| 终端与单文件 | `<C-/>`（或 `<C-_>`）/ `<Esc>` / `<Space>rc` | `n,t` / `t` / `n` | 开关底部终端 / ToggleTerm 退回普通模式 / 编译运行当前单文件 |
| 调试器（DAP） | `<F5>` / `<F10>` `<F11>` `<F12>` / `<Space>b` / `<Space>du` | `n` | 启动继续 / 单步调试 / 断点 / 开关 DAP UI |
| Git / AI / 帮助 | `<Space>lg` / `<Space>a` / `<Space>cl` / `<Space>?` | `n` | LazyGit / CodeCompanion / Claude Code / 打开快捷键清单浮窗 |

---

## 环境变量与自定义扩展

- **AI 助手 API Key**（按需在 `~/.zshrc` 或 `~/.bashrc` 中配置，仓库不包含任何密钥）：
  - `DEEPSEEK_API_ALIYUN`（CodeCompanion 默认的 `aliyun_deepseek` / `aliyun_qwen` / `aliyun_zhipu`）
  - `DEEPSEEK_API_KEY`（`deepseek`）
  - `DEEPSEEK_API_KEY_S`（`siliconflow_r1` / `siliconflow_v3`）
- **ESP-IDF 环境变量**：
  - `IDF_PATH` 与 `PATH`：启动 Neovim 前先加载对应 ESP-IDF 的 `export.sh`。
  - `ESPPORT`：可选，指定默认烧录/监视串口（如 `/dev/ttyACM0`）；未设置时会在触发烧录或监视时交互选择。
- **扩展交叉编译工具链**：在 [lua/config/lspconfig/clangd.lua](./lua/config/lspconfig/clangd.lua) 的 `query_drivers` 列表中按实际路径补充（例如后续使用 ESP32 / ESP32-S3 的 `xtensa-esp-elf-gcc`）。
- **启用其他 LSP**：在 [lua/plugins/lsp.lua](./lua/plugins/lsp.lua) 中按需 `require` 对应的 `lua/config/lspconfig/*.lua` 即可。

---

## 致谢与衍生说明

- 初始配置结构与 `tsumugi` 主题源自 [NexusXian/nvim](https://github.com/NexusXian/nvim)，在此基础上针对嵌入式 C/C++、ESP-IDF、CMake / Makefile 项目工作流、Neovim 0.12 原生 LSP / Tree-sitter API 与按键补全体验进行了全面改造与定制。
- 详细使用说明：[USAGE.md](./USAGE.md) ｜ 完整快捷键清单：[KEYMAPS.md](./KEYMAPS.md)
