# Document converter via Pandoc (Windows PowerShell 5.1+ and PowerShell 7).
# Markdown -> docx|pdf|html|epub|odt, and docx|html -> md.
[CmdletBinding(DefaultParameterSetName = 'Run')]
param(
    [Parameter(ParameterSetName = 'Run', Mandatory = $true, Position = 0)][string[]]$InputFile,
    [Parameter(ParameterSetName = 'Run', Mandatory = $true, Position = 1)][ValidateSet("docx","pdf","html","epub","odt","md")][string]$Format,
    [Parameter(ParameterSetName = 'Run')][string]$OutputFile,
    [Parameter(ParameterSetName = 'Run')][string]$ReferenceDoc,
    [Parameter(ParameterSetName = 'Run')][ValidateSet("auto","on","off")][string]$Rtl = "auto",
    [Parameter(ParameterSetName = 'Run')][ValidateSet("a4","letter","a5","legal")][string]$Paper,
    [Parameter(ParameterSetName = 'Run')][string]$Margin,
    [Parameter(ParameterSetName = 'Run')][switch]$Merge,
    [Parameter(ParameterSetName = 'Run')][switch]$Toc,
    [Parameter(ParameterSetName = 'Run')][switch]$Force,
    [Parameter(ParameterSetName = 'Run')][string[]]$PandocArgs,
    [Parameter(ParameterSetName = 'Advanced', Mandatory = $true)][switch]$Advanced
)
$ErrorActionPreference = "Stop"
$skillDir = Split-Path $PSScriptRoot -Parent

if ($Advanced) {
    Get-Content -LiteralPath (Join-Path $skillDir "references\pandoc-options.md") -Encoding UTF8
    return
}

# --- expand folders ---------------------------------------------------------
$files = @()
foreach ($a in $InputFile) {
    if (Test-Path -LiteralPath $a -PathType Container) {
        $found = @(Get-ChildItem -LiteralPath $a -File | Where-Object { $_.Extension -in ".md", ".markdown" } | Sort-Object Name)
        if ($found.Count -eq 0) { throw "No Markdown files in folder: $a" }
        $files += $found.FullName
    } else {
        if (-not (Test-Path -LiteralPath $a -PathType Leaf)) { throw "Input file not found: $a" }
        $files += (Resolve-Path -LiteralPath $a).Path
    }
}

# --- several files, not merged: run one conversion per file ------------------
if ($files.Count -gt 1 -and -not $Merge) {
    if ($OutputFile) { throw "-OutputFile needs a single input, or use -Merge." }
    $common = @{ Format = $Format; Rtl = $Rtl }
    foreach ($k in "ReferenceDoc", "Paper", "Margin", "PandocArgs") {
        if ($PSBoundParameters.ContainsKey($k)) { $common[$k] = $PSBoundParameters[$k] }
    }
    if ($Toc) { $common["Toc"] = $true }
    if ($Force) { $common["Force"] = $true }
    $failed = 0
    foreach ($f in $files) {
        try { & $PSCommandPath -InputFile $f @common } catch { Write-Host $_.Exception.Message -ForegroundColor Red; $failed++ }
    }
    if ($failed -gt 0) { throw "$failed conversion(s) failed." }
    return
}

# --- single job ----------------------------------------------------------------
$pandoc = Get-Command pandoc -ErrorAction SilentlyContinue
if (-not $pandoc) { throw "Pandoc not found. Install it with: winget install --id JohnMacFarlane.Pandoc (then reopen the terminal)." }

