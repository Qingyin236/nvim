return {
  "Civitasv/cmake-tools.nvim",
  ft = { "cmake", "cpp", "c" }, -- 打开 CMake/C++/C 文件时加载
  cmd = {
    "CMakeGenerate",
    "CMakeBuild",
    "CMakeQuickBuild",
    "CMakeRun",
    "CMakeQuickRun",
    "CMakeRunTest",
    "CMakeClean",
    "CMakeSelectBuildType",
    "CMakeSelectBuildTarget",
    "CMakeSelectLaunchTarget",
    "CMakeSelectConfigurePreset",
    "CMakeSelectBuildPreset",
    "CMakeSelectTestPreset",
    "CMakeSelectCwd",
    "CMakeSelectBuildDir",
    "CMakeOpenExecutor",
    "CMakeCloseExecutor",
    "CMakeStopExecutor",
  },
  config = function()
    local cmake = require("cmake-tools")
    local cmake_utils = require("cmake-tools.utils")
    local project = require("config.project")

    -- 修复锁定版 cmake-tools.nvim utils.softlink 缺陷：
    -- 当 compile_commands.json 已是软链接但指向旧 Preset / 旧构建目录时，原实现未先 unlink 导致 fs_symlink 报 EEXIST。
    if not cmake_utils._softlink_patched then
      local orig_softlink = cmake_utils.softlink
      cmake_utils.softlink = function(src, target)
        src = vim.fs.normalize(src)
        target = vim.fs.normalize(target)
        if cmake_utils.file_exists(src) then
          local stat = vim.uv.fs_lstat(target)
          if stat and stat.type == "link" and vim.uv.fs_readlink(target) ~= src then
            pcall(vim.uv.fs_unlink, target)
          end
        end
        return orig_softlink(src, target)
      end
      cmake_utils._softlink_patched = true
    end

    -- ESP-IDF 工程由 idf.py 管理构建，避免保存其 CMakeLists.txt 时误触发原生 cmake-tools 自动重新生成
    if not cmake._esp_idf_guard_patched then
      local orig_create_regen = cmake.create_regenerate_on_save_autocmd
      cmake.create_regenerate_on_save_autocmd = function(...)
        local cfg = cmake.get_config()
        if cfg and cfg.cwd and project.is_esp_idf_root(cfg.cwd) then
          return
        end
        return orig_create_regen(...)
      end
      cmake._esp_idf_guard_patched = true
    end

    cmake.setup({
      cmake_command = "cmake",
      ctest_command = "ctest",
      cmake_use_preset = true,
      cmake_regenerate_on_save = true,
      cmake_generate_options = { "-DCMAKE_EXPORT_COMPILE_COMMANDS=1" },
      cmake_build_options = {},
      cmake_build_directory = function()
        local osys = require("cmake-tools.osys")
        if osys.iswin32 then
          return "out\\${variant:buildType}"
        end
        return "out/${variant:buildType}"
      end,
      cmake_compile_commands_options = {
        action = "soft_link",
        -- 动态返回当前 CMake 工程根（不再在插件加载时静态固化一次 vim.uv.cwd()）
        target = function()
          local cfg = cmake.get_config()
          if cfg and cfg.cwd and cfg.cwd ~= "" then
            return cfg.cwd
          end
          return vim.uv.cwd()
        end,
      },
      cmake_kits_path = nil,
      cmake_variants_message = {
        short = { show = true },
        long = { show = true, max_length = 40 },
      },
      cmake_dap_configuration = {
        name = "cpp",
        type = "codelldb",
        request = "launch",
        stopOnEntry = false,
        runInTerminal = true,
        console = "integratedTerminal",
      },
      cmake_executor = {
        name = "quickfix",
        opts = {},
        default_opts = {
          quickfix = {
            show = "always",
            position = "belowright",
            size = 10,
            encoding = "utf-8",
            auto_close_when_success = true,
          },
          toggleterm = {
            direction = "float",
            close_on_exit = false,
            auto_scroll = true,
            singleton = true,
          },
          overseer = {
            new_task_opts = {
              strategy = {
                "toggleterm",
                direction = "horizontal",
                auto_scroll = true,
                quit_on_exit = "success",
              },
            },
            on_new_task = function(task)
              require("overseer").open({ enter = false, direction = "right" })
            end,
          },
          terminal = {
            name = "Main Terminal",
            prefix_name = "[CMakeTools]: ",
            split_direction = "horizontal",
            split_size = 11,
            single_terminal_per_instance = true,
            single_terminal_per_tab = true,
            keep_terminal_static_location = true,
            auto_resize = true,
            start_insert = false,
            focus = false,
            do_not_add_newline = false,
          },
        },
      },
      cmake_runner = {
        name = "terminal",
        opts = {},
        default_opts = {
          quickfix = {
            show = "always",
            position = "belowright",
            size = 10,
            encoding = "utf-8",
            auto_close_when_success = true,
          },
          toggleterm = {
            direction = "float",
            close_on_exit = false,
            auto_scroll = true,
            singleton = true,
          },
          overseer = {
            new_task_opts = {
              strategy = {
                "toggleterm",
                direction = "horizontal",
                auto_scroll = true,
                quit_on_exit = "success",
              },
            },
            on_new_task = function(task) end,
          },
          terminal = {
            name = "Main Terminal",
            prefix_name = "[CMakeTools]: ",
            split_direction = "horizontal",
            split_size = 11,
            single_terminal_per_instance = true,
            single_terminal_per_tab = true,
            keep_terminal_static_location = true,
            auto_resize = true,
            start_insert = false,
            focus = false,
            do_not_add_newline = false,
          },
        },
      },
      cmake_notifications = {
        runner = { enabled = true },
        executor = { enabled = true },
        spinner = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" },
        refresh_rate_ms = 100,
      },
      cmake_virtual_text_support = true,
      cmake_use_scratch_buffer = false,
    })
  end,
}
