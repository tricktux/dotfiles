-- Group parsed blocks by reserved turn markers. A model's headings remain
-- ordinary headings inside the details element for that turn.
function Pandoc(doc)
  local blocks, opened, links = pandoc.List(), false, pandoc.List()
  for _, block in ipairs(doc.blocks) do
    local marker = block.t == 'Header' and block.level == 2 and block.content[#block.content]
    local role = marker and marker.t == 'RawInline' and marker.text:match('^<!%-%- ai:(%a+) %-%->$')
    if role == 'draft' or role == 'prompt' or role == 'reply' then
      if opened then blocks:insert(pandoc.RawBlock('html', '</details>')) end
      opened = true
      block.content:remove(#block.content)
      links:insert({ pandoc.Plain({ pandoc.Link(block.content, '#' .. block.identifier) }) })
      blocks:insert(pandoc.RawBlock('html', '<details open class="' .. role .. '" id="' ..
        block.identifier:gsub('&', '&amp;'):gsub('"', '&quot;'):gsub('<', '&lt;') .. '"><summary>'))
      blocks:insert(pandoc.Plain(block.content))
      blocks:insert(pandoc.RawBlock('html', '</summary>'))
    else
      if block.t == 'Header' and opened then block.classes:insert('unlisted') end
      blocks:insert(block)
    end
  end
  if opened then
    blocks:insert(pandoc.RawBlock('html', '</details>'))
    blocks:insert(1, pandoc.Div({ pandoc.BulletList(links) }, { class = 'turns' }))
    doc.blocks = blocks
    return doc
  end
end
