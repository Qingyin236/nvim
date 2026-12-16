return {
  "SilverofLight/kd_translate.nvim",
  cmd = { "TranslateNormal", "TranslateVisual" },
  keys = {
    { "<leader>tw", "<cmd>TranslateNormal<CR>", mode = "n", desc = "Translate Word" },
    { "<leader>tw", ":TranslateVisual<CR>", mode = "v", desc = "Translate Selection" },
  },
  config = function()
    require("kd").setup({
      window = {},
    })
  end,
}
