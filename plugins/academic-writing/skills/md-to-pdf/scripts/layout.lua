-- Write the figures, the tables, the references and the first paragraph as calls to
-- the design (article.typ).
--
-- A figure wider than one column, and a table that needs the room, goes across both
-- columns at the top of a page; any other stays in its column, in the text. The author
-- can choose: {placement=top}, {placement=bottom} or {placement=column} on the image, or
-- on a div around the table. A table can also have {placement=continue}: it stays in its
-- column and runs on in the next one, for a table longer than the page.
--
-- Comments mark where each wide figure begins and ends ("// float 2 begin"), and where
-- one may stand ("// slot 14"), so that build-pdf.py can move a figure that would
-- otherwise land among the references.
-- Citeproc must run first.

local S = pandoc.utils.stringify
local COLUMN_CM = 8.2
local WIDE_TABLE = 52     -- characters in a table row that still fit one column
local out_dir = os.getenv("MD_TO_PDF_WORK")
local floats, in_column, images = 0, 0, 0

-- Citations are made already; write their text, not a Typst citation.
local function typst(blocks)
  local doc = pandoc.Pandoc(blocks):walk({ Cite = function(c) return c.content end })
  return (pandoc.write(doc, "typst"):gsub("%s+$", ""))
end

-- The word and the number that a caption opens with: "Figure", "1b". In "Figure 1A–C"
-- the letters name the panels of one figure, so the number is "1".
-- links.lua has the same function.
local function numbered(caption)
  local word, number, letter, rest = S(caption):match("^%s*(%a+%.?)[%s\u{00A0}]*(%d+)(%a?)(.*)$")
  if not word then return end
  if rest:match("^%s*%-%s*%a%f[%A]") or rest:match("^%s*\u{2013}%s*%a%f[%A]") or rest:match("^%s+and%s+%a%f[%A]")
    or rest:match("^%s*&%s*%a%f[%A]") or rest:match("^,%s*%a[,%.:]") or rest:match("^,%s*%a%s+and%s+%a%f[%A]") then letter = "" end
  return word, number .. letter
end

local labels = {}
local function label_of(caption)
  local word, number = numbered(caption)
  local kind = word and (word:match("^Fig") and "fig" or word == "Table" and "tab")
  if not kind then return "" end
  if labels[kind .. number] then
    io.stderr:write("warning: two captions start with " .. word .. " " .. number .. "\n")
    return ""
  end
  labels[kind .. number] = true
  return " <" .. kind .. "-" .. number .. ">"
end

-- A citation key can hold signs that Typst does not allow in a label, such as "/" or "+".
local function safe(id)
  return (id:gsub("[^%w_%-%.:\128-\255]", function(c) return string.format("_%02x", c:byte()) end))
end

-- A figure inside a box ("::: {.box}") is a figure like any other.
local function unpack_boxes(blocks)
  local out = pandoc.List()
  for _, b in ipairs(blocks) do
    local holds = false
    if b.t == "Div" and b.identifier ~= "refs" and not (b.content[1] and b.content[1].t == "Table") then
      b:walk({ Figure = function() holds = true end, Table = function() holds = true end })
    end
    if holds then
      for _, inner in ipairs(unpack_boxes(b.content)) do
        if inner.t == "Figure" and not inner.attributes.placement then inner.attributes.placement = b.attributes.placement end
        out:insert(inner)
      end
    else
      out:insert(b)
    end
  end
  return out
end

-- "Table 2", or else the start of the caption: the name in a message.
local function name_of(caption)
  local text = S(caption)
  local word, number = numbered(caption)
  return ((word and word .. " " .. number or pandoc.text.sub(text, 1, 40)):gsub('[\\"]', "\\%0"))
end

local function placed(placement, caption, body, is_table)
  local name = ", name: \"" .. name_of(caption) .. "\")[\n"
  if placement == "continue" then return pandoc.RawBlock("typst", "#continued[\n" .. body .. "\n]") end
  if placement == "column" then
    in_column = in_column + 1
    return pandoc.RawBlock("typst", "#in-column(id: " .. in_column .. (is_table and ", is-table: true" or "") .. name .. body .. "\n]")
  end
  floats = floats + 1
  return pandoc.RawBlock("typst", "// float " .. floats .. " begin\n#grid-float(" .. placement .. ", id: " .. floats
    .. name .. body .. "\n]\n// float " .. floats .. " end")
end

local function checked(placement, is_table)
  if placement and placement ~= "top" and placement ~= "bottom" and placement ~= "column"
    and not (is_table and placement == "continue") then
    error("placement is top, bottom or column" .. (is_table and " or continue" or "") .. ", not " .. placement)
  end
  return placement
