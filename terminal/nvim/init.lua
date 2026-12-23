vim.g.mapleader, vim.g.maplocalleader = ' ', ' '
-- No plugin here needs a script host, and probing for Python slows startup.
for _, host in ipairs({ 'python3', 'ruby', 'perl', 'node' }) do
  vim.g['loaded_' .. host .. '_provider'] = 0
end
local o = vim.opt
o.number, o.relativenumber, o.termguicolors = true, true, true
o.tabstop, o.shiftwidth, o.expandtab = 4, 4, true
o.undofile, o.confirm, o.autoread = true, true, true
o.ignorecase, o.smartcase, o.inccommand = true, true, 'split'
o.splitright, o.splitbelow, o.scrolloff = true, true, 6
o.signcolumn, o.updatetime, o.timeoutlen = 'yes', 250, 450
o.clipboard, o.guicursor = 'unnamedplus', 'a:block'
o.laststatus = 3
o.statusline = '  %f %m%r %= %y   %l:%c  '
o.cursorline, o.cursorlineopt = true, 'number'
vim.api.nvim_create_autocmd('TextYankPost', {
  desc = 'Flash the text that was just yanked',
  callback = function()
    vim.hl.on_yank({ timeout = 200 })
  end,
})
vim.api.nvim_create_autocmd('BufReadPost', {
  desc = 'Reopen a file where you left it',
  callback = function(ev)
    local line = vim.api.nvim_buf_get_mark(ev.buf, '"')[1]
    if vim.bo[ev.buf].filetype ~= 'gitcommit' and line > 0 and line <= vim.api.nvim_buf_line_count(ev.buf) then
      vim.cmd('normal! g`"')
    end
  end,
})
vim.api.nvim_create_autocmd('FileType', {
  callback = function(ev)
    if pcall(vim.treesitter.start, ev.buf) then
      -- Indent scripts use syntax groups to skip brackets and ':' in strings
      -- and comments. Tree-sitter turns those off unless we turn them back on.
      vim.bo[ev.buf].syntax = 'ON'
    end
  end,
})
-- PEP 8 and Black use one level inside brackets, not two.
vim.g.python_indent = {
  open_paren = 'shiftwidth()',
  nested_paren = 'shiftwidth()',
  closed_paren_align_last_line = false,
}
-- Show error text: in full under the cursor line, briefly at the end of others.
vim.diagnostic.config({
  severity_sort = true,
  virtual_text = { current_line = false },
  virtual_lines = { current_line = true },
  float = { border = 'rounded', source = true },
})
-- Check disk when returning from T3. Never reload a modified buffer.
vim.api.nvim_create_autocmd({ 'FocusGained', 'BufEnter', 'TermLeave' }, {
  callback = function()
    if vim.fn.getcmdwintype() ~= '' then
      return
    end
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if
        vim.api.nvim_buf_is_loaded(b)
        and vim.bo[b].buftype == ''
        and not vim.bo[b].modified
        and vim.api.nvim_buf_get_name(b) ~= ''
      then
        vim.cmd('checktime ' .. b)
      end
    end
  end,
})

local lazy = vim.fn.stdpath('data') .. '/lazy/lazy.nvim'
if not vim.uv.fs_stat(lazy) then
  vim.notify('Install lazy.nvim before enabling the CookOS editor', vim.log.levels.WARN)
  return
