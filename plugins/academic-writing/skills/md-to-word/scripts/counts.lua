-- Count the abstract, the main text, the figures and the tables.
-- Prints the counts, and writes them where the manuscript has a span of the class
-- "counts", for example on the title page:  **Length:** [counts]{.counts}
-- The main text is every section except those listed below. Citations count, as
-- they stand in the text. Headings, figures, tables and captions do not.
-- Characters include spaces. structure.lua must run first, because it sets the heading levels.

local not_main_text = {
  "highlights", "key points", "keywords", "key words", "abstract", "structured abstract", "references",
  "funding", "acknowledgements", "acknowledgments", "author contributions", "authors' contributions",
  "authors’ contributions", "contributions", "conflict of interest", "conflicts of interest",
  "competing interests", "declaration of interest", "declarations", "disclosure", "disclosures",
  "data availability", "data availability statement", "availability of data and materials",
  "ethics", "ethics statement", "ethics approval", "use of generative ai", "ai use", "abbreviations",
  "supplementary material", "supplementary materials", "supplementary information", "appendix", "appendices",
}
local skip = {}
for _, name in ipairs(not_main_text) do skip[name] = true end

local function grouped(n)
  local s = tostring(n)
  while true do
    local more, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
    s = more
    if k == 0 then return s end
  end
end

local function several(n, one, many)
  return (n == 0 and "no" or tostring(n)) .. " " .. (n == 1 and one or many)
end

local function measure(blocks)
  local words, characters = 0, 0
  local function add(el)
    -- A fixed space, as in "et al.", separates words too.
    local text = pandoc.utils.stringify(el):gsub("\u{A0}", " "):gsub("\u{202F}", " "):gsub("%s+", " ")
    for _ in text:gmatch("%S+") do words = words + 1 end
    characters = characters + pandoc.text.len(text)
  end
  local nothing = function() return {} end
  local prose = pandoc.Blocks(blocks):walk({ Figure = nothing, Table = nothing, Image = nothing, RawInline = nothing })
  prose:walk({ Para = add, Plain = add })
  return grouped(words) .. " words (" .. grouped(characters) .. " characters)"
end

function Pandoc(doc)
  local abstract, main = pandoc.List(), pandoc.List()
  local section
  for _, block in ipairs(doc.blocks) do
    if block.t == "Header" then
      if block.level == 1 then section = pandoc.utils.stringify(block):lower():gsub("^[%d%.%s]+", "") end
    elseif section == "abstract" or section == "structured abstract" then
      abstract:insert(block)
    elseif section and not skip[section] then
      main:insert(block)
    end
  end
  if doc.meta.abstract and #abstract == 0 then
    local value = doc.meta.abstract
    abstract = pandoc.utils.type(value) == "Blocks" and value or { pandoc.Plain(value) }
  end

  local figures, tables = 0, 0
  doc.blocks:walk({
    traverse = "topdown",
    Figure = function(el) figures = figures + 1 return el, false end,
    Image = function() figures = figures + 1 end,
    Table = function() tables = tables + 1 end,
  })

  local text = (#abstract > 0 and "abstract " .. measure(abstract) or "no abstract")
    .. ", main text " .. measure(main) .. ", " .. several(figures, "figure", "figures")
    .. ", " .. several(tables, "table", "tables")
  io.stderr:write("counts: " .. text .. "\n")
  return doc:walk({ Span = function(el)
    if el.classes:includes("counts") then return pandoc.Str(text) end
  end })
end