foreach ($f in $files) {
    if ([IO.Path]::GetExtension($f).ToLower() -notin @(".md", ".markdown", ".docx", ".html", ".htm")) {
        throw "Unsupported input type: $f (use .md, .markdown, .docx or .html)."
    }
}
$first = $files[0]
$inDir = Split-Path $first -Parent
$ext   = [IO.Path]::GetExtension($first).ToLower()
$base  = [IO.Path]::GetFileNameWithoutExtension($first)
$isMd  = $ext -in ".md", ".markdown"
if ($Merge) {
    foreach ($f in $files) {
        if ([IO.Path]::GetExtension($f).ToLower() -notin ".md", ".markdown") { throw "-Merge works with Markdown files only." }
    }
}
if ($Format -eq "md" -and $isMd) { throw "Input is already Markdown." }

$outName = if ($Merge) { "combined" } else { $base }
if (-not $OutputFile) { $OutputFile = Join-Path $inDir "$outName.$Format" }
$outPath = [IO.Path]::GetFullPath($OutputFile)
foreach ($f in $files) { if ($outPath -eq $f) { throw "Output cannot overwrite an input file." } }
if ((Test-Path -LiteralPath $outPath) -and -not $Force) {
    throw "Output already exists: $outPath. Use -Force to overwrite."
}

$utf8 = New-Object Text.UTF8Encoding $false
$text = ""
if ($isMd) { foreach ($f in $files) { $text += [IO.File]::ReadAllText($f, [Text.Encoding]::UTF8) + "`n" } }

# Reader / writer
if ($isMd) { $argsList = @("--from=gfm+yaml_metadata_block+tex_math_dollars+footnotes") }
elseif ($ext -eq ".docx") { $argsList = @("--from=docx", "--extract-media=${base}_media") }
else { $argsList = @("--from=html") }
if ($Format -eq "md") { $argsList += @("--to=gfm-raw_html", "--wrap=none") } else { $argsList += @("--to=$Format", "--standalone") }
$argsList += "--output=$outPath"

# Resource path: folder of every input, so relative images resolve
$sep = [string][IO.Path]::PathSeparator
$rp = "." + ((($files | ForEach-Object { Split-Path $_ -Parent }) | ForEach-Object { $sep + $_ }) -join "")
$argsList += "--resource-path=$rp"

# Right-to-left (Markdown input only): add dir/lang unless the file already sets them
if ($isMd) {
    if ($Rtl -eq "on" -or ($Rtl -eq "auto" -and $text -match '\p{IsHebrew}')) {
        if ($text -notmatch '(?m)^dir:')  { $argsList += @("-M", "dir=rtl") }
        if ($text -notmatch '(?m)^lang:') { $argsList += @("-M", "lang=he") }
        if ($Format -eq "docx") { $argsList += "--lua-filter=$(Join-Path $skillDir 'filters\ltr-code.lua')" }
    }
    if ($text -notmatch '(?m)^title:') {
        if ($Format -eq "html") { $argsList += @("-M", "pagetitle=$outName") }
        if ($Format -eq "epub") { $argsList += @("-M", "title=$outName") }
    }
}

if ($Toc -and $Format -ne "md") { $argsList += "--toc" }
if ($Format -eq "html") { $argsList += "--embed-resources" }