end
o.rtp:prepend(lazy)
require('lazy').setup({
  {
    'catppuccin/nvim',
    name = 'catppuccin',
    priority = 1000,
    config = function()
      require('catppuccin').setup({
        flavour = 'mocha',
        transparent_background = true,
        custom_highlights = {
          Type = { fg = '#68c7e8' },
          LineNr = { fg = '#616b7a' },
          CursorLineNr = { fg = '#b8abff', bold = true },
        },
        color_overrides = {
          mocha = {
            rosewater = '#f1f3f5',
            base = '#101215',
            mantle = '#101215',
            crust = '#101215',
            surface0 = '#181b20',
            surface1 = '#232830',
            surface2 = '#2d343e',
            overlay0 = '#616b7a',
            overlay1 = '#778292',
            overlay2 = '#8d97a6',
            text = '#f1f3f5',
            subtext0 = '#8d97a6',
            subtext1 = '#d9e0e8',
            mauve = '#9b8aff',
            lavender = '#9bb4ce',
            blue = '#4f8dff',
            sapphire = '#68c7e8',
            sky = '#68c7e8',
            teal = '#68c7e8',
            green = '#5fc295',
            yellow = '#f0b84a',
            peach = '#b8abff',
            maroon = '#e84438',
            red = '#e84438',
            pink = '#9b8aff',
            flamingo = '#e84438',
          },
        },
      })
      vim.cmd.colorscheme('catppuccin-mocha')
    end,
  },
  { 'folke/which-key.nvim', opts = { delay = 250 } },
  {
    'nvim-neo-tree/neo-tree.nvim',
    version = '*',
    dependencies = { 'nvim-lua/plenary.nvim', 'nvim-tree/nvim-web-devicons', 'MunifTanjim/nui.nvim' },
    keys = { { '<leader>j', '<cmd>Neotree reveal<CR>', desc = 'Reveal file in explorer', silent = true } },
    opts = {
      filesystem = {
        hijack_netrw_behavior = 'disabled',
        window = { mappings = { ['<leader>j'] = 'close_window' } },
      },
    },
  },
  {
    'nvim-telescope/telescope.nvim',
    dependencies = {
      'nvim-lua/plenary.nvim',
      { 'nvim-telescope/telescope-fzf-native.nvim', build = 'make' },
    },
  },
  { 'ThePrimeagen/harpoon', branch = 'harpoon2', dependencies = 'nvim-lua/plenary.nvim' },
  { 'lewis6991/gitsigns.nvim', opts = {} },
  { 'windwp/nvim-autopairs', opts = {} },
  { 'mason-org/mason.nvim', opts = {} },
  'neovim/nvim-lspconfig',
  {
    'saghen/blink.cmp',
    version = '1.*',
    opts = {
      keymap = {
        preset = 'enter',
        -- Enter fills in the highlighted suggestion. If you already typed all
        -- of it (None, pass, a variable), Enter makes a new line.
        ['<CR>'] = {
          function(cmp)
            local item = cmp.get_selected_item()
            local col = vim.api.nvim_win_get_cursor(0)[2]
            local typed = vim.api.nvim_get_current_line():sub(1, col):match('[%w_]+$')
            local kinds = vim.lsp.protocol.CompletionItemKind
            local plain = { kinds.Text, kinds.Field, kinds.Variable, kinds.Property, kinds.Keyword, kinds.Constant }
            if item and item.label == typed and vim.tbl_contains(plain, item.kind) then
              return
            end
            return cmp.accept()
          end,
          'fallback',
        },
      },
      completion = { documentation = { auto_show = true, auto_show_delay_ms = 250 } },
      signature = { enabled = true },
    },
  },
  {
    'stevearc/conform.nvim',
    opts = {
      formatters_by_ft = {
        c = { 'clang-format' },
        cpp = { 'clang-format' },
        lua = { 'stylua' },
        python = { 'black' },
        javascript = { 'prettier' },
        typescript = { 'prettier' },
        html = { 'prettier' },
        css = { 'prettier' },
      },
      formatters = {
        ['clang-format'] = {
          prepend_args = {
            '--sort-includes=false',
            '--style={BasedOnStyle: InheritParentConfig, IndentWidth: 4, TabWidth: 4, UseTab: Never}',
          },
        },
      },
    },
  },
  {
    'mfussenegger/nvim-dap',
    dependencies = {
      'leoluz/nvim-dap-go',
      'rcarriga/nvim-dap-ui',
      'nvim-neotest/nvim-nio',
    },
  },
}, { change_detection = { notify = false }, install = { missing = false } })
vim.lsp.config('*', { capabilities = require('blink.cmp').get_lsp_capabilities() })
-- Resolve imports from the project's virtual environment when it has one.
vim.lsp.config('pyright', {
  before_init = function(_, config)
    local python = config.root_dir and config.root_dir .. '/.venv/bin/python'
    if python and vim.fn.executable(python) == 1 then
      config.settings.python = vim.tbl_extend('force', config.settings.python or {}, { pythonPath = python })
    end
  end,
})
vim.lsp.enable({ 'clangd', 'gopls', 'pyright', 'rust_analyzer', 'html', 'ts_ls', 'lua_ls' })
local roslyn = vim.fn.expand('~/.dotnet/tools/roslyn-language-server')
if vim.fn.executable(roslyn) == 1 then
  vim.lsp.config('roslyn_ls', { cmd = { roslyn, '--stdio' } })
  vim.lsp.enable('roslyn_ls')
end
require('coursework')
require('cookkeys')
