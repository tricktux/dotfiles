-- The Makefile owns container creation, authentication and all filesystem mounts.
-- Address a running sandbox by ID so a replaced name cannot redirect a prompt.
local M = {}
local api = vim.api
local selected = {}

function M.enabled()
  if vim.fn.has('win32') == 1 then return false end
  local backend = vim.g.ai_codex_backend or 'podman'
  assert(backend == 'podman' or backend == 'native', 'Unknown ai_codex_backend')
  return backend == 'podman'
end

local function target(info)
  local id = info.Id or info.ID
  if type(id) ~= 'string' or not id:match('^%x+$') or not info.State.Running then return end
  local name = info.Name:gsub('^/', '')
  local source, ram
  for _, mount in ipairs(type(info.Mounts) == 'table' and info.Mounts or {}) do
    if mount.Destination == '/workspace' then
      if mount.Type == 'bind' then source = mount.Source end
      ram = mount.Type == 'tmpfs'
    end
  end
  local tmpfs = type(info.HostConfig) == 'table' and info.HostConfig.Tmpfs
  if source and source:sub(1, 1) == '/' then
    return { id = id, key = source, label = source .. ' · ' .. name }
  end
  if name == 'codex-box' and (ram or (type(tmpfs) == 'table' and tmpfs['/workspace'])) then
    -- up-ram copies files and doesn't retain the host source path.
    return { id = id, key = 'ram:' .. id, label = 'RAM · codex-box' }
  end
end

-- Never archive inspect output: it can include the container environment.
local function query(args, callback)
  local ok, err = pcall(vim.system, args, { text = true, timeout = 5000 },
    vim.schedule_wrap(function(result)
      if result.code ~= 0 or result.signal ~= 0 then
        return callback(nil, 'Podman lookup failed. ' .. vim.trim(result.stderr or ''))
      end
      callback(result.stdout)
    end))
  if not ok then callback(nil, 'Could not start Podman. ' .. tostring(err)) end
end

local function discover(done)
  local image = vim.g.ai_codex_image or 'codex-sandbox:latest'
  query({ 'podman', 'ps', '--quiet', '--no-trunc', '--filter', 'ancestor=' .. image },
    function(output, err)
      if err then return done(nil, err) end
      local args = { 'podman', 'container', 'inspect' }
      for id in output:gmatch('%S+') do
        if not id:match('^%x+$') then return done(nil, 'Unexpected Podman container ID') end
        args[#args + 1] = id
      end
      if #args == 3 then return done({}) end
      query(args, function(json, failure)
        if failure then return done(nil, failure) end
        local ok, infos = pcall(vim.json.decode, json)
        if not ok or type(infos) ~= 'table' then return done(nil, 'Invalid Podman inspect output') end
        local choices = {}
        for _, info in ipairs(infos) do
          local valid, item = pcall(target, info)
          if not valid then return done(nil, 'Unexpected container information from Podman') end
          if item then choices[#choices + 1] = item end
        end
        table.sort(choices, function(a, b) return a.label < b.label end)
        done(choices)
      end)
    end)
end

function M.remember(ctx)
  selected[ctx.project] = ctx.workspace
  vim.b[ctx.buf].ai_workspace = ctx.workspace
end

function M.preferred(ctx)
  return ctx.workspace or selected[ctx.project]
end

function M.resolve(ctx, choose, done)
  local preferred = M.preferred(ctx)
  if preferred and type(preferred) ~= 'string' then return done(nil, 'Invalid saved Codex workspace') end
  local function use(item)
    if not item then return done() end
    ctx.workspace, ctx.container = item.key, item.id
    done(item.label .. ' · ' .. item.id:sub(1, 12))
  end
  discover(function(choices, err)
    if ctx.cancelled then return end
    if err then return done(nil, err) end
    if #choices == 0 then
      return done(nil, 'No running Codex sandbox. Start make codex-direct PROJECT=/path/to/repo and keep it open.')
    end
    if preferred and not choose then
      local matches = vim.tbl_filter(function(item) return item.key == preferred end, choices)
      if #matches == 0 then
        return done(nil, 'Codex workspace unavailable: ' .. preferred .. '. Check Space aC before retrying.')
      end
      if #matches == 1 then return use(matches[1]) end
      choices = matches
    end
    if api.nvim_get_current_buf() ~= ctx.buf then return done(nil, 'Return to your note and retry') end
    vim.ui.select(choices, {
      prompt = 'Codex workspace for ' .. ctx.project,
      format_item = function(item) return item.label .. ' · ' .. item.id:sub(1, 12) end,
    }, function(item)
      if item and ctx.session and ctx.workspace and ctx.workspace ~= item.key
          and not (ctx.workspace:match('^ram:') and item.key:match('^ram:')) then
        return done(nil, 'That session belongs to another workspace. Start a new conversation with Space an.')
      end
      use(item)
    end)
  end)
end

function M.command(id, terminal)
  return { 'podman', 'exec', terminal and '-it' or '-i', '-w', '/workspace', id, 'codex' }
end

return M
