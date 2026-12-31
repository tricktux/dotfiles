-- Run inside Pandoc so its Markdown parser handles front matter, title
-- blocks, formatted headings and code fences. Avoid adding a visible title.
local function text(value)
  if value then
    local s = pandoc.utils.stringify(value)
    if s:find('%S') then return s end
  end
end

function Pandoc(doc)
  if text(doc.meta.pagetitle) then return end
  doc.meta.pagetitle = nil
  if text(doc.meta.title) then return doc end

  for _, block in ipairs(doc.blocks) do
    if block.t == 'Header' then
      local heading = text(block.content)
      if heading then
        doc.meta.pagetitle = heading
        return doc
      end
    end
  end
  local filename = pandoc.path.filename(PANDOC_STATE.output_file)
  doc.meta.pagetitle = pandoc.path.split_extension(filename)
  return doc
end
