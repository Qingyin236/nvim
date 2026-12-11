return {
  'saghen/blink.cmp',
  event = { 'InsertEnter', 'CmdlineEnter' },
  version = 'v0.*', -- 使用预编译二进制，避免无 cargo 时 build 失败
  dependencies = {
    'rafamadriz/friendly-snippets',
    'L3MON4D3/LuaSnip',
    'onsails/lspkind.nvim',
  },

  ---@module 'blink.cmp'
  ---@type blink.cmp.Config
  opts = {
    -- -------------------------
    -- 1. 快捷键配置 (Keymaps)
    -- -------------------------
    fuzzy = { implementation = "prefer_rust" },
    keymap = {
      preset = 'none', -- 禁用预设，完全自定义以避免回车没反应
      -- 复用 <C-Space> 手动触发补全或按需打开/关闭文档浮窗
      ['<C-space>'] = { 'show', 'show_documentation', 'hide_documentation' },
      ['<C-e>'] = { 'hide' },
      ['<CR>'] = { 'accept', 'fallback' }, -- 选中候选时确认，未选中时正常换行

      -- 补全菜单开启时上下切换候选；LuaSnip 片段展开后跳转占位符
      ['<Tab>'] = { 'select_next', 'snippet_forward', 'fallback' },
      ['<S-Tab>'] = { 'select_prev', 'snippet_backward', 'fallback' },

      ['<C-p>'] = { 'select_prev', 'fallback' },
      ['<C-n>'] = { 'select_next', 'fallback' },

      ['<C-b>'] = { 'scroll_documentation_up', 'fallback' },
      ['<C-f>'] = { 'scroll_documentation_down', 'fallback' },
    },

    -- -------------------------
    -- 2. 补全列表美化 (UI)
    -- -------------------------
    completion = {
      -- 文档改为按需打开（<C-Space> 切换），减少补全时的遮挡
      documentation = {
        auto_show = false,
        auto_show_delay_ms = 200,
        window = { border = 'rounded' }
      },

      -- 列表显示设置：不预选，确保未选候选时 <CR> 正常换行
      list = {
        selection = {
          preselect = false,
          auto_insert = false,
        }
      },

      -- 菜单外观：最多显示 8 行候选
      menu = {
        max_height = 8,
        border = 'rounded',
        winblend = 0,
        draw = {
          columns = {
            { "kind_icon", "label",       gap = 1 },
            { "kind",      "source_name", gap = 1 }
          },
          components = {
            -- 自定义来源标签渲染
            source_name = {
              text = function(ctx)
                local names = { lsp = 'LSP', snippets = 'SNIP', buffer = 'BUF', path = 'PATH' }
                return "[" .. (names[ctx.source_id] or ctx.source_name) .. "]"
              end,
              highlight = 'BlinkCmpSource',
            },
          }
        }
      },

      -- 确认补全时自动添加括号（由 textEdit 写入，不会触发 nvim-autopairs 重复插括号）
      accept = {
        auto_brackets = { enabled = true },
      },
    },

    -- -------------------------
    -- 3. 辅助功能
    -- -------------------------
    -- 函数签名帮助 (输入参数时的浮窗)
    signature = {
      enabled = true,
      window = { border = 'rounded' }
    },

    appearance = {
      use_nvim_cmp_as_default = true,
      nerd_font_variant = 'mono',
    },

    -- 接入 LuaSnip，使 lua/snippets/ 下的自定义片段生效
    snippets = { preset = 'luasnip' },

    -- 补全来源列表
    sources = {
      default = { 'lsp', 'path', 'snippets', 'buffer' },
    },
  },

  -- 允许其他插件扩展来源 (如 Copilot)
  opts_extend = { "sources.default" }
}
