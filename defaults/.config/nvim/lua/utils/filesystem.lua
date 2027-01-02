local M = {}

local has_bcd = vim.fn.exists(':bcd') == 2

function M.cd_git_root(automatic)
  local path = vim.api.nvim_buf_get_name(0)
  if vim.bo.buftype ~= '' or path == '' or path:match('^%a[%w+.-]*://') then
    return
  end
  -- Initialize once so even an explicit :bcd! survives buffer switches.
  if automatic and has_bcd
    and (vim.b.git_root_initialized or vim.fn.haslocaldir(-1, -1, 0) == 1) then
    return
  end
  if vim.fn.isdirectory(path) == 1 then
    return
  end
  local root = vim.fs.root(0, '.git')
  if not root then
    return
  end
  -- Avoid replacing the previous :lcd directory on every window switch.
  if automatic and not has_bcd and vim.fn.haslocaldir() == 1
    and vim.fs.normalize(vim.fn.getcwd()) == root then
    return
  end
  local change_dir = has_bcd and vim.cmd.bcd or vim.cmd.lcd
  change_dir({ args = { root }, magic = { file = false } })
  if has_bcd then
    vim.b.git_root_initialized = true
  end
  return true
end

-- Check the loaded text, including unsaved files, without reading it into Lua.
function M.is_large_buffer(buf)
  local size = vim.api.nvim_buf_get_offset(buf, vim.api.nvim_buf_line_count(buf))
  local limit = vim.fn.has('win32') == 1 and 256 * 1024 or 1024 * 1024
  return size > limit
end

-- Path is expected to be plenary:Path
local is_full_path = function(path)
  vim.validate('path', path, 'table')
  return path:is_absolute() and path:exists()
end

M.file_size = function(path)
  vim.validate('path', path, 'string')
  local plok, p = pcall(require, 'plenary.path')
  if not plok then
    vim.notify('plenary is not available', vim.log.levels.ERROR)
    return
  end
  local npath = vim.fs.normalize(path)
  local o = p:new(npath)
  if not is_full_path(o) then
    return nil
  end
  return o:size()
end

--- Get the size of a file in bytes
--- Uses native
---@param path string: The full path to the file
---@return size in bytes or nil
M.file_size_native = function(path)
  vim.validate('path', path, 'string')
  local size = vim.uv.fs_stat(path)
  if not size then
    return nil
  end

  return size
end

M.mkfile = function(path)
  vim.validate('path', path, 'string')
  local plok, p = pcall(require, 'plenary.path')
  if not plok then
    vim.notify('plenary is not available', vim.log.levels.ERROR)
    return
  end

  local npath = vim.fs.normalize(path)
  local parent = p:new(npath):parent()
  p:new(parent):mkdir({ parents = true, exist_ok = true })
  return p:new(npath):touch()
end

M.mkdir = function(path)
  vim.validate('path', path, 'string')
  local plok, p = pcall(require, 'plenary.path')
  if not plok then
    vim.notify('plenary is not available', vim.log.levels.ERROR)
    return
  end

  return p:new(vim.fs.normalize(path))
    :mkdir({ parents = true, exist_ok = true })
end

M.is_path = function(path)
  vim.validate('path', path, 'string')
  local plok, p = pcall(require, 'plenary.path')
  if not plok then
    vim.notify('plenary is not available', vim.log.levels.ERROR)
    return
  end

  local npath = vim.fs.normalize(path)
  local o = p:new(npath)
  if is_full_path(o) then
    return o:absolute()
  end
  -- vim.print("its not full path")
  -- Maybe it's relative to the file dir
  local d = vim.fs.dirname(vim.api.nvim_buf_get_name(0))
  local f = p:new(d, npath)
  if is_full_path(f) then
    return f:absolute()
  end
  -- vim.print("it's not relative to file")
  -- Maybe it's relative to the cwd dir
  local c = p:new(vim.uv.cwd(), npath)
  if is_full_path(c) then
    return c:absolute()
  end
  -- vim.print("it's not relative to cwd")
  -- Maybe it has variables
  local e = p:new(o:expand())
  if is_full_path(e) then
    return e:absolute()
  end
  -- vim.print("its not expanded")
  -- We are done
  return nil
end

return M
