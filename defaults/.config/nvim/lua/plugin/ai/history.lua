local fs, fn, uv = vim.fs, vim.fn, vim.uv
local M = {}

function M.read(file)
  if fn.filereadable(file) == 0 then return '' end
  return table.concat(fn.readfile(file, 'b'), '\n')
end

local function write(file, data)
  assert(fn.writefile(vim.split(data, '\n', { plain = true }), file, 'b') == 0)
end

-- Each attempt owns a new directory, including failed and cancelled runs.
-- Derive the resume ID from completed records instead of a shared "last" file.
function M.turns(path)
  local root = path .. '.ai'
  if fn.isdirectory(root) == 0 then return {} end
  local turns = {}
  for name, kind in fs.dir(root) do
    if kind == 'directory' and name:match('^%d+$') then turns[#turns + 1] = name end
  end
  table.sort(turns, function(a, b) return tonumber(a) > tonumber(b) end)
  return turns
end

function M.result(path, name)
  local dir = fs.joinpath(path .. '.ai', name)
  local data = M.read(fs.joinpath(dir, 'result.json'))
  if data ~= '' then return vim.json.decode(data), dir end
end

function M.lookup(path, provider)
  for _, name in ipairs(M.turns(path)) do
    local meta, dir = M.result(path, name)
    if meta and (meta.provider == 'codex' or meta.provider == 'devin') then
      provider = provider or meta.provider
      if meta.provider == provider then
        if meta.session then
          assert(type(meta.session) == 'string' and meta.session:match('^[%w_][%w_%-]*$'),
            'Invalid archived session ID')
          return provider, meta.session, meta.workspace
        end
        if meta.status == 'completed' then
          error('Missing ' .. provider .. ' session ID in ' .. dir .. '. Start a new note to reset.')
        end
      end
    end
  end
  return provider or 'codex'
end

function M.start(run)
  local root = run.path .. '.ai'
  fn.mkdir(root, 'p', 448)
  local n = 0
  for name in fs.dir(root) do
    n = math.max(n, tonumber(name:match('^%d+$')) or 0)
  end
  run.dir = fs.joinpath(root, ('%04d'):format(n + 1))
  assert(uv.fs_mkdir(run.dir, 448))
  write(fs.joinpath(run.dir, 'prompt.md'), run.prompt)
  write(fs.joinpath(run.dir, 'request.json'), vim.json.encode({
    provider = run.provider, session = run.session, started = run.started, cwd = run.cwd,
    workspace = run.workspace, container = run.container,
  }))
end

-- vim.system delivers arbitrary byte chunks on the libuv loop. Store them
-- verbatim so even a cancelled request leaves a readable progress log.
function M.stream(run, name)
  local path = fs.joinpath(run.dir, name)
  return function(err, bytes)
    if err then run.io_error = err end
    if not bytes or run.io_error then return end
    local fd, open_err = uv.fs_open(path, 'a', 384)
    if not fd then run.io_error = open_err return end
    local count, write_err = uv.fs_write(fd, bytes, -1)
    uv.fs_close(fd)
    if count ~= #bytes then run.io_error = write_err or 'Short write to ' .. path end
    run.activity = os.time()
  end
end

function M.finish(run, result, status)
  write(fs.joinpath(run.dir, 'result.json'), vim.json.encode({
    provider = run.provider, session = run.session, finished = os.time(),
    workspace = run.workspace, container = run.container,
    status = status, code = result.code, signal = result.signal, error = run.io_error,
  }))
end

return M
