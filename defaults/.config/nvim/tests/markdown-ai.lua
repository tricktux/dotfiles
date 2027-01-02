-- Run with nvim --clean -l tests/markdown-ai.lua. No service credentials needed.
-- A child Neovim process serves as a deterministic CLI on Windows and Unix.
if arg[1] == 'mock' then
  local prompt = io.read('*a')
  local function value(flag)
    for i, v in ipairs(arg) do
      if v == flag then return arg[i + 1] end
    end
  end
  io.stderr:write('progress\n')
  if prompt == 'delay' then vim.uv.sleep(5000) end
  if prompt == 'fail' then os.exit(2) end
  if value('-o') then
    assert(arg[#arg] == '-')
    io.stdout:write('{"type":"thread.started","thread_id":"session-A"}\n')
    vim.fn.writefile({ '# Inner heading', '', '## Response 3', '',
      'A **verbatim** reply.', '', '```md', '## Me', '## Draft <!-- ai:draft -->', '```' }, value('-o'))
  else
    assert(value('--export') and arg[#arg] == '--print')
    vim.fn.writefile({ '{"session_id":"session-B"}' }, value('--export'))
    io.stdout:write('Devin read ' .. prompt)
  end
  return
end

local api, fn, fs = vim.api, vim.fn, vim.fs
local root, tmp = fn.getcwd(), fn.tempname()
local script = fs.joinpath(root, 'tests/markdown-ai.lua')
vim.opt.rtp:prepend(root)
vim.opt.rtp:append(root .. '/after')
vim.g.ai_codex_backend = 'native' -- Podman has separate tests.
vim.g.mapleader = ' '
vim.g.maplocalleader = 'g'
vim.o.swapfile = false
vim.o.hidden = true
fn['mappings#Set']()
require('mappings'):setup()
vim.cmd('filetype plugin on')
local render = vim.env.RENDER_MARKDOWN_PATH
if render then
  vim.opt.rtp:prepend(render)
  require('render-markdown').setup(require('plugins.markdown')[1].opts)
  vim.cmd('runtime plugin/render-markdown.lua')
  assert(#require('render-markdown.state').validate() == 0)
end
local function keys(str)
  api.nvim_feedkeys(vim.keycode(str), 'mx', false)
end
local wiki = require('plugin.wiki')
local projects = require('plugin.ai.projects')
local history = require('plugin.ai.history')
local ai = require('plugin.ai')
local chat = require('plugin.ai.conversation')
local messages = {}
vim.notify = function(msg) messages[#messages + 1] = msg end
local function last() return messages[#messages] or '' end
local function wait_for(pattern)
  assert(vim.wait(5000, function() return last():match(pattern) end), vim.inspect(messages))
end
wiki.path.personal = nil
wiki.path.work = fs.joinpath(tmp, 'Work #1 (50%)')
local dir = fs.joinpath(wiki.path.work, 'projects', 'a', 'b')
fn.mkdir(dir, 'p')
fn.writefile({}, fs.joinpath(dir, 'a-b.md'))
assert(#projects.list() == 1)
local select_item, input = vim.ui.select, vim.ui.input
vim.ui.select = function(items, _, cb) cb(items[1]) end
vim.ui.input = function(_, cb) cb('Study / notes') end
keys(' an')
local path = api.nvim_buf_get_name(0)
vim.cmd.enew()
keys(' ah')
assert(path == api.nvim_buf_get_name(0))
vim.ui.select, vim.ui.input = select_item, input
api.nvim_win_set_cursor(0, { 5, 0 })
assert(projects.cwd(path) == dir and projects.list()[1].current)
assert(require('plugin.obsidian').get_project_name_from_context({ type = 'insert_template' }) == 'a/b')
assert(vim.bo.filetype == 'markdown' and fn.line('.') == 5)
local prompt = '  Explain $PATH "quoted" & λ  '
api.nvim_set_current_line(prompt)
local lines = api.nvim_buf_get_lines(0, 0, -1, false)
local tick = api.nvim_buf_get_changedtick(0)
vim.wo.number, vim.wo.spell, vim.wo.list = true, true, true
vim.treesitter.start()
vim.treesitter.get_parser():parse(true)
vim.cmd.vsplit()
local other = fn.win_getid(fn.winnr('#'))
vim.wo.conceallevel = 1
keys(' mr')
assert(vim.wo.wrap and not vim.wo.number and not vim.wo.spell and vim.wo[other].number)
if render then
  assert(require('render-markdown').get(api.nvim_get_current_buf()))
  assert(vim.wait(1000, function()
    local ns = api.nvim_get_namespaces()['render-markdown.nvim']
    return ns and #api.nvim_buf_get_extmarks(0, ns, 0, -1, {}) > 0
  end))
end
keys(' ml mb')
vim.cmd('redraw!')
assert(vim.b.md_words and vim.b.md_labels)
keys(' ml mb mr')
if render then assert(vim.wait(1000, function() return vim.wo.conceallevel == 1 end)) end
assert(vim.wo.number and vim.wo.list and vim.wo.spell and not vim.b.md_words)
assert(vim.deep_equal(lines, api.nvim_buf_get_lines(0, 0, -1, false)))
assert(api.nvim_buf_get_changedtick(0) == tick)
vim.cmd.close()

local system, calls = vim.system, {}
vim.system = function(cmd, opts, done)
  calls[#calls + 1] = { cmd = cmd, opts = opts }
  local args = { vim.v.progpath, '--clean', '-l', script, 'mock' }
  return system(vim.list_extend(args, cmd), opts, done)
end

keys(' as')
assert(#calls == 1 and calls[1].opts.stdin == prompt and calls[1].opts.cwd == dir, last())
ai.send()
assert(#calls == 1 and last():match('Already running'))
wait_for('codex replied')
local turn = fs.joinpath(path .. '.ai', '0001')
assert(history.read(fs.joinpath(turn, 'prompt.md')) == prompt)
assert(history.read(fs.joinpath(turn, 'stderr.log')):match('progress'))
assert(history.read(fs.joinpath(turn, 'events.jsonl')):match('session%-A'))
assert(#chat.sections() == 3 and not vim.bo.modified)
assert(vim.deep_equal(fn.readfile(path), api.nvim_buf_get_lines(0, 0, -1, false)))
api.nvim_buf_set_lines(0, 4, 5, true, { '~~~lua' })
keys(' as')
assert(#calls == 1 and last():match('Turn marker inside'), last())
api.nvim_buf_set_lines(0, 4, 5, true, { '' })
local parts = chat.sections()
assert(fn.getline(parts[2].line + 2) == '# Inner heading')
assert(fn.getline(parts[3].line + 2) == prompt)
keys(' af')
assert(fn.foldclosed(parts[2].line + 4) == parts[2].line, vim.wo.foldexpr)
assert(fn.foldtextresult(parts[2].line):find('Inner heading'))
keys(' af')
local row = parts[2].line + 6
api.nvim_win_set_cursor(0, { row, 4 })
keys(' ad')
assert(fn.line('.') == 5)
api.nvim_buf_set_lines(0, 4, 5, true, { 'My second', 'prompt' })
api.nvim_win_set_cursor(0, { 6, 3 })
keys(' ad')
assert(vim.deep_equal(api.nvim_win_get_cursor(0), { row + 1, 4 }))
keys(' ad')
assert(vim.deep_equal(api.nvim_win_get_cursor(0), { 6, 3 }))
keys(' as')
assert(vim.tbl_contains(calls[2].cmd, 'session-A'))
assert(calls[2].opts.stdin == 'My second\nprompt')
wait_for('codex replied')
assert(#chat.sections() == 5)
api.nvim_win_set_cursor(0, { 1, 0 })
keys(']a')
assert(fn.line('.') == chat.sections()[2].line)
keys(']Q')
assert(fn.line('.') == chat.sections()[3].line)

vim.b.ai_provider = 'devin'
api.nvim_win_set_cursor(0, { 5, 0 })
api.nvim_set_current_line('choose only this')
keys('0v5l as')
assert(calls[3] and calls[3].opts.stdin == 'choose', vim.inspect(messages))
wait_for('devin replied')
assert(fn.getline(5) == 'choose only this')
assert(fn.search('Devin read choose', 'nw') > 0)
vim.cmd.bwipeout()
vim.cmd.edit({ args = { path }, magic = { file = false } })
local name, session = history.lookup(path)
assert(name == 'devin' and session == 'session-B')
assert(select(2, history.lookup(path, 'codex')) == 'session-A')
ai.send('fail')
assert(vim.tbl_contains(calls[4].cmd, 'session-B'))
wait_for('devin failed')
assert(#chat.sections() == 7)
ai.send('delay')
ai.cancel()
wait_for('Cancelled')
assert(#chat.sections() == 7)
ai.send('concurrent')
api.nvim_buf_set_lines(0, 4, 5, true, { 'New draft' })
wait_for('Reply preserved')
assert(fn.getline(5) == 'New draft' and #chat.sections() == 7)
assert(history.read(fs.joinpath(path .. '.ai', '0006', 'response.md')):match('concurrent'))
vim.ui.select = function(items, _, cb) cb(items[1]) end
keys(' aI')
assert(fn.getline(5) == 'New draft' and #chat.sections() == 9)
assert(fn.search('Devin read concurrent', 'nw') > 0)
keys(' aq')
assert(fn.line('.') == chat.sections()[3].line)
keys(' al')
assert(vim.bo.readonly)
vim.cmd.close()
vim.ui.select = select_item
ai.send('switched')
vim.cmd.enew()
wait_for('devin replied')
assert(fn.getline(1) == '')
assert(history.read(path):find('Devin read switched'))
vim.system = system
vim.bo.filetype = 'markdown'
api.nvim_buf_set_lines(0, 0, -1, false, { 'My text', '', '## response 2', '', 'Reply here' })
api.nvim_win_set_cursor(0, { 5, 3 })
keys(' ad')
assert(fn.line('.') < 3)
keys(' ad')
assert(vim.deep_equal(api.nvim_win_get_cursor(0), { 5, 3 }))
local term = require('utils.utils').term
local exec = term.exec
term.exec = function(line) assert(line == 'Reply here') end
vim.cmd.clearjumps()
keys('ge')
api.nvim_win_set_cursor(0, { 1, 0 })
keys('<C-o>')
assert(vim.deep_equal(api.nvim_win_get_cursor(0), { 5, 3 }))
local block = { 'ignore', '  first  ', '', '\t  last  ', 'ignore' }
api.nvim_buf_set_lines(0, 0, -1, false, block)
local register = fn.getreg('"')
local sent = {}
term.exec = function(text) sent[#sent + 1] = text end
local expected = table.concat(block, '\n', 2, 4)
for i, case in ipairs({
  { '2G3|v4G4|', expected },
  { '4GV2G', expected },
  { '2G3|<C-v>4G4|', expected },
  { '4G4|v3|', block[4] },
}) do
  keys(case[1] .. 'ge')
  assert(fn.mode() == 'n' and #sent == i)
  assert(sent[i] == case[2], vim.inspect(sent))
  assert(fn.getreg('"') == register and vim.deep_equal(fn.getline(1, '$'), block))
end
api.nvim_win_set_cursor(0, { 1, 0 })
keys('<C-o>')
assert(fn.line('.') == 4)
vim.bo.filetype = 'text'
keys('2GV4Gge')
assert(#sent == 5 and sent[5] == expected)
term.exec = exec
assert(fn.maparg(' as', 'n') == '' and not vim.w['markdown_reading_' .. api.nvim_get_current_buf()])
print('Markdown conversation checks passed')
