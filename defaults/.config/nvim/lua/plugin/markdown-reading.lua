local api = vim.api
local M = {}
local ns = api.nvim_create_namespace('markdown-reading')

local options = {
  number = false, relativenumber = false, cursorline = false,
  list = false, spell = false, signcolumn = 'no', foldcolumn = '0',
  wrap = true, linebreak = true, breakindent = true, breakindentopt = 'list:-1',
}

local function renderer()
  local ok, plugin = pcall(require, 'render-markdown')
  if ok then return plugin end
  vim.notify('Install render-markdown.nvim with :Lazy install', vim.log.levels.WARN)
end

local function set_rendered(plugin, enabled)
  local buf = api.nvim_get_current_buf()
  if plugin.get(buf) == enabled then return end
  if enabled then
    for _, win in ipairs(vim.fn.win_findbuf(buf)) do
      local wo = vim.wo[win][0]
      vim.w[win]['md_conceal_' .. buf] = { wo.conceallevel, wo.concealcursor }
    end
  end
  plugin.set_buf(enabled)
  if not enabled then
    -- The renderer schedules its default conceal settings for the next tick.
    vim.schedule(function()
      if not api.nvim_buf_is_valid(buf) or plugin.get(buf) then return end
      for _, win in ipairs(vim.fn.win_findbuf(buf)) do
        local old = vim.w[win]['md_conceal_' .. buf]
        if old then
          vim.wo[win][0].conceallevel, vim.wo[win][0].concealcursor = old[1], old[2]
          vim.w[win]['md_conceal_' .. buf] = nil
        end
      end
    end)
  end
end

function M.render()
  local plugin = renderer()
  if plugin then set_rendered(plugin, not plugin.get(api.nvim_get_current_buf())) end
end

-- Window settings stay local to this view. Render-markdown decorations are
-- buffer-wide, so remember their previous state until the last reader leaves.
function M.read(enable)
  local key = 'markdown_reading_' .. api.nvim_get_current_buf()
  local saved = vim.w[key]
  if enable == nil then enable = not saved end
  if enable == (saved ~= nil) then return end
  local wo = vim.wo[0][0]
  if enable then
    saved = {}
    for name, value in pairs(options) do
      saved[name] = wo[name]
      wo[name] = value
    end
    vim.w[key] = saved
    local plugin = renderer()
    if plugin and vim.b.read_rendered == nil then
      vim.b.read_rendered = plugin.get(api.nvim_get_current_buf())
      set_rendered(plugin, true)
    end
  else
    for name, value in pairs(saved) do wo[name] = value end
    vim.w[key] = nil
    for _, win in ipairs(vim.fn.win_findbuf(api.nvim_get_current_buf())) do
      if vim.w[win][key] then return end
    end
    if vim.b.read_rendered ~= nil then
      set_rendered(require('render-markdown'), vim.b.read_rendered)
      vim.b.read_rendered = nil
    end
  end
end

local function highlights()
  local fg = api.nvim_get_hl(0, { name = 'Normal', link = false }).fg or 0x999999
  local target = vim.o.background == 'dark' and 255 or 0
  local function channel(shift)
    local v = bit.band(bit.rshift(fg, shift), 255)
    return math.floor(v + (target - v) * 0.4)
  end
  api.nvim_set_hl(0, 'MarkdownWordStart', {
    fg = string.format('#%02x%02x%02x', channel(16), channel(8), channel(0)),
  })
  api.nvim_set_hl(0, 'MarkdownLabel', { bold = true })
end

local function mark(buf, row, first, last, group)
  api.nvim_buf_set_extmark(buf, ns, row, first, {
    end_col = last, ephemeral = true, hl_group = group, hl_mode = 'combine',
  })
end

local labels = { important = true, warning = true, recommendation = true,
  alternative = true, note = true, tip = true, caution = true }

-- Use the Markdown syntax tree for block boundaries even when the opening
-- fence is far above the visible range. Skip lines without parsed prose.
local function decorate(buf, row, line, words, structure)
  local col = line:find('%a')
  if not col then return end
  local node = vim.treesitter.get_node({ bufnr = buf, pos = { row, col - 1 } })
  if not node or node:type() ~= 'inline' then return end
  local prose = line:gsub('`+.-`+', function(s) return (' '):rep(#s) end)
    :gsub('%a+://%S+', function(s) return (' '):rep(#s) end)
    :gsub('%]%b()', function(s) return (' '):rep(#s) end)
  for start, word in prose:gmatch('()(%a+)') do
    local first = start - 1
    if structure and labels[word:lower()] and prose:sub(1, first):match('^[%s>*_%-]*$') then
      mark(buf, row, first, first + #word, 'MarkdownLabel')
    elseif words and #word >= 4 then
      mark(buf, row, first, first + math.floor(#word * 0.35 + 0.5), 'MarkdownWordStart')
    end
  end
end

function M.toggle(key)
  vim.b[key] = not vim.b[key]
  vim.cmd.redraw({ bang = true })
end

highlights()
api.nvim_create_autocmd('WinClosed', {
  callback = function(event)
    local win = tonumber(event.match)
    if api.nvim_win_is_valid(win) and vim.w[win]['markdown_reading_' .. api.nvim_win_get_buf(win)] then
      api.nvim_win_call(win, function() M.read(false) end)
    end
  end,
})
api.nvim_create_autocmd('ColorScheme', { callback = highlights })
api.nvim_set_decoration_provider(ns, {
  on_win = function(_, _, buf)
    return vim.bo[buf].filetype == 'markdown'
      and (vim.b[buf].md_words or vim.b[buf].md_labels or false)
      and vim.treesitter.highlighter.active[buf] ~= nil
  end,
  on_range = function(_, _, buf, first, _, last, end_col)
    local stop = end_col == 0 and last or last + 1
    local words, structure = vim.b[buf].md_words, vim.b[buf].md_labels
    for i, line in ipairs(api.nvim_buf_get_lines(buf, first, stop, false)) do
      decorate(buf, first + i - 1, line, words, structure)
    end
    return stop
  end,
})

return M
