return require('plugin.snippets').templates({
  { 'forsel', 'Iterate over varargs', [[
    for i = 1, select('#', ...) do
      local value = select(i, ...)
      $0
    end]] },
  { 'fn', 'Local function', [[
    local function ${1:name}($2)
      $0
    end]] },
  { 'mod', 'Lua module', [[
    local M = {}

    $0

    return M]] },
  { 'map', 'Neovim key mapping', [[vim.keymap.set('${1:n}', '${2:<leader>x}', ${3:function() end}, { desc = '${4:Action}' })]] },
  { 'auc', 'Neovim autocommand', [[
    vim.api.nvim_create_autocmd('${1:BufEnter}', {
      group = vim.api.nvim_create_augroup('${2:Name}', { clear = true }),
      callback = function(ev)
        $0
      end,
    })]] },
  { 'inspect', 'Inspect a value', 'vim.print($1)' },
})
