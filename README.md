# Academic writing

Skills that help an author turn original research into a journal article with Claude. The author owns the claims and the prose; Claude brings checks, evidence and proposals, and changes the text only when the author agrees.

**Status: 0.2.0, an early release.** The skills grew out of drafting real articles and are still changing. Expect rules and workflows to shift between 0.x versions (see [CHANGELOG.md](CHANGELOG.md)).

## What's inside

| Skill | What it does | Where it works |
| --- | --- | --- |
| `academic-style` | A style guide for academic prose: 64 rules in five groups (clarity and story, APA 7 / EASE conventions, claim strength, AI tells, grammar), each with its reason and an example. Use it to check or edit a passage, a cover letter or a reviewer reply. | Claude Code, claude.ai, desktop, other agents |
| `refine` *(preview)* | Works on the **text** of a Markdown manuscript with you, one **beat** (a paragraph-sized unit) at a time: story, wording, grammar and style. It opens no papers and checks no numbers, so it is quick while the text is still being formed. | Claude Code |
| `check` *(preview)* | Checks the **facts**, beat by beat, once the text stands: every reference against the source PDF, every number against the script that produced it, and every claim that has no reference. | Claude Code |
| `refine-and-check` *(preview)* | Does **both** in one pass, beat by beat: the slow, thorough way. The facts come first, then the text, and then the facts of every sentence that changed. | Claude Code |
| `placeholders` | Marks what the manuscript still needs (a number, a sentence, a citation) so that it shows in Word, HTML and PDF, and lists every open mark, unmarked suspect and empty section before a draft goes out. | Claude Code, other agents |
| `md-to-word` *(preview)* | Builds **one Word file** from the Markdown manuscript, for co-authors: title page, APA 7 citations and reference list, figures, double spacing, line numbers and page numbers. Gaps such as "XXXX" are highlighted, and the abstract, main text, figures and tables are counted. | Claude Code, other agents |
| `md-to-pdf` *(preview)* | Builds a **designed PDF** from the same manuscript, ready to post as a preprint: two columns, framed abstract, APA 7 citations, and links to figures, tables and references. Every page says that it is not peer reviewed. | Claude Code, other agents |

*Preview* means that the skill works, but is new: it was tried on few papers, and its steps may still change.

## Before you start

You need:

