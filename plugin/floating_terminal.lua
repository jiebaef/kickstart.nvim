vim.keymap.set('t', '<esc><esc>', '<c-\\><c-n>')
vim.keymap.set('n', '<leader><leader>t', '<cmd>Floaterminal<CR>', { desc = 'Opens a floating [t]erminal' })

local terminal = { buf = -1, win = -1, job = -1 }
local builds = {}

local function window_config()
  local width = math.max(1, math.min(math.floor(vim.o.columns * 0.8), vim.o.columns - 2))
  local height = math.max(1, math.min(math.floor(vim.o.lines * 0.8), vim.o.lines - 2))
  return {
    relative = 'editor',
    width = width,
    height = height,
    col = math.max(0, math.floor((vim.o.columns - width) / 2)),
    row = math.max(0, math.floor((vim.o.lines - height) / 2)),
    style = 'minimal',
    border = 'rounded',
  }
end

local function toggle(state, command, cwd)
  if vim.api.nvim_win_is_valid(state.win) then
    vim.api.nvim_win_hide(state.win)
    return
  end

  local running = vim.api.nvim_buf_is_valid(state.buf) and state.job > 0 and vim.fn.jobwait({ state.job }, 0)[1] == -1
  if not running then
    if vim.api.nvim_buf_is_valid(state.buf) then
      vim.api.nvim_buf_delete(state.buf, { force = true })
    end
    state.buf = vim.api.nvim_create_buf(false, true)
  end
  state.win = vim.api.nvim_open_win(state.buf, true, window_config())
  if not running then
    local ok, job = pcall(vim.fn.jobstart, command, { term = true, cwd = cwd })
    if not ok or job <= 0 then
      vim.api.nvim_win_hide(state.win)
      state.job = -1
      vim.notify('Unable to start terminal: ' .. tostring(job), vim.log.levels.ERROR)
      return
    end
    state.job = job
  end
end

vim.api.nvim_create_user_command('Floaterminal', function()
  toggle(terminal, { vim.o.shell }, vim.fn.getcwd())
end, { desc = 'Toggle a reusable floating shell' })

vim.api.nvim_create_user_command('NixBuild', function()
  local cwd = vim.fn.getcwd()
  local script = vim.fs.joinpath(cwd, 'scripts', 'build.sh')
  if vim.fn.filereadable(script) ~= 1 then
    vim.notify('No scripts/build.sh in the current directory', vim.log.levels.WARN)
    return
  end
  local command
  if vim.fn.executable(script) == 1 then
    command = { script }
  elseif vim.fn.executable 'bash' == 1 then
    command = { 'bash', script }
  else
    vim.notify('scripts/build.sh must be executable or bash must be available', vim.log.levels.WARN)
    return
  end
  builds[cwd] = builds[cwd] or { buf = -1, win = -1, job = -1 }
  toggle(builds[cwd], command, cwd)
end, { desc = 'Toggle a build terminal for the current project' })

vim.api.nvim_create_autocmd('VimResized', {
  group = vim.api.nvim_create_augroup('custom-floating-terminal', { clear = true }),
  callback = function()
    local states = { terminal }
    vim.list_extend(states, vim.tbl_values(builds))
    for _, state in ipairs(states) do
      if vim.api.nvim_win_is_valid(state.win) then
        vim.api.nvim_win_set_config(state.win, window_config())
      end
    end
  end,
})
