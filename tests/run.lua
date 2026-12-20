-- Run without loading plugins: NVIM_LOG_FILE=/dev/null nvim --headless -u NONE -i NONE -n -l tests/run.lua
vim.opt.rtp:prepend(vim.fn.getcwd())

local passed, failed = 0, 0
local function test(name, callback)
  local ok, err = pcall(callback)
  if ok then
    passed = passed + 1
    print('PASS ' .. name)
  else
    failed = failed + 1
    print('FAIL ' .. name .. ': ' .. tostring(err))
  end
end

local function load_with(path, globals)
  return setfenv(assert(loadfile(path)), setmetatable(globals, { __index = _G }))()
end

local function helpers_for(os, hostname)
  return load_with('lua/misc/helpers.lua', {
    vim = {
      fn = {
        has = function(feature)
          return feature == os and 1 or 0
        end,
        hostname = function()
          return hostname or 'test-machine'
        end,
      },
    },
  })
end

local function servers_for(os, hostname, profile)
  return load_with('lua/misc/lsp-servers.lua', {
    require = function(name)
      if name == 'misc.helpers' then
        return helpers_for(os, hostname)
      elseif name == 'custom.config.env' then
        return { windows = os == 'win32', nixos = hostname == 'nixos', nas = profile == 'nas' }
      end
      return require(name)
    end,
  })
end

test('Linux detection does not identify macOS as Linux', function()
  assert(helpers_for('linux').isLinux())
  assert(not helpers_for('macunix').isLinux())
  assert(not helpers_for('win32').isLinux())
end)

test('Windows and WSL detection remain independent', function()
  assert(helpers_for('win32').isWindows())
  assert(not helpers_for('linux').isWindows())
  assert(helpers_for('wsl').isWSL())
end)

test('NixOS server additions retain shared servers', function()
  local servers = servers_for('linux', 'nixos')
  assert(servers.nil_ls and servers.lua_ls and servers.ts_ls)
end)

test('Windows server additions retain shared servers', function()
  local servers = servers_for('win32', 'DESKTOP-FINN')
  assert(servers.powershell_es and servers.lua_ls and servers.ts_ls)
end)

test('Shared language definitions do not depend on the machine hostname', function()
  local servers = servers_for('linux', 'dockerhost')
  assert(servers.dockerls and servers.docker_compose_language_service)
  assert(servers.ts_ls and servers.lua_ls)
end)

test('Server definitions exclude formatters and the duplicate C# server', function()
  local servers = servers_for 'linux'
  assert(not servers.black and not servers.stylua and not servers.shfmt and not servers.csharp_ls)
  assert(vim.tbl_contains(servers.ts_ls.filetypes, 'javascriptreact'))
  assert(vim.tbl_contains(servers.ts_ls.filetypes, 'typescriptreact'))
end)

test('Native LSP setup preserves options and blocks missing commands before root discovery', function()
  local roots = 0
  require('custom.config.lsp').setup {
    config_test_missing = {
      cmd = { 'config-test-command-that-does-not-exist' },
      filetypes = { 'config_test' },
      settings = { example = true },
      root_dir = function(_, callback)
        roots = roots + 1
        callback(vim.fn.getcwd())
      end,
    },
  }
  local config = vim.lsp.config.config_test_missing
  assert(config.settings.example)
  assert(vim.lsp.is_enabled 'config_test_missing')
  config.root_dir(0, function()
    error 'Missing executable must not start a client'
  end)
  assert(roots == 0)
  vim.lsp.enable('config_test_missing', false)
end)

test('Native LSP setup retains asynchronous root callbacks for available commands', function()
  local expected = vim.fn.getcwd()
  require('custom.config.lsp').setup {
    config_test_available = {
      cmd = { vim.v.progpath },
      filetypes = { 'config_test' },
      root_dir = function(_, callback)
        callback(expected)
      end,
    },
  }
  local actual
  vim.lsp.config.config_test_available.root_dir(0, function(root)
    actual = root
  end)
  assert(actual == expected)
  vim.lsp.enable('config_test_available', false)
end)

