return {
  'L3MON4D3/LuaSnip',
  event = 'InsertEnter',
  keys = {
    {
      '<leader>jS',
      function() require('plugin.snippets').pick() end,
      desc = 'Browse and insert snippets',
    },
  },
  dependencies = {
    'rafamadriz/friendly-snippets',
  },
  config = function()
    local ls = require('luasnip')
    local types = require('luasnip.util.types')
    ls.setup({
      keep_roots = true,
      link_roots = true,
      link_children = true,
      update_events = { 'TextChanged', 'TextChangedI' },
      delete_check_events = { 'TextChanged', 'InsertLeave' },
      enable_autosnippets = false,
      ext_opts = {
        [types.choiceNode] = {
          active = { virt_text = { { '● Ctrl-;', 'DiagnosticWarn' } } },
        },
        [types.insertNode] = {
          active = { virt_text = { { '●', 'DiagnosticInfo' } } },
        },
      },
    })

    ls.filetype_extend('markdown', { 'text' })
    ls.filetype_extend('c', { 'cdoc' })
    ls.filetype_extend('cpp', { 'cppdoc' })
    ls.filetype_extend('lua', { 'luadoc' })
    ls.filetype_extend('python', { 'pydoc' })
    ls.filetype_extend('sh', { 'shelldoc' })
    ls.filetype_extend('bash', { 'sh', 'shelldoc' })
    ls.filetype_extend('jsonc', { 'json' })
    -- Personal snippets win exact trigger matches over collection defaults.
    require('luasnip.loaders.from_lua').lazy_load({ default_priority = 1100 })
    require('luasnip.loaders.from_vscode').lazy_load()
    require('luasnip.loaders.from_snipmate').lazy_load()
  end,
  build = (function()
    -- Build Step is needed for regex support in snippets.
    -- This step is not supported in many windows environments.
    -- Remove the below condition to re-enable on windows.
    if
      vim.fn.has 'win32' == 1
      or vim.fn.executable 'make' == 0
      or vim.g.advanced_plugins == 0
    then
      return
    end
    return 'make install_jsregexp'
  end)(),
}
