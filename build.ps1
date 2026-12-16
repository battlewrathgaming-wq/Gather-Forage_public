#Requires -Version 7.2
# Build in a fresh extracted source tree. Supply the publisher's .120 GitHub ZIP.
param([Parameter(Mandatory)][string]$DatabaseZip)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$pin='639112e5d19a59595e10429de37a8136ca3e61a5'
function Invoke-NodeBuild {
    & node @args
    if($LASTEXITCODE -ne 0){throw "Node failed for $args"}
}
$archive=(Resolve-Path -LiteralPath $DatabaseZip).Path
Push-Location $PSScriptRoot
try {
    if (Test-Path 'tools/target-index/builds/forever-002') { throw 'Use a clean copy of the source.' }
    $capture='tools/dbslim/inputs/forever-71139-20261208'
    $manifest=Get-Content -Raw "$capture/manifest.json" | ConvertFrom-Json
    $db=[IO.Compression.ZipFile]::OpenRead($archive)
    try {
        foreach($f in $manifest.files){
            if($f.path -notmatch '^forever/(ForeverDB(?:_Full)?/ForeverDB(?:_Full)?(?:_\d+)?\.lua)$'){continue}
            $entry=$db.GetEntry("forever-db-$pin/$($Matches[1])")
            if(!$entry -or $entry.Length -gt 16000000){throw "Invalid database entry for $($f.path)"}
            $reader=[IO.StreamReader]::new($entry.Open())
            try{$content=$reader.ReadToEnd().Replace(([string][char]13),'').Replace(([string][char]10),([string][char]13+[char]10))}finally{$reader.Dispose()}
            $file=Join-Path $capture $f.path
            New-Item -ItemType Directory -Force (Split-Path $file) | Out-Null
            Set-Content -LiteralPath $file -Value $content -NoNewline -Encoding utf8NoBOM
            if((Get-FileHash -LiteralPath $file).Hash -ne $f.sha256){throw "Wrong source for $file"}
        }
    } finally { $db.Dispose() }
    $art='research/resource-map-overview/2026-12-11/native-art'
    $index='tools/resource-map-index/builds/spots-002'
    Invoke-NodeBuild tools/target-index/build.cjs --build forever-002 --spots
    Invoke-NodeBuild tools/resource-map-index/build.mjs --spots --out $index
    Invoke-NodeBuild tools/resource-map-index/package.mjs --input $index --out "$art/locations-002" --source "$art/addons/GatherNext_ResourceMapLab" --version 0.5.3
    Invoke-NodeBuild tools/target-index/guide/guidance/build.cjs --displays
    Invoke-NodeBuild release.cjs
} finally { Pop-Location }
