# Neovim 开发工作流使用说明

> 适用环境：Ubuntu · Kitty · tmux · zsh · Neovim `v0.12` · `lazy.nvim`
>
> - **配置目录**：`~/.config/nvim`
> - **快捷键总表**：[KEYMAPS.md](./KEYMAPS.md)（在 Neovim 中按 `<Space>?` 或执行 `:Keymaps` 随时浮窗查看）

---

## 1. 新机器克隆与首次启动

```zsh
# 克隆配置到 ~/.config/nvim
git clone https://github.com/Qingyin236/nvim.git ~/.config/nvim

# 首次启动将按 lazy-lock.json 自动安装锁定版本的插件
nvim
```

### 启动参数与界面布局

| 启动命令 | 实际行为 |
|---|---|
| `nvim`（无参数） | 打开 NEXUS Dashboard 欢迎页（`n` 新建文件、`c` 编辑配置、`k` 查看快捷键清单、`q` 退出） |
| `nvim .` 或 `nvim <目录>` | 跳过欢迎页，直接进入**左侧 30 列 `nvim-tree` 文件树 + 右侧编辑区**分屏；根目录锁定为该目录，默认显示隐藏文件（`.clangd`、`.gitignore` 等）与 Git 状态图标 |
| `nvim <文件路径>` | 直接打开指定文件，按需加载对应语言 LSP 与 Tree-sitter 高亮 |

---

## 2. 嵌入式与 C/C++ 项目开发工作流

### 2.1 ESP32-P4 / ESP-IDF 项目（`idf.py` + 烧录 + 串口监视）

1. **先加载 ESP-IDF 工具链环境，再启动 Neovim**（Neovim 会自动继承当前终端的 `PATH` / `IDF_PATH`）：
   ```zsh
   get_idf
   # 等价于：unset IDF_PYTHON_ENV_PATH IDF_PATH; source ~/toolchains/esp-idf-v5.5.4/export.sh
   nvim /path/to/esp32p4_project
   ```
   > 若未加载环境就执行构建/烧录，Neovim 会直接提示需要运行的 `get_idf` / `export.sh` 命令。

2. **编译数据库与 `clangd` 解析**：
   - 执行一次 `idf.py set-target esp32p4` 或 `idf.py build` 后，会在 `build/compile_commands.json` 生成编译数据库。
   - `clangd` 已收紧 `--query-driver` 至本机已验证的工具链路径（含 `~/.espressif/tools/riscv32-esp-elf/*/riscv32-esp-elf/bin/riscv32-esp-elf-gcc/g++`），并将 ESP-IDF 顶层目录识别为项目根（不会被 `components/*/CMakeLists.txt` 或外层 `.git` 干扰）。
   - **消除 ESP32-P4 私有 `-march` 诊断误报**：标准 `clangd` 不识别 Espressif 私有扩展 `xesploop`/`xespv`，建议在 ESP32-P4 工程根目录放置 `.clangd`：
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

3. **常用操作**：
   - `<Space>Rb`（或 `:ProjectBuild`）：异步执行 `idf.py build`，编译错误自动解析至 Quickfix，完整日志可按 `<Space>Rl` 查看。
   - `<Space>Rf`（或 `:ProjectFlash`）：在独立 ToggleTerm 中执行 `idf.py [-p <port>] flash`。
   - `<Space>Rm`（或 `:ProjectMonitor`）：在独立 ToggleTerm 中执行 `idf.py [-p <port>] monitor`（可只构建或只监视，互不耦合）。
   - `:ProjectSelectPort`：会话内重选当前工程串口。
   - **串口解析优先级**（不在全局写死设备名）：`ESPPORT` 环境变量 → `.vscode/settings.json`（`idf.port`）/ `sdkconfig` → 会话记忆 → 执行烧录/监视时交互选择（扫描 `/dev/ttyACM*`、`/dev/ttyUSB*` 或手动输入）。

---

### 2.2 普通 CMake / CMake Presets 项目

1. **选择 Preset / 构建配置**：
   - 执行 `:CMakeSelectConfigurePreset` / `:CMakeSelectBuildPreset` / `:CMakeSelectTestPreset`（无 Preset 时可用 `:CMakeSelectBuildType` / `:CMakeSelectBuildTarget`）。
   - 执行 `:CMakeGenerate` 后自动导出 `compile_commands.json` 并软链到项目根目录；切换 Preset 或构建目录后会自动更新软链接指向最新构建目录。
2. **构建与测试**：
   - `<Space>Rb`（或 `:ProjectBuild`）：复用 `cmake-tools` 及当前选定 Preset 和 Quickfix executor 执行构建（不改变 Neovim 全局 `cwd`）。
   - `<Space>Rt`（或 `:ProjectTest`）：自动匹配当前激活的 `testPreset` 或对应构建目录，异步执行 `ctest --output-on-failure`。
