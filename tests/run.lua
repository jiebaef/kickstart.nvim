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

local function servers_for(os, hostname)
  return load_with('lua/misc/lsp-servers.lua', {
    require = function(name)
      if name == 'misc.helpers' then
        return helpers_for(os, hostname)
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

test('NAS server selection is applied on Linux', function()
  local servers = servers_for('linux', 'dockerhost')
  assert(servers.dockerls and servers.docker_compose_language_service)
  assert(not servers.ts_ls)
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

print(string.format('%d passed, %d failed', passed, failed))
if failed > 0 then
  vim.cmd 'cquit 1'
end