test('Function commands can use project-local Node executables without a global installation', function()
  local root = vim.fn.getcwd()
  local executable = vim.fs.joinpath(root, 'node_modules', '.bin', 'typescript-language-server')
  local module = load_with('lua/custom/config/lsp.lua', {
    vim = setmetatable({ fn = {
      executable = function(command)
        return command == executable and 1 or 0
      end,
    } }, { __index = vim }),
  })
  module.setup {
    ts_ls = {
      cmd = function() end,
      filetypes = { 'config_test' },
      root_dir = function(_, callback)
        callback(root)
      end,
    },
  }
  local actual
  vim.lsp.config.ts_ls.root_dir(0, function(path)
    actual = path
  end)
  assert(actual == root)
  vim.lsp.enable('ts_ls', false)
end)

test('PowerShell discovery respects the configured shell instead of requiring pwsh', function()
  require('custom.config.lsp').setup {
    powershell_es = {
      cmd = function() end,
      shell = vim.v.progpath,
      filetypes = { 'config_test' },
      root_dir = function(_, callback)
        callback(vim.fn.getcwd())
      end,
    },
  }
  local started = false
  vim.lsp.config.powershell_es.root_dir(0, function()
    started = true
  end)
  assert(started)
  vim.lsp.enable('powershell_es', false)
end)

test('Telescope filters directories on either platform without hiding similarly named files', function()
  local options
  local spec = load_with('lua/custom/plugins/telescope.lua', {
    vim = setmetatable({ keymap = { set = function() end } }, { __index = vim }),
    require = function(name)
      if name == 'telescope' then
        return {
          setup = function(opts)
            options = opts
          end,
          load_extension = function() end,
        }
      elseif name == 'telescope.themes' then
        return { get_dropdown = function() end }
      elseif name == 'telescope.builtin' then
        return {}
      end
      return require(name)
    end,
  })
  spec.config()
  local function ignored(path)
    for _, pattern in ipairs(options.defaults.file_ignore_patterns) do
      if path:find(pattern) then
        return true
      end
    end
    return false
  end
  for _, path in ipairs { '.git/config', 'src/.git/config', 'node_modules/a.js', 'src\\node_modules\\a.js', 'target/debug/app', 'C:\\work\\target\\debug\\app' } do
    assert(ignored(path), path .. ' should be ignored')
  end
  for _, path in ipairs { 'legit/file.lua', '.gitignore', '.github/workflow.yml', '.env', '.env.local', 'src/node_modules_notes.md', 'target/debugging.md' } do
    assert(not ignored(path), path .. ' should remain visible')
  end
end)

test('SQL completion loads on demand and retains the declared common sources', function()
  local filetypes, options
  local specs = load_with('lua/custom/plugins/dadbod.lua', {
    require = function(name)
      if name == 'custom.config.env' then
        return { desktop = true }
      elseif name == 'cmp' then
        return { setup = {
          filetype = function(ft, opts)
            filetypes, options = ft, opts
          end,
        } }
      end
      return require(name)
    end,
  })
  local completion = specs[2]
  assert(completion.ft and completion.dependencies)
  assert(specs[1].cmd and specs[3].cmd)
  completion.config()
  assert(vim.deep_equal(filetypes, { 'sql', 'mysql', 'plsql' }))
  local sources = vim.tbl_map(function(source)
    return source.name
  end, options.sources)
  assert(vim.deep_equal(sources, { 'vim-dadbod-completion', 'nvim_lsp', 'luasnip', 'path' }))
end)

test('Linux snippet mappings fall back when no snippet jump is available', function()
  local mapping = setmetatable({ preset = {
    insert = function(maps)
      return maps
    end,
  } }, {
    __call = function(_, callback)
      return callback
    end,
    __index = function()
      return function() end
    end,
  })
  local maps = require('misc.nvim-cmp-mappings').linux({
    expand_or_locally_jumpable = function()
      return false
    end,
    locally_jumpable = function()
      return false
    end,
  }, { mapping = mapping })
  local fallbacks = 0
  local function fallback()
    fallbacks = fallbacks + 1
  end
  maps['<C-h>'](fallback)
  maps['<C-l>'](fallback)
  assert(fallbacks == 2)
end)

