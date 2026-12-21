vim.g.mapleader, vim.g.maplocalleader = ' ', ' '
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
vim.api.nvim_create_autocmd('FileType', {
  callback = function(ev)
    pcall(vim.treesitter.start, ev.buf)
  end,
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
          String = { fg = '#9bb4ce' },
          Type = { fg = '#68c7e8' },
          LineNr = { fg = '#616b7a' },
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
  { 'saghen/blink.cmp', version = '1.*', opts = { keymap = { preset = 'enter' } } },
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
vim.lsp.enable({ 'clangd', 'gopls', 'pyright', 'rust_analyzer', 'html', 'ts_ls', 'lua_ls' })
local roslyn = vim.fn.expand('~/.dotnet/tools/roslyn-language-server')
if vim.fn.executable(roslyn) == 1 then
  vim.lsp.config('roslyn_ls', { cmd = { roslyn, '--stdio' } })
  vim.lsp.enable('roslyn_ls')
end
require('coursework')
require('cookkeys')
