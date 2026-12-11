local M = {}

local SPECIAL_FILETYPES = {
  NvimTree = true,
  dashboard = true,
  qf = true,
  help = true,
  lazy = true,
  mason = true,
  notify = true,
  TelescopePrompt = true,
  toggleterm = true,
  codecompanion = true,
  ["dap-repl"] = true,
  dapui_scopes = true,
  dapui_breakpoints = true,
  dapui_stacks = true,
  dapui_watches = true,
  dapui_console = true,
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

local function fs_stat(path)
  return path and vim.uv.fs_stat(path) or nil
end

local function is_file(path)
  local st = fs_stat(path)
  return st ~= nil and st.type == "file"
end

local function is_dir(path)
  local st = fs_stat(path)
  return st ~= nil and st.type == "directory"
end

local function read_head(path, max_lines)
  if not is_file(path) then
    return nil
  end
  local ok, lines = pcall(vim.fn.readfile, path, "", max_lines or 120)
  if not ok or type(lines) ~= "table" then
    return nil
  end
  return lines
end

local function join_path(...)
  return normalize_path(vim.fs.joinpath(...))
end

local function get_home_dir()
  return normalize_path(vim.uv.os_homedir() or vim.fn.expand("~"))
end

local function is_stop_dir(dir)
  if not dir or dir == "" or dir == "/" then
    return true
  end
  local home = get_home_dir()
  if home and dir == home then
    return true
  end
  return false
end

local function parent_dir(dir)
  if not dir or dir == "/" then
    return nil
  end
  local p = normalize_path(vim.fs.dirname(dir))
  if not p or p == dir then
    return nil
  end
  return p
end

local function iter_ancestors(start_dir)
  local list = {}
  local cur = normalize_path(start_dir)
  while cur and cur ~= "" do
    table.insert(list, cur)
    if cur == "/" then
      break
    end
    local p = parent_dir(cur)
    if not p or p == cur then
      break
    end
    cur = p
  end
  return list
end

local function has_git_marker(dir)
  return fs_stat(join_path(dir, ".git")) ~= nil
end

local function find_makefile(dir)
  for _, name in ipairs({ "GNUmakefile", "Makefile", "makefile" }) do
    local p = join_path(dir, name)
    if is_file(p) then
      return p
    end
  end
  return nil
end

--- 判断一个 Makefile 是否由 CMake 自动生成
function M.is_cmake_generated_makefile(makefile_path)
  local lines = read_head(makefile_path, 15)
  if not lines then
    return false
  end
  for _, line in ipairs(lines) do
    if line:find("CMAKE generated file", 1, true) then
      return true
    end
  end
  return false
end

--- 判断目录是否为 ESP-IDF 顶层工程根目录（排除组件级 CMakeLists.txt 和 IDF 框架本体）
function M.is_esp_idf_root(dir)
  dir = normalize_path(dir)
  if not dir or is_stop_dir(dir) then
    return false
  end
  -- 排除 ESP-IDF 框架本身
  if is_file(join_path(dir, "tools", "cmake", "project.cmake")) then
    return false
  end

  local cmake_path = join_path(dir, "CMakeLists.txt")
  local lines = read_head(cmake_path, 80)
  if not lines then
    return false
  end

  local has_project_cmake = false
  local has_project_call = false
  local has_component_register = false

  for _, line in ipairs(lines) do
    local stripped = line:gsub("#.*$", "")
    if stripped:match("include%s*%(%s*[^%)]*tools/cmake/project%.cmake") then
      has_project_cmake = true
      break
    end
    if stripped:match("idf_component_register%s*%(") then
      has_component_register = true
    end
    if stripped:match("%f[%w_]project%s*%(") then
      has_project_call = true
    end
  end

  if has_project_cmake then
    return true
  end

  if has_project_call and not has_component_register and is_file(join_path(dir, "main", "CMakeLists.txt")) then
    if
      is_file(join_path(dir, "sdkconfig"))
      or is_file(join_path(dir, "sdkconfig.defaults"))
      or is_file(join_path(dir, "partitions.csv"))
    then
      return true
    end
  end

  return false
end

--- 解析项目级 .clangd 中声明的 CompileFlags.CompilationDatabase 目录
function M.parse_clangd_compilation_db(dir)
  local cfg = join_path(dir, ".clangd")
  local lines = read_head(cfg, 120)
  if not lines then
    return nil
  end
  for _, line in ipairs(lines) do
    local clean = line:gsub("#.*$", "")
    local db = clean:match("^%s*CompilationDatabase%s*:%s*(.-)%s*$")
    if db and db ~= "" then
      db = db:gsub('^"(.*)"$', "%1"):gsub("^'(.*)'$", "%1")
      if db:sub(1, 1) == "/" then
        return normalize_path(db)
      end
      return join_path(dir, db)
    end
  end
  return nil
end

local function is_top_level_cmake_file(cmake_path)
  local lines = read_head(cmake_path, 80)
  if not lines then
    return false
  end
  for _, line in ipairs(lines) do
    local clean = line:gsub("#.*$", "")
    if clean:match("cmake_minimum_required%s*%(") or clean:match("%f[%w_]project%s*%(") then
      return true
    end
  end
  return false
end

--- 检查编译数据库是否存在（用于 clangd 决定是否应用单文件 fallbackFlags）
function M.has_compilation_database(root_dir)
  root_dir = normalize_path(root_dir)
  if not root_dir then
    return false
  end
  if is_file(join_path(root_dir, "compile_commands.json")) then
    return true
  end
  if is_file(join_path(root_dir, "build", "compile_commands.json")) then
    return true
  end
  if is_file(join_path(root_dir, "compile_flags.txt")) then
    return true
  end
  local db_dir = M.parse_clangd_compilation_db(root_dir)
  if db_dir and is_file(join_path(db_dir, "compile_commands.json")) then
    return true
  end
  return false
end

--- 解析同目录同时存在 CMakeLists.txt 和 Makefile 时的归属
local function resolve_mixed_root(dir)
  -- 1. 显式 CMake Presets
  for _, preset_file in ipairs({ "CMakePresets.json", "CMakeUserPresets.json" }) do
    if is_file(join_path(dir, preset_file)) then
      return {
        type = "cmake",
        root = dir,
        note = "检测到 " .. preset_file .. "，按 CMake 项目处理",
      }
    end
  end

  -- 2. .clangd 指向的 CompilationDatabase 目录包含 CMakeCache.txt
  local clangd_db = M.parse_clangd_compilation_db(dir)
  if clangd_db and is_file(join_path(clangd_db, "CMakeCache.txt")) then
    return {
      type = "cmake",
      root = dir,
      build_dir = clangd_db,
      note = "依据 .clangd 指向的 CMake 构建目录，按 CMake 项目处理",
    }
  end

  -- 3. 根目录 compile_commands.json 若为软链接且指向 CMake 构建目录
  local cc_path = join_path(dir, "compile_commands.json")
  local lstat = vim.uv.fs_lstat(cc_path)
  if lstat and lstat.type == "link" then
    local target = vim.uv.fs_readlink(cc_path)
    if target then
      local abs_target = target:sub(1, 1) == "/" and target or join_path(dir, target)
      local target_dir = normalize_path(vim.fs.dirname(abs_target))
      if target_dir and is_file(join_path(target_dir, "CMakeCache.txt")) then
        return {
          type = "cmake",
          root = dir,
          build_dir = target_dir,
          note = "依据 compile_commands.json 软链接，按 CMake 项目处理",
        }
      end
    end
  end

  -- 4. 根目录存在普通 compile_commands.json 且无 CMakeCache.txt -> Makefile 项目
  local has_any_cmake_cache = is_file(join_path(dir, "build", "CMakeCache.txt"))
    or is_file(join_path(dir, "out", "Debug", "CMakeCache.txt"))
    or is_file(join_path(dir, "out", "Release", "CMakeCache.txt"))
  if lstat and lstat.type == "file" and not has_any_cmake_cache then
    return {
      type = "makefile",
      root = dir,
      makefile = find_makefile(dir),
      note = "根目录存在独立 compile_commands.json 且无 CMake 构建缓存，按 Makefile 项目处理",
    }
  end

  return {
    type = "ambiguous",
    root = dir,
    candidates = { "cmake", "makefile" },
    makefile = find_makefile(dir),
    reason = "目录 " .. dir .. " 同时存在 CMakeLists.txt 与 Makefile，且无明确构建预设或构建缓存指向，请使用 :ProjectBuild cmake 或 :ProjectBuild make 指定",
  }
end

--- 从指定目录向上识别项目类型和根目录
function M.detect_from_dir(start_dir)
  start_dir = normalize_path(start_dir)
  if not start_dir or not is_dir(start_dir) then
    return {
      type = "none",
      reason = "起始目录不存在，无法识别项目",
    }
  end

  local ancestors = iter_ancestors(start_dir)

  -- 第一遍：优先识别 ESP-IDF 顶层工程（防止被组件 CMakeLists.txt 误判）
  for _, dir in ipairs(ancestors) do
    if is_stop_dir(dir) then
      break
    end
    if M.is_esp_idf_root(dir) then
      return {
        type = "esp-idf",
        root = dir,
      }
    end
  end

  -- 第二遍：在最近仓库边界（.git）内查找 CMake 与 Makefile
  local cmake_dirs = {}
  local nearest_make_dir = nil
  local nearest_makefile = nil

  for _, dir in ipairs(ancestors) do
    if is_stop_dir(dir) then
      break
    end

    if is_file(join_path(dir, "CMakeLists.txt")) then
      table.insert(cmake_dirs, dir)
    end

    if not nearest_make_dir then
      local mk = find_makefile(dir)
      if mk and not M.is_cmake_generated_makefile(mk) then
        nearest_make_dir = dir
        nearest_makefile = mk
      end
    end

    -- 遇到 .git 边界后停止继续向外层目录扩散，避免嵌套仓库互相干扰
    if has_git_marker(dir) then
      break
    end
  end

  -- 选择最合理的 CMake 根目录（优先最外层声明了 project()/cmake_minimum_required() 的目录）
  local cmake_root = nil
  if #cmake_dirs > 0 then
    for i = #cmake_dirs, 1, -1 do
      local d = cmake_dirs[i]
      if is_top_level_cmake_file(join_path(d, "CMakeLists.txt")) then
        cmake_root = d
        break
      end
    end
    cmake_root = cmake_root or cmake_dirs[#cmake_dirs]
  end

  if cmake_root and not nearest_make_dir then
    return {
      type = "cmake",
      root = cmake_root,
    }
  end

  if nearest_make_dir and not cmake_root then
    return {
      type = "makefile",
      root = nearest_make_dir,
      makefile = nearest_makefile,
    }
  end

  if cmake_root and nearest_make_dir then
    if cmake_root == nearest_make_dir then
      return resolve_mixed_root(cmake_root)
    end
    -- 不同层级：若 Makefile 在更内层独立子目录且该子目录本身不含 CMakeLists.txt，优先最近的独立 Makefile；
    -- 否则若 CMake 根更内层，优先更内层的 CMake 根。
    if #nearest_make_dir > #cmake_root then
      return {
        type = "makefile",
        root = nearest_make_dir,
        makefile = nearest_makefile,
        note = "检测到内层独立 Makefile 子项目",
      }
    end
    return {
      type = "cmake",
      root = cmake_root,
    }
  end

  return {
    type = "none",
    root = start_dir,
    reason = "从当前目录向上未找到 ESP-IDF、CMake 或 Makefile 项目根目录",
  }
end

local function is_normal_source_buf(bufnr)
  if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
    return false, "无效缓冲区"
  end
  local bt = vim.bo[bufnr].buftype
  local ft = vim.bo[bufnr].filetype
  if bt ~= "" then
    return false, bt
  end
  if SPECIAL_FILETYPES[ft] then
    return false, ft
  end
  local name = vim.api.nvim_buf_get_name(bufnr)
  if not name or name == "" then
    return false, "未命名缓冲区"
  end
  -- 过滤非真实文件系统 URI（如 fugitive://、term:// 等）
  if name:match("^%a[%w+.-]*://") then
    return false, "虚拟缓冲区"
  end
  return true, nil
end

--- 从当前缓冲区（或特殊缓冲区对应的上一个源码窗口）解析源码文件上下文
function M.resolve_source_context(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  local ok, label = is_normal_source_buf(bufnr)
  if ok then
    local name = vim.api.nvim_buf_get_name(bufnr)
    local real = vim.uv.fs_realpath(name) or vim.fn.fnamemodify(name, ":p")
    return {
      ok = true,
      bufnr = bufnr,
      file = normalize_path(real),
      dir = normalize_path(vim.fs.dirname(real)),
      from_alt_win = false,
    }
  end

  -- 特殊缓冲区（NvimTree / Quickfix / Terminal / Dashboard 等）：仅尝试当前标签页的上一个活动窗口
  local alt_winnr = vim.fn.winnr("#")
  if alt_winnr > 0 then
    local alt_winid = vim.fn.win_getid(alt_winnr)
    if alt_winid and vim.api.nvim_win_is_valid(alt_winid) then
      local alt_buf = vim.api.nvim_win_get_buf(alt_winid)
      local alt_ok = is_normal_source_buf(alt_buf)
      if alt_ok then
        local name = vim.api.nvim_buf_get_name(alt_buf)
        local real = vim.uv.fs_realpath(name) or vim.fn.fnamemodify(name, ":p")
        return {
          ok = true,
          bufnr = alt_buf,
          file = normalize_path(real),
          dir = normalize_path(vim.fs.dirname(real)),
          from_alt_win = true,
          origin_label = label,
        }
      end
    end
  end

  return {
    ok = false,
    reason = ("当前缓冲区（%s）不是源码文件，无法可靠确定项目根目录，请先切换到源码缓冲区"):format(
      label or "特殊缓冲区"
    ),
  }
end

--- 供 clangd 使用的根目录解析（ESP-IDF 优先，其次最近编译数据库/.clangd，其次项目根，最后单文件目录）
function M.clangd_root_dir(bufnr)
  local ok = is_normal_source_buf(bufnr)
  if not ok then
    return nil
  end
  local name = vim.api.nvim_buf_get_name(bufnr)
  local real = vim.uv.fs_realpath(name) or vim.fn.fnamemodify(name, ":p")
  local file_dir = normalize_path(vim.fs.dirname(real))
  if not file_dir then
    return nil
  end

  local proj = M.detect_from_dir(file_dir)
  if proj.type == "esp-idf" and proj.root then
    return proj.root
  end

  -- 在仓库/项目边界内，优先最近的显式 clangd 配置或编译数据库（支持子目录独立 .clangd，如 driver/）
  local ancestors = iter_ancestors(file_dir)
  for _, dir in ipairs(ancestors) do
    if is_stop_dir(dir) then
      break
    end
    if
      is_file(join_path(dir, ".clangd"))
      or is_file(join_path(dir, "compile_commands.json"))
      or is_file(join_path(dir, "compile_flags.txt"))
      or is_file(join_path(dir, "build", "compile_commands.json"))
    then
      return dir
    end
    if proj.root and dir == proj.root then
      break
    end
    if has_git_marker(dir) then
      break
    end
  end

  if proj.type ~= "none" and proj.root then
    return proj.root
  end

  local fallback = vim.fs.root(bufnr, { ".clang-tidy", ".clang-format", "configure.ac", ".git" })
  if fallback and not is_stop_dir(normalize_path(fallback)) then
    return normalize_path(fallback)
  end

  return file_dir
end

--- 静态扫描 Makefile 中显式定义的目标名（无副作用）
function M.list_make_targets(makefile_path)
  local targets = {}
  local seen = {}
  if not is_file(makefile_path) then
    return targets, seen
  end

  local ok, lines = pcall(vim.fn.readfile, makefile_path)
  if not ok or type(lines) ~= "table" then
    return targets, seen
  end

  for _, line in ipairs(lines) do
    if not line:match("^%s*#") and not line:match("^\t") then
      local lhs = line:match("^([%w%._/%-%s]+)%s*:[^=]")
      if lhs and not lhs:find("%$", 1, true) and not lhs:find("%%", 1, true) then
        for tok in lhs:gmatch("%S+") do
          if not tok:match("^%.") and not seen[tok] then
            seen[tok] = true
            table.insert(targets, tok)
          end
        end
      end
    end
  end

  return targets, seen
end

return M
