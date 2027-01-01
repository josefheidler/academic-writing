# /// script
# requires-python = ">=3.11"
# dependencies = ["python-docx", "pypandoc-binary==1.17"]
# ///
"""Write the Word template (pandoc reference doc) for manuscript drafts.

    uv run --script make-reference.py <out.docx>

Starts from pandoc's own reference doc, so every style pandoc uses exists, and
sets simple formatting: A4, 1-inch margins, Times New Roman 12, double spacing,
line numbers, page number in the footer. To adapt the look, edit this script or
open the result in Word and change the styles; pandoc reads only the styles,
the page setup, the header and the footer.
"""
import subprocess
import sys
import tempfile
from pathlib import Path

import pypandoc
from docx import Document
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_LINE_SPACING
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Inches, Pt, RGBColor

FONT = "Times New Roman"
# Word requires the children of w:pPr in schema order; these come after w:suppressLineNumbers.
AFTER_SUPPRESS_LINE_NUMBERS = (
    "w:pBdr", "w:shd", "w:tabs", "w:suppressAutoHyphens", "w:kinsoku", "w:wordWrap",
    "w:overflowPunct", "w:topLinePunct", "w:autoSpaceDE", "w:autoSpaceDN", "w:bidi",
    "w:adjustRightInd", "w:snapToGrid", "w:spacing", "w:ind", "w:contextualSpacing",
    "w:mirrorIndents", "w:suppressOverlap", "w:jc", "w:textDirection", "w:textAlignment",
    "w:textboxTightWrap", "w:outlineLvl", "w:divId", "w:cnfStyle", "w:rPr", "w:sectPr", "w:pPrChange")


def set_font(style, size=12, bold=None, italic=None):
    """Replace the style's fonts: theme attributes would otherwise win over a plain name."""
    rpr = style.element.get_or_add_rPr()
    for old in rpr.findall(qn("w:rFonts")):
        rpr.remove(old)
    fonts = OxmlElement("w:rFonts")
    for attr in ("ascii", "hAnsi", "cs", "eastAsia"):
        fonts.set(qn(f"w:{attr}"), FONT)
    rpr.insert(0, fonts)
    style.font.size = Pt(size)
    style.font.color.rgb = RGBColor(0, 0, 0)
    if bold is not None:
        style.font.bold = bold
    if italic is not None:
        style.font.italic = italic


def set_paragraph(style, spacing=WD_LINE_SPACING.DOUBLE, before=0, after=0, align=WD_ALIGN_PARAGRAPH.LEFT):
    fmt = style.paragraph_format
    fmt.line_spacing_rule = spacing
    fmt.space_before = Pt(before)
    fmt.space_after = Pt(after)
    fmt.alignment = align


def get_style(doc, name):
    """Pandoc's reference doc names some styles in lower case, so match without case."""
    for style in doc.styles:
        if style.name.lower() == name.lower():
            return style
    return None


def main(out):
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp) / "pandoc-reference.docx"
        base.write_bytes(subprocess.run(
            [pypandoc.get_pandoc_path(), "--print-default-data-file", "reference.docx"],
            check=True, capture_output=True).stdout)
        doc = Document(base)

    section = doc.sections[0]
    section.page_width, section.page_height = Cm(21.0), Cm(29.7)
    section.left_margin = section.right_margin = Inches(1)
    section.top_margin = section.bottom_margin = Inches(1)
    section.header_distance = section.footer_distance = Inches(0.5)
    section.gutter = Inches(0)

    # Line numbers, counted through the whole document.
    numbers = OxmlElement("w:lnNumType")
    numbers.set(qn("w:countBy"), "1")
    numbers.set(qn("w:restart"), "continuous")
    section._sectPr.insert_element_before(
        numbers, "w:pgNumType", "w:cols", "w:formProt", "w:vAlign", "w:noEndnote",
        "w:titlePg", "w:textDirection", "w:bidi", "w:rtlGutter", "w:docGrid", "w:printerSettings")

    # Page number in the footer.
    footer = section.footer.paragraphs[0]
    footer.alignment = WD_ALIGN_PARAGRAPH.CENTER
    field = OxmlElement("w:fldSimple")
    field.set(qn("w:instr"), "PAGE")
    run = OxmlElement("w:r")
    text = OxmlElement("w:t")
    text.text = "1"
    run.append(text)
    field.append(run)
    footer._p.append(field)

    for name in ("Normal", "Body Text", "First Paragraph", "Compact", "Block Text", "Author", "Date", "Abstract"):
        style = get_style(doc, name)
        if style is not None:
            set_font(style)
            set_paragraph(style, after=8)

    # Heading 1, 2 and 3 follow APA levels 1, 2 and 3.
    title = get_style(doc, "Title")
    set_font(title, size=14, bold=True, italic=False)
    set_paragraph(title, WD_LINE_SPACING.SINGLE, before=0, after=12, align=WD_ALIGN_PARAGRAPH.CENTER)
    level1 = get_style(doc, "Heading 1")
    set_font(level1, bold=True, italic=False)
    set_paragraph(level1, WD_LINE_SPACING.SINGLE, before=14, after=8, align=WD_ALIGN_PARAGRAPH.CENTER)
    level2 = get_style(doc, "Heading 2")
    set_font(level2, bold=True, italic=False)
    set_paragraph(level2, WD_LINE_SPACING.SINGLE, before=12, after=6)
    level3 = get_style(doc, "Heading 3")
    set_font(level3, bold=True, italic=True)
    set_paragraph(level3, WD_LINE_SPACING.SINGLE, before=12, after=6)

    # Figures: single spacing, centred, on the caption's page, and no line number for the image.
    for name in ("Figure", "Captioned Figure"):
        style = get_style(doc, name)
        if style is None:
            continue
        set_paragraph(style, WD_LINE_SPACING.SINGLE, before=8, after=4, align=WD_ALIGN_PARAGRAPH.CENTER)
        style.paragraph_format.keep_with_next = True
        style.element.get_or_add_pPr().insert_element_before(
            OxmlElement("w:suppressLineNumbers"), *AFTER_SUPPRESS_LINE_NUMBERS)
    for name, after in (("Image Caption", 12), ("Table Caption", 4)):
        caption = get_style(doc, name)
        set_font(caption, size=10, italic=False)
        set_paragraph(caption, WD_LINE_SPACING.SINGLE, after=after)
        caption.paragraph_format.keep_together = True

    bibliography = get_style(doc, "Bibliography")
    set_font(bibliography)
    set_paragraph(bibliography, after=0)
    bibliography.paragraph_format.left_indent = Inches(0.5)
    bibliography.paragraph_format.first_line_indent = Inches(-0.5)

    doc.save(out)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
