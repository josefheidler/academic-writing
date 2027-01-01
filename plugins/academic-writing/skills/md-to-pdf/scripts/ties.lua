-- What must not split at the end of a line, tied with a no-break space: a number and
-- its unit ("5 km"), a relation and its values ("n = 31"), and "et al.".
-- The reference list stays as it is. Citeproc must run first.

local NBSP = "\u{00A0}"
local UNITS = {
  "g", "mg", "kg", "Hz", "mm", "cm", "m", "km", "km/h", "ms", "s", "min", "h", "hr", "hours", "days", "weeks",
  "years", "W", "rpm", "MET", "METs", "ml", "l", "kcal", "kJ",
}
local RELATIONS = { ["="] = true, ["±"] = true, ["<"] = true, [">"] = true, ["≤"] = true, ["≥"] = true, ["×"] = true }

local function is_unit(text)
  for _, unit in ipairs(UNITS) do
    if text:sub(1, #unit) == unit and text:sub(#unit + 1):match("^[%.,;:%)%]]*$") then return true end
  end
  return false
end

local function tie(inlines)
  for i = 2, #inlines - 1 do
    local a, b = inlines[i - 1], inlines[i + 1]
    if inlines[i].t == "Space" and a.t == "Str" and b.t == "Str" then
      if (a.text:match("%d$") and is_unit(b.text)) or RELATIONS[a.text] or RELATIONS[b.text]
        or (a.text:match("^%(?et$") and b.text:match("^al%.")) then
        inlines[i] = pandoc.Str(NBSP)
      end
    end
  end
  return inlines
end

local function tie_meta(value)
  local kind = pandoc.utils.type(value)
  if kind == "Inlines" then return tie(value) end
  if kind == "List" or kind == "table" then
    for key, item in pairs(value) do value[key] = tie_meta(item) end
  end
  return value
end

function Pandoc(doc)
  for _, key in ipairs({ "title", "key-points", "abstract-parts" }) do
    if doc.meta[key] then doc.meta[key] = tie_meta(doc.meta[key]) end
  end
  doc.blocks = doc.blocks:walk({
    traverse = "topdown",
    Div = function(el) if el.identifier == "refs" then return el, false end end,
    Inlines = tie,
  })
  return doc
end
