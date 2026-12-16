return {
  'neovim/nvim-lspconfig',
  event = { 'BufReadPre', 'BufNewFile' },
  cmd = { 'LspInfo', 'LspStart', 'LspStop', 'LspRestart' },
  dependencies = {
    'williamboman/mason.nvim',
    'williamboman/mason-lspconfig.nvim',
    'onsails/lspkind.nvim',
  },
  config = function()
    local mason_lsp = require('mason-lspconfig')

    -- mason-lspconfig v2 默认 automatic_enable = true，会自动启用所有已安装的 Mason 服务器
    -- （包括 stylua/marksman/zls/c3_lsp，并绕过未 require 的自定义配置）。
    -- 此处显式关闭 automatic_enable，先初始化 mason-lspconfig，再按需加载并启用自定义 LSP 配置。
    mason_lsp.setup({
      ensure_installed = {
        'lua_ls',
        'eslint',
        'html',
        'cssls',
        'clangd',
        'pyright',
        'ts_ls',
        -- 'gopls', -- 暂不使用 Go 开发，取消自动安装
        'rust_analyzer',
      },
      automatic_enable = false,
    })

    -- 加载并启用本机已有工具与实际项目的自定义 LSP 配置
    require('config.lspconfig.cssls')
    require('config.lspconfig.html')
    require('config.lspconfig.eslint')
    require('config.lspconfig.lua_ls')
    require('config.lspconfig.clangd')
    require('config.lspconfig.rust')
    require('config.lspconfig.pyright')
    require('config.lspconfig.ts')
  end,
}
