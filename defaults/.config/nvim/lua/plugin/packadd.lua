local M = {}

M.setup = function()
  vim.cmd('packadd nvim.undotree')
  vim.keymap.set(
    'n',
    '<leader>u',
    require('undotree').open,
    { desc = 'undotree-open' }
  )
end

return M
