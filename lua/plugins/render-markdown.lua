local function apply_markdown_highlights()
  -- 适配当前 tsumugi 配色（基色 #2c323b / 暗面 #242a32 / 前景 #ebdbb2），
  -- 补齐 tsumugi 缺失的现代 @markup.* 与 Obsidian 渲染高亮组，不影响其他语言配色
  local set = vim.api.nvim_set_hl

  -- Tree-sitter 现代 @markup.*（Neovim 0.10+）
  set(0, "@markup.heading.1.markdown", { fg = "#61bff3", bold = true })
  set(0, "@markup.heading.2.markdown", { fg = "#5cca95", bold = true })
  set(0, "@markup.heading.3.markdown", { fg = "#fabd2f", bold = true })
  set(0, "@markup.heading.4.markdown", { fg = "#c678dd", bold = true })
  set(0, "@markup.heading.5.markdown", { fg = "#fe8019", bold = true })
  set(0, "@markup.heading.6.markdown", { fg = "#83a598", bold = true })
  set(0, "@markup.strong.markdown_inline", { fg = "#ebdbb2", bold = true })
  set(0, "@markup.italic.markdown_inline", { fg = "#d5c4a1", italic = true })
  set(0, "@markup.strikethrough", { fg = "#928374", strikethrough = true })
  set(0, "@markup.strikethrough.markdown_inline", { fg = "#928374", strikethrough = true })
  set(0, "@markup.raw.markdown_inline", { fg = "#98c379", bg = "#242a32" })
  set(0, "@markup.quote.markdown", { fg = "#bdae93", italic = true })
  set(0, "@markup.link.label.markdown_inline", { fg = "#61bff3", underline = true })
  set(0, "@markup.link.url.markdown_inline", { fg = "#83a598", underline = true })

  -- render-markdown.nvim 标题层级（图标 + 柔和底色）
  set(0, "RenderMarkdownH1", { fg = "#61bff3", bold = true })
  set(0, "RenderMarkdownH2", { fg = "#5cca95", bold = true })
  set(0, "RenderMarkdownH3", { fg = "#fabd2f", bold = true })
  set(0, "RenderMarkdownH4", { fg = "#c678dd", bold = true })
  set(0, "RenderMarkdownH5", { fg = "#fe8019", bold = true })
  set(0, "RenderMarkdownH6", { fg = "#83a598", bold = true })
  set(0, "RenderMarkdownH1Bg", { bg = "#263845", fg = "#61bff3", bold = true })
  set(0, "RenderMarkdownH2Bg", { bg = "#263a35", fg = "#5cca95", bold = true })
  set(0, "RenderMarkdownH3Bg", { bg = "#3d3728", fg = "#fabd2f", bold = true })
  set(0, "RenderMarkdownH4Bg", { bg = "#372c40", fg = "#c678dd", bold = true })
  set(0, "RenderMarkdownH5Bg", { bg = "#3e3026", fg = "#fe8019", bold = true })
  set(0, "RenderMarkdownH6Bg", { bg = "#2c373d", fg = "#83a598", bold = true })

  -- 代码块与行内代码（修复 tsumugi ColorColumn 无 bg 导致代码块不可读的问题）
  set(0, "RenderMarkdownCode", { bg = "#242a32" })
  set(0, "RenderMarkdownCodeBorder", { bg = "#242a32", fg = "#5f575c" })
  set(0, "RenderMarkdownCodeInfo", { fg = "#83a598", bg = "#242a32", italic = true })
  set(0, "RenderMarkdownCodeFallback", { fg = "#d5c4a1", bg = "#242a32" })
  set(0, "RenderMarkdownCodeInline", { fg = "#98c379", bg = "#242a32" })

  -- Obsidian 特色元素：==高亮==、[[双链]]、复选框、Callout、引用、分割线、表格
  set(0, "RenderMarkdownInlineHighlight", { fg = "#ebdbb2", bg = "#544726", bold = true })
  set(0, "RenderMarkdownWikiLink", { fg = "#af87d7", bold = true })
  set(0, "RenderMarkdownLink", { fg = "#61bff3" })
  set(0, "RenderMarkdownLinkTitle", { fg = "#61bff3", underline = true })
  set(0, "RenderMarkdownBullet", { fg = "#83a598" })
  set(0, "RenderMarkdownDash", { fg = "#665c54" })
  set(0, "RenderMarkdownQuote", { fg = "#83a598" })
  set(0, "RenderMarkdownQuote1", { fg = "#61bff3" })
  set(0, "RenderMarkdownQuote2", { fg = "#5cca95" })
  set(0, "RenderMarkdownQuote3", { fg = "#fabd2f" })
  set(0, "RenderMarkdownQuote4", { fg = "#c678dd" })
  set(0, "RenderMarkdownQuote5", { fg = "#fe8019" })
  set(0, "RenderMarkdownQuote6", { fg = "#83a598" })
  set(0, "RenderMarkdownUnchecked", { fg = "#83a598" })
  set(0, "RenderMarkdownChecked", { fg = "#98c379" })
  set(0, "RenderMarkdownTodo", { fg = "#928374" })
  set(0, "RenderMarkdownTableHead", { fg = "#61bff3", bold = true })
  set(0, "RenderMarkdownTableRow", { fg = "#d5c4a1" })

  -- Callout 高亮（避免继承 tsumugi 中 reverse = true 的 DiagnosticOk）
  set(0, "RenderMarkdownInfo", { fg = "#61bff3", bold = true })
  set(0, "RenderMarkdownSuccess", { fg = "#98c379", bold = true })
  set(0, "RenderMarkdownHint", { fg = "#c678dd", bold = true })
  set(0, "RenderMarkdownWarn", { fg = "#fabd2f", bold = true })
  set(0, "RenderMarkdownError", { fg = "#fb4934", bold = true })
