local M = { draft = '## Draft <!-- ai:draft -->' }
local api, fn = vim.api, vim.fn
local ns = api.nvim_create_namespace('conversation-positions')
local reading = require('plugin.markdown-reading')

-- Only our own turn headings have these suffixes. The entire message body
-- stays ordinary Markdown, including # headings, lists and fenced examples.
local function kind(line)
  if line == M.draft then return 'draft' end
  return line:match('^## .+ <!%-%- ai:(%a+) %-%->$')
end

function M.sections(buf)
  local parts, fence = {}
  for i, line in ipairs(api.nvim_buf_get_lines(buf or 0, 0, -1, false)) do
    if fence then
      if line:match('^ ? ? ?' .. fence .. fence:sub(1, 1) .. '*%s*$') then fence = nil end
    else
      fence = line:match('^ ? ? ?(```+)') or line:match('^ ? ? ?(~~~+)')
    end
    local role = not fence and kind(line)
    if role == 'draft' or role == 'reply' or role == 'prompt' then
      parts[#parts + 1] = { role = role, line = i, title = line:match('^## (.-) <!') }
    end
  end
  return parts
end

-- Zero-based start, exclusive end (the lines between turn headers).
function M.bounds(buf)
  local parts = M.sections(buf)
  if not parts[1] or parts[1].role ~= 'draft' then return end
  if parts[2] and parts[2].role ~= 'reply' then return end
  for i = 2, #parts do
    if parts[i].role == 'draft' then return end
  end
  return parts[1].line, parts[2] and parts[2].line - 1 or api.nvim_buf_line_count(buf)
end

local function remember(id, pos)
  pos = pos or api.nvim_win_get_cursor(0)
  api.nvim_buf_set_extmark(0, ns, pos[1] - 1, pos[2], { id = id, right_gravity = true })
end

local function recall(id)
  local mark = api.nvim_buf_get_extmark_by_id(0, ns, id, {})
  if mark[1] then return { mark[1] + 1, mark[2] } end
end

local function jump(pos)
  vim.cmd("normal! m'")
  api.nvim_win_set_cursor(0, pos)
  vim.cmd('normal! zvzz')
end

function M.bookmark()
  remember(1)
  vim.b.ai_drafting = true
  vim.notify('Draft position saved')
end

function M.swap()
  local first, last = M.bounds(0)
  local row = fn.line('.')
  local drafting = vim.b.ai_drafting
  if first then
    drafting = row >= first and row <= last
  elseif not recall(1) then
    -- Existing notes can use the user's "## Response X" convention.
    local response = fn.search([[^##\c\s\+response\>]], 'bnWc')
    if response <= 1 then return vim.notify('Set the draft position with <leader>ab first') end
    local changed = fn.line("'.")
    remember(1, { changed > 0 and changed < response and changed or response - 1, 0 })
    drafting = false
  elseif not recall(2) then
    drafting = false
  end
  local dest = recall(drafting and 2 or 1)
  if not dest and first then
    if drafting and last < api.nvim_buf_line_count(0) then
      dest = { math.min(last + 3, api.nvim_buf_line_count(0)), 0 }
    elseif not drafting then
      dest = { math.min(first + 2, last), 0 }
    end
  end
  if not dest then return vim.notify('No reading position yet') end
  remember(drafting and 1 or 2)
  vim.b.ai_drafting = not drafting
  if not vim.b.ai_manual_reading then reading.read(drafting) end
  jump(dest)
end

function M.auto_read()
  vim.b.ai_manual_reading = not vim.b.ai_manual_reading
  vim.notify(vim.b.ai_manual_reading and 'Manual reading mode' or 'Follow draft and reply automatically')
end

function M.move(role, direction)
  local row, dest = fn.line('.')
  for _, part in ipairs(M.sections()) do
    if part.role == role and (part.line - row) * direction > 0 then
      dest = part.line
      if direction == 1 then break end
    end
  end
  if dest then jump({ dest, 0 }) end
end

local function preview(start, last)
  for i = start + 1, math.min(last, start + 8) do
    local s = vim.trim(fn.getline(i))
    if s ~= '' then return fn.strcharpart(s, 0, 90) end
  end
  return ''
end

function M.outline(questions)
  local items, parts = {}, M.sections()
  local buf = api.nvim_get_current_buf()
  for i, part in ipairs(parts) do
    if not questions or part.role == 'prompt' then
      local last = parts[i + 1] and parts[i + 1].line - 1 or fn.line('$')
      part.label = part.title .. '   ' .. preview(part.line, last)
      items[#items + 1] = part
    end
  end
  if #items == 0 then return vim.notify('No matching turns') end
  local function select(item)
    if item and buf == api.nvim_get_current_buf() then jump({ item.line, 0 }) end
  end
  local title = questions and 'Questions' or 'Conversation'
  -- The config's vim.ui.select uses Telescope when available.
  vim.ui.select(items, { prompt = title, format_item = function(item) return item.label end }, select)
end

function M.fold(lnum)
  if kind(fn.getline(lnum)) then
    local cache = M.fold_cache
    if not cache or cache.buf ~= api.nvim_get_current_buf() or cache.tick ~= vim.b.changedtick then
      cache = { buf = api.nvim_get_current_buf(), tick = vim.b.changedtick }
      for _, part in ipairs(M.sections()) do
        cache[part.line] = part.role == 'draft' and 0 or '>1'
      end
      M.fold_cache = cache
    end
    return cache[lnum] or '='
  end
  return '='
end

function M.foldtext()
  local start, last = vim.v.foldstart, vim.v.foldend
  return ('  %s   %s   (%d lines)'):format(fn.getline(start):match('^## (.-) <!') or '',
    preview(start, last), last - start + 1)
end

function M.folds()
  local wo = vim.wo[0][0]
  local key = 'ai_folds_' .. api.nvim_get_current_buf()
  local saved = vim.w[key]
  if saved then
    wo.foldexpr, wo.foldtext, wo.foldmethod = saved.foldexpr, saved.foldtext, saved.foldmethod
    wo.foldlevel, wo.foldenable = saved.foldlevel, saved.foldenable
    vim.w[key] = nil
    return
  end
  if #M.sections() == 0 then return vim.notify('No conversation headers') end
  vim.w[key] = { foldmethod = wo.foldmethod, foldexpr = wo.foldexpr,
    foldtext = wo.foldtext, foldenable = wo.foldenable, foldlevel = wo.foldlevel }
  wo.foldexpr = "v:lua.require'plugin.ai.conversation'.fold(v:lnum)"
  wo.foldtext = "v:lua.require'plugin.ai.conversation'.foldtext()"
  wo.foldmethod, wo.foldenable, wo.foldlevel = 'expr', true, 0
end

function M.leave(event)
  local buf = api.nvim_get_current_buf()
  if event and event.buf ~= buf then return end
  reading.read(false)
  if vim.w['ai_folds_' .. buf] then M.folds() end
end

-- A normal send promotes the draft in place. A visual send keeps the
-- original selection and draft intact and inserts a snapshot of the selection.
function M.insert(buf, prompt, reply, provider, stamp, visual)
  local first, last = M.bounds(buf)
  assert(first or visual, 'Missing conversation draft')
  local lines = {}
  if not first or not visual then
    if not first then lines[1] = '' end
    vim.list_extend(lines, { M.draft, '', '', '' })
  end
  local reply_line = #lines + 1
  vim.list_extend(lines, { '## ' .. provider .. ' · ' .. stamp .. ' <!-- ai:reply -->', '' })
  vim.list_extend(lines, vim.split(reply, '\n', { plain = true }))
  vim.list_extend(lines, { '', '## Me · ' .. stamp .. ' <!-- ai:prompt -->' })
  local offset = first and first - 1 or api.nvim_buf_line_count(buf)
  if visual then
    offset = last or offset
    vim.list_extend(lines, { '' })
    vim.list_extend(lines, vim.split(prompt, '\n', { plain = true }))
    lines[#lines + 1] = ''
  end
  api.nvim_buf_set_lines(buf, offset, visual and offset or first, true, lines)
  api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  local row = offset + reply_line + 1
  api.nvim_buf_set_extmark(buf, ns, row, 0, { id = 2 })
  return row + 1
end

return M
