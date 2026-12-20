local function executable(name)
  if vim.fn.executable(name) == 1 then
    vim.health.ok('Found executable: ' .. name)
  else
    vim.health.warn('Optional executable not found: ' .. name)
  end
end

return {
  check = function()
    vim.health.start 'Neovim configuration'
    if vim.fn.has 'nvim-0.12' == 1 then
      vim.health.ok('Neovim ' .. tostring(vim.version()))
    else
      vim.health.error 'The full configuration requires Neovim 0.12 or newer'
      return
    end

    local env = require 'custom.config.env'
    vim.health.info('Profile: ' .. env.profile .. '; tool provider: ' .. env.tool_provider)
    vim.health.info('NixOS: ' .. tostring(env.nixos) .. '; clipboard enabled: ' .. tostring(env.clipboard))
    vim.health.info 'Only install optional tools for workflows you use; provisioning is explicit.'
    local tools = env.nas and { 'bash-language-server', 'docker-compose-langserver', 'vscode-json-language-server', 'yaml-language-server', 'lemminx' }
      or { 'git', 'rg', 'make', 'cc', 'unzip' }
    for _, name in ipairs(tools) do
      executable(name)
    end
    if not vim.uv.fs_stat(vim.fs.joinpath(vim.fn.stdpath 'data', 'lazy', 'lazy.nvim')) then
      vim.health.warn 'lazy.nvim is missing; see README.md for bootstrap instructions'
    end
    if env.nas then
      vim.health.info 'NAS: native completion with <C-x><C-o>, no automatic formatting. Use :checkhealth vim.lsp.'
    else
      vim.health.info 'Use :ConformInfo and :checkhealth vim.lsp to inspect formatting and enabled servers.'
    end
  end,
}
