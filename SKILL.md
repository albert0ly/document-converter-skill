---
name: document-converter
description: Convert Markdown (.md) to Word (.docx), PDF, HTML, EPUB or ODT with Pandoc, merge several Markdown files into one document, or turn .docx/.html into Markdown. Windows and macOS, Hebrew/RTL aware.
---

# Document Converter

Run the bundled script. Do not write a new conversion script. Script paths are relative to this skill's folder.

- macOS / Linux: `scripts/convert.sh FILE_OR_FOLDER... FORMAT [options] [-- pandoc options]`
- Windows: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/convert.ps1 -InputFile FILE... -Format FORMAT [options]`

`FORMAT`: `docx`, `pdf`, `html`, `epub`, `odt`, or `md` (converts a .docx/.html input TO Markdown).

| Need | macOS (`convert.sh`) | Windows (`convert.ps1`) |
|---|---|---|
| Output name | `-o FILE` | `-OutputFile FILE` |
| Combine files into one document (order as given; a folder = its .md files, sorted) | `--merge` | `-Merge` |
| Paper size: a4 (default), letter, a5, legal | `--paper letter` | `-Paper letter` |
| Margins (default 2.5cm) | `--margin 2cm` | `-Margin 2cm` |
| Table of contents | `--toc` | `-Toc` |
| Hebrew direction (default auto) | `--rtl auto\|on\|off` | `-Rtl auto\|on\|off` |
| Own Word template | `--reference-doc F` | `-ReferenceDoc F` |
| Overwrite existing output | `--force` | `-Force` |
| Extra Pandoc options | `-- --number-sections ...` | `-PandocArgs '--number-sections','...'` |
| Show the extra options list | `--advanced` | `-Advanced` |

## Workflow

1. Find the input file(s). If the output format is unclear, ask.
2. If the request needs something not in the table above (numbered headings, TOC depth, code colors, citations, fonts, document title/author), run the script with `--advanced` / `-Advanced`, pick the option, and pass it after `--` / in `-PandocArgs`.
3. Several files without `--merge` are converted one by one. Use `--merge` only when the user wants ONE combined document. Put YAML front matter (title etc.) in the first file only.
4. Output goes next to the (first) source. Existing outputs and sources are never overwritten unless the user asks (`--force`).
5. Report the full output path and relay any warning about missing images or fonts.

## Hebrew / RTL

- Hebrew in Markdown is detected automatically: the script sets `dir: rtl` and `lang: he` (unless the file already sets them). Use `--rtl off` to keep a Hebrew file left-to-right.
- `templates/reference.docx` is Pandoc's default Word template with A4 pages, Hebrew language and complex-script font settings. It is fine for English too.
- Known limits in Word: table columns are not mirrored (the user can fix a table via Table Properties > right-to-left), and Hebrew mixed with URLs or numbers may need a visual check. Pandoc 3.1.x prints harmless "translations/he.yaml" warnings for Hebrew.
- `--paper` / `--margin` for Word patch a temporary copy of the template; margins for `.docx` are only applied when given explicitly or via the template's defaults.

## PDF

Needs Pandoc plus Typst (`brew install typst` / `winget install --id Typst.Typst`). If `typst` is missing, say so and give the install command. Do not switch engines silently.
