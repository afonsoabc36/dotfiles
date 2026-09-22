return {
  'folke/noice.nvim',
  cond = not vim.g.started_by_firenvim,
  event = 'VeryLazy',
  opts = {
    -- add any options here
  },
  dependencies = {
    -- if you lazy-load any plugin below, make sure to add proper `module="..."` entries
    'MunifTanjim/nui.nvim',
    -- OPTIONAL:
    --   `nvim-notify` is only needed, if you want to use the notification view.
    --   If not available, we use `mini` as the fallback
    'rcarriga/nvim-notify',
  },
  config = function()
    -- Set up noice.nvim and other settings here if needed
    require('noice').setup({
      -- Noice-specific configuration (if any)
      --lsp = {
      -- progress = { enabled = false },
      -- },
      routes = {
        {
          view = 'cmdline',
          filter = { event = 'msg_showmode' },
        },
        -- Disable noice for input prompts (DAP debugging)
        {
          filter = { event = 'msg_show', kind = 'confirm_sub' },
          opts = { skip = true },
        },
        -- Disable noice for input() and inputlist()
        {
          filter = { event = 'cmdline', kind = '' },
          opts = { skip = true },
        },
      },
      status = {
        enabled = true,
      },
      statusline = {
        enabled = false,
      },
    })

    -- Now configure nvim-notify
    require('notify').setup({
      timeout = 500, -- 2000 milliseconds = 2 seconds (adjust this value as needed)
      max_width = 40,
      max_height = 20,
      render = 'wrapped-compact',
    })
  end,
}
