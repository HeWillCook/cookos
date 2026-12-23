local function map(key, action, desc)
  vim.keymap.set('n', key, action, { desc = desc, silent = true })
end
require('which-key').add({
  { '<leader>s', group = 'Search' },
  { '<leader>g', group = 'Git review' },
  { '<leader>c', group = 'Code' },
  { '<leader>d', group = 'Debug' },
})
map('<Esc>', '<cmd>nohlsearch<CR>', 'Clear search')
map('<S-h>', '<cmd>bprevious<CR>', 'Previous buffer')
map('<S-l>', '<cmd>bnext<CR>', 'Next buffer')
vim.keymap.set({ 'n', 'i', 'x' }, '<C-s>', '<Cmd>update<CR><Esc>', { desc = 'Save file', silent = true })
vim.keymap.set('x', '<', '<gv', { desc = 'Indent left, keep selection' })
vim.keymap.set('x', '>', '>gv', { desc = 'Indent right, keep selection' })
local telescope = require('telescope')
telescope.setup({ defaults = { layout_config = { width = 0.94, height = 0.85 } } })
pcall(telescope.load_extension, 'fzf')
local find = require('telescope.builtin')
map('<leader>sf', find.find_files, 'Files')
map('<leader>sg', find.live_grep, 'Grep project')
map('<leader>ff', find.find_files, 'Files')
map('<leader>fg', find.live_grep, 'Grep project')
map('<leader>sw', find.grep_string, 'Word under cursor')
map('<leader>sd', find.diagnostics, 'Diagnostics')
map('<leader><leader>', find.buffers, 'Open buffers')
map('<leader>gs', find.git_status, 'Changed files')
local git = require('gitsigns')
map(']h', function()
  git.nav_hunk('next')
end, 'Next change')
map('[h', function()
  git.nav_hunk('prev')
end, 'Previous change')
map('<leader>gp', git.preview_hunk, 'Preview change')
map('<leader>gd', function()
  git.diffthis('HEAD')
end, 'Diff against HEAD')
map('<leader>cf', function()
  require('conform').format({ lsp_format = 'fallback', timeout_ms = 3000 })
end, 'Format file')
map('gd', vim.lsp.buf.definition, 'Definition')
map('<leader>cr', vim.lsp.buf.rename, 'Rename symbol')
map('<leader>ca', vim.lsp.buf.code_action, 'Code action')
map('<leader>cd', vim.diagnostic.open_float, 'Describe diagnostic')
local pins = require('harpoon')
pins:setup()
map('<leader>a', function()
  pins:list():add()
end, 'Pin file')
map('<leader>e', function()
  pins.ui:toggle_quick_menu(pins:list())
end, 'Edit pins')
for n = 1, 4 do
  map('<leader>' .. n, function()
    pins:list():select(n)
  end, 'Pinned file ' .. n)
end
local dap, ui = require('dap'), require('dapui')
ui.setup({})
require('dap-go').setup()
dap.adapters.codelldb = { type = 'executable', command = 'codelldb' }
dap.configurations.c = {
  {
    name = 'Launch executable',
    type = 'codelldb',
    request = 'launch',
    cwd = '${workspaceFolder}',
    program = function()
      return vim.fn.input('Executable: ', vim.fn.getcwd() .. '/', 'file')
    end,
  },
}
dap.configurations.cpp = dap.configurations.c
dap.listeners.after.event_initialized.cook = function()
  ui.open()
end
dap.listeners.before.event_terminated.cook = function()
  ui.close()
end
dap.listeners.before.event_exited.cook = function()
  ui.close()
end
map('<leader>b', dap.toggle_breakpoint, 'Toggle breakpoint')
map('<leader>dc', dap.continue, 'Start or continue')
map('<leader>di', dap.step_into, 'Step into')
map('<leader>do', dap.step_over, 'Step over')
map('<leader>dO', dap.step_out, 'Step out')
map('<leader>du', ui.toggle, 'Debug panels')
map('<leader>dq', dap.terminate, 'Stop debugging')
