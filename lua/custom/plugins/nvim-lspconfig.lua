return { -- LSP Configuration & Plugins
  'neovim/nvim-lspconfig',
  dependencies = {
    {
      'mason-org/mason.nvim',
      cond = function()
        return require('custom.config.env').mason
      end,
    },
    {
      'mason-org/mason-lspconfig.nvim',
      cond = function()
        return require('custom.config.env').mason
      end,
    },
    {
      'WhoIsSethDaniel/mason-tool-installer.nvim',
      cond = function()
        return require('custom.config.env').mason
      end,
    },

    { 'j-hui/fidget.nvim', opts = {} },

    { 'folke/lazydev.nvim', opts = {} },
    { 'folke/neoconf.nvim', opts = {} },
  },
  config = function()
    vim.api.nvim_create_autocmd('LspAttach', {
      group = vim.api.nvim_create_augroup('kickstart-lsp-attach', { clear = true }),
      callback = function(event)
        local map = function(keys, func, desc)
          vim.keymap.set('n', keys, func, { buffer = event.buf, desc = 'LSP: ' .. desc })
        end

        map('gd', require('telescope.builtin').lsp_definitions, '[G]oto [D]efinition')

        map('gr', require('telescope.builtin').lsp_references, '[G]oto [R]eferences')

        map('gI', require('telescope.builtin').lsp_implementations, '[G]oto [I]mplementation')

        map('<leader>D', require('telescope.builtin').lsp_type_definitions, 'Type [D]efinition')

        map('<leader>ds', require('telescope.builtin').lsp_document_symbols, '[D]ocument [S]ymbols')

        map('<leader>sS', require('telescope.builtin').lsp_dynamic_workspace_symbols, 'Search workspace [S]ymbols')

        map('<leader>rn', vim.lsp.buf.rename, '[R]e[n]ame')

        map('<leader>ca', vim.lsp.buf.code_action, '[C]ode [A]ction')

        map('K', vim.lsp.buf.hover, 'Hover Documentation')

        map('gD', vim.lsp.buf.declaration, '[G]oto [D]eclaration')

        local client = vim.lsp.get_client_by_id(event.data.client_id)
        if client and client:supports_method 'textDocument/documentHighlight' then
          local highlight_group = vim.api.nvim_create_augroup('custom-lsp-highlight-' .. event.buf, { clear = true })
          vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
            group = highlight_group,
            buffer = event.buf,
            callback = vim.lsp.buf.document_highlight,
          })

          vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
            group = highlight_group,
            buffer = event.buf,
            callback = vim.lsp.buf.clear_references,
          })
          vim.api.nvim_create_autocmd('LspDetach', {
            group = highlight_group,
            buffer = event.buf,
            callback = function(detach)
              local remaining = vim.tbl_filter(function(attached)
                return attached.id ~= detach.data.client_id and attached:supports_method 'textDocument/documentHighlight'
              end, vim.lsp.get_clients { bufnr = detach.buf })
              if #remaining == 0 then
                vim.api.nvim_buf_call(detach.buf, vim.lsp.buf.clear_references)
                vim.api.nvim_clear_autocmds { group = highlight_group }
              end
            end,
          })
        end
      end,
    })

    local capabilities = vim.lsp.protocol.make_client_capabilities()
    capabilities = vim.tbl_deep_extend('force', capabilities, require('cmp_nvim_lsp').default_capabilities())
    vim.lsp.config('*', { capabilities = capabilities })

    local servers = require 'misc.lsp-servers'

    if require('custom.config.env').mason then
      require('mason').setup {
        registries = {
          'github:mason-org/mason-registry',
          'github:Crashdummyy/mason-registry',
        },
      }
      if servers.powershell_es then
        -- Native enabling does not apply the bridge's Mason-specific bundle path.
        servers.powershell_es = vim.tbl_deep_extend('force', require 'mason-lspconfig.lsp.powershell_es', servers.powershell_es)
      end
      local ensure_installed = vim.tbl_keys(servers)
      vim.list_extend(ensure_installed, require 'misc.tools')
      require('mason-tool-installer').setup { ensure_installed = ensure_installed, run_on_start = false }
    end

    -- mason-lspconfig supplies installer name mappings; native configuration owns enabling.
    -- Calling its setup would also refresh the registry during ordinary startup.
    require('custom.config.lsp').setup(servers)
  end,
}
