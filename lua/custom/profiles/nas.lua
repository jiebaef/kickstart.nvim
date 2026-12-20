-- Keep the NAS independent of desktop plugin dependencies and their setup hooks.
return {
  {
    'neovim/nvim-lspconfig',
    ft = { 'bash', 'sh', 'yaml', 'yaml.docker-compose', 'json', 'jsonc', 'xml', 'xsd', 'xsl', 'xslt' },
    config = function()
      require('custom.config.lsp').setup(require 'misc.lsp-servers')
    end,
  },
}
