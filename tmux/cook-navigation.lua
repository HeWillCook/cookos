-- Load via Neovim's after/plugin directory. Leave standalone Neovim alone.
if not vim.env.TMUX or not vim.env.TMUX_PANE then return end

local directions = {
  h = { 'L', 'left' }, j = { 'D', 'bottom' },
  k = { 'U', 'top' }, l = { 'R', 'right' },
}
for key, direction in pairs(directions) do
  vim.keymap.set('n', '<C-' .. key .. '>', function()
    local before = vim.api.nvim_get_current_win()
    vim.cmd('wincmd ' .. key)
    if before == vim.api.nvim_get_current_win() then
      vim.fn.system({
        'tmux', 'if-shell', '-t', vim.env.TMUX_PANE, '-F',
        '#{pane_at_' .. direction[2] .. '}', '',
        'select-pane -t ' .. vim.env.TMUX_PANE .. ' -' .. direction[1],
      })
    end
  end, { desc = 'Move between Neovim and tmux splits (' .. key .. ')' })
end
