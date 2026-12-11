return {
  "nvim-treesitter/nvim-treesitter",
  branch = "main",
  -- main 分支不支持懒加载，启动时初始化轻量注册表即可
  lazy = false,
  build = ":TSUpdate",
  config = function()
    require("nvim-treesitter").setup({
      install_dir = vim.fn.stdpath("data") .. "/site",
    })

    -- 为打开的缓冲区自动启用 Neovim 原生 Tree-sitter 高亮与缩进（大文件自动跳过以防卡顿）
    vim.api.nvim_create_autocmd("FileType", {
      group = vim.api.nvim_create_augroup("TreesitterAutoStart", { clear = true }),
      callback = function(args)
        local buf = args.buf
        local ft = vim.bo[buf].filetype
        if ft == "" then
          return
        end

        local ok_stat, stat = pcall(vim.uv.fs_stat, vim.api.nvim_buf_get_name(buf))
        if ok_stat and stat and stat.size > 512 * 1024 then
          return
        end

        local lang = vim.treesitter.language.get_lang(ft) or ft
        if pcall(vim.treesitter.start, buf, lang) then
          vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
        end
      end,
    })
  end,
}
