-- "Figure 1A" and "Table 2" in the text become links to that figure or table. Its
-- number is the one its caption opens with. Runs before layout.lua, which sets the
-- labels. Says so when the text names a figure that the paper does not have, or
-- never names one that it has.

local S = pandoc.utils.stringify
local KINDS = { Figure = "fig", Figures = "fig", ["Fig."] = "fig", ["Figs."] = "fig", Table = "tab", Tables = "tab" }
local NAMES = { fig = "Figure", tab = "Table" }
local exists, order, named, missing = {}, {}, {}, {}

-- The word and the number that a caption opens with: "Figure", "1b". In "Figure 1A–C"
-- the letters name the panels of one figure, so the number is "1".
-- layout.lua has the same function.
local function numbered(caption)
  local word, number, letter, rest = S(caption):match("^%s*(%a+%.?)[%s\u{00A0}]*(%d+)(%a?)(.*)$")
  if not word then return end
  if rest:match("^%s*%-%s*%a%f[%A]") or rest:match("^%s*\u{2013}%s*%a%f[%A]") or rest:match("^%s+and%s+%a%f[%A]")
    or rest:match("^%s*&%s*%a%f[%A]") or rest:match("^,%s*%a[,%.:]") or rest:match("^,%s*%a%s+and%s+%a%f[%A]") then letter = "" end
  return word, number .. letter
end

local function note(caption)
  local word, number = numbered(caption)
  local kind = word and KINDS[word]
  if kind then
    exists[kind .. "-" .. number] = true
    order[#order + 1] = kind .. "-" .. number
  end
end

-- "Figure 1b" goes to the caption "Figure 1b", or else to "Figure 1", where b is a panel.
local function link(kind, number, panel, text)
  local id = kind .. "-" .. number
  if exists[id .. panel] then id = id .. panel elseif not exists[id] and exists[id .. "a"] then id = id .. "a" end
  if exists[id] then
    named[id] = true
    return pandoc.RawInline("typst", "#link(<" .. id .. ">)[" .. text .. "]")
  end
  missing[NAMES[kind] .. " " .. number] = true
end

local function link_all(inlines)
  local i = 1
  while i <= #inlines - 2 do
    local a, gap, b = inlines[i], inlines[i + 1], inlines[i + 2]
    local before = inlines[i - 2]
    local elsewhere = before and before.t == "Str"
      and (before.text:match("[Ss]upplementa") or before.text:match("[Aa]ppendix") or before.text:match("[Oo]nline"))
    if a.t == "Str" and b.t == "Str" and (gap.t == "Space" or gap.t == "SoftBreak") and not elsewhere then
      local open, word = a.text:match("^([%(%[]*)(%a+%.?)$")
      local number, panel, rest = b.text:match("^(%d+)([A-Za-z]?)(.*)$")
      local kind = word and KINDS[word]
      if kind and number and not rest:match("^%w") then
        local made = link(kind, number, panel, word .. "~" .. number .. panel)
        if made then
          inlines[i] = pandoc.Str(open)
          inlines[i + 1] = made
          inlines[i + 2] = pandoc.Str(rest)
        end
        -- "Figures 1 and 2", "Figures 1, 2 and 3"
        local j, last = i + 2, rest
        while word:match("s%.?$") and inlines[j + 2] do
          local nxt, value = inlines[j + 2], nil
          if inlines[j + 1].t ~= "Space" or nxt.t ~= "Str" then break end
          if nxt.text == "and" or nxt.text == "to" or nxt.text == "&" then
            j, last = j + 2, ","
          elseif last == "," then
            value, panel, rest = nxt.text:match("^(%d+)([A-Za-z]?)(%p*)$")
            if not value then break end
            made = link(kind, value, panel, value .. panel)
            if made then
              inlines[j + 2] = made
              inlines:insert(j + 3, pandoc.Str(rest))
              j = j + 1
            end
            j, last = j + 2, rest
          else
            break
          end
        end
      end
    end
    i = i + 1
  end
  return inlines
end

function Pandoc(doc)
  doc.blocks:walk({
    Figure = function(el) note(el.caption.long) end,
    Table = function(el) note(el.caption.long) end,
  })
  doc.blocks = doc.blocks:walk({
    traverse = "topdown",
    Figure = function(el) return el, false end,
    Table = function(el) return el, false end,
    Div = function(el) if el.identifier == "refs" then return el, false end end,
    Cite = function(el) return el, false end,
    Inlines = link_all,
  })
  for name in pairs(missing) do io.stderr:write("warning: the text names " .. name .. ", but no caption starts with it\n") end
  for _, id in ipairs(order) do
    if not named[id] then
      io.stderr:write("warning: the text never names " .. NAMES[id:sub(1, 3)] .. " " .. id:sub(5) .. "\n")
    end
  end
  return doc
end
