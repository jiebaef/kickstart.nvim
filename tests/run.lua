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
      elseif name == 'lspconfig.util' then
        return { root_pattern = function() end }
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

print(string.format('%d passed, %d failed', passed, failed))
if failed > 0 then
  vim.cmd 'cquit 1'
end
