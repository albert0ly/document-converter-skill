# Extra options (advanced)

The converter already handles: format, output name, Hebrew/RTL, paper size (`--paper`), margins (`--margin`),
table of contents (`--toc`), merging files (`--merge`).

Anything else can be passed straight to Pandoc by putting it after a lone `--`:

    convert.sh report.md docx -- --number-sections --toc-depth=2
    convert.ps1 -InputFile report.md -Format docx -PandocArgs '--number-sections','--toc-depth=2'

## Common options

| Option | What it does | Works for |
|---|---|---|
| `--toc-depth=N` | How many heading levels appear in the table of contents (use with `--toc`) | docx pdf html epub |
| `--number-sections` | Numbers the headings: 1, 1.1, 1.2 ... | docx pdf html |
| `--highlight-style=NAME` | Colors for code blocks (`pygments`, `tango`, `kate`, `zenburn`, `monochrome`...). List: `pandoc --list-highlight-styles` | docx pdf html |
| `--no-highlight` | Plain code blocks without colors | all |
| `-M title="..."` `-M author="..."` `-M date="..."` | Set document title / author / date without editing the file | all |
| `-V fontsize=12pt` | Base font size | pdf |
| `-V mainfont="Arial"` | Main font (must be installed) | pdf |
| `--shift-heading-level-by=-1` | Promote or demote all headings (e.g. `# ` becomes the title) | all |
| `--citeproc --bibliography=refs.bib --csl=apa.csl` | Citations and bibliography from a BibTeX/CSL file | docx pdf html |
| `--wrap=none` | No line wrapping in Markdown output | md |
| `--dpi=150` | Image resolution | docx odt |
| `--lua-filter=FILE` | Run a Lua filter that modifies the document while converting | all |

Full list: `pandoc --help`, or the manual at https://pandoc.org/MANUAL.html

## Notes
- Your own Word template is not here: use the script's own `--reference-doc FILE` (PowerShell: `-ReferenceDoc`).
- Options after `--` come last, so they override the defaults the script set.
- Typst (PDF) ignores LaTeX-only variables such as `geometry` or `documentclass`; use `--paper` and `--margin` instead.
