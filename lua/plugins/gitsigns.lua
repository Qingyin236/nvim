return {
  "lewis6991/gitsigns.nvim",
  event = { "BufReadPre", "BufNewFile" },
  opts = {
    signs = {
      add = { text = "▎" },
      change = { text = "▎" },
      delete = { text = "" },
      topdelete = { text = "" },
      changedelete = { text = "▎" },
      untracked = { text = "▎" },
    },
    signs_staged = {
      add = { text = "▎" },
      change = { text = "▎" },
      delete = { text = "" },
      topdelete = { text = "" },
      changedelete = { text = "▎" },
    },
    current_line_blame = false,
    current_line_blame_opts = {
      delay = 400,
      virt_text_pos = "eol",
    },
    preview_config = {
      border = "rounded",
    },
    on_attach = function(bufnr)
      local gs = require("gitsigns")
      local function map(mode, lhs, rhs, desc)
        vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, silent = true, desc = desc })
      end

      -- Hunk 导航
      map("n", "]h", function()
        if vim.wo.diff then
          vim.cmd.normal({ "]c", bang = true })
        else
          gs.nav_hunk("next")
        end
      end, "Git: Next Hunk")

      map("n", "[h", function()
        if vim.wo.diff then
          vim.cmd.normal({ "[c", bang = true })
        else
          gs.nav_hunk("prev")
        end
      end, "Git: Prev Hunk")

      -- Hunk 操作（全部归入 <leader>g 分组，无前缀重叠）
      map("n", "<leader>gp", gs.preview_hunk, "Git: Preview Hunk")
      map("n", "<leader>gs", gs.stage_hunk, "Git: Stage Hunk")
      map("v", "<leader>gs", function()
        gs.stage_hunk({ vim.fn.line("."), vim.fn.line("v") })
      end, "Git: Stage Selected Hunk")
      map("n", "<leader>gr", gs.reset_hunk, "Git: Reset Hunk")
      map("v", "<leader>gr", function()
        gs.reset_hunk({ vim.fn.line("."), vim.fn.line("v") })
      end, "Git: Reset Selected Hunk")
      map("n", "<leader>gS", gs.stage_buffer, "Git: Stage Buffer")
      map("n", "<leader>gR", gs.reset_buffer, "Git: Reset Buffer")
      map("n", "<leader>gu", gs.undo_stage_hunk, "Git: Undo Stage Hunk")
      map("n", "<leader>gb", function()
        gs.blame_line({ full = true })
      end, "Git: Blame Line")
      map("n", "<leader>gB", gs.toggle_current_line_blame, "Git: Toggle Inline Blame")
      map("n", "<leader>gd", gs.diffthis, "Git: Diff This")

      -- Text object：选区/操作当前改动块（例如 vih / dih）
      map({ "o", "x" }, "ih", ":<C-U>Gitsigns select_hunk<CR>", "Git: Select Hunk")
    end,
  },
}