- **[Claude Code](https://code.claude.com/docs/en/overview)**. `academic-style` also works in the Claude app, and some skills work in other agents (see the table).
- **[uv](https://docs.astral.sh/uv/getting-started/installation/)**, a small program that runs the scripts of the skills. It fetches what they need on the first use, for example pandoc for the Word file.
- **Your manuscript as one Markdown file** (`.md`), in a folder with its figures and its `.bib` file. If you have a Word file, ask Claude: "turn paper.docx into Markdown, with the figures in their own folder". Then compare the result with the original.
- **[Git](https://git-scm.com/downloads)**, for `refine` and `check`. They compare your text with the last saved version to see what you edited. If the folder does not use git yet, Claude can set it up. On Windows, install Git in any case: it brings Git Bash, a program that several skills need.

The scripts were tested on Linux and Windows. They should also work on a Mac, but nobody has tried that yet.

**New here?** Install the plugin, open Claude Code in the folder of your paper, and write "refine the Introduction".

## Install

### Claude Code

```bash
claude plugin marketplace add josefheidler/academic-writing
claude plugin install academic-writing@academic-writing
```

You can also run the same commands inside a session as `/plugin marketplace add …` and `/plugin install …`. Start a new session afterwards, or run `/reload-plugins`.

The skills are then available as `/academic-writing:refine`, `/academic-writing:check`, `/academic-writing:refine-and-check`, `/academic-writing:academic-style`, `/academic-writing:placeholders`, `/academic-writing:md-to-word` and `/academic-writing:md-to-pdf`. You can also just ask, for example "refine the Introduction", "check the references and numbers in the Methods", "what is still missing in the paper?", "make a Word copy for my co-authors", "make a preprint PDF" or "check this paragraph against academic-style".

**Updating.** Run `/plugin`, open **Marketplaces → academic-writing → Update marketplace**, then run `/reload-plugins`. From the shell, run:

```bash
claude plugin marketplace update academic-writing
claude plugin update academic-writing@academic-writing
```

**Staying on one version.** Add the marketplace pinned to a release tag:

```bash
claude plugin marketplace add josefheidler/academic-writing#academic-writing--v0.2.0
```

**Sharing within an article repo.** To give every co-author who uses Claude Code the toolkit, commit this to the article repo's `.claude/settings.json`. Each of them then gets it once they trust the folder:

```json
{
  "extraKnownMarketplaces": {
    "academic-writing": {
      "source": { "source": "github", "repo": "josefheidler/academic-writing" }
    }
  },
  "enabledPlugins": { "academic-writing@academic-writing": true }
}
```

### claude.ai and the Claude desktop app

- **Whole plugin:** go to **Customize → Plugins → Add → Add marketplace** and enter `josefheidler/academic-writing`. Alternatively, download `academic-writing-<version>.zip` from [Releases](https://github.com/josefheidler/academic-writing/releases) and use **Upload plugin**.
- **One skill:** the skills that work alone have their own file in Releases. Download `academic-style-<version>.zip`, then go to **Customize → Skills → + → Upload a skill**. Turn on "Code execution and file creation" in settings.

In chat, `academic-style` is the useful one: paste a passage and ask Claude to check it. `refine` and `check` expect a manuscript in a git repository, so use them in Claude Code.

### Other agents (Codex, Copilot, Cursor, Gemini CLI, …)

Every skill folder follows the open [Agent Skills](https://agentskills.io/) format. Copy `plugins/academic-writing/skills/academic-style/` into your tool's skills folder, for example `.agents/skills/`. `refine`, `check` and `refine-and-check` share files, use `academic-style`, and rely on Claude Code features (subagents and `${CLAUDE_SKILL_DIR}`), so they may not work elsewhere.

## First `refine`, then `check`

- **`refine`** while you are forming the text. New wordings appear straight away; grammar and style are checked once per beat, when you say it is done. Numbers and citations stay as they are.
- **`check`** once the text stands. It remembers which beats have had their facts checked, so it skips a beat that has not changed, unless one of its facts is still open, and looks again at one that you refined later.
- **`refine-and-check`** when you want to take your time and do both for each beat.

In all three, you answer by number ("1 OK, 2b, skip 3"). "Skip" drops a point until you change its sentence.

## Setting up an article for `refine` and `check`

Both work on what is on disk and ask before they change anything. They work best when the article repo has:

- **The manuscript in Markdown, under git.** The skills read `git diff` to see your own edits. Claude asks once per session whether it may save a version after each finished beat.
- **Beat markers**, one HTML comment at the start of each beat, such as `<!-- methods beat 2: who took part -->`, numbered within each section. A beat ends at the next marker or heading, and a figure or table belongs to the beat it stands in. If a section has none, the skill proposes where they go and waits for your OK.
- **A `.bib` file** with the citation keys used in the text (`[@smith2020]`), and **the source PDFs on disk**, so quotes can be checked word for word.
- **Numbers that come from scripts in the repo**, so each one can be traced to its source.
- **An `AGENTS.md` or `CLAUDE.md`** that says where the article's story and settled decisions are kept. Without one, the decisions go to the top of `beat-notes.md`. `academic-style` also writes a short "Paper choices" list in `AGENTS.md` or `CLAUDE.md` the first time it runs: for example, whether the Results may interpret. It asks you once and does not ask again.

The skills create the rest themselves: a reference ledger (`references/ledger.csv`) that records, for each citation, the quote from the source that supports the sentence; and `beat-notes.md` beside the manuscript, which holds the working notes of each finished beat.

## Making a Word copy

`md-to-word` expects the whole paper in one Markdown file, with the authors, affiliations and declarations (funding, conflicts of interest) included, and figures as PNG, JPG or SVG. To get "(WHO, 2025)" after the first full "World Health Organization [WHO]", add `shortauthor = {WHO}` to the `.bib` entry. A paper without a title page gets a [default one](plugins/academic-writing/skills/md-to-word/assets/manuscript.md) proposed, which you can change. To show the length of the paper on the title page, add the line `**Length:** [counts]{.counts}`.

## Making a preprint PDF

`md-to-pdf` reads the same Markdown file as `md-to-word`, so one manuscript gives both. A line or section that is not filled in stays out of the PDF, and the build names it. Other content that has no place in the design, such as a list in the abstract, stops the build with a message, so nothing is lost in silence. When a table is longer than a page, Claude asks you what to do. Add the DOI from the preprint server as `**Preprint DOI:** 10.1234/abcd` to get the link on page 1 and a "Cite as" line. To use your own colour, put `accent: "#1F4E79"` in the YAML header.

## AI-use disclosure

Most journals allow AI-assisted language editing, but they ask you to disclose it, and some restrict AI drafting. Check your journal's policy and keep your own note of how you used these skills. The claims, interpretations and conclusions must stay yours.

## Feedback

Open an [issue](https://github.com/josefheidler/academic-writing/issues). Describe what you asked for, what the skill did, and what you expected. Please do not paste unpublished manuscript text into a public issue.

## Licence

[MIT](LICENSE), with these exceptions. `md-to-word` and `md-to-pdf` include the APA style file of the [Citation Style Language project](https://github.com/citation-style-language/styles), unchanged, under [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/). `md-to-pdf` also includes the font [Libertinus Sans](https://github.com/alerque/libertinus), under the [SIL Open Font License 1.1](plugins/academic-writing/skills/md-to-pdf/assets/fonts/OFL.txt), and the Typst package [droplet](https://github.com/EpicEricEE/typst-droplet), under its own [MIT licence](plugins/academic-writing/skills/md-to-pdf/assets/droplet/LICENSE). The style rules paraphrase and cite their sources (APA 7, EASE guidelines, Purdue OWL, and others). Each rule file lists them under "Sources".
