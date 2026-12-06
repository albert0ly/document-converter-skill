# Document Converter skill (Windows + macOS)

Markdown to DOCX / PDF / HTML / EPUB / ODT with Pandoc, Hebrew (RTL) aware. Also: merge several files into one
document, A4 / Letter paper and margins, and .docx or .html back to Markdown.

## Install
Copy the whole `document-converter` folder to:
- macOS: `~/.claude/skills/document-converter`
- Windows: `%USERPROFILE%\.claude\skills\document-converter`

## Dependencies
| | macOS | Windows |
|---|---|---|
| Pandoc (required) | `brew install pandoc` | `winget install --id JohnMacFarlane.Pandoc` |
| Typst (PDF only)  | `brew install typst`  | `winget install --id Typst.Typst` |

Reopen the terminal afterwards. On macOS, if the script is not executable: `chmod +x ~/.claude/skills/document-converter/scripts/convert.sh`.

## Examples
macOS:
```bash
S=~/.claude/skills/document-converter/scripts/convert.sh
$S notes.md docx                                  # one file
$S notes.md pdf --paper letter --margin 2cm
$S ch1.md ch2.md ch3.md docx --merge -o book.docx # combine into one
$S ./chapters docx --merge                        # all .md in a folder -> chapters/combined.docx
$S ./chapters pdf                                 # each .md -> its own PDF
$S report.docx md                                 # Word -> Markdown
$S notes.md docx -- --number-sections --toc-depth=2
$S --advanced                                     # list of extra Pandoc options
```
Windows:
```powershell
$S = "$HOME\.claude\skills\document-converter\scripts\convert.ps1"
& $S notes.md docx
& $S notes.md pdf -Paper letter -Margin 2cm
& $S ch1.md,ch2.md,ch3.md docx -Merge -OutputFile book.docx
& $S notes.md docx -PandocArgs '--number-sections','--toc-depth=2'
& $S -Advanced
```
Or just ask Claude Code in plain words: "Merge these chapters into one Word file, A4, numbered headings".

## Files
- `templates/reference.docx` - Pandoc's default Word styles + A4 + Hebrew language/fonts. Edit styles in Word, keep the file name.
- `filters/ltr-code.lua` - keeps code blocks left-to-right in RTL Word documents.
- `references/pandoc-options.md` - the "advanced" list printed by `--advanced`.
