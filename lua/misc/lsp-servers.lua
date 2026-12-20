local helpers = require 'misc.helpers'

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

local extensions = {}

if helpers.isLinux() then
  if helpers.hosts.isNas() then
    servers = {
      docker_compose_language_service = {},
      dockerls = {},
      lua_ls = servers.lua_ls,
    }
  elseif helpers.hosts.isNixos() then
    extensions = {
      nil_ls = {},
    }
  end
else
  if helpers.hosts.isWindowsMain() then
    extensions = {
      powershell_es = {},
    }
  end
end

servers = vim.tbl_deep_extend('force', servers, extensions)

return servers
