return {
  {
    "akinsho/toggleterm.nvim",
    version = "*",
    cmd = { "ToggleTerm", "TermExec" },
    keys = {
      { "<C-/>", "<cmd>ToggleTerm<CR>", desc = "Toggle Terminal" },
      { "<C-_>", "<cmd>ToggleTerm<CR>", desc = "Toggle Terminal" },
      { "<leader>rc", desc = "Run Current File" },
    },
    config = function()
      local Terminal = require("toggleterm.terminal").Terminal

      require("toggleterm").setup({
        size = 12,
        -- 不占用普通模式原生 <C-t>（标签栈返回），终端开关统一由 <C-/> 与 <C-_> 负责
        open_mapping = nil,
        insert_mappings = false,
        terminal_mappings = false,
        hide_numbers = true,
        shade_filetypes = {},
        shade_terminals = true,
        shading_factor = 2,
        start_in_insert = true,
        persist_size = true,
        direction = "horizontal",
        float_opts = {
          border = "curved",
          winblend = 3,
        },
      })

      local dynamic_term = nil

      local function build_single_file_run_spec()
        local fullpath = vim.api.nvim_buf_get_name(0)
        if not fullpath or fullpath == "" then
          return nil, "当前缓冲区尚未保存为文件，无法编译运行"
        end
        if vim.bo.modified then
          vim.cmd("silent update")
        end

        local filetype = vim.bo.filetype
        local dir = vim.fn.fnamemodify(fullpath, ":p:h")
        local filename = vim.fn.fnamemodify(fullpath, ":t")
        local filename_no_ext = vim.fn.fnamemodify(fullpath, ":t:r")
        local q_file = vim.fn.shellescape(filename)
        local q_out = vim.fn.shellescape("./" .. filename_no_ext)

        if filetype == "java" then
          return {
            dir = dir,
            cmd = "javac " .. q_file .. " && java " .. vim.fn.shellescape(filename_no_ext),
          }
        elseif filetype == "cpp" then
          local cxx = vim.fn.executable("clang++") == 1 and "clang++" or "g++"
          return {
            dir = dir,
            cmd = cxx .. " -std=c++23 " .. q_file .. " -o " .. q_out .. " && " .. q_out,
          }
        elseif filetype == "c" then
          local cc = vim.fn.executable("clang") == 1 and "clang" or "gcc"
          return {
            dir = dir,
            cmd = cc .. " -std=c23 " .. q_file .. " -o " .. q_out .. " && " .. q_out,
          }
        elseif filetype == "python" then
          return {
            dir = dir,
            cmd = "python3 " .. q_file,
          }
        elseif filetype == "dart" then
          return {
            dir = dir,
            cmd = "dart " .. q_file,
          }
        elseif filetype == "typescript" or filetype == "javascript" then
          return {
            dir = dir,
            cmd = "node " .. q_file,
          }
        elseif filetype == "rust" then
          return {
            dir = dir,
            cmd = "cargo run",
          }
        elseif filetype == "lua" then
          return {
            dir = dir,
            cmd = "lua " .. q_file,
          }
        else
          return nil, "Unsupported filetype: " .. filetype
        end
      end

      local function toggle_dynamic_term()
        local spec, err = build_single_file_run_spec()
        if not spec then
          if dynamic_term then
            dynamic_term:close()
            dynamic_term = nil
          end
          vim.notify(err or ("Unsupported filetype: " .. vim.bo.filetype), vim.log.levels.WARN)
          return
        end

        if dynamic_term then
          dynamic_term:close()
          dynamic_term = nil
        end

        -- 通过 dir 参数直接指定 cwd，配合 shellescape 兼容含空格与中文的路径
        dynamic_term = Terminal:new({
          cmd = spec.cmd,
          dir = spec.dir,
          hidden = true,
          direction = "float",
          close_on_exit = false,
          on_close = function(term)
            if term.job_id then
              pcall(vim.fn.jobstop, term.job_id)
            end
            dynamic_term = nil
          end,
        })

        dynamic_term:toggle()
      end

      -- 仅在 ToggleTerm 缓冲区中绑定 <Esc> 退出终端模式及 <C-/>/<C-_> 快速隐藏，避免干扰 LazyGit/Ranger/Claude Code
      vim.api.nvim_create_autocmd("TermOpen", {
        group = vim.api.nvim_create_augroup("ToggleTermKeymaps", { clear = true }),
        pattern = "term://*#toggleterm#*",
        callback = function(ev)
          vim.keymap.set("t", "<Esc>", [[<C-\><C-n>]], { buffer = ev.buf, silent = true, desc = "Exit Terminal Mode" })
          vim.keymap.set("t", "<C-/>", "<Cmd>ToggleTerm<CR>", { buffer = ev.buf, silent = true, desc = "Toggle Terminal" })
          vim.keymap.set("t", "<C-_>", "<Cmd>ToggleTerm<CR>", { buffer = ev.buf, silent = true, desc = "Toggle Terminal" })
        end,
      })

      -- 保留 <leader>rc 单文件编译运行
      vim.keymap.set("n", "<leader>rc", toggle_dynamic_term, { silent = true, desc = "Run Current File" })
    end,
  },
}
