return {
  'seblyng/roslyn.nvim',
  ft = { 'cs', 'razor' },
  dependencies = { 'neovim/nvim-lspconfig' },
  ---@module 'roslyn.config'
  ---@type RoslynNvimConfig
  opts = {
    -- your configuration comes here; leave empty for default settings
  },
  config = function(_, opts)
    require('roslyn').setup(opts)
    require('custom.config.lsp').setup { roslyn = {} }
  end,
}