# Paper size / margins
if ($Margin -and $Margin -notmatch '^[0-9]+(\.[0-9]+)?(cm|mm|in|pt)$') {
    throw "-Margin must look like 2.5cm, 20mm, 1in or 70pt."
}
$tmpFiles = @()
try {
    if ($Format -eq "pdf") {
        if (-not (Get-Command typst -ErrorAction SilentlyContinue)) {
            throw "Typst PDF engine not found. Install it with: winget install --id Typst.Typst, then reopen the terminal."
        }
        $argsList += "--pdf-engine=typst"
        $tp = switch ($Paper) { "letter" { "us-letter" } "legal" { "us-legal" } "a5" { "a5" } default { "a4" } }
        $m = if ($Margin) { $Margin } else { "2.5cm" }
        $yaml = "papersize: $tp`nmargin:`n  x: $m`n  y: $m`n"
        $yamlPath = Join-Path ([IO.Path]::GetTempPath()) ("conv-" + [guid]::NewGuid().ToString("N") + ".yaml")
        [IO.File]::WriteAllText($yamlPath, $yaml, $utf8); $tmpFiles += $yamlPath
        $argsList += "--metadata-file=$yamlPath"
    }

    if ($Format -in @("docx", "odt")) {
        if (-not $ReferenceDoc -and $Format -eq "docx") { $ReferenceDoc = Join-Path $skillDir "templates\reference.docx" }
        if ($ReferenceDoc) {
            if (-not (Test-Path -LiteralPath $ReferenceDoc)) { throw "Reference document not found: $ReferenceDoc" }
            $ref = (Resolve-Path -LiteralPath $ReferenceDoc).Path
            # Explicit -Paper/-Margin on a Word file: patch a temporary copy of the template
            if ($Format -eq "docx" -and ($PSBoundParameters.ContainsKey('Paper') -or $PSBoundParameters.ContainsKey('Margin'))) {
                $mm = if ($Margin) { $Margin } else { "2.5cm" }
                $null = $mm -match '^([0-9.]+)(cm|mm|in|pt)$'
                $factor = @{ cm = 567; mm = 56.7; "in" = 1440; pt = 20 }[$Matches[2]]
                $tw = [int]([double]::Parse($Matches[1], [Globalization.CultureInfo]::InvariantCulture) * $factor)
                switch ($Paper) {
                    "letter" { $pw = 12240; $ph = 15840 }
                    "legal"  { $pw = 12240; $ph = 20160 }
                    "a5"     { $pw = 8391;  $ph = 11906 }
                    default  { $pw = 11906; $ph = 16838 }
                }
                $sect = "<w:sectPr><w:pgSz w:w=`"$pw`" w:h=`"$ph`"/><w:pgMar w:top=`"$tw`" w:right=`"$tw`" w:bottom=`"$tw`" w:left=`"$tw`" w:header=`"709`" w:footer=`"709`" w:gutter=`"0`"/></w:sectPr>"
                $tmpRef = Join-Path ([IO.Path]::GetTempPath()) ("conv-" + [guid]::NewGuid().ToString("N") + ".docx")
                Copy-Item -LiteralPath $ref -Destination $tmpRef; $tmpFiles += $tmpRef
                Add-Type -AssemblyName System.IO.Compression
                Add-Type -AssemblyName System.IO.Compression.FileSystem
                $zip = [IO.Compression.ZipFile]::Open($tmpRef, [IO.Compression.ZipArchiveMode]::Update)
                try {
                    $entry = $zip.GetEntry("word/document.xml")
                    $sr = New-Object IO.StreamReader($entry.Open(), [Text.Encoding]::UTF8)
                    $xml = $sr.ReadToEnd(); $sr.Close()
                    $xml = [regex]::Replace($xml, '<w:sectPr\b[^>]*?/>|<w:sectPr\b.*?</w:sectPr>', $sect, [Text.RegularExpressions.RegexOptions]::Singleline)
                    $entry.Delete()
                    $newEntry = $zip.CreateEntry("word/document.xml")
                    $sw = New-Object IO.StreamWriter($newEntry.Open(), $utf8)
                    $sw.Write($xml); $sw.Close()
                } finally { $zip.Dispose() }
                $ref = $tmpRef
            }
            $argsList += "--reference-doc=$ref"
        }
    }

    # Run from the first input's folder so relative images/includes resolve.
    Push-Location -LiteralPath $inDir
    try {
        if ($PandocArgs) { $argsList += $PandocArgs }
        & $pandoc.Source @argsList @files
        if ($LASTEXITCODE -ne 0) { throw "Pandoc failed with exit code $LASTEXITCODE." }
    } finally {
        Pop-Location
    }
} finally {
    foreach ($t in $tmpFiles) { Remove-Item -LiteralPath $t -Force -ErrorAction SilentlyContinue }
}
Write-Host "Created: $outPath" -ForegroundColor Green
