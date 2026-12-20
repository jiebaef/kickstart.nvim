local M = {}

-- Some upstream configurations resolve project-local Node commands at launch time.
local function_commands = {
  cssls = 'vscode-css-language-server',
  html = 'vscode-html-language-server',
  svelte = 'svelteserver',
  ts_ls = 'typescript-language-server',
  powershell_es = 'pwsh',
  jsonls = 'vscode-json-language-server',
  yamlls = 'yaml-language-server',
}

function M.setup(servers)
  for name, options in pairs(servers) do
    vim.lsp.config(name, options)
    local config = vim.lsp.config[name]
    local root_dir = config.root_dir
    local command = type(config.cmd) == 'table' and config.cmd[1] or function_commands[name]
    if name == 'powershell_es' then
      command = type(config.cmd) == 'table' and config.cmd[1] or config.shell or command
    end

    vim.lsp.config(name, {
      root_dir = function(bufnr, on_dir)
        if name == 'powershell_es' and config.bundle_path and vim.fn.isdirectory(config.bundle_path) ~= 1 then
          return
        end
        -- Avoid invoking expensive root discovery (for example cargo) for missing tools.
        if type(config.cmd) == 'table' and (not command or vim.fn.executable(command) ~= 1) then
          return
        end

        local function available(root)
          local local_command = root and command and vim.fs.joinpath(root, 'node_modules', '.bin', command)
          if not command or vim.fn.executable(command) == 1 or (local_command and vim.fn.executable(local_command) == 1) then
            on_dir(root)
          end
        end

        if type(root_dir) == 'function' then
          root_dir(bufnr, available)
        else
          available(root_dir or (config.root_markers and vim.fs.root(bufnr, config.root_markers)))
        end
      end,
    })
    vim.lsp.enable(name)
  end
end

return M
