-- Run from the config root with nvim --clean -l tests/editing.lua.
local api, fn = vim.api, vim.fn
vim.opt.rtp:prepend(fn.getcwd())
vim.g.mapleader, vim.g.maplocalleader = ' ', 'g'
fn['mappings#Set']()
require('mappings'):setup()

local function keys(input)
  api.nvim_feedkeys(vim.keycode(input), 'mx', false)
end

local function pastes()
  -- Exercise the real fallback through the clipboard provider without a terminal.
  vim.env.SSH_TTY = 'test'
  require('options'):unix()
  vim.o.clipboard = 'unnamedplus'
  vim.bo.indentexpr = '0'
  vim.bo.autoindent = true
  local function check(expected)
    local lines = api.nvim_buf_get_lines(0, 0, -1, false)
    assert(vim.deep_equal(lines, expected), vim.inspect(lines))
  end
  local block = { '', '  one', '\ttwo', '', '' }
  for _, key in ipairs({ 'p', '<A-v>' }) do
    api.nvim_buf_set_lines(0, 0, -1, false, { '  start', 'end' })
    vim.bo.undolevels = vim.bo.undolevels -- Start a new undo block after seeding the buffer.
    fn.setreg('"', block, 'V')
    keys('gg' .. key)
    check({ '  start', '', '  one', '\ttwo', '', '', 'end' })
    keys('u')
    check({ '  start', 'end' })

    fn.setreg('"', '    replacement', 'v')
    keys('gg0v$h' .. key .. 'j0v$h' .. key)
    check({ '    replacement', '    replacement' })
    assert(fn.getreg('"') == '    replacement')
  end

  api.nvim_buf_set_lines(0, 0, -1, false, { '  start' })
  fn.setreg('a', '!', 'v')
  keys('gg$"a2p')
  check({ '  start!!' })
  fn.setreg('"', { 'first', '', '    next' }, 'v')
  keys('A<A-v><Esc>')
  check({ '  start!!first', '', '    next' })

  api.nvim_buf_set_lines(0, 0, -1, false, { 'a1', 'b2', 'c3' })
  fn.setreg('"', { 'xyz', 'ab', '' }, 'b3')
  keys('gg0p')
  check({ 'axyz1', 'bab 2', 'c   3' })
end

local function directories()
  local base = vim.fs.normalize(fn.tempname())
  local root = base .. '/test # project'
  local nested = root .. '/src/nested'
  fn.mkdir(root .. '/.git', 'p')
  fn.mkdir(nested .. '/lib', 'p')
  fn.writefile({ 'gitdir: elsewhere' }, nested .. '/.git')
  fn.writefile({ 'hello' }, root .. '/src/file')
  vim.cmd.enew()
  vim.cmd.cd(base)
  require('aucmds').setup()
  local function edit(path)
    vim.cmd.edit({ args = { path }, magic = { file = false } })
  end
  local function cwd()
    assert(vim.fs.normalize(fn.getcwd(-1, -1)) == base)
    return vim.fs.normalize(fn.getcwd())
  end
  if not vim.fs.root(base, '.git') then
    edit(base .. '/outside')
    assert(cwd() == base)
  end
  local scratch = api.nvim_create_buf(false, true)
  api.nvim_buf_set_name(scratch, root .. '/scratch')
  api.nvim_set_current_buf(scratch)
  assert(cwd() == base)
  edit(root .. '/src/file')
  assert(cwd() == root)
  local first = api.nvim_get_current_win()
  vim.cmd.vsplit()
  edit(nested .. '/lib/new')
  assert(cwd() == nested)
  local buf = api.nvim_get_current_buf()
  api.nvim_set_current_win(first)
  assert(cwd() == root)
  vim.cmd.wincmd('p')
  assert(cwd() == nested)

  if fn.exists(':bcd') == 2 then
    keys(' cd')
    assert(cwd() == nested .. '/lib')
    vim.cmd.enew()
    assert(cwd() == base)
    api.nvim_set_current_buf(buf)
    assert(cwd() == nested .. '/lib')
    keys(' c!')
    vim.cmd.enew()
    api.nvim_set_current_buf(buf)
    assert(cwd() == base)
  else
    vim.cmd.lcd(base)
  end
  keys(' cr')
  assert(cwd() == nested)
end

if fn.has('unix') == 1 then pastes() end
directories()
print('Paste and directory checks passed')
