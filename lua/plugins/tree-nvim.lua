return {
  {
    "nvim-tree/nvim-tree.lua",
    lazy = false,
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
      require("nvim-tree").setup({
        disable_netrw = true,
        hijack_netrw = true,
        hijack_unnamed_buffer_when_opening = false,
        -- 由下方 VimEnter 回调接管目录参数，避免直接全屏打开文件树
        hijack_directories = {
          enable = false,
          auto_open = false,
        },
        prefer_startup_root = true,
        sync_root_with_cwd = false,
        respect_buf_cwd = false,
        actions = {
          open_file = {
            quit_on_open = false, -- 打开文件后保持左侧文件树常驻
          },
        },
        update_focused_file = {
          enable = true,
          update_root = {
            enable = false, -- 保持根目录锁定为当前打开的文件夹
          },
        },
        view = {
          width = 30,
          side = "left",
          preserve_window_proportions = true,
        },
        git = {
          enable = true,
          show_on_dirs = true,
          show_on_open_dirs = true,
        },
        renderer = {
          highlight_git = "name",
          icons = {
            show = {
              file = true,
              folder = true,
              folder_arrow = true,
              git = true,
            },
          },
        },
        filters = {
          dotfiles = false, -- 默认显示隐藏文件（如 .vscode、.gitignore、.clangd）
          git_ignored = false, -- 默认显示被 .gitignore 忽略的文件/目录
        },
      })

      -- 以目录参数启动（nvim . / nvim <文件夹路径>）时，进入“左侧文件树 + 右侧编辑区”分屏
      vim.api.nvim_create_autocmd("VimEnter", {
        group = vim.api.nvim_create_augroup("NvimTreeOpenOnDirectory", { clear = true }),
        callback = function(data)
          local path = data.file
          if path == "" and vim.fn.argc() > 0 then
            path = vim.fn.argv(0)
          end
          if path == "" or vim.fn.isdirectory(path) ~= 1 then
            return
          end

          local dir = vim.fn.fnamemodify(path, ":p"):gsub("[/\\]+$", "")
          if dir == "" then
            dir = "/"
          end

          -- 锁定当前工作目录为打开的文件夹
          vim.fn.chdir(dir)

          -- 用空白可编辑缓冲替换目录缓冲，确保右侧是正常的代码编辑窗口
          local dir_buf = data.buf
          vim.cmd("enew")
          if vim.api.nvim_buf_is_valid(dir_buf) and dir_buf ~= vim.api.nvim_get_current_buf() then
            pcall(vim.api.nvim_buf_delete, dir_buf, { force = true })
          end

          -- 在左侧打开宽度为 30 列、根目录锁定为 dir 的文件树
          require("nvim-tree.api").tree.open({ path = dir })
        end,
      })
    end,
  },
}
