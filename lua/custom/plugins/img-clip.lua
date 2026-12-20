local helpers = require 'misc.helpers'
if helpers.isLinux() and helpers.hosts.isNas() then
  return {}
end

return { -- paste an image from the clipboard or drag-and-drop
  'HakonHarnes/img-clip.nvim',
  ft = { 'markdown', 'quarto', 'tex' },
  keys = { { '<leader>ii', '<cmd>PasteImage<CR>', desc = 'Insert image from clipboard' } },
  opts = {
    default = {
      dir_path = 'img',
    },
    filetypes = {
      markdown = {
        url_encode_path = true,
        template = '![$CURSOR]($FILE_PATH)',
        drag_and_drop = {
          download_images = false,
        },
      },
      quarto = {
        url_encode_path = true,
        template = '![$CURSOR]($FILE_PATH)',
        drag_and_drop = {
          download_images = false,
        },
      },
    },
  },
  config = function(_, opts)
    require('img-clip').setup(opts)
    vim.keymap.set('n', '<leader>ii', ':PasteImage<cr>', { desc = 'insert [i]mage from clipboard' })
  end,
}
