-- Read the plain manuscript (the form that md-to-word uses too) into the fields of
-- the design: the title page, the highlights, the abstract and the keywords.
-- Runs after html.lua and before citeproc, so that citations in those parts are made as well.
-- What is not filled in, that is empty or nothing but [...]{.mark} gaps, stays out
-- of the PDF and is named on stderr. A gap inside real text stays, in yellow.
-- Content that has no place in the design stops the build: nothing is lost in silence.

local S = pandoc.utils.stringify
local left_out = {}
local lost = {} -- { what, where it can go }

local function set(names)
  local found = {}
  for _, name in ipairs(names) do found[name] = true end
  return found
end

-- Closing statements, set in small type.
local STATEMENTS = set({
  "funding", "acknowledgements", "acknowledgments", "author contributions", "authors' contributions",
  "authors’ contributions", "contributions", "conflict of interest", "conflicts of interest",
  "competing interests", "declaration of interest", "declarations", "disclosure", "disclosures",
  "data availability", "data availability statement", "availability of data and materials",
  "ethics", "ethics statement", "ethics approval", "use of generative ai", "ai use",
  "supplementary material", "supplementary materials", "supplementary information",
})

local function filled(content, name)
  local blocks = pandoc.utils.type(content) == "Inlines" and { pandoc.Plain(content) } or content
  local text = pandoc.Pandoc(blocks):walk({
    Span = function(el) if el.classes:includes("mark") then return {} end end,
    Image = function() return pandoc.Str("image") end,
    Table = function() return pandoc.Plain("table") end,
    Math = function() return pandoc.Str("math") end,
  })
  if S(text):match("[%w\128-\255]") then return true end
  left_out[#left_out + 1] = name
  return false
end

-- A block for a message: what it is, and how it begins.
local KINDS = { BulletList = "list", OrderedList = "list", DefinitionList = "list", BlockQuote = "quote", Table = "table",
  Figure = "figure", CodeBlock = "code", LineBlock = "lines", Header = "heading", Div = "box", Para = "text", Plain = "text" }
local function described(b)
  local text = S(b.caption and b.caption.long or b):gsub("%s+", " ")
  return (KINDS[b.t] or b.t) .. ' "' .. pandoc.text.sub(text, 1, 60) .. (pandoc.text.len(text) > 60 and "…" or "") .. '"'
end

-- Name each block that is not of one of the kinds the design can show here.
local function only(blocks, kinds, where, advice)
  for _, b in ipairs(blocks) do
    if not kinds[b.t] and b.t ~= "RawBlock" and b.t ~= "HorizontalRule" then
      lost[#lost + 1] = { where .. ": " .. described(b), advice }
    end
  end
end

local function trim(il)
  local function blank(el) return el and (el.t == "Space" or el.t == "SoftBreak") end
  while blank(il[1]) do il:remove(1) end
  while blank(il[#il]) do il:remove(#il) end
  return il
end

local function lines_of(blocks)
  local lines = {}
  for _, b in ipairs(blocks) do
    if b.t == "Para" or b.t == "Plain" then
      local line = pandoc.Inlines({})
      for _, el in ipairs(b.content) do
        if el.t == "LineBreak" then
          lines[#lines + 1] = trim(line)
          line = pandoc.Inlines({})
        elseif el.t ~= "RawInline" then
          line:insert(el)
        end
      end
      lines[#lines + 1] = trim(line)
    end
  end
  return lines
end

-- "**Label:** rest" gives "label" and the rest.
local function labelled(line)
  if line[1] and line[1].t == "Strong" then
    local rest = pandoc.Inlines({})
    for i = 2, #line do rest:insert(line[i]) end
    return S(line[1]):gsub("%s*:%s*$", ""):lower(), trim(rest)
  end
end

local DEGREES = set({ "phd", "dphil", "md", "msc", "mph", "ma", "ba", "bsc", "mba", "dr", "prof", "drph", "edd", "rn", "pt", "jr", "sr", "ii", "iii",
  "ms", "bs", "mphil", "psyd", "pharmd", "dpt", "scd", "dsc", "jd", "dds", "dmd", "mbbs", "mbchb", "facsm", "facp", "frcp", "cscs", "mpt", "msn", "dnp" })

local function authors_of(il)
  local authors, name = pandoc.List(), pandoc.Inlines({})
  local function close(affil)
    name = trim(name)
    if #name > 0 then authors:insert({ name = pandoc.MetaInlines(name), affil = affil, orcid = "" }) end
    name = pandoc.Inlines({})
  end
  for _, el in ipairs(il) do
    local text = el.t == "Str" and el.text
    if el.t == "Superscript" then
      local affil = pandoc.List()
      for mark in S(el):gmatch("[^,%s]+") do affil:insert(mark) end
      close(affil)
    elseif text and (text:match("^[,;&]+$") or text == "and") then
      close(pandoc.List())
    elseif text and text:match("[,;]$") then
      name:insert(pandoc.Str((text:gsub("[,;]$", ""))))
      close(pandoc.List())
    else
      name:insert(el)
    end
  end
  close(pandoc.List())
  for _, author in ipairs(authors) do
    local name = S(author.name)
    if not name:match("[%a\128-\255]") or DEGREES[name:lower():gsub("[%.%s]", "")] then
      lost[#lost + 1] = { 'authors: "' .. name .. '" was read as a name', "write names only, without degrees or signs, as Ann Lee^1^, Bo Kim^1,2^" }
    elseif not name:match("[%s\u{00A0}]") then
      io.stderr:write('warning: "' .. name .. '" was read as the whole name of an author\n')
    end
  end
  return authors
end

local function with_mail(il)
  return il:walk({ Str = function(el)
    local mail, rest = el.text:match("^([%w%.%-_+]+@[%w%.%-]+%w)(.*)$")
    if mail then return { pandoc.Link(mail, "mailto:" .. mail), pandoc.Str(rest) } end
  end })
end

local TITLE_PAGE = "move it below a heading, remove it, or start its line with one of these labels: Article type, Running head, "
  .. "Preprint DOI, Authors, Corresponding author, Date, Cite as (for example **Authors:**); an affiliation starts with its number, ^1^"

local function has_citation(line)
  local found = false
  line:walk({ Cite = function() found = true end })
  return found
end

-- Bold words that stand above lines of the title page, as "**Email addresses and ORCID:**".
local HEADINGS = set({ "email", "emails", "email addresses", "email addresses and orcid", "orcid", "orcids", "orcid ids",
  "affiliation", "affiliations", "authors", "author", "title page" })
for _, name in ipairs({ "article type", "running head", "corresponding author", "doi", "preprint doi", "date", "cite as", "length", "word count" }) do
  HEADINGS[name] = true
end

-- What a line with an email address says besides names of authors, addresses and ORCID iDs.
local function besides_contact(line, authors)
  local text = S(line):gsub("[^%s@,;:%(%)<>]+@[%w%.%-]+", " "):gsub("https?://orcid%.org/", " ")
    :gsub("%d%d%d%d%-%d%d%d%d%-%d%d%d%d%-%d%d%d[%dX]", " ")
  local names = pandoc.List()
  for _, author in ipairs(authors or {}) do names:insert(S(author.name)) end
  names:sort(function(a, b) return #a > #b end)
  for _, name in ipairs(names) do
    local from, to = text:find(name, 1, true)
    if from then text = text:sub(1, from - 1) .. " " .. text:sub(to + 1) end
  end
  text = (" " .. text:lower() .. " "):gsub("[%s%p]orcid[%s%p]", " "):gsub("[%s%p]e%-?mail[%s%p]", " "):gsub(" and ", " ")
  return text:match("[%w\128-\255]") ~= nil
end

local function title_page(blocks, meta)
  local affiliations, orcid, contacts = pandoc.List(), {}, pandoc.List()
  local function no_place(line) lost[#lost + 1] = { "title page: " .. described(pandoc.Plain(line)), TITLE_PAGE } end
  only(blocks, { Para = true, Plain = true }, "title page", TITLE_PAGE)
  for _, line in ipairs(lines_of(blocks)) do
    local label, rest = labelled(line)
    local id = S(line):match("%d%d%d%d%-%d%d%d%d%-%d%d%d%d%-%d%d%d[%dX]")
    if #line == 0 or (label and #rest == 0 and HEADINGS[label]) then -- a heading of the lines below it
    elseif label and #rest == 0 and not S(line):match(":%s*$") then no_place(line) -- bold text, not a label
    elseif label == "length" or label == "word count" then -- for the draft only
    elseif label and not filled(rest, label) then -- left out
    elseif label == "authors" or label == "author" then meta.authors = authors_of(rest)
    elseif label == "article type" then meta.kind = rest
    elseif label == "running head" then meta["short-title"] = rest
    elseif label == "corresponding author" then meta.correspondence = with_mail(rest)
    elseif label == "doi" or label == "preprint doi" then
      meta["doi-number"] = S(rest):match("10%.%d%d%d%d+/%S+")
      if not meta["doi-number"] then error("the title page has no valid DOI: " .. S(rest)) end
    elseif label == "date" then meta.date = rest
    elseif label == "cite as" then meta["cite-as"] = rest
    elseif not label and line[1].t == "Superscript" then
      local mark = S(line:remove(1))
      if filled(line, "affiliation " .. mark) then
        affiliations:insert({ mark = mark, text = pandoc.MetaInlines(trim(line)) })
      end
    elseif not label and id then
      local name = S(line):match("^(.-)%s*:")
      if filled(line, "ORCID of " .. (name or "an author")) then
        if name then orcid[name] = id end
        contacts:insert(line)
      end
    elseif not label and S(line):match("[^%s@]@[%w%.%-]+%.%a") and not has_citation(line) then contacts:insert(line)
    elseif filled(line, S(line)) then no_place(line) end
  end
  -- An email address is for the draft only; anything more in its line would be lost.
  for _, line in ipairs(contacts) do
    if besides_contact(line, meta.authors) then no_place(line) end
  end
  local known = {}
  for _, a in ipairs(affiliations) do known[a.mark] = true end
  for _, author in ipairs(meta.authors or {}) do
    author.orcid = orcid[S(author.name)] or ""
    -- No number for an affiliation that is left out.
    author.affil = author.affil:filter(function(mark) return known[mark] end)
  end
  meta.affiliations = affiliations
end

-- The citation, with the names in full: which word is the surname would be a guess.
local function citation(meta)
  local names = {}
  for _, author in ipairs(meta.authors) do names[#names + 1] = S(author.name) end
  local who = names[1]
  if #names == 2 then who = names[1] .. " and " .. names[2]
  elseif #names > 2 then who = table.concat(names, ", ", 1, #names - 1) .. ", and " .. names[#names] end
  local year = meta.date and S(meta.date):match("%d%d%d%d") or os.date("%Y")
  local url = "https://doi.org/" .. meta["doi-number"]
  return pandoc.Inlines({ pandoc.Str(who .. " (" .. year .. ")."), pandoc.Space(), pandoc.Emph(meta.title),
    pandoc.Space(), pandoc.Str("[Preprint]."), pandoc.Space(), pandoc.Link(url, url) })
end

-- One part for each paragraph; "**Background:** ...", or a heading "### Background"
-- above the paragraph, gives the part its label.
local function abstract_of(blocks)
  only(blocks, { Para = true, Plain = true, Header = true }, "abstract", "write it as plain paragraphs, or move it into a section")
  local parts, heading = pandoc.List(), nil
  for _, b in ipairs(blocks) do
    if b.t == "Header" then heading = (heading and heading .. ", " or "") .. S(b):gsub("[:.]%s*$", "") end
    for _, line in ipairs(lines_of({ b })) do
      local first = line[1]
      if not heading and first and first.t == "Strong" and S(first):match("[:.]%s*$") then
        line:remove(1)
        parts:insert({ label = (S(first):gsub("[:.]%s*$", "")), text = pandoc.MetaInlines(trim(line)) })
      elseif #line > 0 then
        parts:insert({ label = heading, text = pandoc.MetaInlines(line) })
      end
      if #line > 0 then heading = nil end
    end
  end
  if heading then left_out[#left_out + 1] = heading end
  return parts
end

local function items_of(blocks)
  only(blocks, { Para = true, BulletList = true, OrderedList = true }, "highlights", "write the highlights as a list")
  local items = pandoc.List()
  for _, b in ipairs(blocks) do
    if b.t == "BulletList" or b.t == "OrderedList" then
      for _, item in ipairs(b.content) do items:insert(pandoc.MetaInlines(pandoc.utils.blocks_to_inlines(item))) end
    elseif b.t == "Para" then
      items:insert(pandoc.MetaInlines(b.content))
    end
  end
  return items
end

local function keywords_of(blocks)
  only(blocks, { Para = true, Plain = true, BulletList = true, OrderedList = true }, "keywords", "write the keywords in one line, with commas")
  local words, texts = pandoc.List(), pandoc.List()
  for _, b in ipairs(blocks) do
    if b.t == "BulletList" or b.t == "OrderedList" then
      for _, item in ipairs(b.content) do texts:insert(S(pandoc.utils.blocks_to_inlines(item, { pandoc.Str(", ") }))) end
    else
      for _, line in ipairs(lines_of({ b })) do texts:insert(S(line)) end
    end
  end
  for word in table.concat(texts, ", "):gmatch("[^,;]+") do
    word = word:gsub("^%s+", ""):gsub("%s+$", "")
    if word ~= "" then words:insert(word) end
  end
  return words
end

function Pandoc(doc)
  local meta = doc.meta
  local blocks = doc.blocks:walk({ RawBlock = function(b) if b.format == "html" then return {} end end })

  -- The title is the YAML title, or else a "#" line that is the first heading.
  if not meta.title then
    for i, b in ipairs(blocks) do
      if b.t == "Header" then
        if b.level == 1 and S(b):lower() ~= "references" then
          meta.title = b.content
          blocks:remove(i)
        end
        break
      end
    end
  end
  if not meta.title then error("the manuscript has no title: start it with a line '# Title of the paper'") end

  -- The next heading sets the level of a section. A later heading with fewer # is a
  -- section too, so one slip ("# References") does not turn the paper into a title page.
  -- structure.lua in md-to-word follows the same rule.
  local top
  for _, b in ipairs(blocks) do
    if b.t == "Header" then top = b.level break end
  end
  local sections = { { name = "", blocks = pandoc.List() } }
  for _, b in ipairs(blocks) do
    if b.t == "Header" and b.level <= top then
      sections[#sections + 1] = { name = S(b):lower(), header = b, blocks = pandoc.List() }
    else
      sections[#sections].blocks:insert(b)
    end
  end

  title_page(sections[1].blocks, meta)
  local out, ended = pandoc.List(), false
  -- From here on no figure of the main text may stand (build-pdf.py reads the mark).
  local function main_text_ends()
    if not ended then out:insert(pandoc.RawBlock("typst", "#main-end")) end
    ended = true
  end
  -- The last section of the main text: after it stand only statements and appendices.
  local last_main = 1
  for i = 2, #sections do
    local name = sections[i].name
    if not STATEMENTS[name] and not name:match("^append") and name ~= "references" and not name:match("^key ?words$") then last_main = i end
  end
  for i = 2, #sections do
    local s = sections[i]
    if i > last_main and s.name ~= "references" then main_text_ends() end
    -- "## Methods" straight above "### Sample" is not empty, also where "###" came first in the paper.
    local parent = sections[i + 1] and #s.blocks == 0 and sections[i + 1].header.level > s.header.level
    if s.name == "references" then -- made from the citations; only its empty place holder may stand here
      local rest = s.blocks:filter(function(b) return not (b.t == "Div" and b.identifier == "refs") end)
      only(rest, {}, "below References", "the list is made from the citations, so move this above the heading, or remove it")
    elseif not parent and not filled(s.blocks, S(s.header)) then -- left out
    elseif s.name == "highlights" or s.name == "key points" then
      meta["key-points"], meta["key-points-title"] = items_of(s.blocks), s.header.content
    elseif s.name == "keywords" or s.name == "key words" then meta.keywords = keywords_of(s.blocks)
    elseif s.name == "abstract" or s.name == "structured abstract" then meta["abstract-parts"] = abstract_of(s.blocks)
    else
      local small = STATEMENTS[s.name]
      s.header.level = 1
      out:insert(s.header)
      if small then out:insert(pandoc.RawBlock("typst", "#small-type[")) end
      for _, b in ipairs(s.blocks) do
        if b.t == "Header" then b.level = math.min(b.level - top + 1, 3) end
        out:insert(b)
      end
      if small then out:insert(pandoc.RawBlock("typst", "]")) end
    end
  end

  for field, place in pairs({ author = "authors", abstract = "abstract-parts", subtitle = "" }) do
    if meta[field] and not meta[place] then
      lost[#lost + 1] = { "YAML header: " .. field, ({ author = "write it on the title page, as **Authors:** Ann Lee^1^, Bo Kim^2^",
        abstract = "write it below a heading, ## Abstract", subtitle = "write it as part of the title" })[field] }
    end
  end
  if #lost > 0 then
    io.stderr:write("The manuscript has content with no place in the PDF:\n")
    for i, item in ipairs(lost) do
      io.stderr:write("- " .. item[1] .. "\n")
      if not lost[i + 1] or lost[i + 1][2] ~= item[2] then io.stderr:write("  -> " .. item[2] .. "\n") end
    end
    os.exit(1)
  end

  if meta["doi-number"] and meta.authors and not meta["cite-as"] then meta["cite-as"] = citation(meta) end
  main_text_ends()
  if #meta.affiliations > 0 or meta.correspondence or meta["cite-as"] then
    out:insert(pandoc.Header(1, "Author Details"))
    out:insert(pandoc.RawBlock("typst", "#author-details"))
  end
  doc.blocks = out

  meta["short-title"] = meta["short-title"] or meta.title
  local accent = meta.accent and S(meta.accent):gsub("^#", "")
  if accent and not accent:match("^%x%x%x%x%x%x$") then
    error("accent is not a colour such as \"#C8102E\": " .. S(meta.accent))
  end
  meta.accent = accent
  if #left_out > 0 then
    io.stderr:write("not filled in, so not in the PDF: " .. table.concat(left_out, ", ") .. "\n")
  end
  return doc
end
