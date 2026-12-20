local env = require 'custom.config.env'

-- shared servers
local servers = {
  cssls = {},
  cssmodules_ls = {},
  docker_compose_language_service = {},
  dockerls = {},
  emmet_language_server = {
    filetypes = {
      'css',
      'html',
      'javascriptreact',
      'less',
      'sass',
      'scss',
      'svelte',
      'typescriptreact',
    },
  },
  html = { filetypes = { 'html', 'twig', 'hbs' } },
  lua_ls = {
    settings = {
      Lua = {
        completion = {
          callSnippet = 'Replace',
        },
      },
    },
  },
  rust_analyzer = {},
  svelte = {
    settings = {
      typescript = {
        inlayHints = {
          parameterNames = { enabled = 'all' },
          parameterTypes = { enabled = false },
          variableTypes = { enabled = true },
          propertyDeclarationTypes = { enabled = true },
          functionLikeReturnTypes = { enabled = false },
          enumMemberValues = { enabled = true },
        },
      },
    },
  },
  ts_ls = {
    before_init = function(_, config)
      local candidates = {
        vim.env.NVIM_VUE_TYPESCRIPT_PLUGIN or '',
        vim.fs.joinpath(config.root_dir or vim.fn.getcwd(), 'node_modules', '@vue', 'typescript-plugin'),
        vim.fs.joinpath(
          vim.fn.stdpath 'data',
          'mason',
          'packages',
          'vue-language-server',
          'node_modules',
          '@vue',
          'language-server',
          'node_modules',
          '@vue',
          'typescript-plugin'
        ),
      }
      for _, path in ipairs(candidates) do
        if vim.fn.isdirectory(path) == 1 then
          config.init_options = config.init_options or {}
          config.init_options.plugins = {
            { name = '@vue/typescript-plugin', location = path, languages = { 'javascript', 'typescript', 'vue' } },
          }
          break
        end
      end
    end,
    filetypes = {
      'javascript',
      'javascriptreact',
      'typescript',
      'typescriptreact',
      'vue',
    },
  },
}

if env.nas then
  servers = {
    bashls = {
      settings = { bashIde = { backgroundAnalysisMaxFiles = 0, shellcheckExternalSources = false } },
    },
    docker_compose_language_service = {},
    jsonls = {
      settings = { json = { schemaDownload = { enable = false } } },
    },
    yamlls = {
      filetypes = { 'yaml' }, -- Compose has its own server.
      settings = { yaml = { schemaStore = { enable = false }, kubernetesCRDStore = { enable = false } } },
    },
    lemminx = {
      filetypes = { 'xml', 'xsd', 'xsl', 'xslt' },
      settings = { xml = { downloadExternalResources = { enabled = false } } },
    },
  }
elseif env.nixos then
  servers.nil_ls = {}
end
if env.windows and not env.nas then
  servers.powershell_es = { shell = vim.fn.executable 'pwsh' == 1 and 'pwsh' or 'powershell' }
end

for name, options in pairs(env.servers or {}) do
  if name == 'roslyn' then
    -- Its plugin applies the override once the C#/Razor integration is loaded.
  elseif options == false then
    servers[name] = nil
  else
    servers[name] = vim.tbl_deep_extend('force', servers[name] or {}, options)
  end
end

return servers