local function environment(options)
  options = options or {}
  return load_with('lua/custom/config/env.lua', {
    vim = setmetatable({
      env = options.env or {},
      g = {},
      uv = {
        fs_stat = function(path)
          if (path == '/etc/NIXOS' and options.nixos) or (path:match 'local.lua$' and options.overrides) then
            return { type = 'file' }
          end
        end,
      },
      api = {
        nvim_list_uis = function()
          return options.headless and {} or { {} }
        end,
      },
      fn = {
        has = function(feature)
          return feature == options.os and 1 or 0
        end,
        stdpath = function()
          return '/config'
        end,
        hostname = function()
          return options.hostname or 'test-machine'
        end,
        executable = function(name)
          return (options.executables or {})[name] and 1 or 0
        end,
      },
    }, { __index = vim }),
    dofile = function()
      return options.overrides
    end,
  })
end

test('Desktop, headless, SSH, and NixOS defaults select the appropriate tool provider', function()
  local desktop = environment()
  assert(desktop.desktop and desktop.mason and desktop.nerd_font)
  for _, options in ipairs { { headless = true }, { env = { SSH_CONNECTION = 'test' } } } do
    local server = environment(options)
    assert(not server.desktop and not server.mason and not server.nerd_font and not server.clipboard)
  end
  local nixos = environment { nixos = true }
  assert(nixos.nixos and nixos.desktop and not nixos.mason)
end)

test('Explicit profiles and local overrides take precedence over automatic defaults', function()
  local explicit = environment { headless = true, env = { NVIM_PROFILE = 'desktop', NVIM_TOOL_PROVIDER = 'system' } }
  assert(explicit.desktop and not explicit.mason)
  local local_options = environment { overrides = { profile = 'server', tool_provider = 'mason', nerd_font = true } }
  assert(not local_options.desktop and local_options.mason and local_options.nerd_font)
end)

test('The NAS hostname selects the minimal profile even outside SSH', function()
  local nas = environment { hostname = 'dockerhost' }
  assert(nas.profile == 'nas' and nas.nas)
  assert(not nas.desktop and not nas.mason and not nas.nerd_font and not nas.clipboard)
  local explicit = environment { env = { NVIM_PROFILE = 'nas', NVIM_TOOL_PROVIDER = 'mason' } }
  assert(explicit.nas and explicit.tool_provider == 'system')
  assert(environment({ hostname = 'dockerhost', env = { NVIM_PROFILE = 'server' } }).profile == 'server')
  assert(environment({ hostname = 'dockerhost', overrides = { profile = 'desktop' } }).desktop)
end)

test('NAS servers cover only shell and configuration files without duplicate Compose clients', function()
  local servers = servers_for('linux', 'dockerhost', 'nas')
  local names = vim.tbl_keys(servers)
  table.sort(names)
  assert(vim.deep_equal(names, { 'bashls', 'docker_compose_language_service', 'jsonls', 'lemminx', 'yamlls' }))
  assert(servers.bashls.settings.bashIde.backgroundAnalysisMaxFiles == 0)
  assert(vim.deep_equal(servers.yamlls.filetypes, { 'yaml' }))
  assert(not servers.jsonls.settings.json.schemaDownload.enable)
  assert(not servers.yamlls.settings.yaml.schemaStore.enable)
  assert(not servers.lemminx.settings.xml.downloadExternalResources.enabled)
end)

