---@module markdown after ftplugin
---@author Reinaldo Molina
if vim.b.did_markdown_ftplugin then return end
vim.b.did_markdown_ftplugin = 1

local read = require('plugin.markdown-reading')
local chat = require('plugin.ai.conversation')
local undo = {
  vim.b.undo_ftplugin or '',
  'unlet! b:did_markdown_ftplugin b:md_words b:md_labels',
  "call v:lua.require'plugin.ai.conversation'.leave()",
}
local function map(lhs, rhs, desc, mode)
  mode = mode or 'n'
  vim.keymap.set(mode, lhs, rhs, { buffer = true, desc = desc })
  table.insert(undo, 'silent! ' .. mode .. 'unmap <buffer> ' .. lhs)
end

map('<leader>mr', read.read, 'Toggle reading in this split')
map('<leader>mm', read.render, 'Toggle Markdown rendering')
map('<leader>mb', function() read.toggle('md_words') end, 'Toggle brighter word starts')
map('<leader>ml', function() read.toggle('md_labels') end, 'Toggle emphasis on labels')
map('<leader>am', chat.auto_read, 'Toggle automatic reading on replies and draft switches')
map('<leader>ad', chat.swap, 'Switch between draft and reading position')
map('<leader>ab', chat.bookmark, 'Remember draft position')
map('<leader>ao', chat.outline, 'Conversation outline')
map('<leader>aq', function() chat.outline(true) end, 'Find a previous question')
map('<leader>af', chat.folds, 'Toggle conversation folds')
for key, role in pairs({ a = 'reply', Q = 'prompt' }) do
  map(']' .. key, function() chat.move(role, 1) end, 'Next ' .. role)
  map('[' .. key, function() chat.move(role, -1) end, 'Previous ' .. role)
end

local function action(name)
  return function()
    local ok, err = pcall(require('plugin.ai')[name])
    if not ok then vim.notify(tostring(err), vim.log.levels.ERROR) end
  end
end
map('<leader>as', action('send'), 'Send draft')
map('<leader>as', action('visual'), 'Send selected text', 'x')
map('<leader>ap', action('provider'), 'Select provider')
if vim.fn.has('unix') == 1 then
  map('<leader>aC', action('container'), 'Choose running Codex workspace')
end
map('<leader>ax', action('cancel'), 'Cancel running turn')
map('<leader>ai', action('status'), 'Show session or progress')
map('<leader>aI', action('recover'), 'Insert a saved turn and keep the draft')
map('<leader>al', action('logs'), 'View archived events, logs and messages')
map('<leader>at', action('terminal'), 'Open interactive agent terminal')

local leave = vim.api.nvim_create_autocmd('BufWinLeave', {
  buffer = 0,
  callback = chat.leave,
})
table.insert(undo, ('call nvim_del_autocmd(%d)'):format(leave))

if vim.fn.executable('pandoc') == 1 then
  vim.cmd.compiler('pandoc')
  local export = require('plugin.markdown-export')
  table.insert(undo, 'unlet! b:current_compiler')
  table.insert(undo, 'setlocal makeprg< errorformat<')
  -- The shared mappings and which-key use different make targets.
  map('<Plug>make', export.html, 'Export Markdown to HTML')
  map('<Plug>make_file', export.html, 'Export Markdown to HTML')
  map('<localleader>j', '<Plug>make_file', 'Export Markdown to HTML')
  map('<localleader>k', export.slides, 'Export Markdown to Reveal.js slides')
  map('<Plug>preview', export.preview, 'Export and open HTML')
  map('<localleader>p', '<Plug>preview', 'Export and open HTML')
end
vim.b.undo_ftplugin = table.concat(undo, '\n')
