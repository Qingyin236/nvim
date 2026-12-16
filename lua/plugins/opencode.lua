local tui = {
  buf = nil,
  win = nil,
  prev_win = nil,
  job = nil,
  cwd = nil,
  session_id = nil,
}

---@type table<string, { title?: string, cwd?: string, waiting: boolean }>
local tracked_sessions = {}

local function notify(msg, level, timeout)
  vim.notify(msg, level or vim.log.levels.INFO, {
    title = "OpenCode",
    timeout = timeout or 4500,
  })
end

local function short_id(id)
  if type(id) ~= "string" then
    return ""
  end
  return id:sub(1, 14)
end

local function session_label(session)
  local title = session and session.title
  local id = session and session.id or ""
  if title and title ~= "" then
    return string.format("「%s」(%s)", title, short_id(id))
  end
  return string.format("(%s)", short_id(id))
end

local function tui_job_running()
  return tui.job ~= nil
    and tui.buf ~= nil
    and vim.api.nvim_buf_is_valid(tui.buf)
    and vim.fn.jobwait({ tui.job }, 0)[1] == -1
end

local function tui_is_visible()
  if not (tui.win and vim.api.nvim_win_is_valid(tui.win)) then
    return false
  end
  local wins = vim.api.nvim_tabpage_list_wins(0)
  for _, w in ipairs(wins) do
    if w == tui.win then
      return true
    end
  end
  return false
end

local function setup_tui_win(win)
  vim.wo[win].number = false
  vim.wo[win].relativenumber = false
  vim.wo[win].signcolumn = "no"
  vim.wo[win].foldcolumn = "0"
  vim.wo[win].winblend = 0
end

local function build_float_win_config(cwd)
  local cols = vim.o.columns
  local lines = math.max(12, vim.o.lines - vim.o.cmdheight)
  local width = math.min(math.max(60, math.floor(cols * 0.88)), math.max(20, cols - 4))
  local height = math.min(math.max(16, math.floor(lines * 0.84)), math.max(10, lines - 4))
  local row = math.max(1, math.floor((lines - height) / 2))
  local col = math.max(0, math.floor((cols - width) / 2))
  local dir_name = vim.fn.fnamemodify(cwd or vim.fn.getcwd(), ":t")
  if dir_name == "" then
    dir_name = "Workspace"
  end
  return {
    relative = "editor",
    width = width,
    height = height,
    row = row,
    col = col,
    style = "minimal",
    border = "rounded",
    title = string.format(" OpenCode · %s · Alt+d hide · Alt+x exit ", dir_name),
    title_pos = "left",
    zindex = 45,
  }
end

local function remember_editor_win()
  local cur = vim.api.nvim_get_current_win()
  if vim.api.nvim_win_is_valid(cur) then
    local cfg = vim.api.nvim_win_get_config(cur)
    if (cfg.relative or "") == "" then
      tui.prev_win = cur
    end
  end
end

local function restore_editor_win()
  if tui.prev_win and vim.api.nvim_win_is_valid(tui.prev_win) then
    pcall(vim.api.nvim_set_current_win, tui.prev_win)
  end
end

local function hide_opencode_tui()
  if not tui_is_visible() then
    return
  end
  vim.cmd("stopinsert")
  pcall(vim.api.nvim_win_close, tui.win, true)
  tui.win = nil
  restore_editor_win()
end

local function open_tui_float(buf, cwd, enter, start_insert)
  vim.api.nvim_exec_autocmds("User", {
    pattern = "FloatTerminalOpen",
    data = { source = "opencode" },
  })
  remember_editor_win()
  local win = vim.api.nvim_open_win(buf, true, build_float_win_config(cwd))
  setup_tui_win(win)
  tui.win = win
  if enter == false then
    vim.cmd("stopinsert")
    restore_editor_win()
  elseif start_insert ~= false then
    vim.schedule(function()
      if vim.api.nvim_win_is_valid(win) and vim.api.nvim_get_current_win() == win then
        vim.cmd("startinsert")
      end
    end)
  end
  return win
end

local function close_stale_tui()
  if tui.win and vim.api.nvim_win_is_valid(tui.win) then
    pcall(vim.api.nvim_win_close, tui.win, true)
  end
  tui.win = nil
  if tui.job then
    pcall(vim.fn.jobstop, tui.job)
    tui.job = nil
  end
  if tui.buf and vim.api.nvim_buf_is_valid(tui.buf) then
    pcall(vim.api.nvim_buf_delete, tui.buf, { force = true })
  end
  tui.buf = nil
  tui.cwd = nil
  tui.session_id = nil
