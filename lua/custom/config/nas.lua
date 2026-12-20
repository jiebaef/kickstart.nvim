vim.filetype.add {
  filename = {
    ['.env'] = 'env',
    ['compose.yml'] = 'yaml.docker-compose',
    ['compose.yaml'] = 'yaml.docker-compose',
    ['docker-compose.yml'] = 'yaml.docker-compose',
    ['docker-compose.yaml'] = 'yaml.docker-compose',
  },
  pattern = {
    ['%.env%..*'] = 'env',
    ['compose%..*%.ya?ml'] = 'yaml.docker-compose',
    ['docker%-compose%..*%.ya?ml'] = 'yaml.docker-compose',
  },
}

local capabilities = vim.lsp.protocol.make_client_capabilities()
capabilities.textDocument.completion.completionItem.snippetSupport = true
vim.lsp.config('*', { capabilities = capabilities })
vim.opt.completeopt = { 'menu', 'menuone', 'noselect' }

vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('custom-nas-lsp-attach', { clear = true }),
  callback = function(event)
    local function map(key, action, desc)
      vim.keymap.set('n', key, action, { buffer = event.buf, desc = 'LSP: ' .. desc })
    end
    map('gd', vim.lsp.buf.definition, 'Definition')
    map('gr', vim.lsp.buf.references, 'References')
    map('gI', vim.lsp.buf.implementation, 'Implementation')
    map('gD', vim.lsp.buf.declaration, 'Declaration')
    map('K', vim.lsp.buf.hover, 'Hover documentation')
    map('<leader>D', vim.lsp.buf.type_definition, 'Type definition')
    map('<leader>ds', vim.lsp.buf.document_symbol, 'Document symbols')
    map('<leader>sS', vim.lsp.buf.workspace_symbol, 'Workspace symbols')
    map('<leader>rn', vim.lsp.buf.rename, 'Rename')
    map('<leader>ca', vim.lsp.buf.code_action, 'Code action')

    local client = vim.lsp.get_client_by_id(event.data.client_id)
    if client and client:supports_method 'textDocument/completion' then
      -- Manual <C-x><C-o> completion; accepting with <C-y> uses native snippet support.
      vim.lsp.completion.enable(true, client.id, event.buf, { autotrigger = false })
    end
  end,
})
