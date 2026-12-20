vim.api.nvim_create_autocmd('TextYankPost', {
  desc = 'Highlight when yanking (copying) text',
  group = vim.api.nvim_create_augroup('kickstart-highlight-yank', { clear = true }),
  callback = function()
    vim.hl.on_yank()
  end,
})

vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('custom-netrw', { clear = true }),
  desc = 'fix move left in netrw file preview',
  pattern = 'netrw',
  callback = function()
    if vim.fn.maparg('<C-l>', 'n', false, true).buffer == 1 then
      vim.keymap.del('n', '<C-l>', { buffer = true })
    end
  end,
})

vim.api.nvim_create_autocmd({ 'BufEnter', 'BufWinEnter' }, {
  group = vim.api.nvim_create_augroup('custom-fugitive-statusline', { clear = true }),
  desc = 'Label Fugitive buffers in the statusline',
  pattern = '*',
  callback = function()
    local fugitive_type = vim.b.fugitive_type
    if fugitive_type then
      local label = {
        index = 'REMOTE (Index)',
        worktree = 'LOCAL (Working Copy)',
        blob = 'REMOTE (Blob)',
      }
      vim.opt_local.statusline = (label[fugitive_type] or fugitive_type) .. ' - %f'
    end
  end,
})
