local lsp_common = require('config.lspconfig.init')

local base_on_attach = vim.lsp.config.eslint and vim.lsp.config.eslint.on_attach

-- 配置 eslint 服务器（保留上游 on_attach 以创建 :LspEslintFixAll，并用独立 augroup 防重复注册）
vim.lsp.config('eslint', {
  capabilities = lsp_common.capabilities,
  on_attach = function(client, bufnr)
    if base_on_attach then
      base_on_attach(client, bufnr)
    end

    local group = vim.api.nvim_create_augroup('LspEslintFixAll_' .. bufnr, { clear = true })
    vim.api.nvim_create_autocmd('BufWritePre', {
      group = group,
      buffer = bufnr,
      callback = function()
        if vim.fn.exists(':LspEslintFixAll') == 2 then
          vim.cmd('LspEslintFixAll')
        end
      end,
    })
  end,
})

-- 启用 eslint 服务器（自动在 JS/TS 等文件类型中激活）
vim.lsp.enable('eslint')
