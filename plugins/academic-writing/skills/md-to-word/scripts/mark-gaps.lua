-- Highlight the gaps that nobody marked: XX or longer, TODO, TBD and FIXME.
-- A gap inside [...]{.mark} is yellow already. A lone X stays as it is, because it is often real text.

local function is_gap(text)
  for word in text:gmatch("%w+") do
    if word:match("^XX+$") or word == "TODO" or word == "TBD" or word == "FIXME" then return true end
  end
  return false
end

function Pandoc(doc)
  return doc:walk({
    traverse = "topdown",
    Span = function(el) if el.classes:includes("mark") then return el, false end end,
    Str = function(el)
      if is_gap(el.text) then return pandoc.Span({ el }, pandoc.Attr("", { "mark" })), false end
    end,
  })
end