test('JSON and YAML function commands do not start when their executable is missing', function()
  local module = load_with('lua/custom/config/lsp.lua', {
    vim = setmetatable({ fn = {
      executable = function()
        return 0
      end,
    } }, { __index = vim }),
  })
  for _, name in ipairs { 'jsonls', 'yamlls' } do
    module.setup {
      [name] = {
        cmd = function() end,
        filetypes = { 'config_test' },
        root_dir = function(_, callback)
          callback(vim.fn.getcwd())
        end,
      },
    }
    local started = false
    vim.lsp.config[name].root_dir(0, function()
      started = true
    end)
    assert(not started)
    vim.lsp.enable(name, false)
  end
end)

test('The NAS plugin specification has one optional configuration plugin and no desktop dependencies', function()
  local specs = dofile 'lua/custom/profiles/nas.lua'
  assert(#specs == 1 and specs[1][1] == 'neovim/nvim-lspconfig')
  assert(specs[1].dependencies == nil)
  assert(vim.tbl_contains(specs[1].ft, 'sh'))
  assert(vim.tbl_contains(specs[1].ft, 'yaml.docker-compose'))
  assert(not vim.tbl_contains(specs[1].ft, 'env'))
end)

test('NAS and desktop plugin imports use separate lockfiles', function()
  for _, nas in ipairs { false, true } do
    local spec, options
    load_with('lua/custom/config/lazy.lua', {
      vim = {
        fn = {
          stdpath = function()
            return '/config'
          end,
          has = function()
            return 1
          end,
        },
        uv = {
          fs_stat = function()
            return {}
          end,
        },
        opt = { rtp = { prepend = function() end } },
        g = { have_nerd_font = true },
      },
      require = function(name)
        if name == 'custom.config.env' then
          return { nas = nas }
        elseif name == 'lazy' then
          return {
            setup = function(selected, opts)
              spec, options = selected, opts
            end,
          }
        end
        error('Unexpected module: ' .. name)
      end,
    })
    assert(spec[1].import == (nas and 'custom.profiles.nas' or 'custom.plugins'))
    assert(options.lockfile == '/config/' .. (nas and 'lazy-lock-nas.json' or 'lazy-lock.json'))
    assert(options.install.missing == false and options.checker.enabled == false)
  end
end)

test('The NAS lockfile reuses the existing locked revisions', function()
  local function read_lock(path)
    return vim.json.decode(table.concat(vim.fn.readfile(path), '\n'))
  end
  local nas, shared = read_lock 'lazy-lock-nas.json', read_lock 'lazy-lock.json'
  assert(vim.tbl_count(nas) == 2)
  assert(vim.deep_equal(nas['lazy.nvim'], shared['lazy.nvim']))
  assert(vim.deep_equal(nas['nvim-lspconfig'], shared['nvim-lspconfig']))
end)

test('Clipboard integration requires a usable provider pair and a desktop profile', function()
  local options = { env = { WAYLAND_DISPLAY = 'wayland-test' }, executables = { ['wl-copy'] = true } }
  assert(not environment(options).clipboard)
  options.executables['wl-paste'] = true
  assert(environment(options).clipboard)
  options.headless = true
  assert(not environment(options).clipboard)
  assert(environment({ os = 'win32', executables = { ['win32yank.exe'] = true } }).clipboard)
end)

test('Windows shell setup preserves the default without PowerShell and configures redirection when available', function()
  for _, available in ipairs { false, true } do
    local shell_options = { shell = 'cmd.exe' }
    load_with('lua/custom/config/shell.lua', {
      vim = { o = shell_options, fn = {
        executable = function(name)
          return available and name == 'pwsh' and 1 or 0
        end,
      } },
      require = function()
        return { windows = true }
      end,
    })
    assert(shell_options.shell == (available and 'pwsh' or 'cmd.exe'))
    if available then
      assert(shell_options.shellredir == '> %s 2>&1')
      assert(shell_options.shellpipe == '> %s 2>&1')
      assert(shell_options.shelltemp == false)
    end
  end
end)

test('Unsupported Neovim versions retain defaults without importing configuration modules', function()
  local notified = false
  load_with('init.lua', {
    vim = {
      g = {},
      fn = {
        has = function()
          return 0
        end,
      },
      notify = function()
        notified = true
      end,
      log = vim.log,
    },
    require = function()
      error 'Unsupported versions must not load modules'
    end,
  })
  assert(notified)
end)

test('Roslyn stays disabled when system tools are missing even if a cached Mason binary exists', function()
  local functions = setmetatable({
    executable = function(name)
      return name:find('mason', 1, true) and 1 or 0
    end,
  }, { __index = vim.fn })
  local spec = load_with('lua/custom/plugins/roslyn.lua', {
    vim = setmetatable({ fn = functions }, { __index = vim }),
    require = function()
      return { mason = false }
    end,
  })
  assert(not spec.cond())
end)

test('Missing lazy.nvim leaves the core available without starting an installer', function()
  local notified = false
  load_with('lua/custom/config/lazy.lua', {
    vim = {
      fn = {
        stdpath = function()
          return '/missing-data'
        end,
        has = function()
          return 1
        end,
      },
      uv = { fs_stat = function() end },
      notify = function()
        notified = true
      end,
      log = vim.log,
    },
    require = function()
      error 'No module should be required when lazy.nvim is missing'
    end,
  })
  assert(notified)
end)

test('Reloading custom autocommands does not duplicate handlers', function()
  dofile 'lua/custom/config/autocommands.lua'
  dofile 'lua/custom/config/autocommands.lua'
  assert(#vim.api.nvim_get_autocmds { group = 'kickstart-highlight-yank' } == 1)
  assert(#vim.api.nvim_get_autocmds { group = 'custom-netrw' } == 1)
  assert(#vim.api.nvim_get_autocmds { group = 'custom-fugitive-statusline' } == 2)
end)

test('LSP highlights avoid duplicate callbacks and survive until the last supporting client detaches', function()
  local clients = {
    {
      id = 1,
      supports_method = function()
        return true
      end,
    },
    {
      id = 2,
      supports_method = function()
        return true
      end,
    },
  }
  local lsp = setmetatable({
    get_client_by_id = function(id)
      return clients[id]
    end,
    get_clients = function()
      return clients
    end,
  }, { __index = vim.lsp })
  local spec = load_with('lua/custom/plugins/nvim-lspconfig.lua', {
    vim = setmetatable({ lsp = lsp }, { __index = vim }),
    require = function(name)
      if name == 'custom.config.env' then
        return { mason = false }
      elseif name == 'cmp_nvim_lsp' then
        return {
          default_capabilities = function()
            return {}
          end,
        }
      elseif name == 'misc.lsp-servers' then
        return {}
      elseif name == 'custom.config.lsp' then
        return { setup = function() end }
      elseif name == 'telescope.builtin' then
        return setmetatable({}, {
          __index = function()
            return function() end
          end,
        })
      end
      error('Unexpected module: ' .. name)
    end,
  })
  spec.config()
  local buffer = vim.api.nvim_get_current_buf()
  local group = 'custom-lsp-highlight-' .. buffer
  for _, id in ipairs { 1, 2 } do
    vim.api.nvim_exec_autocmds('LspAttach', { buffer = buffer, data = { client_id = id } })
    assert(#vim.api.nvim_get_autocmds { group = group } == 5)
  end
  vim.api.nvim_exec_autocmds('LspDetach', { buffer = buffer, data = { client_id = 1 } })
  assert(#vim.api.nvim_get_autocmds { group = group } == 5)
  clients = { clients[2] }
  vim.api.nvim_exec_autocmds('LspDetach', { buffer = buffer, data = { client_id = 2 } })
  assert(#vim.api.nvim_get_autocmds { group = group } == 0)
  vim.api.nvim_clear_autocmds { group = 'kickstart-lsp-attach' }
end)

test('Floating shell and project builds use independent jobs and handle missing scripts', function()
  local jobs, warnings = {}, 0
  local script_exists = false
  load_with('plugin/floating_terminal.lua', {
    vim = setmetatable({
      notify = function()
        warnings = warnings + 1
      end,
      fn = setmetatable({
        jobstart = function(command)
          jobs[#jobs + 1] = command
          return #jobs
        end,
        jobwait = function()
          return { -1 }
        end,
        filereadable = function()
          return script_exists and 1 or 0
        end,
        executable = function(name)
          return name == 'bash' and 1 or 0
        end,
      }, { __index = vim.fn }),
    }, { __index = vim }),
  })
  vim.cmd.Floaterminal()
  local shell_window = vim.api.nvim_get_current_win()
  assert(#jobs == 1 and jobs[1][1] == vim.o.shell)
  vim.cmd.NixBuild()
  assert(#jobs == 1 and warnings == 1)
  script_exists = true
  vim.cmd.NixBuild()
  local build_window = vim.api.nvim_get_current_win()
  assert(build_window ~= shell_window and #jobs == 2)
  assert(jobs[2][1] == 'bash' and jobs[2][2] == vim.fs.joinpath(vim.fn.getcwd(), 'scripts', 'build.sh'))
  vim.api.nvim_exec_autocmds('VimResized', {})
  assert(vim.api.nvim_win_get_config(build_window).height > 0)
  vim.cmd.Floaterminal()
  vim.cmd.Floaterminal()
  assert(#jobs == 2, 'The running shell should be reused')
  vim.cmd.Floaterminal()
  vim.cmd.NixBuild()
end)

test('NAS filetypes distinguish dotenv, Compose variants, and ordinary configuration files', function()
  dofile 'lua/custom/config/nas.lua'
  local expected = {
    ['.env'] = 'env',
    ['.env.production'] = 'env',
    ['compose.yml'] = 'yaml.docker-compose',
    ['compose.yaml'] = 'yaml.docker-compose',
    ['docker-compose.yml'] = 'yaml.docker-compose',
    ['docker-compose.yaml'] = 'yaml.docker-compose',
    ['compose.prod.yaml'] = 'yaml.docker-compose',
    ['docker-compose.override.yml'] = 'yaml.docker-compose',
    ['settings.yaml'] = 'yaml',
    ['settings.json'] = 'json',
    ['settings.xml'] = 'xml',
    ['script.sh'] = 'sh',
  }
  for file, filetype in pairs(expected) do
    assert(vim.filetype.match { filename = vim.fs.joinpath(vim.fn.getcwd(), file) } == filetype, file)
  end
  local nas = servers_for('linux', 'dockerhost', 'nas')
  assert(not nas.bashls.filetypes or not vim.tbl_contains(nas.bashls.filetypes, 'env'))
  vim.api.nvim_clear_autocmds { group = 'custom-nas-lsp-attach' }
end)

test('NAS LSP attachment uses native navigation and manual completion without external modules', function()
  local enabled
  local client = {
    id = 1001,
    supports_method = function()
      return true
    end,
  }
  local lsp = setmetatable({
    get_client_by_id = function()
      return client
    end,
    completion = {
      enable = function(on, id, buf, opts)
        enabled = { on = on, id = id, buf = buf, opts = opts }
      end,
    },
  }, { __index = vim.lsp })
  load_with('lua/custom/config/nas.lua', {
    vim = setmetatable({ lsp = lsp }, { __index = vim }),
    require = function(name)
      error('NAS core must not import plugins: ' .. name)
    end,
  })
  local buffer = vim.api.nvim_get_current_buf()
  vim.api.nvim_exec_autocmds('LspAttach', { buffer = buffer, data = { client_id = client.id } })
  assert(vim.fn.maparg('gd', 'n', false, true).callback == vim.lsp.buf.definition)
  assert(vim.fn.maparg('gr', 'n', false, true).callback == vim.lsp.buf.references)
  assert(enabled.on and enabled.id == client.id and enabled.buf == buffer)
  assert(enabled.opts.autotrigger == false)
  vim.api.nvim_clear_autocmds { group = 'custom-nas-lsp-attach' }
end)

print(string.format('%d passed, %d failed', passed, failed))
if failed > 0 then
  vim.cmd 'cquit 1'
end