end

-- Copy the image beside the Typst file, and give its width in cm when it is known.
local function fetch(img)
  local ok, _, data = pcall(pandoc.mediabag.fetch, img.src)
  if not ok or not data then error("the figure " .. img.src .. " does not exist or cannot be read") end
  local kind = img.src:lower():match("%.(%a+)$") or "png"
  if kind == "eps" then error("the PDF cannot show the figure " .. img.src .. "; use a PNG, JPG, SVG or PDF version of it") end
  images = images + 1
  local name = "figure-" .. images .. "." .. kind
  pandoc.system.write_file(out_dir .. "/" .. name, data)
  local sized, size = pcall(pandoc.image.size, data)
  return name, sized and size.dpi_horz and size.width / size.dpi_horz * 2.54 or nil
end

local function figure(fig)
  local img, extra
  fig:walk({ Image = function(el) if img then extra = true else img = el end end })
  if not img then return nil end
  if extra then error("a figure holds more than one image; make one image of them: " .. S(fig.caption.long):sub(1, 60)) end
  local name, cm = fetch(img)
  local placement = checked(img.attributes.placement or fig.attributes.placement)
  if not placement and (not cm or cm > 1.3 * COLUMN_CM) then placement = "top" end
  local width = img.attributes.width and img.attributes.width:match("^%d+%.?%d*%%$") or "100%"
  local alt = img.attributes.alt or ""
  local body = "#figure(image(\"" .. name .. "\", width: " .. width
    .. (alt ~= "" and ", alt: \"" .. alt:gsub('[\\"]', "\\%0") .. "\"" or "") .. "), caption: ["
    .. typst(fig.caption.long) .. "])" .. label_of(fig.caption.long)
  return placed(placement or "column", fig.caption.long, body)
end

-- The longest text of each column, in characters.
local function lengths(tbl)
  local longest = {}
  local function rows(list)
    for _, row in ipairs(list) do
      local column = 1
      for _, cell in ipairs(row.cells) do
        if cell.col_span == 1 then
          longest[column] = math.max(longest[column] or 3, pandoc.text.len(S(pandoc.Pandoc(cell.contents))))
        end
        column = column + cell.col_span
      end
    end
  end
  rows(tbl.head.rows)
  for _, body in ipairs(tbl.bodies) do rows(body.head); rows(body.body) end
  rows(tbl.foot.rows)
  return longest
end

-- To Typst, a cell that opens with "+ 4", "- 3" or "14. " is a list; "/ " and "= " mean something too.
local function escape_signs(tbl)
  local function rows(list)
    for _, row in ipairs(list) do
      for _, cell in ipairs(row.cells) do
        for _, b in ipairs(cell.contents) do
          local first = (b.t == "Plain" or b.t == "Para") and b.content[1]
          if first and first.t == "Str" and (first.text:match("^[%+%-/]$") or first.text:match("^=+$")) then
            b.content[1] = pandoc.RawInline("typst", "\\" .. first.text)
          elseif first and first.t == "Str" and first.text:match("^%d+%.$") then
            b.content[1] = pandoc.RawInline("typst", first.text:sub(1, -2) .. "\\.")
          end
        end
      end
    end
  end
  rows(tbl.head.rows)
  for _, body in ipairs(tbl.bodies) do rows(body.head); rows(body.body) end
  rows(tbl.foot.rows)
end

local function table_figure(tbl, notes, attributes)
  local longest, total, weights, sum = lengths(tbl), 0, {}, 0
  for i = 1, #tbl.colspecs do
    local n = longest[i] or 3
    total = total + n + 2
    weights[i] = math.min(math.max(n, 5), 45) + 2
    sum = sum + weights[i]
  end
  for i, spec in ipairs(tbl.colspecs) do tbl.colspecs[i] = { spec[1], weights[i] / sum } end
  local placement = checked(attributes.placement, true) or (total > WIDE_TABLE and "top" or "column")
  local caption = tbl.caption.long
  tbl.caption = pandoc.Caption()
  tbl.identifier = ""
  escape_signs(tbl)
  -- The writer wraps the table in a #figure of its own; keep the table only.
  local body, n = typst({ tbl }):gsub("^%s*#figure%(%s*(.-),%s*kind:%s*table%s*%)%s*$", "#%1")
  assert(n == 1, "layout.lua: this pandoc writes tables in a way that is not known here")
  local out = "#figure(kind: table, table-block(caption: [" .. typst(caption) .. "])[" .. body
  if #notes > 0 then out = out .. "\n#table-notes[" .. typst(notes) .. "]" end
  out = out .. "])" .. label_of(caption)
  return placed(placement, caption, out, true)
