-- Title and headings of a manuscript draft, and the checks on its figures.
-- The title is the YAML title, or else a "#" line that is the first heading (style
-- Title). The next heading sets the level of a section, which becomes Heading 1. A
-- later heading with fewer # is a section too, so one slip does not shift the rest.
-- front.lua in md-to-pdf follows the same rule.
-- Citeproc must run first, because it adds the References heading.

local KEEP = {
  title = true, subtitle = true, author = true, date = true, abstract = true, ["abstract-title"] = true,
  keywords = true, subject = true, description = true, category = true, lang = true, toc = true, ["toc-title"] = true,
}

local function name_of(block)
  return pandoc.utils.stringify(block):lower()
end

-- Pandoc puts a PDF or EPS figure into the file without a warning, but Word cannot show it.
function Image(el)
  local kind = el.src:lower():match("%.(%a+)$")
  if kind == "pdf" or kind == "eps" then
    error("Word cannot show the figure " .. el.src .. "; use a PNG, JPG or SVG version of it")
  end
end

function Pandoc(doc)
  local blocks = pandoc.List()
  local references_seen = false
  for i = #doc.blocks, 1, -1 do
    local block = doc.blocks[i]
    -- Citeproc adds its own References heading, also when the manuscript ends with one.
    local is_references = block.t == "Header" and name_of(block) == "references"
    if not (is_references and references_seen) then blocks:insert(1, block) end
    references_seen = references_seen or is_references
  end

  if not doc.meta.title then
    for i, block in ipairs(blocks) do
      if block.t == "Header" then
        if block.level == 1 and name_of(block) ~= "references" then
          doc.meta.title = block.content
          blocks:remove(i)
        end
        break
      end
    end
  end

  local section
  for _, block in ipairs(blocks) do
    if block.t == "Header" then
      if name_of(block) == "references" then
        block.level = 1
      else
        section = section or block.level
        block.level = math.max(block.level - section + 1, 1)
      end
    end
  end
  doc.blocks = blocks

  -- Pandoc writes the other YAML fields into the properties of the Word file. Keep the
  -- paths on the author's computer, and the settings of the build, out of it.
  for field in pairs(doc.meta) do
    if not KEEP[field] then doc.meta[field] = nil end
  end
  return doc
end
