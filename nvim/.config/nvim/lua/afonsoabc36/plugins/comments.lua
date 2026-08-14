return {
  "numToStr/Comment.nvim",
  event = { "BufReadPre", "BufNewFile" },
  dependencies = { "JoosepAlviste/nvim-ts-context-commentstring" },
  config = function()
    local comment = require("Comment")

    require("ts_context_commentstring").setup({
      enable_autocmd = false,
    })

    local ts_context_commentstring = require("ts_context_commentstring.integrations.comment_nvim")

    comment.setup({
      padding = true,
      sticky = true,
      ignore = "^$",
      mappings = {
        basic = true,
        extra = true,
      },
      toggler = {
        line = "gc",
        block = "gC",
      },
      opleader = {
        line = "gc",
        block = "gC",
      },
      extra = {
        above = "gca",
        below = "gcb",
        eol = "gce",
      },
      -- This continues to work perfectly without the CursorHold autocommand
      pre_hook = ts_context_commentstring.create_pre_hook(),
      post_hook = function() end,
    })
  end,
}
