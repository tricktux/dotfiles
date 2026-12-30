-- Run with nvim --clean -l tests/multicursor.lua. Multicursor replay needs
-- input from the editor's event loop, not a script calling feedkeys().
local fn = vim.fn
local child = fn.jobstart({ vim.v.progpath, '--clean', '--embed', '--headless' }, { rpc = true })
assert(child > 0)

local function lua(code)
  return vim.rpcrequest(child, 'nvim_exec_lua', code, {})
end

local function input(keys, condition)
  vim.rpcrequest(child, 'nvim_input', keys)
  assert(vim.wait(1500, function() return lua('return ' .. condition) end, 10), keys)
end

local function check()
  lua([[
    vim.opt.rtp:prepend(vim.fn.getcwd())
    vim.g.mapleader, vim.g.maplocalleader = ' ', 'g'
    vim.o.wrapscan = false
    vim.fn['mappings#Set']()
    require('mappings'):setup()
    assert(vim.fn.maparg('Q', 'n'):find('qf_loclist_toggle'))
    assert(vim.fn.maparg('<C-l>', 'n', false, true).desc == 'refresh_buffer')
    assert(vim.fn.maparg('q', 'n') == '' and vim.fn.maparg('@', 'n') == '')
  ]])
  if fn.exists('v:cascading') == 0 then
    assert(lua([[return vim.fn.maparg('<C-q>', 'n') == '' and vim.fn.maparg(' qq', 'n') == '']]))
    return
  end
  lua([[
    local ns = vim.api.nvim_create_namespace('nvim.multicursor')
    function cursors() return #vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, {}) end
    function text() return table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), '|') end
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'foo', 'foo', 'foo' })
  ]])
  input('<C-q>', 'cursors() == 1')
  input(' qq', 'cursors() == 0')
  input('qagUiwq', [[vim.fn.getreg('a') == 'gUiw']])
  input('j0Vj<C-q>', 'cursors() == 2')
  input('@a', [[text() == 'FOO|FOO|FOO']])
  input(' qc', 'cursors() == 0')
  input(' qr', 'cursors() == 2')
  input(' qc', 'cursors() == 0')
  input(' qw', 'cursors() == 3 and not vim.o.wrapscan')
  input('gvcname<Esc>', [[text() == 'name|name|name']])
  input(' qc', 'cursors() == 0')
  lua([[vim.fn.setreg('/', 'name')]])
  input('ggVj qs', 'cursors() == 2 and not vim.o.wrapscan')
  input('gvcnew<Esc>', [[text() == 'new|new|name']])
  input(' qc', 'cursors() == 0')
end

local ok, err = xpcall(check, debug.traceback)
vim.rpcnotify(child, 'nvim_command', 'qa!')
fn.jobwait({ child }, 1500)
assert(ok, err)
print('Multicursor checks passed')
