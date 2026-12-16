local float_term = {
  buf = nil,
  win = nil,
  prev_win = nil,
  job = nil,
  cwd = nil,
}

local function float_term_running()
  return float_term.job ~= nil
    and float_term.buf ~= nil
    and vim.api.nvim_buf_is_valid(float_term.buf)
    and vim.fn.jobwait({ float_term.job }, 0)[1] == -1
end

local function float_term_visible()
  if not (float_term.win and vim.api.nvim_win_is_valid(float_term.win)) then
    return false
  end
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if w == float_term.win then
      return true
    end
  end
  return false
end

local function build_float_term_config(cwd)
  local cols = vim.o.columns
  local lines = math.max(12, vim.o.lines - vim.o.cmdheight)
  local width = math.min(math.max(60, math.floor(cols * 0.88)), math.max(20, cols - 4))
  local height = math.min(math.max(16, math.floor(lines * 0.84)), math.max(10, lines - 4))
  local row = math.max(1, math.floor((lines - height) / 2))
  local col = math.max(0, math.floor((cols - width) / 2))
  local dir_name = vim.fn.fnamemodify(cwd or vim.fn.getcwd(), ":t")
  if dir_name == "" then
    dir_name = "Shell"
  end
  return {
    relative = "editor",
    width = width,
    height = height,
    row = row,
    col = col,
    style = "minimal",
    border = "rounded",
    title = string.format(" Terminal · %s · Alt+d hide · Alt+x exit ", dir_name),
    title_pos = "left",
    zindex = 45,
  }
end

local function remember_float_prev_win()
  local cur = vim.api.nvim_get_current_win()
  if vim.api.nvim_win_is_valid(cur) then
    local cfg = vim.api.nvim_win_get_config(cur)
    if (cfg.relative or "") == "" then
      float_term.prev_win = cur
    end
  end
end

local function restore_float_prev_win()
  if float_term.prev_win and vim.api.nvim_win_is_valid(float_term.prev_win) then
    pcall(vim.api.nvim_set_current_win, float_term.prev_win)
  end
end

local function hide_float_term()
  if not float_term_visible() then
    return
  end
  vim.cmd("stopinsert")
  pcall(vim.api.nvim_win_close, float_term.win, true)
  float_term.win = nil
  restore_float_prev_win()
end

local function destroy_float_term()
  if float_term.win and vim.api.nvim_win_is_valid(float_term.win) then
    pcall(vim.api.nvim_win_close, float_term.win, true)
  end
  float_term.win = nil
  if float_term.job then
    pcall(vim.fn.jobstop, float_term.job)
    float_term.job = nil
  end
  if float_term.buf and vim.api.nvim_buf_is_valid(float_term.buf) then
    pcall(vim.api.nvim_buf_delete, float_term.buf, { force = true })
  end
  float_term.buf = nil
  float_term.cwd = nil
end

local function exit_float_term()
  vim.cmd("stopinsert")
  destroy_float_term()
  restore_float_prev_win()
  vim.notify("浮动终端已退出", vim.log.levels.INFO, { title = "Terminal", timeout = 2000 })
end

local function open_float_term_win(buf, cwd, start_insert)
  vim.api.nvim_exec_autocmds("User", {
    pattern = "FloatTerminalOpen",
    data = { source = "terminal" },
  })
  remember_float_prev_win()
  local win = vim.api.nvim_open_win(buf, true, build_float_term_config(cwd))
  vim.wo[win].number = false
  vim.wo[win].relativenumber = false
  vim.wo[win].signcolumn = "no"
  vim.wo[win].foldcolumn = "0"
  vim.wo[win].winblend = 0
  float_term.win = win
  if start_insert ~= false then
    vim.schedule(function()
      if vim.api.nvim_win_is_valid(win) and vim.api.nvim_get_current_win() == win then
        vim.cmd("startinsert")
      end
    end)
  end
  return win
end

