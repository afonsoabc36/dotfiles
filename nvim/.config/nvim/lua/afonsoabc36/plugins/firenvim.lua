-- Register this BEFORE lazy evaluates plugin configs so UIEnter is never missed
if vim.g.started_by_firenvim then
  vim.api.nvim_create_autocmd({ 'UIEnter', 'BufEnter' }, {
    callback = function()
      -- Firenvim attaches and reports size asynchronously; deferring by 10ms
      -- ensures our size runs AFTER the browser handshake and opens at 5 lines
      vim.defer_fn(function()
        vim.cmd('set lines=5 columns=80')
      end, 10)
    end,
  })
end

return {
  {
    'glacambre/firenvim',
    lazy = not vim.g.started_by_firenvim,
    build = function()
      vim.fn['firenvim#install'](0)
    end,
    config = function()
      if not vim.g.started_by_firenvim then
        return
      end

      ---------------------------------------------------------------------------
      -- 1. Leader+Z: 3-Stage Cycle (5 lines -> 25 lines -> Full Screen -> repeat)
      ---------------------------------------------------------------------------
      -- Stage 1: Compact (5 lines)
      -- Stage 2: Expanded (25 lines)
      -- Stage 3: Full Screen (max out at 100 lines / 300 cols, clamped by browser)
      local zoom_stage = 1

      vim.keymap.set('n', '<leader>z', function()
        if zoom_stage == 1 then
          vim.cmd('set lines=25 columns=100')
          zoom_stage = 2
        elseif zoom_stage == 2 then
          vim.cmd('set lines=100 columns=300')
          zoom_stage = 3
        else
          vim.cmd('set lines=5 columns=80')
          zoom_stage = 1
        end
      end, { desc = 'Cycle Firenvim size (5 -> 25 -> Full)' })

      ---------------------------------------------------------------------------
      -- 2. Pure text-box aesthetics & silence bells/errors
      ---------------------------------------------------------------------------
      vim.opt.clipboard:append('unnamedplus')
      vim.o.laststatus = 0
      vim.o.showtabline = 0
      vim.o.ruler = false
      vim.o.wrap = true
      vim.o.linebreak = true
      vim.o.signcolumn = 'no'
      vim.opt.belloff = 'all'

      vim.notify = function() end
      if vim.diagnostic and vim.diagnostic.enable then
        vim.diagnostic.enable(false)
      end
      vim.diagnostic.config({
        virtual_text = false,
        signs = false,
        underline = false,
        float = false,
      })

      ---------------------------------------------------------------------------
      -- 3. Clipboard keymaps (macOS Command+V / Command+C)
      ---------------------------------------------------------------------------
      vim.keymap.set({ 'n', 'x' }, '<D-v>', '"+p', { desc = 'Paste from clipboard' })
      vim.keymap.set('i', '<D-v>', '<C-r><C-o>+', { desc = 'Paste without auto-indent' })
      vim.keymap.set('c', '<D-v>', '<C-r>+', { desc = 'Paste into command-line' })
      vim.keymap.set('x', '<D-c>', '"+y', { desc = 'Copy selection to clipboard' })
    end,
  },
}
