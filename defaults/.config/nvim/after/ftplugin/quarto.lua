---@module quarto (qmd) after ftplugin
---@author Reinaldo Molina

if vim.b.did_quarto_ftplugin then
  return
end

vim.b.did_quarto_ftplugin = 1

vim.opt_local.formatoptions:append('t')
vim.opt_local.textwidth = 100
local u = require('utils.utils')

local preview = function()
  local o = vim.fn.expand('%:p:r') .. '.html'
  u.browser.open_file_async(o)
end

if not vim.g.no_plugin_maps and not vim.g.no_quarto_maps and vim.fn.executable('quarto') == 1 then
  vim.keymap.set('n', '<plug>preview', preview, { buffer = true, desc = 'quarto-preview' })
  vim.keymap.set('n', '<plug>make_file', function()
    local filename = vim.fn.shellescape(vim.fn.expand('%:p'))
    u.term.exec('quarto render ' .. filename .. ' --to html')
  end, { buffer = true, desc = 'quarto-render-html' })
end
