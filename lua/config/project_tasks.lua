local project = require("config.project")

local M = {}

local state = {
  run_seq = 0,
  latest_qf_run_id = 0,
  latest_log_id = nil,
  active_jobs = {}, -- [key] = { job_id, run_id, superseded, title }
  logs = {}, -- [run_id] = { title, cmd, cwd, code, lines, started_at, finished_at }
  log_buf = nil,
  project_ports = {}, -- [proj_root] = port string or false (auto)
  esp_terms = {}, -- [proj_root .. "::" .. action] = ToggleTerm Terminal
}

local function normalize_path(path)
  if not path or path == "" then
    return nil
  end
  local norm = vim.fs.normalize(path)
  if #norm > 1 then
    norm = norm:gsub("/+$", "")
  end
  return norm
end

local function is_file(path)
  local st = path and vim.uv.fs_stat(path) or nil
  return st ~= nil and st.type == "file"
end

local function is_dir(path)
  local st = path and vim.uv.fs_stat(path) or nil
  return st ~= nil and st.type == "directory"
end

local function strip_ansi(str)
  return (str:gsub("\27%[[%d;?]*[A-Za-z]", ""):gsub("\r", ""))
end

local function format_cmd(argv)
  if type(argv) == "string" then
    return argv
  end
  local parts = {}
  for _, arg in ipairs(argv) do
    if arg:find("[%s'\"\\$`]") then
      table.insert(parts, vim.fn.shellescape(arg))
    else
      table.insert(parts, arg)
    end
  end
  return table.concat(parts, " ")
end

