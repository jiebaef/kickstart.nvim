local M = {
  windows = vim.fn.has 'win32' == 1,
  nixos = vim.uv.fs_stat '/etc/NIXOS' ~= nil,
  headless = #vim.api.nvim_list_uis() == 0,
  ssh = vim.env.SSH_CONNECTION ~= nil or vim.env.SSH_TTY ~= nil,
  hostname = vim.fn.hostname(),
}

M.profile = vim.env.NVIM_PROFILE or (M.hostname == 'dockerhost' and 'nas' or ((M.headless or M.ssh) and 'server' or 'desktop'))
M.tool_provider = vim.env.NVIM_TOOL_PROVIDER

-- Keep machine-specific paths and preferences outside the shared configuration.
local local_path = vim.fs.joinpath(vim.fn.stdpath 'config', 'local.lua')
if vim.uv.fs_stat(local_path) then
  local ok, overrides = pcall(dofile, local_path)
  if ok and type(overrides) == 'table' then
    M = vim.tbl_deep_extend('force', M, overrides)
  else
    vim.notify('Invalid local.lua: ' .. tostring(overrides), vim.log.levels.ERROR)
  end
end

if M.profile ~= 'desktop' and M.profile ~= 'server' and M.profile ~= 'nas' then
  vim.notify('Unknown NVIM_PROFILE; using server defaults', vim.log.levels.WARN)
  M.profile = 'server'
end
M.desktop = M.profile == 'desktop'
M.nas = M.profile == 'nas'
M.tool_provider = M.nas and 'system' or (M.tool_provider or ((M.nixos or not M.desktop) and 'system' or 'mason'))
if M.tool_provider ~= 'system' and M.tool_provider ~= 'mason' then
  vim.notify('Unknown NVIM_TOOL_PROVIDER; using system tools', vim.log.levels.WARN)
  M.tool_provider = 'system'
end
M.mason = M.tool_provider == 'mason'
if M.nerd_font == nil then
  M.nerd_font = M.desktop
end

local function executable(name)
  return vim.fn.executable(name) == 1
end

if M.clipboard == nil then
  M.clipboard = M.desktop
    and (
      type(vim.g.clipboard) == 'table'
      or executable 'win32yank.exe'
      or (executable 'pbcopy' and executable 'pbpaste')
      or (vim.env.WAYLAND_DISPLAY ~= nil and executable 'wl-copy' and executable 'wl-paste')
      or (vim.env.DISPLAY ~= nil and (executable 'xclip' or executable 'xsel'))
      or (M.windows and executable 'clip' and executable 'powershell')
    )
end

return M
