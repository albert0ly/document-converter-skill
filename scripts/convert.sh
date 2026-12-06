#!/usr/bin/env bash
# Document converter via Pandoc (macOS / Linux). Markdown -> docx|pdf|html|epub|odt, and docx|html -> md.
set -euo pipefail

SELF="${BASH_SOURCE[0]}"
SKILL_DIR="$(cd "$(dirname "$SELF")/.." && pwd)"

usage() {
  cat >&2 <<'EOF'
Usage: convert.sh FILE_OR_FOLDER... FORMAT [options] [-- extra pandoc options]

FORMAT: docx | pdf | html | epub | odt | md   (md = convert a .docx/.html file TO Markdown)

Options:
  -o, --output FILE    output file (single input, or with --merge)
  --merge              combine all inputs (in the order given) into ONE document
  --paper SIZE         a4 (default) | letter | a5 | legal        (docx, pdf)
  --margin SIZE        page margin, e.g. 2.5cm (default), 20mm, 1in   (docx, pdf)
  --toc                add a table of contents
  --rtl auto|on|off    right-to-left handling (default auto: on if the text contains Hebrew)
  --reference-doc F    use your own Word template instead of the bundled one
  --force              overwrite existing output
  --advanced           show more Pandoc options you can pass after a lone "--"
  -h, --help           this help

Several inputs without --merge are converted one by one. A folder means all .md files in it.
EOF
  exit "${1:-2}"
}

is_format() { case "$1" in docx|pdf|html|epub|odt|md) return 0 ;; *) return 1 ;; esac; }

