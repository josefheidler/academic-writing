-- HTML tags in the manuscript, such as 10<sup>-3</sup>. Word and Typst know no HTML, so
-- pandoc would drop the tags and change what the text says. The usual ones become real
-- formatting. An image or a table in HTML stops the build, because it would be lost.
-- For any other tag the text stays, and a warning names the tag. Comments are left alone.
-- Runs first. md-to-word and md-to-pdf each carry a copy of this file.

local MAKE = {
  sup = pandoc.Superscript, sub = pandoc.Subscript,
  b = pandoc.Strong, strong = pandoc.Strong, i = pandoc.Emph, em = pandoc.Emph,
}
local unknown, listed = {}, {}

-- "</sup>" gives "sup" and true; nil for a comment.
local function tag_of(el)
  if el.format ~= "html" then return end
  local slash, name = el.text:match("^%s*<(/?)%s*(%a%w*)")
  if name then return name:lower(), slash == "/" end
end

local function check(name, text)
  if name == "img" or name == "table" then
    io.stderr:write("The manuscript has an " .. (name == "img" and "image" or "HTML table") .. " that would be lost: "
      .. text:sub(1, 80) .. "\n  -> write it in Markdown, as "
      .. (name == "img" and "![**Figure 1.** Caption.](figure.png)" or "a table with | between the cells") .. "\n")
    os.exit(1)
  end
  if not unknown[name] then
    unknown[name] = true
    listed[#listed + 1] = "<" .. name .. ">"
  end
end

local function Inlines(inlines)
  local open, out = {}, pandoc.Inlines({}) -- open: the tags that wait for their end
  for _, el in ipairs(inlines) do
    local name, closes
    if el.t == "RawInline" then name, closes = tag_of(el) end
    if name == "br" then
      out:insert(pandoc.LineBreak())
    elseif name and MAKE[name] and not closes then
      open[#open + 1] = { name = name, before = out, tag = el }
      out = pandoc.Inlines({})
    elseif name and MAKE[name] and #open > 0 and open[#open].name == name then
      local start = table.remove(open)
      start.before:insert(MAKE[name](out))
      out = start.before
    else
      if name then check(name, el.text) end
      out:insert(el)
    end
  end
  while #open > 0 do -- a tag with no end
    local start = table.remove(open)
    check(start.name, start.tag.text)
    start.before:extend(out)
    out = start.before
  end
  return out
end

local function RawBlock(el)
  local name = tag_of(el)
  if name then check(name, el.text) end
end

function Pandoc(doc)
  doc = doc:walk({ Inlines = Inlines, RawBlock = RawBlock })
  if #listed > 0 then
    io.stderr:write("warning: HTML tags without effect, their text stays: " .. table.concat(listed, ", ") .. "\n")
  end
  return doc
end
