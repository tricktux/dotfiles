local M = {}
local uv = vim.uv

local function read_note(path)
  local buf = vim.fn.bufnr(path)
  if buf ~= -1 and vim.bo[buf].modified then
    error('Save unsaved changes first in ' .. path)
  end
  local stat, err, code = uv.fs_lstat(path)
  if not stat and code == 'ENOENT' then
    return { path = path, lines = {}, newline = '\n' }
  end
  assert(stat, err)
  assert(stat.type == 'file', 'Expected a regular file at ' .. path)
  local file = assert(io.open(path, 'rb'))
  local data, read_err = file:read('*a')
  file:close()
  assert(data, read_err)
  local newline = data:find('\r\n', 1, true) and '\r\n' or '\n'
  local lines = vim.split(data, newline, { plain = true })
  if lines[#lines] == '' then
    table.remove(lines)
  end
  return { path = path, lines = lines, original = data, newline = newline }
end

-- Replace only after a complete write next to the destination. On Windows,
-- renaming across volumes would otherwise require a non-atomic copy.
local function save(note)
  local current = read_note(note.path)
  assert(current.original == note.original, 'File changed during collection: ' .. note.path)
  local data = table.concat(note.lines, note.newline)
  if not note.original or note.original == '' or vim.endswith(note.original, '\n') then
    data = data .. note.newline
  end
  local fd, tmp = uv.fs_mkstemp(note.path .. '.XXXXXX')
  assert(fd, tmp)
  local ok, err = pcall(function()
    local mode = vim.fn.getfperm(note.path)
    if mode ~= '' then
      assert(vim.fn.setfperm(tmp, mode) == 1, 'Cannot preserve permissions')
    end
    assert(uv.fs_write(fd, data, 0) == #data, 'Incomplete write to ' .. tmp)
    assert(uv.fs_fsync(fd))
    assert(uv.fs_close(fd))
    fd = nil
    assert(uv.fs_rename(tmp, note.path))
  end)
  if not ok then
    if fd then
      uv.fs_close(fd)
    end
    uv.fs_unlink(tmp)
    error(err)
  end
end

-- Keep the entire top-level block containing each task, including subtasks.
local function collect_blocks(lines)
  local blocks, count = {}, 0
  local first = 1
  while first <= #lines do
    local last = first
    while lines[last + 1] and not lines[last + 1]:match('^%S') do
      last = last + 1
    end
    local block = vim.list_slice(lines, first, last)
    local found = false
    for i = first, last do
      if lines[i]:find('- [ ]', 1, true) then
        lines[i] = lines[i]:gsub('%- %[ %]', '- [>]')
        count = count + 1
        found = true
      end
    end
    if found then
      table.insert(blocks, block)
    end
    first = last + 1
  end
  return blocks, count
end

local function append_blocks(lines, key, blocks)
  local header = '## ' .. key
  local pos
  for i, line in ipairs(lines) do
    if line == header then
      pos = i + 1
      while lines[pos] and not lines[pos]:match('^## .+') do
        pos = pos + 1
      end
      break
    end
  end
  if not pos then
    vim.list_extend(lines, { '', header })
    pos = #lines + 1
  end
  local additions = {}
  for _, block in ipairs(blocks) do
    table.insert(additions, '')
    vim.list_extend(additions, block)
  end
  vim.list_extend(additions, vim.list_slice(lines, pos))
  for i, line in ipairs(additions) do
    lines[pos + i - 1] = line
  end
end

local function collect(dir)
  local backlog = read_note(vim.fs.joinpath(dir, 'backlog.md'))
  if #backlog.lines == 0 then
    backlog.lines = { '# Task Backlog' }
  end
  local today = os.date('%Y-%m-%d.md')
  local names = {}
  for name, kind in vim.fs.dir(dir) do
    if kind == 'file' and name:match('%.md$') and name ~= today and name ~= 'backlog.md' then
      table.insert(names, name)
    end
  end
  table.sort(names, function(a, b)
    local date = '^%d%d%d%d%-%d%d%-%d%d%.md$'
    if (a:match(date) ~= nil) == (b:match(date) ~= nil) then
      return a < b
    end
    return a:match(date) ~= nil
  end)

  local pending, total = {}, 0
  for _, name in ipairs(names) do
    local note = read_note(vim.fs.joinpath(dir, name))
    assert(note.original, 'Missing note ' .. name)
    local blocks, count = collect_blocks(note.lines)
    if count > 0 then
      append_blocks(backlog.lines, name:sub(1, -4), blocks)
      table.insert(pending, note)
      total = total + count
    end
  end
  if total == 0 then
    return 0, 0
  end

  local cache = vim.fs.joinpath(vim.fn.stdpath('cache'), 'dailies', vim.fn.sha256(dir))
  vim.fn.mkdir(cache, 'p')
  for _, note in ipairs(pending) do
    assert(uv.fs_copyfile(note.path, vim.fs.joinpath(cache, vim.fs.basename(note.path))))
  end

  save(backlog)
  for _, note in ipairs(pending) do
    local ok, err = pcall(save, note)
    if not ok then
      error('Backlog saved. Check remaining tasks before retrying. ' .. err)
    end
  end
  return total, #pending
end

function M.collect_tasks()
  local path = vim.api.nvim_buf_get_name(0)
  if path == '' then
    vim.notify('No file in current buffer', vim.log.levels.WARN)
    return
  end
  local ok, count, files = pcall(collect, vim.fs.dirname(path))
  if not ok then
    vim.notify(count, vim.log.levels.ERROR)
    return
  end
  vim.notify(('Collected %d tasks from %d files'):format(count, files))
end

return M