end

local function exit_opencode_tui()
  vim.cmd("stopinsert")
  close_stale_tui()
  restore_editor_win()
  notify("OpenCode 浮窗进程已退出（会话仍保留，按 Alt+o 或 <leader>ot 可重新打开）", vim.log.levels.INFO, 3000)
end

local function launch_tui(cmd, cwd, session_id, enter)
  close_stale_tui()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buflisted = false
  vim.bo[buf].bufhidden = "hide"
  tui.buf = buf
  tui.cwd = cwd
  tui.session_id = session_id

  local win = open_tui_float(buf, cwd, true, false)

  -- 浮窗内快捷键：Alt+d 隐藏到后台，Alt+o 切换，Alt+x 退出进程；保留 <Esc> 给 OpenCode TUI，不冲突 tmux <C-a>
  vim.keymap.set({ "t", "n" }, "<M-d>", hide_opencode_tui, { buffer = buf, silent = true, desc = "OpenCode Float: Hide (Background)" })
  vim.keymap.set({ "t", "n" }, "<M-o>", hide_opencode_tui, { buffer = buf, silent = true, desc = "OpenCode Float: Toggle Hide" })
  vim.keymap.set({ "t", "n" }, "<M-x>", exit_opencode_tui, { buffer = buf, silent = true, desc = "OpenCode Float: Exit Process" })
  vim.keymap.set("n", "q", hide_opencode_tui, { buffer = buf, silent = true, desc = "OpenCode Float: Hide (Background)" })

  local job_id = vim.fn.jobstart(cmd, {
    term = true,
    cwd = cwd,
    on_exit = function()
      vim.schedule(function()
        if tui.buf ~= buf then
          return
        end
        if tui.win and vim.api.nvim_win_is_valid(tui.win) then
          pcall(vim.api.nvim_win_close, tui.win, true)
        end
        if vim.api.nvim_buf_is_valid(buf) then
          pcall(vim.api.nvim_buf_delete, buf, { force = true })
        end
        tui.buf = nil
        tui.win = nil
        tui.job = nil
        tui.cwd = nil
        tui.session_id = nil
        restore_editor_win()
      end)
    end,
  })

  if job_id <= 0 then
    close_stale_tui()
    restore_editor_win()
    notify("无法启动 OpenCode 浮窗终端（请确认 `opencode` 在 PATH 中）", vim.log.levels.ERROR, 6000)
    return
  end

  tui.job = job_id
  if enter == false then
    hide_opencode_tui()
  elseif vim.api.nvim_win_is_valid(win) then
    vim.schedule(function()
      if vim.api.nvim_win_is_valid(win) and vim.api.nvim_get_current_win() == win then
        vim.cmd("startinsert")
      end
    end)
  end
end

---解析当前目录目标会话；若尚无会话则通过 OpenCode V2 API 自动创建一个绑定到当前目录的会话。
---@param server opencode.server.Server
---@param cwd string
---@return Promise<{ session: opencode.server.Session, created: boolean }>
local function ensure_session(server, cwd)
  local Promise = require("opencode.promise")
  return server:resolve_session():next(function(session)
    return Promise.resolve({ session = session, created = false })
  end, function(err)
    if type(err) == "string" and err:match("No OpenCode session found") then
      return server
        :request("/api/session", "POST", { location = { directory = cwd } }, { max_time = 10 })
        :next(function(resp)
          local session = resp and resp.data
          if session and session.id then
            return Promise.resolve({ session = session, created = true })
          end
          return Promise.reject("OpenCode 创建会话失败：服务端未返回有效 session ID")
        end)
    end
    return Promise.reject(err)
  end)
end

local function notify_sent(session, created)
  local label = session_label(session)
  local visible = tui_is_visible()
  if visible and tui.session_id == session.id then
    notify("已发送至 OpenCode 会话 " .. label, vim.log.levels.INFO, 3000)
  elseif visible and tui.session_id ~= session.id then
    notify(
      "已发送至 OpenCode 会话 "
        .. label
        .. "\n当前 OpenCode 浮窗附着的是其他会话，按 Alt+x 退出后再按 Alt+o 可切换至目标会话",
      vim.log.levels.WARN,
      5500
    )
  elseif created then
    notify(
      "当前目录尚无会话，已自动新建并发送至 "
        .. label
        .. "\n按 Alt+o 或 <leader>ot 打开 OpenCode 浮窗查看回复（或在 tmux 运行 opencode --session "
        .. session.id
        .. "）",
      vim.log.levels.INFO,
      5500
    )
  else
    notify(
      "已发送至 OpenCode 会话 "
        .. label
        .. "\n按 Alt+o 或 <leader>ot 打开 OpenCode 浮窗查看回复（或在 tmux 运行 opencode -c）",
      vim.log.levels.INFO,
      5000
    )
  end
