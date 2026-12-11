return {
  'xeluxee/competitest.nvim',
  cmd = 'CompetiTest',
  dependencies = 'MunifTanjim/nui.nvim',
  config = function()
    require('competitest').setup({
      template_file = {
        cpp = vim.fn.stdpath('config') .. '/templates/cp_template.cpp',
      }
    })
  end,
}
