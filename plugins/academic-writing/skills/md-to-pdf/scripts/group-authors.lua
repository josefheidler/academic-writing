-- APA form for group authors in citations. The short name comes from the field
-- "shortauthor" of the .bib entry; citeproc itself ignores that field.
--   first citation:  (National Health Agency [NHA], 2020)   or   National Health Agency (NHA, 2020)
--   after that:      (NHA, 2025)                            or   NHA (2025)
-- Text that already says "National Health Agency (NHA)" counts as the first time. The count starts again at
-- the Introduction, because the abstract is read on its own.
-- A group author without the field keeps its full name everywhere, and so does the reference list.
-- Citeproc must run first.

local groups = {}
local names = {} -- the longest first: "National Health Agency Europe" before "National Health Agency"

local function words(text)
  local list = {}
  for word in text:gmatch("%S+") do list[#list + 1] = word end
  return list
end

-- The short name of each entry that has one, by citation key.
local function short_names(bib)
  local by_key = {}
  for start, key in bib:gmatch("()@%a+%s*{%s*([^,%s{}]+)%s*,") do
    local entry = bib:match("^@%a+%s*(%b{})", start)
    local field = entry and entry:lower():find("[,%s]shortauthor%s*=")
    if field then
      local value = entry:match("^.-=%s*(%b{})", field) or entry:match('^.-=%s*(%b"")', field)
      by_key[key] = value and (value:gsub('[{}"]', ""))
    end
  end
  return by_key
end

local function read_groups(meta)
  local paths = meta.bibliography
  if not paths then return end
  if pandoc.utils.type(paths) ~= "List" then paths = { paths } end
  for _, path in ipairs(paths) do
    path = pandoc.utils.stringify(path)
    -- Not io.open: on Windows it cannot open a path with a letter such as "ü".
    local found, bib = pcall(pandoc.system.read_file, path)
    if found and path:match("%.bib$") then
      local short = short_names(bib)
      if next(short) then
        for _, ref in ipairs(pandoc.read(bib, "biblatex").meta.references or {}) do
          local abbreviation = short[pandoc.utils.stringify(ref.id)]
          local author = ref.author and #ref.author == 1 and ref.author[1].literal
          if abbreviation and author then
            local name = pandoc.utils.stringify(author)
            groups[name] = groups[name] or { words = words(name), short = abbreviation }
          end
        end
      end
    end
  end
end

-- If the words of a name start at position i, return the position of the last
-- word, the punctuation before the first word and the text after the last word.
local function match_at(inlines, i, name_words)
  local at, prefix = i, ""
  for n, word in ipairs(name_words) do
    local el = inlines[at]
    if not el or el.t ~= "Str" then return nil end
    local text = el.text
    if n == 1 then
      prefix = text:match("^[%(%[]*")
      text = text:sub(#prefix + 1)
    end
    if n == #name_words then
      local suffix = text:sub(#word + 1)
      if text:sub(1, #word) ~= word or suffix:match("^[%w\128-\255]") then return nil end
      return at, prefix, suffix
    end
    if text ~= word then return nil end
    local gap = inlines[at + 1]
    if not gap or (gap.t ~= "Space" and gap.t ~= "SoftBreak") then return nil end
    at = at + 2
  end
end

local function shorten(content)
  local out = pandoc.List()
  local i = 1
  while i <= #content do
    local el, last = content[i], nil
    for _, name in ipairs(names) do
      local group = groups[name]
      local prefix, suffix
      last, prefix, suffix = match_at(content, i, group.words)
      if last then
        local year = content[last + 2]
        if group.seen then
          out:insert(pandoc.Str(prefix .. group.short .. suffix))
        elseif suffix == "" and year and year.t == "Str" and year.text:sub(1, 1) == "(" then
          out:extend({ pandoc.Str(prefix .. name), pandoc.Space(), pandoc.Str("(" .. group.short .. ","), pandoc.Space() })
          if #year.text > 1 then out:insert(pandoc.Str(year.text:sub(2))) end
          last = last + 2
        else
          out:insert(pandoc.Str(prefix .. name .. " [" .. group.short .. "]" .. suffix))
        end
        group.seen = true
        break
      end
    end
    if last then
      i = last + 1
    else
      if el.t == "Link" or el.t == "Span" then el.content = shorten(el.content) end
      out:insert(el)
      i = i + 1
    end
  end
  return out
end

local function read_inlines(inlines)
  for i, el in ipairs(inlines) do
    if el.t == "Cite" then
      el.content = shorten(el.content)
      inlines[i] = el
    else
      for _, group in pairs(groups) do
        local last = match_at(inlines, i, group.words)
        local after = last and inlines[last + 2]
        if after and after.t == "Str" and after.text:match("^[%(%[](.*)") then
          local short = after.text:sub(2, #group.short + 1)
          if short == group.short and not after.text:sub(#group.short + 2):match("^%w") then group.seen = true end
        end
      end
    end
  end
  return inlines
end

function Pandoc(doc)
  read_groups(doc.meta)
  if not next(groups) then return nil end
  for name in pairs(groups) do names[#names + 1] = name end
  table.sort(names, function(a, b) return #a > #b or (#a == #b and a < b) end)
  for i, block in ipairs(doc.blocks) do
    if block.t == "Header" and pandoc.utils.stringify(block):lower():match("^[%d%.%s]*introduction$") then
      for _, group in pairs(groups) do group.seen = false end
    end
    -- Top down, so that text and citations are met in reading order.
    doc.blocks[i] = block:walk({ traverse = "topdown", Inlines = read_inlines })
  end
  return doc
end