end

return {
  "MeanderingProgrammer/render-markdown.nvim",
  ft = { "markdown", "codecompanion" },
  cmd = { "RenderMarkdown" },
  keys = {
    {
      "<leader>mr",
      "<cmd>RenderMarkdown toggle<CR>",
      ft = { "markdown", "codecompanion" },
      desc = "Markdown: Toggle Obsidian Render",
    },
  },
  dependencies = {
    "nvim-treesitter/nvim-treesitter",
    "nvim-tree/nvim-web-devicons",
  },
  ---@module 'render-markdown'
  ---@type render.md.UserConfig
  opts = function()
    return {
      -- Obsidian Live Preview 预设：编辑/浏览态持续渲染，光标所在行自动展开源码
      preset = "obsidian",
    file_types = { "markdown", "codecompanion" },
    anti_conceal = {
      enabled = true,
      above = 0,
      below = 0,
      ignore = {
        code_background = true,
        sign = true,
      },
    },
    heading = {
      enabled = true,
      sign = false,
      position = "inline",
      icons = { "󰲡 ", "󰲣 ", "󰲥 ", "󰲧 ", "󰲩 ", "󰲫 " },
      width = "full",
      left_pad = 1,
    },
    code = {
      enabled = true,
      sign = false,
      style = "full",
      position = "left",
      language_icon = true,
      language_name = true,
      language_pad = 1,
      width = "block",
      left_pad = 2,
      right_pad = 2,
      min_width = 50,
      border = "thin",
    },
    bullet = {
      enabled = true,
      icons = { "●", "○", "◆", "◇" },
      right_pad = 1,
    },
    checkbox = {
      enabled = true,
      right_pad = 1,
      unchecked = {
        icon = "󰄱 ",
        highlight = "RenderMarkdownUnchecked",
      },
      checked = {
        icon = "󰱒 ",
        highlight = "RenderMarkdownChecked",
        scope_highlight = "@markup.strikethrough",
      },
      -- 扩展 Obsidian 常用自定义任务状态
      custom = {
        todo = { raw = "[-]", rendered = "󰥔 ", highlight = "RenderMarkdownTodo", scope_highlight = "@markup.strikethrough" },
        in_progress = { raw = "[/]", rendered = "󰡖 ", highlight = "RenderMarkdownWarn" },
        forwarded = { raw = "[>]", rendered = "󰒊 ", highlight = "RenderMarkdownInfo" },
        important = { raw = "[!]", rendered = "󰀨 ", highlight = "RenderMarkdownError" },
        question = { raw = "[?]", rendered = "󰘥 ", highlight = "RenderMarkdownHint" },
      },
    },
    quote = {
      enabled = true,
      icon = "▋",
      repeat_linebreak = false,
    },
    pipe_table = {
      enabled = true,
      preset = "round",
      style = "full",
      cell = "padded",
      wrap = true,
    },
    link = {
      enabled = true,
      wiki = {
        enabled = true,
        icon = "󱗖 ",
        conceal_destination = true,
        highlight = "RenderMarkdownWikiLink",
      },
    },
    inline_highlight = {
      enabled = true,
      highlight = "RenderMarkdownInlineHighlight",
    },
    yaml = {
      enabled = true,
    },
    html = {
      enabled = true,
      comment = {
        conceal = true,
      },
    },
    -- 系统未安装 utftex/latex2text 与 latex parser；如需公式渲染可安装 pylatexenc 与 :TSInstall latex 后改为 true
    latex = {
      enabled = false,
    },
    -- 仅在渲染 Markdown 时自动开启软折行，切换到代码文件时自动还原全局设置
    win_options = {
      wrap = { default = vim.o.wrap, rendered = true },
      linebreak = { default = vim.o.linebreak, rendered = true },
      breakindent = { default = vim.o.breakindent, rendered = true },
    },
      completions = {
        blink = { enabled = true },
      },
    }
  end,
  config = function(_, opts)
    apply_markdown_highlights()
    require("render-markdown").setup(opts)

    local group = vim.api.nvim_create_augroup("ObsidianMarkdownStyle", { clear = true })

    vim.api.nvim_create_autocmd("ColorScheme", {
      group = group,
      callback = apply_markdown_highlights,
      desc = "Re-apply Obsidian Markdown highlights after colorscheme change",
    })
  end,
}
