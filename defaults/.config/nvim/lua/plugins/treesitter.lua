local ts = vim.treesitter
local api = vim.api
local parsers = {
  'bash', 'c', 'cpp', 'html', 'lua', 'markdown', 'markdown_inline',
  'python', 'query', 'vim', 'vimdoc',
}

local function set_textobjects(buf, ft)
  local opts = { buffer = buf }
  local function move(lhs, action, capture, group)
    vim.keymap.set({ 'n', 'x', 'o' }, lhs, function()
      require('nvim-treesitter-textobjects.move')[action](capture, group or 'textobjects')
    end, opts)
  end

  local function select(lhs, capture, group)
    vim.keymap.set({ 'x', 'o' }, lhs, function()
      require('nvim-treesitter-textobjects.select').select_textobject(capture, group or 'textobjects')
    end, opts)
  end
  select('am', '@function.outer')
  select('im', '@function.inner')
  select('ac', '@class.outer')
  select('ic', '@class.inner')
  select('as', '@local.scope', 'locals')

  vim.keymap.set('n', '<leader>rSn', function()
    require('nvim-treesitter-textobjects.swap').swap_next('@parameter.inner')
  end, { buffer = buf, desc = 'Swap next parameter' })
  vim.keymap.set('n', '<leader>rSp', function()
    require('nvim-treesitter-textobjects.swap').swap_previous('@parameter.inner')
  end, { buffer = buf, desc = 'Swap previous parameter' })

  move(']m', 'goto_next_start', '@function.outer')
  move('[m', 'goto_previous_start', '@function.outer')
  move(']M', 'goto_next_end', '@function.outer')
  move('[M', 'goto_previous_end', '@function.outer')
  move(']o', 'goto_next_start', { '@loop.inner', '@loop.outer' })
  move(']s', 'goto_next_start', '@local.scope', 'locals')
  move(']z', 'goto_next_start', '@fold', 'folds')
  move(']d', 'goto_next', '@conditional.outer')
  move('[d', 'goto_previous', '@conditional.outer')

  local remap = { buffer = buf, remap = true }
  if ft == 'markdown' then
    -- Keep Neovim's Markdown section motions.
    vim.keymap.set('n', '<C-j>', ']]', remap)
    vim.keymap.set('n', '<C-k>', '[[', remap)
  else
    move(']]', 'goto_next_start', '@class.outer')
    move('[[', 'goto_previous_start', '@class.outer')
    move('][', 'goto_next_end', '@class.outer')
    move('[]', 'goto_previous_end', '@class.outer')
    move('<C-j>', 'goto_next_start', '@function.outer')
    move('<C-k>', 'goto_previous_start', '@function.outer')
  end

  -- 0.12 provides these text objects with an LSP selection-range fallback.
  vim.keymap.set({ 'x', 'o' }, ';', 'an', remap)
  vim.keymap.set({ 'x', 'o' }, ',', 'in', remap)
end

local function start(buf, ft)
  local lang = ts.language.get_lang(ft)
  if not lang or not ts.language.add(lang) then
    return false
  end
  if not ts.highlighter.active[buf] then
    ts.start(buf, lang)
  end
  if not vim.wo.diff and ts.query.get(lang, 'folds') then
    vim.wo[0][0].foldexpr = 'v:lua.vim.treesitter.foldexpr()'
    vim.wo[0][0].foldmethod = 'expr'
  end
  if ts.query.get(lang, 'indents') then
    vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
  end
  set_textobjects(buf, ft)
  return true
end

local function setup()
  require('nvim-treesitter').setup({})
  api.nvim_create_user_command('TSInstallDefaults', function()
    require('nvim-treesitter').install(parsers, { summary = true })
  end, { desc = 'Install missing parsers for this configuration' })

  api.nvim_create_autocmd('FileType', {
    group = api.nvim_create_augroup('ConfigTreesitter', { clear = true }),
    callback = function(event)
      if require('utils.filesystem').is_large_buffer(event.buf) then
        ts.stop(event.buf)
        return
      end
      start(event.buf, event.match)
    end,
  })

  vim.keymap.set('n', '<leader>tt', function()
    local buf = api.nvim_get_current_buf()
    if ts.highlighter.active[buf] then
      ts.stop(buf)
    elseif not start(buf, vim.bo[buf].filetype) then
      vim.notify('No parser for ' .. vim.bo[buf].filetype, vim.log.levels.WARN)
    end
  end, { desc = 'Toggle Tree-sitter highlighting' })
end

return {
  {
    'nvim-treesitter/nvim-treesitter',
    lazy = false,
    branch = 'main',
    build = ':TSUpdate',
    config = setup,
  },
  {
    'HiPhish/rainbow-delimiters.nvim',
    event = 'BufReadPost',
    dependencies = 'nvim-treesitter/nvim-treesitter',
  },
  {
    'nvim-treesitter/nvim-treesitter-context',
    event = 'BufReadPost',
    dependencies = 'nvim-treesitter/nvim-treesitter',
    config = function(_, opts)
      require('plugin.vim_queries').ensure('context')
      require('treesitter-context').setup(opts)
    end,
    opts = {
      max_lines = '30%',
      on_attach = function(buf)
        return not require('utils.filesystem').is_large_buffer(buf)
      end,
    },
  },
  {
    'nvim-treesitter/nvim-treesitter-textobjects',
    branch = 'main',
    config = function(_, opts)
      require('plugin.vim_queries').ensure('textobjects')
      require('nvim-treesitter-textobjects').setup(opts)
    end,
    opts = {
      select = {
        lookahead = true,
        selection_modes = {
          ['@parameter.outer'] = 'v',
          ['@function.outer'] = 'V',
        },
      },
      move = { set_jumps = true },
    },
  },
  {
    'danymat/neogen',
    keys = {
      {
        '<leader>rD',
        function()
          require('neogen').generate()
        end,
        desc = 'generate_neogen',
      },
      {
        '<leader>rdf',
        function()
          require('neogen').generate({ type = 'func' })
        end,
        desc = 'generate_neogen_function',
      },
      {
        '<leader>rdc',
        function()
          require('neogen').generate({ type = 'class' })
        end,
        desc = 'generate_neogen_class',
      },
      {
        '<leader>rdi',
        function()
          require('neogen').generate({ type = 'file' })
        end,
        desc = 'generate_neogen_file',
      },
      {
        '<leader>rdt',
        function()
          require('neogen').generate({ type = 'type' })
        end,
        desc = 'generate_neogen_type',
      },
    },
    opts = {
      enabled = true,
      snippet_engine = 'luasnip',
      languages = {
        csharp = {
          template = {
            annotation_convention = 'xmldoc',
          },
        },
      },
    },
    dependencies = 'nvim-treesitter/nvim-treesitter',
  },
  {
    'ThePrimeagen/refactoring.nvim',
    dependencies = {
      'nvim-lua/plenary.nvim',
      'nvim-treesitter/nvim-treesitter',
    },
    keys = {
      {
        '<leader>rr',
        function()
          require('refactoring').select_refactor()
        end,
        mode = { 'n', 'x' },
        desc = 'refactoring_select',
      },
      {
        '<leader>rp',
        function()
          require('refactoring').debug.printf({ below = false })
        end,
        mode = { 'n' },
        desc = 'refactoring_printf_debug',
      },
      {
        '<leader>rv',
        function()
          require('refactoring').debug.print_var()
        end,
        mode = { 'n', 'x' },
        desc = 'refactoring_printf_debug',
      },
    },
    opts = {},
  },
}
