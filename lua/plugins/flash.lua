return {
  "folke/flash.nvim",
  event = "VeryLazy",
  ---@type Flash.Config
  opts = {
    modes = {
      -- 保持默认 / ? 搜索习惯，按 <C-s> 按需切换 Flash 标签
      search = {
        enabled = false,
      },
      char = {
        jump_labels = true,
      },
    },
  },
  keys = {
    {
      "s",
      mode = { "n", "x", "o" },
      function()
        require("flash").jump()
      end,
      desc = "Flash: Jump",
    },
    {
      -- 使用 gs 触发 Treesitter 节点跳转，避免覆盖 vim-surround 在可视模式下的 S
      "gs",
      mode = { "n", "x", "o" },
      function()
        require("flash").treesitter()
      end,
      desc = "Flash: Treesitter Select",
    },
    {
      "r",
      mode = "o",
      function()
        require("flash").remote()
      end,
      desc = "Flash: Remote",
    },
    {
      "R",
      mode = "o",
      function()
        require("flash").treesitter_search()
      end,
      desc = "Flash: Treesitter Search",
    },
    {
      "<c-s>",
      mode = { "c" },
      function()
        require("flash").toggle()
      end,
      desc = "Flash: Toggle Search",
    },
  },
}