end

-- "Note. ..." straight under a table belongs to the table.
local function is_note(block)
  return block and block.t == "Para" and S(block):match("^Notes?[%.:]") ~= nil
end

-- Each entry is a block with its label, and tells where it starts (for the last page).
-- The number of a numbered style stands in a gutter of its own.
local function references(refs)
  local digits, numbers = 0, {}
  for i, div in ipairs(refs.content) do
    local first = div.content[1] and div.content[1].content and div.content[1].content[1]
    if first and first.t == "Span" and first.classes:includes("csl-left-margin") then
      numbers[i] = S(first):gsub("%s", "")
      digits = math.max(digits, #numbers[i])
    end
  end
  local out = pandoc.List({ pandoc.RawBlock("typst", "#references(digits: " .. digits .. ")[") })
  for i, div in ipairs(refs.content) do
    if numbers[i] then div.content[1].content:remove(1) end
    local call = "#ref-start(\"" .. div.identifier .. "\"" .. (numbers[i] and ", number: [" .. numbers[i] .. "]" or "") .. ")"
    div.content[1].content:insert(1, pandoc.RawInline("typst", call))
    out:insert(pandoc.RawBlock("typst", "#block["))
    out:extend(div.content)
    out:insert(pandoc.RawBlock("typst", "] <" .. div.identifier .. ">"))
  end
  out:insert(pandoc.RawBlock("typst", "]"))
  return out
end

-- The first paragraph opens with a large letter, if it is long enough to stand beside it.
local function first_letter(blocks)
  for i, b in ipairs(blocks) do
    if b.t == "Para" then
      local first = b.content[1]
      if first and first.t == "Str" and first.text:match("^%a") and pandoc.text.len(S(b)) > 250 then
        b.content:insert(1, pandoc.RawInline("typst", "#first-letter["))
        b.content:insert(pandoc.RawInline("typst", "]"))
        local nxt = blocks[i + 1]
        if nxt and nxt.t == "Para" then nxt.content:insert(1, pandoc.RawInline("typst", "#h(INDENT)")) end
      end
      return
    end
  end
end

function Pandoc(doc)
  doc.blocks = pandoc.Blocks(unpack_boxes(doc.blocks)):walk({
    Div = function(el) if el.identifier:match("^ref%-") then el.identifier = safe(el.identifier) return el end end,
    Link = function(el) if el.target:match("^#ref%-") then el.target = "#" .. safe(el.target:sub(2)) return el end end,
  })
  first_letter(doc.blocks)
  local out, slots, previous = pandoc.List(), 0, nil
  local i = 1
  while i <= #doc.blocks do
    local b = doc.blocks[i]
    local made
    if b.t == "Figure" then
      made = figure(b)
    elseif b.t == "Table" then
      local notes = pandoc.List()
      if is_note(doc.blocks[i + 1]) then notes:insert(doc.blocks[i + 1]); i = i + 1 end
      made = table_figure(b, notes, b.attributes)
    elseif b.t == "Div" and b.identifier == "refs" then
      out:extend(references(b))
      made = {}
    elseif b.t == "Div" and b.content[1] and b.content[1].t == "Table" then
      local notes = pandoc.List(b.content)
      local tbl = notes:remove(1)
      made = table_figure(tbl, notes, b.attributes)
    elseif b.t == "Header" and b.level >= 2 and previous and previous.t == "Header" and previous.level == b.level - 1 then
      -- A heading straight under its parent stands closer to it.
      made = pandoc.RawBlock("typst", "#heading(level: " .. b.level .. ", supplement: [after-heading])["
        .. typst({ pandoc.Plain(b.content) }) .. "]")
    end
    if not made and (b.t == "Para" or b.t == "Header") and not (previous and previous.t == "Header") then
      slots = slots + 1
      out:insert(pandoc.RawBlock("typst", "// slot " .. slots))
    end
    if made then
      if made.t then out:insert(made) end
    else
      out:insert(b)
    end
    previous = b
    i = i + 1
  end
  -- A figure or a table inside a list or a quote stays there.
  local function here(el) el.attributes.placement = el.attributes.placement or "column" return el end
  doc.blocks = pandoc.Blocks(out):walk({
    Figure = function(fig) return figure(here(fig)) end,
    Table = function(tbl) return table_figure(tbl, {}, here(tbl).attributes) end,
  })
  -- The images that are left stand inside the text, or have no caption.
  doc.blocks = doc.blocks:walk({ Image = function(img) img.src = fetch(img) return img end })
  return doc
end
