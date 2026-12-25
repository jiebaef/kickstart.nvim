return { -- Highlight, edit, and navigate code
  'nvim-treesitter/nvim-treesitter',
  branch = 'master', -- Keep the installer API compatible with the existing lockfile.
  lazy = false,
  build = require('custom.config.env').tool_provider == 'mason' and ':TSUpdate' or false,
  opts = {
    ensure_installed = {},
    auto_install = false,
    parser_install_dir = vim.fs.joinpath(vim.fn.stdpath 'data', 'site'),
    -- Neovim 0.12+ owns highlighting and indentation; avoid legacy module hooks.
    highlight = { enable = false },
    indent = { enable = false },
  },
  config = function(_, opts)
    vim.opt.rtp:prepend(opts.parser_install_dir)
    require('nvim-treesitter.configs').setup(opts)

    -- The master branch's Markdown directive expects a single node, but Neovim passes a list.
    local injections = vim.fs.joinpath(vim.env.VIMRUNTIME, 'queries', 'markdown', 'injections.scm')
    if vim.fn.filereadable(injections) == 1 then
      vim.treesitter.query.set('markdown', 'injections', table.concat(vim.fn.readfile(injections), '\n'))
    end

    vim.api.nvim_create_autocmd('FileType', {
      group = vim.api.nvim_create_augroup('custom-treesitter', { clear = true }),
      callback = function(event)
        if vim.bo[event.buf].buftype ~= '' then
          return
        end
        -- Missing or incompatible parsers leave the normal syntax/indent fallback intact.
        local ok = pcall(vim.treesitter.start, event.buf)
        if ok and vim.bo[event.buf].filetype ~= 'ruby' and vim.treesitter.indentexpr then
          vim.bo[event.buf].indentexpr = 'v:lua.vim.treesitter.indentexpr()'
        end
      end,
    })
  end,
}
