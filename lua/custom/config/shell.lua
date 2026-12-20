local env = require 'custom.config.env'
if not env.windows then
  return
end

local shell = vim.fn.executable 'pwsh' == 1 and 'pwsh' or (vim.fn.executable 'powershell' == 1 and 'powershell' or nil)
if not shell then
  return -- Retain Neovim's default shell when PowerShell is unavailable.
end

vim.o.shell = shell
vim.o.shellcmdflag = '-NoLogo -NoProfile -ExecutionPolicy RemoteSigned -Command '
  .. '[Console]::InputEncoding=[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new();'
  .. "$PSDefaultParameterValues['Out-File:Encoding']='utf8';"
  .. (shell == 'pwsh' and "$PSStyle.OutputRendering='PlainText';" or '')
vim.o.shellredir = '> %s 2>&1'
vim.o.shellpipe = '> %s 2>&1'
vim.o.shellquote = ''
vim.o.shellxquote = ''
vim.o.shelltemp = false
