local M = {}

-- Each row contains a trigger, a searchable name and an LSP snippet body.
function M.templates(rows)
  local parse = require('luasnip').parser.parse_snippet
  local snippets = {}
  for _, row in ipairs(rows) do
    table.insert(snippets, parse({ trig = row[1], name = row[2] }, row[3]))
  end
  return snippets
end

function M.logs()
  local rows = {}
  for _, level in ipairs({ 'info', 'warn', 'error' }) do
    table.insert(rows, {
      'lg' .. level:sub(1, 1),
      'LG ' .. level,
      'LG.' .. level .. '("${1:description}"${2:, variables});',
    })
  end
  return M.templates(rows)
end

function M.pick()
  local ls = require('luasnip')
  local actions = require('telescope.actions')
  local state = require('telescope.actions.state')
  local api = vim.api
  local source = api.nvim_get_current_buf()
  local entries = {}
  for ft, snippets in pairs(ls.available(function(s) return s end)) do
    for _, snip in ipairs(snippets) do
      if not snip.hidden and not snip.regTrig then
        local label = ('%-14s %s  [%s]'):format(snip.trigger, snip.name, ft)
        table.insert(entries, { value = snip, display = label, ordinal = label })
      end
    end
  end
  table.sort(entries, function(a, b) return a.display < b.display end)

  require('telescope.pickers').new({ cache_picker = false }, {
    prompt_title = 'Snippets',
    finder = require('telescope.finders').new_table({
      results = entries,
      entry_maker = function(entry) return entry end,
    }),
    sorter = require('telescope.config').values.generic_sorter({}),
    previewer = require('telescope.previewers').new_buffer_previewer({
      title = 'Template',
      define_preview = function(self, entry)
        local lines = entry.value:get_docstring()
        if type(lines) == 'string' then lines = vim.split(lines, '\n') end
        api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, lines)
      end,
    }),
    attach_mappings = function(prompt)
      actions.select_default:replace(function()
        local entry = state.get_selected_entry()
        actions.close(prompt)
        if entry and api.nvim_get_current_buf() == source and vim.bo.modifiable then
          ls.snip_expand(entry.value)
        end
      end)
      return true
    end,
  }):find()
end

return M
