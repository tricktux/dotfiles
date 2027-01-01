-- Run with nvim --clean -l tests/markdown-export.lua and Pandoc on PATH.
local api, fn = vim.api, vim.fn
assert(fn.executable('pandoc') == 1, 'This test requires Pandoc')
vim.opt.rtp:prepend(fn.getcwd())
vim.opt.rtp:append(fn.getcwd() .. '/after')
vim.g.mapleader = ' '
vim.g.maplocalleader = 'g'
fn['mappings#Set']()
require('mappings'):setup()
vim.cmd('filetype plugin on')

local dir = vim.fs.joinpath(fn.tempname(), 'notes #1 (50%)')
fn.mkdir(dir, 'p')
local stem = vim.fs.joinpath(dir, 'R&D review.v2')
local input, output = stem .. '.md', stem .. '.html'
fn.writefile({ 'old text' }, input)
fn.writefile({ '<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>' },
  vim.fs.joinpath(dir, 'chart.svg'))
vim.cmd.edit({ args = { input }, magic = { file = false } })
assert(vim.bo.filetype == 'markdown')

local message, level, opened
vim.notify = function(msg, severity)
  message, level = msg, severity
end
vim.ui.open = function(path)
  opened = path
  return {}
end

local function run(keys, lines, title)
  message, level, opened = nil, nil, nil
  api.nvim_buf_set_lines(0, 0, -1, false, lines)
  api.nvim_feedkeys(vim.keycode(keys), 'mx', false)
  assert(vim.wait(10000, function() return message ~= nil end), 'Timed out: ' .. keys)
  assert(vim.deep_equal(fn.readfile(input), lines))
  if not title then
    assert(level == vim.log.levels.ERROR and message:find('YAML'), message)
    assert(not opened)
    return
  end
  assert(message:find('Exported', 1, true) and level ~= vim.log.levels.WARN, message)
  assert(fn.filereadable(stem) == 0)
  local html = table.concat(fn.readfile(output), '\n')
  assert(html:find('<title>' .. title .. '</title>', 1, true), html:sub(1, 400))
  if keys == 'gp' then
    assert(vim.fs.normalize(opened) == vim.fs.normalize(output))
  else
    assert(not opened)
  end
  return html
end

local page = run('gj', {
  '```', '# Not a title', '```', '', '# Weekly *review*', '', '![Chart](chart.svg)',
}, 'Weekly review')
assert(page:find('data:image/svg', 1, true))
assert(not page:find('title-block-header', 1, true))
run('gj', { 'Just a paragraph.' }, 'R&amp;D review.v2')
run('gj', { '---', 'title: ""', '---', '', '# New title' }, 'New title')
local chat = run('gp', {
  '# Conversation', '', '## Draft <!-- ai:draft -->', '', 'Work in progress', '',
  '## Codex · 2027-01-01 <!-- ai:reply -->', '', '# Inner heading', '', 'Answer', '',
  '## Me · 2027-01-01 <!-- ai:prompt -->', '', 'Question',
}, 'Conversation')
assert(chat:find('prefers%-color%-scheme') and chat:find('class="turns"'))
assert(chat:find('<details open class="reply"') and chat:find('<details open class="prompt"'))
assert(chat:find('href="#codex') and not chat:find('href="#inner%-heading'))
run('gp', { '---', 'title: Official', '---', '', '# Heading' }, 'Official')
run('<Plug>make', { '% Document title', '', '# Heading' }, 'Document title')
run('gj', { '---', 'pagetitle: Tab', 'title: Document', '---' }, 'Tab')
run('gp', { '---', 'title: [invalid', '---', '', '# Heading' })

-- Supply local Reveal.js resources so the export never needs a CDN.
for _, name in ipairs({
  'dist/reset.css', 'dist/reveal.css', 'dist/theme/black.css', 'dist/reveal.js',
  'plugin/notes/notes.js', 'plugin/search/search.js', 'plugin/zoom/zoom.js',
}) do
  local path = vim.fs.joinpath(dir, 'slides', name)
  fn.mkdir(vim.fs.dirname(path), 'p')
  fn.writefile({ '/* offline test */' }, path)
end
local slides = run('gk', { '---', 'revealjs-url: slides', '---', '', '# Demo' }, 'Demo')
assert(slides:find('class="reveal"', 1, true))

-- Never preview the previous export when saving or starting Pandoc fails.
api.nvim_buf_set_lines(0, 0, -1, false, { '# Unsaved changes' })
vim.bo.readonly = true
api.nvim_feedkeys('gp', 'mx', false)
assert(level == vim.log.levels.ERROR and message:find('Cannot save'), message)
assert(vim.bo.modified and not opened)
vim.bo.readonly = false
local system = vim.system
vim.system = function() error('simulated launch failure') end
api.nvim_feedkeys('gp', 'mx', false)
vim.system = system
assert(level == vim.log.levels.ERROR and message:find('launch failure'), message)
assert(not opened)
run('gj', { 'Retry', '=====' }, 'Retry')

vim.bo.filetype = 'text'
for _, keys in ipairs({ 'gj', 'gk', 'gp' }) do
  assert(fn.maparg(keys, 'n', false, true).buffer == 0)
end
vim.cmd.enew()
vim.bo.filetype = 'markdown'
api.nvim_feedkeys('gj', 'mx', false)
assert(level == vim.log.levels.WARN and message:find('Save'), message)
print('Markdown export checks passed')
