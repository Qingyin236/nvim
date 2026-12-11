-- 启用 Lua 模块字节码缓存，加速启动
if vim.loader then
  vim.loader.enable()
end

-- 禁用原生 netrw，交由 nvim-tree 管理目录
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

require("config.lazy")
require("config.keymaps")
require("config.basic")
require("extra.copy-light")