local function toggle_float_term()
  if float_term_visible() then
    hide_float_term()
    return
  end

  if vim.fn.mode() == "t" then
    vim.cmd("stopinsert")
  end

  if float_term_running() then
    open_float_term_win(float_term.buf, float_term.cwd, true)
    return
  end

  destroy_float_term()
  local cwd = vim.fn.getcwd()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buflisted = false
  vim.bo[buf].bufhidden = "hide"
  float_term.buf = buf
  float_term.cwd = cwd

  local win = open_float_term_win(buf, cwd, false)

  -- 浮窗内快捷键：Alt+d 隐藏后台继续运行，Alt+t 切换，Alt+x 退出；保留 <Esc> 与 tmux <C-a>
  vim.keymap.set({ "t", "n" }, "<M-d>", hide_float_term, { buffer = buf, silent = true, desc = "Float Terminal: Hide (Background)" })
  vim.keymap.set({ "t", "n" }, "<M-t>", hide_float_term, { buffer = buf, silent = true, desc = "Float Terminal: Toggle Hide" })
  vim.keymap.set({ "t", "n" }, "<M-x>", exit_float_term, { buffer = buf, silent = true, desc = "Float Terminal: Exit Process" })
  vim.keymap.set("n", "q", hide_float_term, { buffer = buf, silent = true, desc = "Float Terminal: Hide (Background)" })

  local shell = (vim.o.shell and vim.o.shell ~= "") and vim.o.shell or "/bin/zsh"
  local job_id = vim.fn.jobstart({ shell }, {
    term = true,
    cwd = cwd,
    on_exit = function()
      vim.schedule(function()
        if float_term.buf ~= buf then
          return
        end
        if float_term.win and vim.api.nvim_win_is_valid(float_term.win) then
          pcall(vim.api.nvim_win_close, float_term.win, true)
        end
        if vim.api.nvim_buf_is_valid(buf) then
          pcall(vim.api.nvim_buf_delete, buf, { force = true })
        end
        float_term.buf = nil
        float_term.win = nil
        float_term.job = nil
        float_term.cwd = nil
        restore_float_prev_win()
      end)
    end,
  })

  if job_id <= 0 then
    destroy_float_term()
    restore_float_prev_win()
    vim.notify("无法启动浮动终端: " .. shell, vim.log.levels.ERROR, { title = "Terminal", timeout = 4000 })
    return
  end

  float_term.job = job_id
  if vim.api.nvim_win_is_valid(win) then
    vim.schedule(function()
      if vim.api.nvim_win_is_valid(win) and vim.api.nvim_get_current_win() == win then
        vim.cmd("startinsert")
      end
    end)
  end
end

return {
  {
    "akinsho/toggleterm.nvim",
    version = "*",
    cmd = { "ToggleTerm", "TermExec", "FloatTerm" },
    keys = {
      { "<C-/>", "<cmd>ToggleTerm<CR>", desc = "Toggle Terminal" },
      { "<C-_>", "<cmd>ToggleTerm<CR>", desc = "Toggle Terminal" },
      { "<leader>rc", desc = "Run Current File" },
      { "<leader>tf", toggle_float_term, mode = { "n" }, desc = "Toggle Float Terminal" },
      { "<M-t>", toggle_float_term, mode = { "n", "t" }, desc = "Toggle Float Terminal (Alt+t)" },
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

      -- 通用浮动终端：自适应窗口大小、与其他浮窗互斥隐藏及 :FloatTerm 命令
      local float_group = vim.api.nvim_create_augroup("FloatTermLifecycle", { clear = true })
      vim.api.nvim_create_autocmd("VimResized", {
        group = float_group,
        callback = function()
          if float_term_visible() then
            pcall(vim.api.nvim_win_set_config, float_term.win, build_float_term_config(float_term.cwd))
          end
        end,
        desc = "Resize generic floating terminal on terminal resize",
      })
      vim.api.nvim_create_autocmd("User", {
        group = float_group,
        pattern = "FloatTerminalOpen",
        callback = function(args)
          if args.data and args.data.source ~= "terminal" and float_term_visible() then
            hide_float_term()
          end
        end,
        desc = "Auto-hide generic floating terminal when another float opens",
      })
      vim.api.nvim_create_user_command("FloatTerm", toggle_float_term, {
        desc = "Toggle background persistent floating terminal",
      })

      -- 保留 <leader>rc 单文件编译运行
      vim.keymap.set("n", "<leader>rc", toggle_dynamic_term, { silent = true, desc = "Run Current File" })
    end,
  },
}
