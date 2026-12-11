local M = {}

-- 获取 blink 兼容的 capabilities
-- 注意：这里不再需要引用 cmp_nvim_lsp
M.capabilities = require("blink.cmp").get_lsp_capabilities()

-- 通用：保存时自动格式化
M.format_on_save = function(client, bufnr)
  if client:supports_method("textDocument/formatting") then
    vim.api.nvim_create_autocmd("BufWritePre", {
      buffer = bufnr,
      callback = function()
        vim.lsp.buf.format({ bufnr = bufnr, timeout_ms = 2000 })
      end,
    })
  end
end

return M
