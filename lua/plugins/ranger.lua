return {
  "kelly-lin/ranger.nvim",
  keys = {
    { "<leader>r", function() require("ranger-nvim").open(true) end, desc = "Open file manager (Ranger)" },
  },
  dependencies = { "nvim-lua/plenary.nvim" }, -- 确保依赖被加载
  config = function()
    -- 仅通过快捷键按需打开，不接管目录启动（由 nvim-tree 负责）
    require("ranger-nvim").setup({ replace_netrw = false })
  end,
}
