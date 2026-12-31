---@module markdown after ftplugin
---@author Reinaldo Molina

if vim.b.did_markdown_ftplugin or vim.fn.executable('pandoc') == 0 then
  return
end

vim.b.did_markdown_ftplugin = 1
vim.cmd.compiler('pandoc')

local export = require('plugin.markdown-export')
local undo = {
  vim.b.undo_ftplugin or '',
  'unlet! b:did_markdown_ftplugin b:current_compiler',
  'setlocal makeprg< errorformat<',
}
local function map(lhs, rhs, desc)
  vim.keymap.set('n', lhs, rhs, { buffer = true, desc = desc })
  table.insert(undo, 'silent! nunmap <buffer> ' .. lhs)
end

-- The shared mappings and which-key use different make targets.
map('<Plug>make', export.html, 'Export Markdown to HTML')
map('<Plug>make_file', export.html, 'Export Markdown to HTML')
map('<localleader>j', '<Plug>make_file', 'Export Markdown to HTML')
map('<localleader>k', export.slides, 'Export Markdown to Reveal.js slides')
map('<Plug>preview', export.preview, 'Export and open HTML')
map('<localleader>p', '<Plug>preview', 'Export and open HTML')
vim.b.undo_ftplugin = table.concat(undo, '\n')