3. **保存 `CMakeLists.txt`**：普通 CMake 项目保存后会自动触发重新生成；ESP-IDF 项目已隔离，保存其 `CMakeLists.txt` 不会误触发原生 `cmake`。

---

### 2.3 Makefile 项目（如 ProtocolParser、ARM 裸机/Linux 工程）

1. **编译与测试**：
   - `<Space>Rb`（或 `:ProjectBuild`）：在项目根目录异步执行 `make`（独立 `cwd`，不改 Neovim 全局目录）。
   - `<Space>Rt`（或 `:ProjectTest`）：自动扫描 `Makefile` 中是否定义了 `test` 或 `check` 目标，存在则运行 `make test` / `make check`，不存在则提示可用目标并停止。
2. **`compile_commands.json` 说明**：
   - 已有有效的 `compile_commands.json` 或 `compile_flags.txt` 时，`clangd` 直接按项目真实参数分析。
   - 移动项目目录后需同步更新其中的路径，或使用 `bear -- make` 重新生成，避免使用带猜测参数的数据库。
3. **混合项目（同目录同时存在 `CMakeLists.txt` 与 `Makefile`）**：
   - 优先尊重 `CMakePresets.json`、`.clangd` 指向的 `CMakeCache.txt` 目录或 `compile_commands.json` 软链接。
   - 若无可靠判定信号，会中止并提示使用 `:ProjectBuild cmake` / `:ProjectBuild make`（以及 `:ProjectTest cmake|make`）显式指定。

---

### 2.4 单文件 C/C++ 练习

- **语法分析**：无编译数据库的独立 `.c` / `.cpp` 文件自动启用 `-std=c23` / `-std=c++23` 回退标准（不影响有编译数据库的真实项目）。
- **一键编译运行**：在源码缓冲按 `<Space>rc`，自动保存并在浮动终端编译运行当前文件（C 用 `clang`/`gcc -std=c23`，C++ 用 `clang++`/`g++ -std=c++23`，另支持 Python/Lua/Rust/JS/TS/Java/Dart；兼容含空格与中文的路径）。

---

## 3. 构建错误跳转、日志与诊断分工

| 场景 | 入口 | 说明 |
|---|---|---|
| 浏览构建/编译报错 | `[q` / `]q`（或 `:copen`） | 浏览 Quickfix 条目；相对路径按 `make`/`ninja` 工作目录解析为精确绝对路径，避免误跳同名文件 |
| 查看完整原始输出 | `<Space>Rl`（或 `:ProjectTaskLog`） | 查看最近一次异步构建/测试的完整输出（含无文件行号的链接错误、配置失败等）；按 `q`/`Esc` 关闭 |
| 查看 LSP 诊断列表 | `<Space>xl`（推荐） | 写入窗口级 Location List，**不会覆盖**构建产生的 Quickfix |
| LSP 诊断写入 Quickfix | `<Space>xq` | 写入全局 Quickfix（**会替换**当前构建 Quickfix，需注意区分） |
| 重复/并发触发构建 | 自动保护 | 同项目重复构建会停止旧任务；跨项目旧任务晚于新任务结束时，不会覆盖更新任务的 Quickfix |

> 在 Quickfix、文件树等特殊缓冲区按下 `<Space>R*` 时，会自动尝试读取当前标签页的上一个活动源码窗口；若当前没有源码窗口（如停留在 Dashboard 或空白缓冲），会给出提示并停止操作。

---

## 4. 代码补全、代码片段、编辑与终端

### 4.1 自动补全（`blink.cmp`）与片段（`LuaSnip`）
- 补全菜单最多显示 **8 行**，默认不预选：
  - 菜单打开且未选候选时，按 `<CR>` **正常换行**；
  - 用 `<Tab>` / `<S-Tab>` 或 `<C-n>` / `<C-p>` 选中候选后，按 `<CR>` 确认补全（C/C++ 函数补全不插双份括号）。
- 文档浮窗改为**按需打开**：按 `<C-Space>` 打开或关闭文档，`<C-b>` / `<C-f>` 翻页。
- C/C++ 函数签名浮窗在输入参数时自动提示。
- LuaSnip 片段展开后，用 `<Tab>` / `<S-Tab>` 在占位符之间前后跳转（自定义片段位于 `lua/snippets/`）。
- 普通模式 `<C-n>` 启动多光标（`vim-visual-multi`），插入模式 `<C-n>` 选择下一个补全项，互不冲突。

