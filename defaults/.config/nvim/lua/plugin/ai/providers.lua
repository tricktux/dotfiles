local M = {}
local fs = vim.fs
local podman = require('plugin.ai.podman')

local function command(name)
  -- npm's Windows .cmd shim cannot be launched directly by libuv.
  if vim.fn.has('win32') == 1 then
    local exe = vim.fn.exepath(name .. '.exe')
    if exe ~= '' then return { exe } end
    local shim = vim.fn.exepath(name .. '.cmd')
    if name == 'codex' and shim ~= '' then
      local js = fs.joinpath(fs.dirname(shim), 'node_modules', '@openai', 'codex', 'bin', 'codex.js')
      if vim.fn.filereadable(js) == 1 then return { 'node', js } end
    end
  end
  return { name }
end

function M.args(provider, session, dir, container)
  local cmd = container and podman.command(container, false) or command(provider)
  if provider == 'codex' then
    -- Notes may live outside Git. Keep automated turns read-only.
    vim.list_extend(cmd, { 'exec', '--sandbox', 'read-only' })
    if session then vim.list_extend(cmd, { 'resume', session }) end
    vim.list_extend(cmd, { '--skip-git-repo-check', '--json' })
    if not container then
      vim.list_extend(cmd, { '-o', fs.joinpath(dir, 'response.md') })
    end
    cmd[#cmd + 1] = '-'
  else
    if session then vim.list_extend(cmd, { '--resume', session }) end
    vim.list_extend(cmd, { '--export', fs.joinpath(dir, 'events.json'), '--print' })
  end
  return cmd
end

function M.terminal(provider, session, container)
  local cmd = container and podman.command(container, true) or command(provider)
  if session then
    vim.list_extend(cmd, { provider == 'codex' and 'resume' or '--resume', session })
  end
  return cmd
end

-- The host archive is outside /workspace. Read the last completed agent
-- message from the JSONL stream without exposing any host path to Codex.
function M.capture(dir)
  local file = fs.joinpath(dir, 'events.jsonl')
  local message, completed
  if vim.fn.filereadable(file) == 1 then
    for line in io.lines(file) do
      local ok, event = pcall(vim.json.decode, line)
      if ok and type(event) == 'table' then
        if event.type == 'turn.started' or event.type == 'turn.failed' then
          message, completed = nil, false
        elseif event.type == 'item.completed' and type(event.item) == 'table'
            and event.item.type == 'agent_message' then
          message = event.item.text
        elseif event.type == 'turn.completed' then
          completed = true
        end
      end
    end
  end
  if not completed or type(message) ~= 'string' or not message:find('%S') then
    return 'No completed Codex reply in ' .. file
  end
  assert(vim.fn.writefile(vim.split(message, '\n', { plain = true }),
    fs.joinpath(dir, 'response.md'), 'b') == 0)
end

function M.session(provider, dir)
  local file = fs.joinpath(dir, provider == 'codex' and 'events.jsonl' or 'events.json')
  if vim.fn.filereadable(file) == 0 then return end
  local id
  if provider == 'codex' then
    for _, line in ipairs(vim.fn.readfile(file, '', 32)) do
      local ok, event = pcall(vim.json.decode, line)
      if ok and type(event) == 'table' and event.type == 'thread.started' then
        id = event.thread_id
        break
      end
    end
  else
    local ok, export = pcall(vim.json.decode, table.concat(vim.fn.readfile(file), '\n'))
    if ok and type(export) == 'table' then id = export.session_id end
  end
  if type(id) == 'string' and id:match('^[%w_][%w_%-]*$') then return id end
end

return M
