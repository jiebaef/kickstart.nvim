local lazypath = vim.fn.stdpath 'data' .. '/lazy/lazy.nvim'
if vim.fn.has 'nvim-0.12' == 0 then
  vim.notify('This configuration requires Neovim 0.12 or newer; continuing with core settings only', vim.log.levels.WARN)
  return
end
if not vim.uv.fs_stat(lazypath) then
  vim.notify('lazy.nvim is not installed; continuing with core settings. See README.md for provisioning.', vim.log.levels.WARN)
  return
end
vim.opt.rtp:prepend(lazypath)

local env = require 'custom.config.env'
require('lazy').setup({
  { import = env.nas and 'custom.profiles.nas' or 'custom.plugins' },
}, {
  lockfile = vim.fn.stdpath 'config' .. (env.nas and '/lazy-lock-nas.json' or '/lazy-lock.json'),
  install = { missing = false },
  checker = { enabled = false },
  local_spec = false,
  rocks = { enabled = false },
  ui = {
    icons = vim.g.have_nerd_font and {} or require('misc.style').icons,
  },
})
