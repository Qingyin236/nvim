return {
  'williamboman/mason.nvim',
  cmd = { 'Mason', 'MasonInstall', 'MasonUpdate', 'MasonUninstall', 'MasonLog' },
  build = ':MasonUpdate',
  -- LSP 服务器统一由 lsp.lua 中的 mason-lspconfig.ensure_installed 管理，避免重复维护与安装未启用工具（如 c3-lsp/zls）
  opts = {},
}
