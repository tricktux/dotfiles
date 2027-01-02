-- nvim --clean -l tests/markdown-podman.lua
-- Mock Podman discovery and use a real child process for stdin and JSONL.
if arg[1] == 'exec' then
  local prompt = io.read('*a')
  local function event(data) io.stdout:write(vim.json.encode(data), '\n') end
  event({ type = 'thread.started', thread_id = 'thread-A' })
  event({ type = 'turn.started' })
  event({ type = 'item.completed', item = { type = 'agent_message', text = 'progress' } })
  event({ type = 'item.completed', item = { type = 'command_execution', text = 'not the reply' } })
  event({ type = 'item.completed', item = { type = 'agent_message', text = '## Answer\n\n' .. prompt } })
  if prompt ~= 'interrupt' then event({ type = 'turn.completed' }) end
  return
end
if vim.fn.has('win32') == 1 then return end

local api, fn, fs = vim.api, vim.fn, vim.fs
local script = fs.joinpath(fn.getcwd(), 'tests/markdown-podman.lua')
vim.opt.rtp:prepend(fn.getcwd())
vim.opt.rtp:append(fn.getcwd() .. '/after')
vim.g.mapleader, vim.g.maplocalleader = ' ', 'g'
vim.cmd('filetype plugin on')
vim.o.swapfile = false
local projects = require('plugin.ai.projects')
local ai = require('plugin.ai')
local history = require('plugin.ai.history')
local project = fs.joinpath(fn.tempname(), 'wiki', 'projects', 'review')
local note = projects.create(project, 'sandbox')
local src = '/home/user/code/project #1'
local direct = {
  Id = ('a'):rep(64), Name = 'random_name', State = { Running = true },
  Mounts = {
    { Type = 'bind', Destination = '/home/coder/.codex', Source = '/secret' },
    { Type = 'bind', Destination = '/workspace', Source = src },
  },
}
local ram = {
  Id = ('b'):rep(64), Name = 'codex-box', State = { Running = true },
  HostConfig = { Tmpfs = { ['/workspace'] = 'rw,exec,nosuid' } },
}
local inspect = { ram, direct }
local messages, calls, picks = {}, {}, 0
local system = vim.system
vim.notify = function(msg) messages[#messages + 1] = msg end
local function wait(pattern)
  assert(vim.wait(4000, function() return (messages[#messages] or ''):find(pattern) end), vim.inspect(messages))
  messages = {}
end
local function keys(input) api.nvim_feedkeys(input, 'mx', false) end
local pick = src
vim.ui.select = function(items, opts, cb)
  picks = picks + 1
  for _, item in ipairs(items) do
    if opts.format_item(item):find(pick, 1, true) then return cb(item) end
  end
  error('Missing expected mount')
end

vim.system = function(args, opts, done)
  assert(args[1] == 'podman', 'Unexpected host command')
  if args[2] == 'ps' then
    assert(vim.tbl_contains(args, 'ancestor=codex-sandbox:latest'))
    assert(not opts.stdin)
    local ids = vim.tbl_map(function(i) return i.Id end, inspect)
    return done({ code = 0, signal = 0, stdout = table.concat(ids, '\n') })
  elseif args[2] == 'container' then
    assert(args[3] == 'inspect' and not opts.stdin)
    return done({ code = 0, signal = 0, stdout = vim.json.encode(inspect) })
  end
  calls[#calls + 1] = args
  assert(vim.deep_equal(vim.list_slice(args, 1, 5), { 'podman', 'exec', '-i', '-w', '/workspace' }))
  assert(args[7] == 'codex' and args[8] == 'exec' and args[#args] == '-')
  assert(not vim.tbl_contains(args, '-o') and vim.tbl_contains(args, '--json'))
  assert(not table.concat(args, ' '):find(project, 1, true))
  return system({ vim.v.progpath, '--clean', '-l', script, 'exec' }, opts, done)
end

local prompt = ' λ "quotes" & $HOME  '
api.nvim_set_current_line(prompt)
keys(' as')
wait('codex replied')
assert(picks == 1 and calls[1][6] == direct.Id)
local dir = fs.joinpath(note .. '.ai', '0001')
assert(history.read(fs.joinpath(dir, 'response.md')) == '## Answer\n\n' .. prompt)
assert(history.read(fs.joinpath(dir, 'events.jsonl')):find('progress'))
assert(not history.read(note):find('progress') and history.read(note):find(prompt, 1, true))
local meta = history.result(note, '0001')
assert(meta.workspace == src and meta.session == 'thread-A' and meta.container == direct.Id)

-- Makefile restarts direct containers with a different name and ID.
vim.cmd.bwipeout()
vim.cmd.edit({ args = { note }, magic = { file = false } })
direct.Id, direct.Name = ('c'):rep(64), 'new_name'
ai.send('continue')
wait('codex replied')
assert(picks == 1 and calls[2][6] == direct.Id and vim.tbl_contains(calls[2], 'thread-A'))
local jobstart = fn.jobstart
local interactive
fn.jobstart = function(args, opts)
  assert(opts.term)
  interactive = args
  return 1
end
keys(' at')
assert(vim.wait(1000, function() return interactive ~= nil end))
assert(vim.deep_equal(interactive, { 'podman', 'exec', '-it', '-w', '/workspace',
  direct.Id, 'codex', 'resume', 'thread-A' }))
fn.jobstart = jobstart
vim.cmd.close()

ai.send('interrupt')
wait('codex failed')
assert(history.result(note, '0003').status == 'failed')
assert(not history.read(note):find('interrupt'))

-- Never silently fall back to RAM, another project, or the host.
direct.Mounts[2].Source = '/elsewhere'
ai.send('wrong folder')
wait('unavailable')
pick = '/elsewhere'
keys(' aC')
wait('another workspace')
inspect = {}
ai.send('stopped')
wait('No running')
assert(#calls == 3)
inspect = { ram }
projects.create(project, 'RAM')
pick = 'RAM'
keys(' aC')
wait('Codex workspace')
ai.send('ram')
wait('codex replied')
assert(calls[4][6] == ram.Id)
ram.Id = ('d'):rep(64)
ai.send('recreated')
wait('unavailable')
assert(#calls == 4)
keys(' aC')
wait('Codex workspace')
ai.send('cancel before lookup returns')
assert(vim.g.markdown_ai_progress:find('Codex'))
ai.cancel()
wait('Cancelled sandbox lookup')
vim.wait(50)
assert(vim.g.markdown_ai_progress == '')
assert(#calls == 4)
ai.send('changed before lookup')
api.nvim_set_current_line('editing while waiting')
wait('Nothing sent')
assert(vim.g.markdown_ai_progress == '')
assert(#calls == 4)

vim.system = function() error('Podman not installed') end
ai.send('missing executable')
wait('Could not start Podman')
assert(vim.g.markdown_ai_progress == '')
vim.system = system
print('Podman conversation checks passed')
