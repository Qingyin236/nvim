return {
  {
    "tpope/vim-dadbod",
    cmd = { "DB", "DBUI", "DBUIToggle", "DBUIAddConnection", "DBUIFindBuffer" },
    dependencies = {
      "kristijanhusak/vim-dadbod-ui",
      "kristijanhusak/vim-dadbod-completion",
    },
    init = function()
      -- UI 配置（在插件加载前设置全局变量）
      vim.g.db_ui_save_location = vim.fn.stdpath("config") .. "/db_ui"
      vim.g.db_ui_show_help = 0
      vim.g.db_ui_win_width = 35
      vim.g.db_ui_force_echo_notifications = 1
    end,
    keys = {
      { "<leader>dtu", "<cmd>DBUIToggle<cr>", desc = "Toggle DB UI" },
      { "<leader>dtf", "<cmd>DBUIFindBuffer<cr>", desc = "Find DB Buffer" },
    },
  },
}
