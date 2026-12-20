return {
  'seblyng/roslyn.nvim',
  ft = { 'cs', 'razor' },
  dependencies = { 'neovim/nvim-lspconfig' },
  cond = function()
    local env = require 'custom.config.env'
    local options = (env.servers or {}).roslyn
    if options == false then
      return false
    end
    if options and options.cmd then
      return type(options.cmd) == 'function' or vim.fn.executable(options.cmd[1]) == 1
    end
    if vim.fn.executable 'roslyn-language-server' == 1 then
      return true
    end
    local binary = env.windows and 'roslyn-language-server.cmd' or 'roslyn-language-server'
    return env.mason and vim.fn.executable(vim.fs.joinpath(vim.fn.stdpath 'data', 'mason', 'bin', binary)) == 1
  end,
  ---@module 'roslyn.config'
  ---@type RoslynNvimConfig
  opts = {
    -- your configuration comes here; leave empty for default settings
  },
  config = function(_, opts)
    require('roslyn').setup(opts)
    local env = require 'custom.config.env'
    local options = (env.servers or {}).roslyn
    if options == false then
      vim.lsp.enable('roslyn', false)
      return
    end
    if not env.mason then
      local cmd = vim.deepcopy(vim.lsp.config.roslyn.cmd)
      cmd[1] = 'roslyn-language-server'
      vim.lsp.config('roslyn', { cmd = cmd })
    end
    require('custom.config.lsp').setup { roslyn = options or {} }
  end,
}