end

local function ask_with_feedback(default, pre_hint)
  local cwd = vim.fn.getcwd()
  require("opencode.server.discovery")
    .get()
    :next(function(server)
      local context = require("opencode.context").new(server)
      if pre_hint then
        notify(pre_hint, vim.log.levels.INFO, 3000)
      end
      return require("opencode.ui.ask")
        .ask(default, context)
        :next(function(input)
          if vim.trim(input or "") == "" then
            context:clear()
            notify("未输入有效问题，已取消发送", vim.log.levels.WARN, 2500)
            return
          end
          local plaintext = context:render(input).output:plaintext()
          return ensure_session(server, cwd):next(function(resolved)
            local session = resolved.session
            tracked_sessions[session.id] = {
              title = session.title,
              cwd = cwd,
              waiting = true,
            }
            return server
              :request("/api/session/" .. session.id .. "/prompt", "POST", { text = plaintext }, { max_time = 10 })
              :next(function()
                context:clear()
                notify_sent(session, resolved.created)
              end, function(err)
                tracked_sessions[session.id] = nil
                return require("opencode.promise").reject(err)
              end)
          end)
        end)
        :catch(function(err)
          context:resume()
          return require("opencode.promise").reject(err)
        end)
    end)
    :catch(function(err)
      if err then
        notify("发送失败：" .. tostring(err), vim.log.levels.ERROR, 6500)
      end
    end)
end

local function select_with_feedback()
  local cwd = vim.fn.getcwd()
  require("opencode.server.discovery")
    .get()
    :next(function(server)
      local context = require("opencode.context").new(server)
      return require("opencode.ui.select").select(context):next(function()
        return server:resolve_session():next(function(session)
          tracked_sessions[session.id] = {
            title = session.title,
            cwd = cwd,
            waiting = true,
          }
          notify_sent(session, false)
        end, function()
          -- 会话查询非关键错误不影响已发出的指令
        end)
      end)
    end)
    :catch(function(err)
      if not err then
        return
      end
      local msg = tostring(err)
      if msg:match("No OpenCode session found") then
        notify(
          "当前目录（"
            .. cwd
            .. "）尚无 OpenCode 会话。\n请先按 <leader>ot 打开 OpenCode（将自动创建并附着会话），或使用 <leader>oa 提问自动建会话。",
          vim.log.levels.WARN,
          6500
        )
      else
        notify("OpenCode 菜单操作失败：" .. msg, vim.log.levels.ERROR, 6500)
      end
    end)
end

local function toggle_opencode_tui()
  if tui_is_visible() then
    hide_opencode_tui()
    return
  end

  if vim.fn.mode() == "t" then
    vim.cmd("stopinsert")
  end

  local cwd = vim.fn.getcwd()
  -- 已有同目录存活的 OpenCode 后台浮窗进程时，零延迟秒开，无需等待 HTTP 往返
  if tui_job_running() and tui.cwd == cwd then
    open_tui_float(tui.buf, cwd, true, true)
    return
  end

  require("opencode.server.discovery")
    .get()
    :next(function(server)
      return ensure_session(server, cwd):next(function(resolved)
        local session = resolved.session
        launch_tui({ "opencode", "--session", session.id }, cwd, session.id, true)
        if resolved.created then
          notify("已在当前目录新建并附着 OpenCode 会话 " .. session_label(session), vim.log.levels.INFO, 4000)
        end
      end)
    end)
    :catch(function()
      -- 后台服务尚未运行时直接启动交互式 opencode（将自动拉起后台服务）
      launch_tui({ "opencode" }, cwd, nil, true)
    end)
end

