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

return M
