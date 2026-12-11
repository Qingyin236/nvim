return {
  "SilverofLight/kd_translate.nvim",
  cmd = { "TranslateNormal", "TranslateVisual" },
  keys = {
    { "<leader>t", "<cmd>TranslateNormal<CR>", mode = "n", desc = "Translate Word" },
    { "<leader>t", ":TranslateVisual<CR>", mode = "v", desc = "Translate Selection" },
  },
  config = function()
    require("kd").setup({
      window = {},
    })
  end,
}