--- 按 :h channel-lines 规范拼接增量输出，完整保留行边界
local function append_stream_chunks(stream_state, data)
  if not data or #data == 0 then
    return
  end
  stream_state.partial = stream_state.partial .. data[1]
  if #data > 1 then
    table.insert(stream_state.lines, strip_ansi(stream_state.partial))
    for i = 2, #data - 1 do
      table.insert(stream_state.lines, strip_ansi(data[i]))
    end
    stream_state.partial = data[#data]
  end
end

local function flush_stream_chunks(stream_state)
  if stream_state.partial ~= "" then
    table.insert(stream_state.lines, strip_ansi(stream_state.partial))
    stream_state.partial = ""
  end
end

--- 按构建工作目录解析相对诊断路径，确保不会误跳到同名其他文件
local function resolve_diag_file(raw_file, dir_stack, search_dirs)
  if not raw_file or raw_file == "" then
    return nil
  end
  raw_file = raw_file:gsub("^%s+", ""):gsub("%s+$", "")

  if raw_file:sub(1, 1) == "/" then
    if is_file(raw_file) then
      return normalize_path(raw_file)
    end
    return nil
  end

  -- 1. 优先使用 make / ninja Entering directory 栈顶目录
  for i = #dir_stack, 1, -1 do
    local candidate = normalize_path(vim.fs.joinpath(dir_stack[i], raw_file))
    if is_file(candidate) then
      return candidate
    end
  end

  -- 2. 按优先级检查构建目录与项目根目录
  for _, base in ipairs(search_dirs) do
    if base and base ~= "" then
      local candidate = normalize_path(vim.fs.joinpath(base, raw_file))
      if is_file(candidate) then
        return candidate
      end
    end
  end

  return nil
end

--- 解析 GCC / Clang / Linker / CMake 输出为带绝对路径的 Quickfix 条目
function M.parse_diagnostics(lines, opts)
  opts = opts or {}
  local search_dirs = {}
  if opts.build_dir then
    table.insert(search_dirs, opts.build_dir)
  end
  if opts.cwd then
    table.insert(search_dirs, opts.cwd)
  end

  local dir_stack = {}
  local items = {}

  for _, raw_line in ipairs(lines) do
    local line = strip_ansi(raw_line)

    -- 追踪 make / ninja 工作目录切换
    local enter_make = line:match("Entering directory ['`](.-)'")
      or line:match("Entering directory `(.-)'")
    if enter_make and is_dir(enter_make) then
      table.insert(dir_stack, normalize_path(enter_make))
    elseif line:match("Leaving directory ") then
      if #dir_stack > 0 then
        table.remove(dir_stack)
      end
    else
      local file, lnum, col, severity, text

      -- 格式 1: file:line:col: error|fatal error|warning|note: msg
      file, lnum, col, severity, text =
        line:match("^%s*(.-):(%d+):(%d+):%s*(fatal error):%s*(.+)$")
      if not file then
        file, lnum, col, severity, text =
          line:match("^%s*(.-):(%d+):(%d+):%s*(error):%s*(.+)$")
      end
      if not file then
        file, lnum, col, severity, text =
          line:match("^%s*(.-):(%d+):(%d+):%s*(warning):%s*(.+)$")
      end
      if not file then
        file, lnum, col, severity, text =
          line:match("^%s*(.-):(%d+):(%d+):%s*(note):%s*(.+)$")
      end

      -- 格式 2: file:line: error|fatal error|warning|note: msg（无列号）
      if not file then
        file, lnum, severity, text =
          line:match("^%s*(.-):(%d+):%s*(fatal error):%s*(.+)$")
      end
      if not file then
        file, lnum, severity, text =
          line:match("^%s*(.-):(%d+):%s*(error):%s*(.+)$")
      end
      if not file then
        file, lnum, severity, text =
          line:match("^%s*(.-):(%d+):%s*(warning):%s*(.+)$")
      end

      -- 格式 3: 链接器带源码行号错误，例如 main.c:12: undefined reference to `foo'
      if not file then
        local lf, ll, lt = line:match("^%s*(.-):(%d+):%s*(undefined reference to .+)$")
        if not lf then
          lf, ll, lt = line:match("^%s*(.-):(%d+):%s*(multiple definition of .+)$")
        end
        if lf then
          file, lnum, col, severity, text = lf, ll, "1", "error", lt
        end
      end

      -- 格式 4: CMake Error at CMakeLists.txt:10 (add_executable):
      if not file then
        local cf, cl = line:match("^CMake Error at (.-):(%d+)%s*%(")
        if cf then
          file, lnum, col, severity, text = cf, cl, "1", "error", line
        end
      end

      if file and lnum then
        local resolved = resolve_diag_file(file, dir_stack, search_dirs)
        if resolved then
          local qtype = "E"
          if severity == "warning" then
            qtype = "W"
          elseif severity == "note" then
            qtype = "I"
          end
          table.insert(items, {
            filename = resolved,
            lnum = tonumber(lnum) or 1,
            col = tonumber(col) or 1,
            type = qtype,
            text = text,
          })
        end
      end
    end
  end

  return items
end

--- 打开最近一次（或指定 run_id）任务的完整原始日志缓冲区
function M.show_log(run_id)
  local id = run_id or state.latest_log_id
  local entry = id and state.logs[id] or nil
  if not entry then
    vim.notify("暂无项目任务构建/测试日志", vim.log.levels.INFO)
    return
  end

  local header = {
    "=== " .. entry.title .. " ===",
    "Command : " .. entry.cmd,
    "CWD     : " .. entry.cwd,
    "Status  : " .. (entry.code == nil and "running..." or ("exit " .. tostring(entry.code))),
    string.rep("-", 72),
  }
  local content = vim.list_extend(header, entry.lines)

  if not state.log_buf or not vim.api.nvim_buf_is_valid(state.log_buf) then
    state.log_buf = vim.api.nvim_create_buf(false, true)
    vim.bo[state.log_buf].bufhidden = "hide"
    vim.bo[state.log_buf].buftype = "nofile"
    vim.bo[state.log_buf].swapfile = false
    vim.bo[state.log_buf].filetype = "log"
    vim.api.nvim_buf_set_name(state.log_buf, "ProjectTaskLog")
    vim.keymap.set("n", "q", "<cmd>close<CR>", { buffer = state.log_buf, silent = true, nowait = true })
    vim.keymap.set("n", "<Esc>", "<cmd>close<CR>", { buffer = state.log_buf, silent = true, nowait = true })
  end

  vim.bo[state.log_buf].modifiable = true
  vim.api.nvim_buf_set_lines(state.log_buf, 0, -1, false, content)
  vim.bo[state.log_buf].modifiable = false

  -- 若日志窗口已打开则复用，否则在底部新开分屏
  local existing_win = vim.fn.bufwinid(state.log_buf)
  if existing_win ~= -1 and vim.api.nvim_win_is_valid(existing_win) then
    vim.api.nvim_set_current_win(existing_win)
  else
    vim.cmd("botright 14split")
    vim.api.nvim_win_set_buf(0, state.log_buf)
  end
  vim.wo[0].wrap = false
  vim.wo[0].number = false
  vim.wo[0].relativenumber = false
  vim.api.nvim_win_set_cursor(0, { #content, 0 })
end

--- 通用异步任务执行器（独立 cwd，保留完整行边界，防止旧任务覆盖新任务 Quickfix）
function M.run_async_task(spec)
  local key = (spec.cwd or "") .. "::" .. (spec.kind or "task")
  local prev = state.active_jobs[key]
  if prev and prev.job_id and prev.job_id > 0 then
    prev.superseded = true
    pcall(vim.fn.jobstop, prev.job_id)
  end

  state.run_seq = state.run_seq + 1
  local run_id = state.run_seq
  state.latest_qf_run_id = run_id
  state.latest_log_id = run_id

  local log_entry = {
    title = spec.title or "Project Task",
    cmd = format_cmd(spec.argv),
    cwd = spec.cwd,
    code = nil,
    lines = {},
    started_at = os.date("%H:%M:%S"),
  }
  state.logs[run_id] = log_entry

  local stdout_state = { partial = "", lines = {} }
  local stderr_state = { partial = "", lines = {} }
  local merged_lines = log_entry.lines

  local function flush_into_merged(stream_state, data)
    local prev_len = #stream_state.lines
    append_stream_chunks(stream_state, data)
    for i = prev_len + 1, #stream_state.lines do
      table.insert(merged_lines, stream_state.lines[i])
    end
  end

  local job_record = {
    job_id = nil,
    run_id = run_id,
    superseded = false,
    title = log_entry.title,
  }
  state.active_jobs[key] = job_record

  vim.notify(("[%s] 开始执行：%s（cwd: %s）"):format(log_entry.title, log_entry.cmd, spec.cwd), vim.log.levels.INFO)

  local job_id = vim.fn.jobstart(spec.argv, {
    cwd = spec.cwd,
    stdout_buffered = false,
    stderr_buffered = false,
    on_stdout = function(_, data)
      flush_into_merged(stdout_state, data)
    end,
    on_stderr = function(_, data)
      flush_into_merged(stderr_state, data)
    end,
    on_exit = function(_, code)
      vim.schedule(function()
        local prev_out = #stdout_state.lines
        flush_stream_chunks(stdout_state)
        for i = prev_out + 1, #stdout_state.lines do
          table.insert(merged_lines, stdout_state.lines[i])
        end

        local prev_err = #stderr_state.lines
        flush_stream_chunks(stderr_state)
        for i = prev_err + 1, #stderr_state.lines do
          table.insert(merged_lines, stderr_state.lines[i])
        end

        log_entry.code = code
        log_entry.finished_at = os.date("%H:%M:%S")

        if state.active_jobs[key] == job_record then
          state.active_jobs[key] = nil
        end

        -- 被同项目更新任务取代的旧任务，不覆盖日志焦点与 Quickfix
        if job_record.superseded then
          if spec.on_done then
            spec.on_done(code, {}, log_entry, true)
          end
          return
        end

        local items = M.parse_diagnostics(merged_lines, {
          cwd = spec.cwd,
          build_dir = spec.build_dir,
        })

        -- 若期间其他项目触发了更新的任务，避免旧任务覆盖更新的 Quickfix
        if run_id ~= state.latest_qf_run_id then
          vim.notify(
            ("[%s] 旧任务已结束（退出码 %d），未覆盖更新任务的 Quickfix；可执行 :ProjectTaskLog %d 查看日志"):format(
              log_entry.title,
              code,
              run_id
            ),
            vim.log.levels.INFO
          )
          if spec.on_done then
            spec.on_done(code, items, log_entry, true)
          end
          return
        end

        if code == 0 then
          vim.fn.setqflist({}, "r", { title = log_entry.title, items = items })
          if #items > 0 then
            vim.notify(
              ("[%s] 成功（含 %d 条告警/提示，可用 [q / ]q 浏览，:ProjectTaskLog 查看完整输出）"):format(
                log_entry.title,
                #items
              ),
              vim.log.levels.INFO
            )
          else
            vim.notify(("[%s] 成功"):format(log_entry.title), vim.log.levels.INFO)
          end
        else
          vim.fn.setqflist({}, "r", { title = log_entry.title .. " (FAILED)", items = items })
          if #items > 0 then
            vim.cmd("botright copen")
            vim.notify(
              ("[%s] 失败（退出码 %d，已解析 %d 条诊断到 Quickfix；按 <leader>Rl 或 :ProjectTaskLog 查看完整日志）"):format(
                log_entry.title,
                code,
                #items
              ),
              vim.log.levels.ERROR
            )
          else
            vim.notify(
              ("[%s] 失败（退出码 %d，无文件/行号可跳转条目，可能是链接或配置错误；按 <leader>Rl 或执行 :ProjectTaskLog 查看完整日志）"):format(
                log_entry.title,
                code
              ),
              vim.log.levels.ERROR
            )
          end
        end

        if spec.on_done then
          spec.on_done(code, items, log_entry, false)
        end
      end)
    end,
  })

  if job_id <= 0 then
    state.active_jobs[key] = nil
    log_entry.code = -1
    vim.notify(("[%s] 启动失败：%s"):format(log_entry.title, log_entry.cmd), vim.log.levels.ERROR)
    return nil
  end

  job_record.job_id = job_id
  return run_id
end

--- 检测 ESP-IDF 是否已加载到当前 Neovim 进程环境
function M.check_esp_idf_env()
  if vim.fn.executable("idf.py") == 1 then
    return true, nil
  end

  local home = vim.fs.normalize(vim.uv.os_homedir() or vim.fn.expand("~"))
  local export_candidates = vim.fn.glob(home .. "/toolchains/esp-idf-*/export.sh", false, true)
  local export_hint = "source <你的 ESP-IDF 路径>/export.sh"
  if #export_candidates > 0 then
    table.sort(export_candidates)
    export_hint = "get_idf（或 source " .. export_candidates[#export_candidates] .. "）"
  end

  return false,
    "当前 Neovim 环境未找到 idf.py（未加载 ESP-IDF 工具链）。请先在终端中执行 "
      .. export_hint
      .. "，再从该终端启动 Neovim。"
end

--- 读取项目已有串口配置或环境变量（绝不在全局写死设备名）
function M.detect_configured_esp_port(proj_root)
  -- 1. 优先读取进程环境 ESPPORT
  if vim.env.ESPPORT and vim.env.ESPPORT ~= "" then
    return vim.env.ESPPORT, "ESPPORT"
  end

  -- 2. 读取项目 .vscode/settings.json 的 idf.port（如存在）
  local vscode_settings = vim.fs.joinpath(proj_root, ".vscode", "settings.json")
  if is_file(vscode_settings) then
    local ok, raw = pcall(vim.fn.readfile, vscode_settings)
    if ok and type(raw) == "table" then
      local joined = table.concat(raw, "\n")
      local ok_json, parsed = pcall(vim.json.decode, joined)
      if ok_json and type(parsed) == "table" and type(parsed["idf.port"]) == "string" and parsed["idf.port"] ~= "" then
        return parsed["idf.port"], ".vscode/settings.json"
      end
    end
  end

  -- 3. 读取项目 sdkconfig 中显式设置的 CONFIG_ESPTOOLPY_PORT（如存在且非空）
  local sdkconfig = vim.fs.joinpath(proj_root, "sdkconfig")
  if is_file(sdkconfig) then
    local ok, lines = pcall(vim.fn.readfile, sdkconfig)
    if ok and type(lines) == "table" then
      for _, line in ipairs(lines) do
        local port = line:match('^CONFIG_ESPTOOLPY_PORT="([^"]+)"')
        if port and port ~= "" then
          return port, "sdkconfig"
        end
      end
    end
  end

  -- 4. 本次会话中为该项目手动选择过的串口
  local cached = state.project_ports[proj_root]
  if type(cached) == "string" and cached ~= "" then
    return cached, "session"
  elseif cached == false then
    return nil, "auto"
  end

  return nil, nil
end

--- 纯函数：生成 ESP-IDF 烧录或串口监视命令（便于自动化验证）
function M.build_esp_idf_command(action, port)
  local parts = { "idf.py" }
  if port and port ~= "" then
    table.insert(parts, "-p")
    table.insert(parts, vim.fn.shellescape(port))
  end
  table.insert(parts, action)
  return table.concat(parts, " ")
end

local function list_serial_ports()
  local ports = {}
  for _, pat in ipairs({ "/dev/ttyACM*", "/dev/ttyUSB*" }) do
    for _, p in ipairs(vim.fn.glob(pat, false, true)) do
      table.insert(ports, p)
    end
  end
  table.sort(ports)
  return ports
end

local function prompt_esp_port(proj_root, callback)
  local detected, source = M.detect_configured_esp_port(proj_root)
  if source ~= nil then
    callback(detected, source)
    return
  end

  local ports = list_serial_ports()
  local choices = vim.deepcopy(ports)
  local AUTO_LABEL = "不指定 -p（交由 idf.py 自动探测）"
  local MANUAL_LABEL = "手动输入串口设备路径..."
  table.insert(choices, AUTO_LABEL)
  table.insert(choices, MANUAL_LABEL)

  vim.ui.select(choices, {
    prompt = "选择 ESP-IDF 串口设备（" .. vim.fn.fnamemodify(proj_root, ":t") .. "）:",
  }, function(choice)
    if not choice then
      vim.notify("已取消选择串口", vim.log.levels.INFO)
      return
    end
    if choice == AUTO_LABEL then
      state.project_ports[proj_root] = false
      callback(nil, "auto")
    elseif choice == MANUAL_LABEL then
      vim.ui.input({ prompt = "输入串口设备路径（例如 /dev/ttyACM0）: " }, function(input)
        if not input then
          vim.notify("已取消输入串口", vim.log.levels.INFO)
          return
        end
        input = vim.trim(input)
        if input == "" then
          state.project_ports[proj_root] = false
          callback(nil, "auto")
        else
          state.project_ports[proj_root] = input
          callback(input, "manual")
        end
      end)
    else
      state.project_ports[proj_root] = choice
      callback(choice, "selected")
    end
  end)
end

local function run_esp_idf_terminal(proj_root, action, port)
  local ok_tt, tt_term = pcall(require, "toggleterm.terminal")
  if not ok_tt then
    vim.notify("ToggleTerm 未加载，无法启动 ESP-IDF " .. action, vim.log.levels.ERROR)
    return
  end

  local cmd = M.build_esp_idf_command(action, port)
  local key = proj_root .. "::" .. action
  local existing = state.esp_terms[key]
  if existing then
    pcall(function()
      existing:shutdown()
    end)
    state.esp_terms[key] = nil
  end

  local term = tt_term.Terminal:new({
    cmd = cmd,
    dir = proj_root,
    direction = "horizontal",
    close_on_exit = false,
    hidden = true,
    display_name = "ESP-IDF " .. action,
    on_close = function()
      -- 保留对象可重开，停止旧任务由下次触发处理
    end,
  })
  state.esp_terms[key] = term
  term:open(14, "horizontal")
end

--- 同步 cmake-tools 的工程目录而不改变 Neovim 全局 cwd
local function sync_cmake_tools_root(proj)
  local cmake = require("cmake-tools")
  local session = require("cmake-tools.session")
  local cfg = cmake.get_config()
  local cur_cwd = normalize_path(cfg.cwd)
  local target_root = normalize_path(proj.root)

  if cur_cwd ~= target_root then
    if cur_cwd and is_dir(cur_cwd) then
      pcall(session.save, cur_cwd, cfg)
    end
    cfg.cwd = target_root
    -- 清理旧工程会话字段，加载目标工程已有会话
    cfg.configure_preset = nil
    cfg.build_preset = nil
    cfg.test_preset = nil
    cfg.build_type = nil
    cfg.build_target = nil
    cfg.launch_target = nil
    cfg.selected_test = nil
    cfg.kit = nil

    local saved = session.load(target_root)
    if saved and next(saved) ~= nil then
      session.update(cfg, saved)
    else
      -- 若项目已有 .clangd 指定的 CMake 构建目录，则直接复用而非新建 out/Debug
      if proj.build_dir and is_file(vim.fs.joinpath(proj.build_dir, "CMakeCache.txt")) then
        cfg:update_build_dir(proj.build_dir, proj.build_dir)
      else
        local const = require("cmake-tools.const")
        local default_dir = type(const.cmake_build_directory) == "function" and const.cmake_build_directory()
          or const.cmake_build_directory
        local abs_default = default_dir:sub(1, 1) == "/" and default_dir
          or vim.fs.joinpath(target_root, default_dir)
        cfg:update_build_dir(abs_default, abs_default)
      end
    end
  elseif proj.build_dir and not cfg:has_build_directory() and is_file(vim.fs.joinpath(proj.build_dir, "CMakeCache.txt")) then
    cfg:update_build_dir(proj.build_dir)
  end

  return cmake, cfg
end

--- 解析 CMake 项目的 ctest 执行参数（优先与当前 Preset / 构建目录严格匹配）
function M.resolve_cmake_test_plan(proj)
  local root = normalize_path(proj.root)
  local ok_cm, cmake = pcall(require, "cmake-tools")
  local cfg = ok_cm and cmake.get_config() or nil
  local cfg_matches = cfg and normalize_path(cfg.cwd) == root

  -- 1. 优先检查 CMake Presets 中的 testPreset
  local presets_file = nil
  for _, name in ipairs({ "CMakePresets.json", "CMakeUserPresets.json" }) do
    local p = vim.fs.joinpath(root, name)
    if is_file(p) then
      presets_file = p
      break
    end
  end

  if presets_file then
    local ok_p, Presets = pcall(require, "cmake-tools.presets")
    if ok_p and Presets.exists(root) then
      local presets = Presets:parse(root)
      -- 1a. cmake-tools 已选定 test_preset
      if cfg_matches and cfg.test_preset then
        local tp = presets:get_test_preset(cfg.test_preset)
        if tp and tp:isValid() then
          return {
            argv = { "ctest", "--preset", cfg.test_preset, "--output-on-failure" },
            cwd = root,
            build_dir = cfg:has_build_directory() and cfg:build_directory_path() or nil,
            label = "CTest (preset: " .. cfg.test_preset .. ")",
          }
        end
      end
      -- 1b. 若已选定 configure_preset，尝试匹配对应的唯一 testPreset
      if cfg_matches and cfg.configure_preset and presets.testPresets then
        local matched = {}
        for _, tp in ipairs(presets.testPresets) do
          if tp.configurePreset == cfg.configure_preset and not tp.hidden then
            table.insert(matched, tp.name)
          end
        end
        if #matched == 1 then
          return {
            argv = { "ctest", "--preset", matched[1], "--output-on-failure" },
            cwd = root,
            build_dir = cfg:has_build_directory() and cfg:build_directory_path() or nil,
            label = "CTest (preset: " .. matched[1] .. ")",
          }
        end
      end
    end
  end

  -- 2. 按优先级查找包含 CTestTestfile.cmake 的匹配构建目录
  local candidate_dirs = {}
  local function add_dir(d)
    d = normalize_path(d)
    if d and is_dir(d) and not vim.tbl_contains(candidate_dirs, d) then
      table.insert(candidate_dirs, d)
    end
  end

  if cfg_matches and cfg:has_build_directory() then
    add_dir(cfg:build_directory_path())
  end
  if proj.build_dir then
    add_dir(proj.build_dir)
  end
  local clangd_db = project.parse_clangd_compilation_db(root)
  if clangd_db then
    add_dir(clangd_db)
  end
  -- 检查 compile_commands.json 软链接指向的构建目录
  local cc_link = vim.fs.joinpath(root, "compile_commands.json")
  local lstat = vim.uv.fs_lstat(cc_link)
  if lstat and lstat.type == "link" then
    local target = vim.uv.fs_readlink(cc_link)
    if target then
      local abs = target:sub(1, 1) == "/" and target or vim.fs.joinpath(root, target)
      add_dir(vim.fs.dirname(abs))
    end
  end
  -- 常见 CMake 构建目录回退
  for _, rel in ipairs({ "build", "out/Debug", "out/Release", "out/RelWithDebInfo" }) do
    add_dir(vim.fs.joinpath(root, rel))
  end

  for _, bdir in ipairs(candidate_dirs) do
    if is_file(vim.fs.joinpath(bdir, "CTestTestfile.cmake")) then
      return {
        argv = { "ctest", "--test-dir", bdir, "--output-on-failure" },
        cwd = root,
        build_dir = bdir,
        label = "CTest (" .. vim.fn.fnamemodify(bdir, ":t") .. ")",
      }
    end
  end

  return nil,
    "未找到与当前构建匹配的 CTest 配置（请先运行 <leader>Rb / :CMakeGenerate，或确认 CMakeLists.txt 启用了 include(CTest) / enable_testing()）"
end

--- 统一解析当前上下文的项目信息（支持可选强制类型覆盖 cmake / make / idf）
function M.resolve_project(override_type, bufnr)
  local ctx = project.resolve_source_context(bufnr)
  if not ctx.ok then
    return nil, ctx.reason
  end

  local proj = project.detect_from_dir(ctx.dir)
  proj.source_file = ctx.file
  proj.from_alt_win = ctx.from_alt_win

  if override_type and override_type ~= "" then
    local norm = override_type:lower()
    if norm == "make" or norm == "makefile" then
      if proj.root and (is_file(vim.fs.joinpath(proj.root, "Makefile")) or is_file(vim.fs.joinpath(proj.root, "GNUmakefile")) or is_file(vim.fs.joinpath(proj.root, "makefile"))) then
        proj.type = "makefile"
        proj.makefile = proj.makefile
          or (is_file(vim.fs.joinpath(proj.root, "Makefile")) and vim.fs.joinpath(proj.root, "Makefile"))
          or (is_file(vim.fs.joinpath(proj.root, "GNUmakefile")) and vim.fs.joinpath(proj.root, "GNUmakefile"))
          or vim.fs.joinpath(proj.root, "makefile")
      else
        return nil, "项目根目录中未找到 Makefile：" .. tostring(proj.root)
      end
    elseif norm == "cmake" then
      if proj.root and is_file(vim.fs.joinpath(proj.root, "CMakeLists.txt")) then
        proj.type = "cmake"
      else
        return nil, "项目根目录中未找到 CMakeLists.txt：" .. tostring(proj.root)
      end
    elseif norm == "idf" or norm == "esp-idf" then
      if proj.root and project.is_esp_idf_root(proj.root) then
        proj.type = "esp-idf"
      else
        return nil, "当前目录不属于 ESP-IDF 工程：" .. tostring(proj.root)
      end
    else
      return nil, "不支持的项目类型参数：" .. override_type .. "（可选：cmake / make / idf）"
    end
  end

  if proj.type == "none" or proj.type == "ambiguous" then
    return nil, proj.reason
  end

  return proj, nil
end

--- 构建当前项目（<leader>Rb / :ProjectBuild）
function M.build(opts)
  opts = opts or {}
  local proj, err = M.resolve_project(opts.force_type, opts.bufnr)
  if not proj then
    vim.notify(err, vim.log.levels.WARN)
    return nil
  end

  if proj.type == "esp-idf" then
    local ok_env, env_err = M.check_esp_idf_env()
    if not ok_env then
      vim.notify(env_err, vim.log.levels.ERROR)
      return nil
    end
    return M.run_async_task({
      kind = "build",
      title = "ESP-IDF Build (" .. vim.fn.fnamemodify(proj.root, ":t") .. ")",
      argv = { "idf.py", "build" },
      cwd = proj.root,
      build_dir = vim.fs.joinpath(proj.root, "build"),
      on_done = opts.on_done,
    })
  elseif proj.type == "cmake" then
    -- 复用现有 cmake-tools 及 Quickfix executor / Preset 配置
    local cmake, cfg = sync_cmake_tools_root(proj)
    local has_presets = cfg.base_settings.use_preset and require("cmake-tools.presets").exists(cfg.cwd)
    local build_opt = {}
    if not has_presets and cfg.build_target == nil then
      build_opt.target = "all"
    end
    vim.notify(
      ("[CMake Build] 使用 cmake-tools 构建：%s"):format(proj.root),
      vim.log.levels.INFO
    )
    cmake.build(build_opt, opts.on_done)
    return "cmake-tools"
  elseif proj.type == "makefile" then
    return M.run_async_task({
      kind = "build",
      title = "Make Build (" .. vim.fn.fnamemodify(proj.root, ":t") .. ")",
      argv = { "make" },
      cwd = proj.root,
      build_dir = proj.root,
      on_done = opts.on_done,
    })
  end
end

--- 运行当前项目测试（<leader>Rt / :ProjectTest）
function M.test(opts)
  opts = opts or {}
  local proj, err = M.resolve_project(opts.force_type, opts.bufnr)
  if not proj then
    vim.notify(err, vim.log.levels.WARN)
    return nil
  end

  if proj.type == "esp-idf" then
    vim.notify(
      "当前为 ESP-IDF 固件工程，未配置主机侧自动化测试入口（如需运行板级/pytest 测试请在终端执行对应命令）",
      vim.log.levels.WARN
    )
    return nil
  elseif proj.type == "cmake" then
    local plan, plan_err = M.resolve_cmake_test_plan(proj)
    if not plan then
      vim.notify(plan_err, vim.log.levels.WARN)
      return nil
    end
    return M.run_async_task({
      kind = "test",
      title = plan.label .. " (" .. vim.fn.fnamemodify(proj.root, ":t") .. ")",
      argv = plan.argv,
      cwd = plan.cwd,
      build_dir = plan.build_dir or plan.cwd,
      on_done = opts.on_done,
    })
  elseif proj.type == "makefile" then
    local targets, target_set = project.list_make_targets(proj.makefile)
    local chosen = nil
    if target_set["test"] then
      chosen = "test"
    elseif target_set["check"] then
      chosen = "check"
    end
    if not chosen then
      local avail = #targets > 0 and table.concat(targets, ", ") or "无"
      vim.notify(
        ("Makefile 中未定义 test 或 check 目标（检测到目标：%s），已停止执行测试"):format(avail),
        vim.log.levels.WARN
      )
      return nil
    end
    return M.run_async_task({
      kind = "test",
      title = ("Make %s (%s)"):format(chosen, vim.fn.fnamemodify(proj.root, ":t")),
      argv = { "make", chosen },
      cwd = proj.root,
      build_dir = proj.root,
      on_done = opts.on_done,
    })
  end
end

--- ESP-IDF 烧录（<leader>Rf / :ProjectFlash）
function M.flash(opts)
  opts = opts or {}
  local proj, err = M.resolve_project(nil, opts.bufnr)
  if not proj then
    vim.notify(err, vim.log.levels.WARN)
    return nil
  end
  if proj.type ~= "esp-idf" then
    vim.notify("烧录入口仅适用于 ESP-IDF 项目（当前检测为：" .. proj.type .. "）", vim.log.levels.WARN)
    return nil
  end
  local ok_env, env_err = M.check_esp_idf_env()
  if not ok_env then
    vim.notify(env_err, vim.log.levels.ERROR)
    return nil
  end

  if opts.dry_run then
    local port, src = M.detect_configured_esp_port(proj.root)
    return {
      cmd = M.build_esp_idf_command("flash", opts.port or port),
      cwd = proj.root,
      port = opts.port or port,
      port_source = opts.port and "arg" or src,
    }
  end

  prompt_esp_port(proj.root, function(port)
    run_esp_idf_terminal(proj.root, "flash", port)
  end)
end

--- ESP-IDF 串口监视（<leader>Rm / :ProjectMonitor）
function M.monitor(opts)
  opts = opts or {}
  local proj, err = M.resolve_project(nil, opts.bufnr)
  if not proj then
    vim.notify(err, vim.log.levels.WARN)
    return nil
  end
  if proj.type ~= "esp-idf" then
    vim.notify("串口监视入口仅适用于 ESP-IDF 项目（当前检测为：" .. proj.type .. "）", vim.log.levels.WARN)
    return nil
  end
  local ok_env, env_err = M.check_esp_idf_env()
  if not ok_env then
    vim.notify(env_err, vim.log.levels.ERROR)
    return nil
  end

  if opts.dry_run then
    local port, src = M.detect_configured_esp_port(proj.root)
    return {
      cmd = M.build_esp_idf_command("monitor", opts.port or port),
      cwd = proj.root,
      port = opts.port or port,
      port_source = opts.port and "arg" or src,
    }
  end

  prompt_esp_port(proj.root, function(port)
    run_esp_idf_terminal(proj.root, "monitor", port)
  end)
end

--- 允许用户重新选择当前 ESP-IDF 项目的串口
function M.select_port(opts)
  opts = opts or {}
  local proj, err = M.resolve_project(nil, opts.bufnr)
  if not proj then
    vim.notify(err, vim.log.levels.WARN)
    return
  end
  if proj.type ~= "esp-idf" then
    vim.notify("仅 ESP-IDF 项目支持串口设置（当前：" .. proj.type .. "）", vim.log.levels.WARN)
    return
  end
  state.project_ports[proj.root] = nil
  prompt_esp_port(proj.root, function(port, source)
    vim.notify(
      ("已更新 %s 串口设置：%s（来源：%s）"):format(
        vim.fn.fnamemodify(proj.root, ":t"),
        port or "自动探测",
        source or "manual"
      ),
      vim.log.levels.INFO
    )
  end)
end

--- 供外部检查内部状态（测试/诊断用）
function M._get_state()
  return state
end

function M.setup_commands()
  vim.api.nvim_create_user_command("ProjectBuild", function(cmd_opts)
    local arg = cmd_opts.fargs[1]
    M.build({ force_type = arg })
  end, {
    nargs = "?",
    complete = function()
      return { "cmake", "make", "idf" }
    end,
    desc = "Build current project (ESP-IDF / CMake / Makefile)",
  })

  vim.api.nvim_create_user_command("ProjectTest", function(cmd_opts)
    local arg = cmd_opts.fargs[1]
    M.test({ force_type = arg })
  end, {
    nargs = "?",
    complete = function()
      return { "cmake", "make" }
    end,
    desc = "Run tests for current project (CTest / Makefile test)",
  })

  vim.api.nvim_create_user_command("ProjectFlash", function()
    M.flash()
  end, { desc = "Flash current ESP-IDF project via ToggleTerm" })

  vim.api.nvim_create_user_command("ProjectMonitor", function()
    M.monitor()
  end, { desc = "Open ESP-IDF serial monitor via ToggleTerm" })

  vim.api.nvim_create_user_command("ProjectSelectPort", function()
    M.select_port()
  end, { desc = "Select serial port for current ESP-IDF project" })

  vim.api.nvim_create_user_command("ProjectTaskLog", function(cmd_opts)
    local id = tonumber(cmd_opts.fargs[1])
    M.show_log(id)
  end, {
    nargs = "?",
    desc = "Show raw output log for latest project build/test task",
  })
end

return M