[[ $# -ge 1 ]] || usage
inputs=(); format=""; output=""; merge=0; force=0; toc=0
rtl="auto"; paper=""; margin=""; refdoc=""; extra=(); common=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --) shift; extra=("$@"); break ;;
    --advanced) cat "$SKILL_DIR/references/pandoc-options.md"; exit 0 ;;
    -h|--help) usage 0 ;;
    -o|--output) shift; [[ $# -gt 0 ]] || usage; output="$1" ;;
    --merge) merge=1 ;;
    --force) force=1; common+=("--force") ;;
    --toc) toc=1; common+=("--toc") ;;
    --rtl) shift; [[ $# -gt 0 ]] || usage; rtl="$1"; common+=("--rtl" "$1") ;;
    --paper) shift; [[ $# -gt 0 ]] || usage; paper="$1"; common+=("--paper" "$1") ;;
    --margin) shift; [[ $# -gt 0 ]] || usage; margin="$1"; common+=("--margin" "$1") ;;
    --reference-doc) shift; [[ $# -gt 0 ]] || usage; refdoc="$1"; common+=("--reference-doc" "$1") ;;
    -*) echo "Unknown option: $1" >&2; usage ;;
    *) if [[ -z "$format" ]] && is_format "$1" && [[ ! -e "$1" ]]; then format="$1"; else inputs+=("$1"); fi ;;
  esac
  shift
done

[[ -n "$format" ]] || { echo "Missing output FORMAT." >&2; usage; }
[[ ${#inputs[@]} -ge 1 ]] || { echo "No input files given." >&2; usage; }
case "$rtl" in auto|on|off) ;; *) usage ;; esac

# --- expand folders -------------------------------------------------------
files=()
for a in "${inputs[@]}"; do
  if [[ -d "$a" ]]; then
    found=0
    for f in "$a"/*.md "$a"/*.markdown; do [[ -f "$f" ]] && { files+=("$f"); found=1; }; done
    [[ $found -eq 1 ]] || { echo "No Markdown files in folder: $a" >&2; exit 1; }
  else
    [[ -f "$a" ]] || { echo "Input file not found: $a" >&2; exit 1; }
    files+=("$a")
  fi
done

# --- several files, not merged: run one conversion per file ----------------
if [[ ${#files[@]} -gt 1 && $merge -eq 0 ]]; then
  [[ -z "$output" ]] || { echo "-o needs a single input, or use --merge." >&2; exit 2; }
  failed=0
  for f in "${files[@]}"; do
    "$SELF" "$f" "$format" ${common[@]+"${common[@]}"} ${extra[@]+-- "${extra[@]}"} || failed=$((failed+1))
  done
  [[ $failed -eq 0 ]] || { echo "$failed conversion(s) failed." >&2; exit 1; }
  exit 0
fi

# --- single job ------------------------------------------------------------
command -v pandoc >/dev/null 2>&1 || { echo "Pandoc not found. Install it with: brew install pandoc" >&2; exit 1; }

abs() { echo "$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"; }
abs_files=(); dirs=()
for f in "${files[@]}"; do
  af="$(abs "$f")"; abs_files+=("$af"); dirs+=("$(dirname "$af")")
  case "${af##*.}" in
    md|markdown|docx|html|htm) ;;
    *) echo "Unsupported input type: $f (use .md, .markdown, .docx or .html)." >&2; exit 1 ;;
  esac
done
first="${abs_files[0]}"; in_dir="$(dirname "$first")"; base="$(basename "${first%.*}")"
ext="$(echo "${first##*.}" | tr '[:upper:]' '[:lower:]')"

is_md=0; case "$ext" in md|markdown) is_md=1 ;; esac
if [[ $merge -eq 1 ]]; then
  for f in "${abs_files[@]}"; do
    case "${f##*.}" in md|markdown) ;; *) echo "--merge works with Markdown files only." >&2; exit 1 ;; esac
  done
fi
if [[ "$format" == "md" && $is_md -eq 1 ]]; then echo "Input is already Markdown." >&2; exit 1; fi

out_name="$base"; [[ $merge -eq 1 ]] && out_name="combined"
if [[ -z "$output" ]]; then output="$in_dir/$out_name.$format"; fi
if [[ "$output" != /* ]]; then output="$(pwd)/$output"; fi
for f in "${abs_files[@]}"; do
  [[ "$output" != "$f" ]] || { echo "Output cannot overwrite an input file." >&2; exit 1; }
done
if [[ -e "$output" && $force -ne 1 ]]; then
  echo "Output already exists: $output (use --force to overwrite)." >&2
  exit 1
fi

tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

# Reader / writer
if [[ $is_md -eq 1 ]]; then
  args=("--from=gfm+yaml_metadata_block+tex_math_dollars+footnotes")
elif [[ "$ext" == "docx" ]]; then
  args=("--from=docx" "--extract-media=${base}_media")
else
  args=("--from=html")
fi
if [[ "$format" == "md" ]]; then args+=("--to=gfm-raw_html" "--wrap=none"); else args+=("--to=$format" "--standalone"); fi
args+=("--output=$output")

# Resource path: folder of every input, so relative images resolve
rp="."; for d in "${dirs[@]}"; do rp="$rp:$d"; done
args+=("--resource-path=$rp")

# Right-to-left (Markdown input only): add dir/lang unless the file already sets them
if [[ $is_md -eq 1 ]]; then
  want_rtl=0
  if [[ "$rtl" == "on" ]]; then want_rtl=1
  elif [[ "$rtl" == "auto" ]]; then
    for f in "${abs_files[@]}"; do
      perl -CSD -0777 -ne 'exit(/\p{Hebrew}/ ? 0 : 1)' "$f" && { want_rtl=1; break; }
    done
  fi
  if [[ $want_rtl -eq 1 ]]; then
    cat "${abs_files[@]}" | grep -qE '^dir:'  || args+=("-M" "dir=rtl")
    cat "${abs_files[@]}" | grep -qE '^lang:' || args+=("-M" "lang=he")
    [[ "$format" == "docx" ]] && args+=("--lua-filter=$SKILL_DIR/filters/ltr-code.lua")
  fi
  if ! cat "${abs_files[@]}" | grep -qE '^title:'; then
    case "$format" in html) args+=("-M" "pagetitle=$out_name") ;; epub) args+=("-M" "title=$out_name") ;; esac
  fi
fi

[[ $toc -eq 1 && "$format" != "md" ]] && args+=("--toc")
[[ "$format" == "html" ]] && args+=("--embed-resources")

# Paper size / margins
if [[ -n "$paper" ]]; then case "$paper" in a4|letter|a5|legal) ;; *) echo "--paper must be a4, letter, a5 or legal." >&2; exit 2 ;; esac; fi
if [[ -n "$margin" ]] && ! [[ "$margin" =~ ^[0-9]+(\.[0-9]+)?(cm|mm|in|pt)$ ]]; then
  echo "--margin must look like 2.5cm, 20mm, 1in or 70pt." >&2; exit 2
fi

if [[ "$format" == "pdf" ]]; then
  command -v typst >/dev/null 2>&1 || { echo "Typst PDF engine not found. Install it with: brew install typst" >&2; exit 1; }
  args+=("--pdf-engine=typst")
  case "${paper:-a4}" in letter) tp="us-letter" ;; legal) tp="us-legal" ;; *) tp="${paper:-a4}" ;; esac
  m="${margin:-2.5cm}"
  printf 'papersize: %s\nmargin:\n  x: %s\n  y: %s\n' "$tp" "$m" "$m" > "$tmp/page.yaml"
  args+=("--metadata-file=$tmp/page.yaml")
fi

if [[ "$format" == "docx" || "$format" == "odt" ]]; then
  if [[ -z "$refdoc" && "$format" == "docx" ]]; then refdoc="$SKILL_DIR/templates/reference.docx"; fi
  if [[ -n "$refdoc" ]]; then
    [[ -f "$refdoc" ]] || { echo "Reference document not found: $refdoc" >&2; exit 1; }
    refdoc="$(abs "$refdoc")"
    # Explicit --paper/--margin on a Word file: patch a temporary copy of the template
    if [[ "$format" == "docx" && ( -n "$paper" || -n "$margin" ) ]]; then
      command -v zip >/dev/null 2>&1 || { echo "'zip' is needed for --paper/--margin with docx." >&2; exit 1; }
      tw="$(perl -e '$_=shift; /^([0-9.]+)(cm|mm|in|pt)$/ or exit 1; %f=(cm=>567,mm=>56.7,in=>1440,pt=>20); printf "%d",$1*$f{$2}' "${margin:-2.5cm}")"
      case "${paper:-a4}" in letter) pw=12240; ph=15840 ;; legal) pw=12240; ph=20160 ;; a5) pw=8391; ph=11906 ;; *) pw=11906; ph=16838 ;; esac
      sect="<w:sectPr><w:pgSz w:w=\"$pw\" w:h=\"$ph\"/><w:pgMar w:top=\"$tw\" w:right=\"$tw\" w:bottom=\"$tw\" w:left=\"$tw\" w:header=\"709\" w:footer=\"709\" w:gutter=\"0\"/></w:sectPr>"
      mkdir -p "$tmp/word"
      unzip -p "$refdoc" word/document.xml | SECT="$sect" perl -0pe 's{<w:sectPr\b[^>]*?/>|<w:sectPr\b.*?</w:sectPr>}{$ENV{SECT}}s' > "$tmp/word/document.xml"
      cp "$refdoc" "$tmp/ref.docx"
      ( cd "$tmp" && zip -q ref.docx word/document.xml )
      refdoc="$tmp/ref.docx"
    fi
    args+=("--reference-doc=$refdoc")
  fi
fi

# Run from the first input's folder so relative images/includes resolve.
( cd "$in_dir" && pandoc "${args[@]}" ${extra[@]+"${extra[@]}"} "${abs_files[@]}" )
echo "Created: $output"