### 4.2 代码导航、极速跳转与格式化
- `gd` / `gD` / `gt` / `gi` / `gr`：定义 / 声明 / 类型定义 / 实现 / 引用（多结果自动用 Telescope 带预览展示，已消除 `gr` 前缀延迟）。
- `s` / `gs`：Flash 屏幕内极速跳转 / Treesitter 语法节点选择（不干扰 `vim-surround` 的可视模式 `S`）。
- `<C-t>`：Neovim 原生标签栈返回（跳转定义后可 `<C-t>` 返回）。
- `<Space>ch`（或 `:LspClangdSwitchSourceHeader`）：在 C/C++ 源文件与头文件之间一键切换；`<Space>uh` 开关 LSP 内联参数/类型提示（Inlay Hints）。
- `<Space>cf`：手动格式化当前文件，`<Space>co` 整理导入（JS/TS 中 ESLint 在保存前自动执行 `:LspEslintFixAll`，`ts_ls` 已禁用格式化避免冲突）。

### 4.3 浮动终端、文件管理、Git、Markdown 与 OpenCode
- **居中圆角浮窗终端（后台保活，不挤压代码视野）**：
  - **OpenCode 浮窗**：`Alt+o` / `<Space>ot` 秒开/隐藏并自动附着当前目录目标会话；配合 `<Space>oa`（光标/选区）、`<Space>ob`（整文件）、`<Space>od`（`clangd` 诊断）、`<Space>os`（功能菜单）向 OpenCode 提问，隐藏状态下回复完成自动弹通知。
  - **通用命令浮窗**：`Alt+t` / `<Space>tf` / `:FloatTerm` 秒开/隐藏默认 shell 浮窗，支持运行编译/服务/TUI 并后台保活。
  - **浮窗内通用操作**：`Alt+d` 一键隐藏回代码区（后台持续运行），`Alt+x` 彻底退出该浮窗进程；`Alt+o` ↔ `Alt+t` 可直接互切且自动隐藏另一方。
- **底部横屏终端（ToggleTerm）**：普通模式和 ToggleTerm 终端模式均按 `<C-/>`（兼容 Kitty + tmux 的 `<C-_>`）开关；终端内按 `<Esc>` 退出终端模式回到普通模式（不影响浮窗 / LazyGit / Ranger / OpenCode）。
- **文件与缓冲区管理**：`<Space>e` 开关左侧 `nvim-tree`；`<Space>rf` 打开 Ranger；`H`/`L` 切 Buffer、`<Space>qd` 安全关闭当前 Buffer（保留文件树布局）、`<Space>qo` 关闭其他 Buffer；`<Space>ff`/`fg`/`fs`/`fw`/`fr` 进行 Telescope 检索（已过滤 `build/` 等构建产物）。
- **Git**：`gitsigns.nvim` 提供行内增删改标记、`[h`/`]h` 跳改动块、`<Space>gp` 预览 Diff、`<Space>gs`/`gr` 暂存/撤销、`<Space>gb`/`gB` 查看 Blame；`<Space>lg` 浮窗启动 LazyGit。
- **Obsidian 风格 Markdown**：打开 `.md` 自动启用 `render-markdown.nvim`（Obsidian Live Preview、Callout、双链、7 种复选框、`==高亮==`、YAML 属性与圆角表格），按 `<Space>mr` 切换源码/渲染，`<Space>mk` 开关浏览器预览。
- **调试（DAP）**：`<Space>b` 设断点、`<F5>` 启动/继续调试、`<F10>/<F11>/<F12>` 单步、`<Space>du` 开关调试面板（C/C++/Rust 使用 `codelldb`）。
- **其他 AI 与效率工具**：`<Space>a` 打开 CodeCompanion 聊天；`<Space>cl` / `<C-,>` 开关 Claude Code 侧栏；插入模式 Supermaven 行内补全；`<Space>tw` 翻译光标词/选区。

---

## 5. 工具链支持范围与扩展

当前 `clangd` `--query-driver`（`lua/config/lspconfig/clangd.lua`）覆盖：
- 主机 C/C++：`/usr/bin/gcc`、`g++`、`cc`、`c++`、`gcc-*`、`g++-*`
- ARM 裸机：`/usr/bin/arm-none-eabi-gcc`、`arm-none-eabi-g++`
- 嵌入式 Linux ARM：`/usr/local/arm/*/bin/arm-*linux-gnueabihf-gcc`、`g++`
- ESP32-P4 RISC-V：`~/.espressif/tools/riscv32-esp-elf/*/riscv32-esp-elf/bin/riscv32-esp-elf-gcc`、`g++`

> 如需支持其他交叉编译器（例如 ESP32 / ESP32-S3 的 `xtensa-esp-elf-gcc`），按本机实际路径模式补充到 `lua/config/lspconfig/clangd.lua` 的 `query_drivers` 列表中即可。

---

## 6. 日常维护常用命令

- `:Keymaps`（或 `<Space>?`）：浮窗查阅快捷键清单
- `:Lazy` / `:Mason`：查看插件与 LSP/DAP 工具状态
- `:LspInfo` / `:checkhealth`：排查 LSP 附加状态与健康检查
- `:TSUpdate`：更新 Tree-sitter 语法解析器
