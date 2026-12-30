local M = {}
local loaded = {}

local function key(path)
  local real = vim.uv.fs_realpath(path) or vim.fs.normalize(path)
  return vim.fn.has('win32') == 1 and real:lower() or real
end

local function source_project()
  if not vim.o.exrc then
    return
  end
  local path = vim.fs.joinpath(vim.fn.getcwd(), '.nvim.lua')
  local id = key(path)
  if loaded[id] or vim.fn.filereadable(path) == 0 then
    return
  end

  local content = vim.secure.read(path)
  if type(content) ~= 'string' then
    return
  end
  -- Execute exactly the bytes approved by the trust check.
  local chunk, err = loadstring(content, '@' .. path)
  if chunk then
    loaded[id] = true
    local ok
    ok, err = pcall(chunk)
    if ok then
      return
    end
    loaded[id] = nil
  end
  vim.notify('[exrc] ' .. path .. '\n' .. tostring(err), vim.log.levels.ERROR)
end

function M.setup()
  local group = vim.api.nvim_create_augroup('Exrc', { clear = true })
  -- Native 'exrc' owns startup, including parent directories on 0.12.
  for _, path in ipairs(vim.fs.find('.nvim.lua', {
    upward = true, type = 'file', limit = math.huge,
  })) do
    loaded[key(path)] = true
  end
  vim.api.nvim_create_autocmd('DirChanged', {
    group = group,
    callback = function()
      if vim.v.vim_did_enter == 1 then
        source_project()
      end
    end,
  })
end

return M
