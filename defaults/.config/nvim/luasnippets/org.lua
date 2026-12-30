local date = '$CURRENT_YEAR-$CURRENT_MONTH-$CURRENT_DATE $CURRENT_DAY_NAME_SHORT'
local created = '[' .. date .. ' $CURRENT_HOUR:$CURRENT_MINUTE]'
local function todo(stars, kind, description)
  return stars .. ' TODO ' .. description .. '\n  ' .. kind .. ': <' .. date .. '>\n  ' .. created
end

local rows = {}
for level = 1, 5 do
  local stars = string.rep('*', level)
  for _, kind in ipairs({ 'DEADLINE', 'SCHEDULED' }) do
    table.insert(rows, {
      string.rep(kind == 'DEADLINE' and 'd' or 't', level),
      kind .. ' level ' .. level,
      todo(stars, kind, '${1:description}'),
    })
  end
end
table.insert(rows, { 'tc', 'Schedule with choice of level', todo('${1|*,**,***|}', 'SCHEDULED', '${2:description}') })
return require('plugin.snippets').templates(rows)