return {
  {
    "nickjvandyke/opencode.nvim",
    branch = "main",
    version = false,
    event = "VeryLazy",
    init = function()
      vim.g.opencode_opts = vim.g.opencode_opts or {}
    end,
    config = function()
      -- 当后台守护服务未运行时，通过浮窗后台拉起 OpenCode
      local cfg = require("opencode.config")
      if cfg.opts and cfg.opts.server then
        cfg.opts.server.start = function()
          launch_tui({ "opencode" }, vim.fn.getcwd(), nil, false)
        end
      end

      -- 监听 OpenCode V2 SSE 事件、窗口缩放及其他浮窗打开事件
      local group = vim.api.nvim_create_augroup("OpencodeUserFeedback", { clear = true })

      vim.api.nvim_create_autocmd("VimResized", {
        group = group,
        callback = function()
          if tui_is_visible() then
            pcall(vim.api.nvim_win_set_config, tui.win, build_float_win_config(tui.cwd))
          end
        end,
        desc = "Resize OpenCode floating window on terminal resize",
      })

      vim.api.nvim_create_autocmd("User", {
        group = group,
        pattern = "FloatTerminalOpen",
        callback = function(args)
          if args.data and args.data.source ~= "opencode" and tui_is_visible() then
            hide_opencode_tui()
          end
        end,
        desc = "Auto-hide OpenCode float when another floating terminal opens",
      })

      vim.api.nvim_create_autocmd("User", {
        group = group,
        pattern = { "OpencodeEvent:session.execution.succeeded", "OpencodeEvent:session.status" },
        callback = function(args)
          local event = args.data and args.data.event
          local ev_type = event and event.type
          local data = event and event.data
          local sid = data and data.sessionID
          local tracked = sid and tracked_sessions[sid]
          if not tracked or not tracked.waiting then
            return
          end
          local is_done = (ev_type == "session.execution.succeeded")
            or (ev_type == "session.status" and data.status and data.status.type == "idle")
          if is_done then
            tracked.waiting = false
            if not (tui_is_visible() and tui.session_id == sid) then
              local label = (tracked.title and tracked.title ~= "") and ("「" .. tracked.title .. "」")
                or ("(" .. short_id(sid) .. ")")
              notify(
                "OpenCode 已完成回复 " .. label .. "\n按 Alt+o 或 <leader>ot 打开浮窗查看（或在 tmux 运行 opencode -c）",
                vim.log.levels.INFO,
                5000
              )
            end
          end
        end,
        desc = "Notify when OpenCode finishes replying to a Neovim prompt",
      })

      vim.api.nvim_create_autocmd("User", {
        group = group,
        pattern = "OpencodeEvent:session.execution.failed",
        callback = function(args)
          local event = args.data and args.data.event
          local data = event and event.data or {}
          local sid = data.sessionID
          if sid and tracked_sessions[sid] then
            tracked_sessions[sid].waiting = false
          end
          local err_msg = data.error or data.message or vim.inspect(data)
          notify("OpenCode 执行失败：" .. tostring(err_msg), vim.log.levels.ERROR, 7000)
        end,
        desc = "Notify on OpenCode execution failure",
      })

      vim.api.nvim_create_user_command("OpencodeToggle", toggle_opencode_tui, {
        desc = "Toggle OpenCode TUI attached to current project session",
      })

      vim.api.nvim_create_user_command("OpencodeSession", function()
        local cwd = vim.fn.getcwd()
        require("opencode.server.discovery")
          .get()
          :next(function(server)
            return server:resolve_session():next(function(session)
              notify(
                "当前目录："
                  .. cwd
                  .. "\n目标会话："
                  .. session_label(session)
                  .. "\n完整 ID："
                  .. session.id,
                vim.log.levels.INFO,
                5500
              )
            end)
          end)
          :catch(function(err)
            notify(tostring(err), vim.log.levels.WARN, 5500)
          end)
      end, {
        desc = "Show current OpenCode target session for Neovim cwd",
      })
    end,
    keys = {
      {
        "<leader>oa",
        function()
          ask_with_feedback("@this: ")
        end,
        mode = { "n", "x" },
        desc = "OpenCode: Ask (@this)",
      },
      {
        "<leader>ob",
        function()
          ask_with_feedback("@buffer: ")
        end,
        mode = { "n", "x" },
        desc = "OpenCode: Ask Buffer (@buffer)",
      },
      {
        "<leader>od",
        function()
          local hint = (#vim.diagnostic.get(0) == 0) and "当前缓冲区暂无 LSP/clangd 诊断，仍可继续提问" or nil
          ask_with_feedback("检查 @diagnostics：", hint)
        end,
        mode = { "n", "x" },
        desc = "OpenCode: Diagnostics (@diagnostics)",
      },
      {
        "<leader>os",
        function()
          select_with_feedback()
        end,
        mode = { "n", "x" },
        desc = "OpenCode: Select Menu",
      },
      {
        "<leader>ot",
        function()
          toggle_opencode_tui()
        end,
        mode = { "n" },
        desc = "OpenCode: Toggle Float TUI",
      },
      {
        "<M-o>",
        function()
          toggle_opencode_tui()
        end,
        mode = { "n", "t" },
        desc = "OpenCode: Toggle Float TUI (Alt+o)",
      },
    },
  },
}
