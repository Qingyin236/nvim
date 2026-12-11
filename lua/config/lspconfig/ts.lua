local lsp_common = require('config.lspconfig.init')

local base_on_attach = vim.lsp.config.ts_ls and vim.lsp.config.ts_ls.on_attach

-- 保留上游 on_attach（:LspTypescriptSourceAction 等命令），关闭 ts_ls 格式化避免与 ESLint/手动格式化冲突
vim.lsp.config('ts_ls', {
  capabilities = lsp_common.capabilities,
  filetypes = {
    'javascript',
    'javascriptreact',
    'typescript',
    'typescriptreact',
  },
  on_attach = function(client, bufnr)
    if base_on_attach then
      base_on_attach(client, bufnr)
    end
    client.server_capabilities.documentFormattingProvider = false
    client.server_capabilities.documentRangeFormattingProvider = false
  end,
})

vim.lsp.enable('ts_ls')
