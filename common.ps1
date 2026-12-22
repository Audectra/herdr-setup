# Functions install.ps1 and update.ps1 share. A failure is thrown with the message the
# person reads; the scripts print it and exit 1.
$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

$repo = $PSScriptRoot
$herdrHome = if ($env:HERDR_APP_HOME) { $env:HERDR_APP_HOME } else { Join-Path $HOME ".config/herdr-app" }
$installed = Join-Path $repo ".installed"
$modPath = "mods/my-sheet-side"
$layoutPath = "layouts/my-main.json"
$notesPath = "AGENTS.local.md"
$utf8 = [System.Text.UTF8Encoding]::new($false)

class CheckFailed : System.Exception { CheckFailed([string]$message) : base($message) {} }

# Native tools report on stderr; with "Stop" PowerShell would turn that into an exception.
function Invoke-Native([string]$exe, [string[]]$arguments) {
  $ErrorActionPreference = "Continue"
  $output = & $exe @arguments 2>&1 | ForEach-Object { "$_" }
  [pscustomobject]@{ Code = $LASTEXITCODE; Output = ($output -join "`n") }
}

# Line endings never depend on this machine's git configuration.
function Invoke-Git([string[]]$arguments, [string]$in = $repo) {
  Invoke-Native "git" (@("-C", $in, "-c", "core.autocrlf=false", "-c", "core.safecrlf=false") + $arguments)
}

function Assert-Git([string[]]$arguments, [string]$in = $repo) {
  $result = Invoke-Git $arguments $in
  if ($result.Code -ne 0) { throw "git $($arguments -join ' ') failed: $($result.Output)" }
  $result.Output
}

# Herdr writes these into every mod folder; they belong to nobody's edits.
function Test-Generated([string]$path) {
  $name = Split-Path $path -Leaf
  $name -eq "jsconfig.json" -or $name -like "*.d.ts"
}

function Test-Binary([string]$path) { ([IO.File]::ReadAllBytes($path)) -contains [byte]0 }
function Write-Text([string]$path, [string]$text) { [IO.File]::WriteAllText($path, $text, $utf8) }

# Copies each non-generated file, text with LF line endings.
function Copy-Lf([string]$source, [string]$target, [scriptblock]$transform = { param($text) $text }) {
  New-Item -ItemType Directory -Force $target | Out-Null
  foreach ($file in Get-ChildItem $source -Recurse -File) {
    if (Test-Generated $file.FullName) { continue }
    $to = Join-Path $target ([IO.Path]::GetRelativePath($source, $file.FullName))
    New-Item -ItemType Directory -Force (Split-Path $to) | Out-Null
    if (Test-Binary $file.FullName) { Copy-Item $file.FullName $to; continue }
    Write-Text $to (& $transform ([IO.File]::ReadAllText($file.FullName, $utf8).Replace("`r`n", "`n")))
  }
}

function New-WorkFolder {
  $work = Join-Path ([IO.Path]::GetTempPath()) "herdr-setup-$([guid]::NewGuid().ToString('n'))"
  New-Item -ItemType Directory $work | Out-Null
  $work
}

function Get-HerdrVersion {
  $result = Invoke-Native "herdr-app" @("--version")
  $version = ($result.Output -split '\s+')[-1]
  if ($result.Code -ne 0 -or $version -notmatch '^\d+(\.\d+)+$') { throw "Could not read the Herdr version: $($result.Output)" }
  $version
}

function Get-Branch { (Invoke-Git @("branch", "--show-current")).Output }

# Herdr's sheet-side under the name of the modified copy, with the version it comes from.
function Copy-Shipped([string]$target, [string]$version) {
  Copy-Lf (Join-Path $herdrHome "mods/sheet-side") $target {
    param($text)
    ($text -replace '(\bmod\s*:\s*|"mod"\s*:\s*)"sheet-side"', '$1"my-sheet-side"').Replace("mods/sheet-side/", "mods/my-sheet-side/")
  }
  $manifest = Join-Path $target "mod.json"
  $json = Get-Content $manifest -Raw | ConvertFrom-Json
  $json | Add-Member -Force -NotePropertyName cloned_from -NotePropertyValue ([ordered]@{ name = "sheet-side"; version = $version })
  # ConvertTo-Json writes CRLF on Windows.
  Write-Text $manifest (($json | ConvertTo-Json -Depth 20).Replace("`r`n", "`n") + "`n")
}

# Herdr's main layout with every sheet-side block on my-sheet-side.
function New-Layout([string]$version) {
  $raw = [IO.File]::ReadAllText((Join-Path $herdrHome "layouts/main.json"), $utf8)
  $pattern = '("mod"\s*:\s*)"sheet-side"'
  if (-not [regex]::IsMatch($raw, $pattern)) { throw "Herdr's layouts/main.json no longer uses sheet-side. Nothing was changed." }
  $nl = if ($raw.Contains("`r`n")) { "`r`n" } else { "`n" }
  $text = [regex]::Replace($raw, $pattern, '$1"my-sheet-side"')
  $text = ([regex]'^\s*\{').Replace($text, "{$nl  `"cloned_from`": { `"name`": `"main`", `"version`": `"$version`" },", 1)
  $null = $text | ConvertFrom-Json
  $text
}

# Everything an install puts into the Herdr home, laid out as it is there.
function New-Stage([string]$stage, [string]$version) {
  if (-not (Test-Path (Join-Path $herdrHome "mods/sheet-side"))) { throw "Herdr no longer ships mods/sheet-side. Nothing was changed." }
  Copy-Lf (Join-Path $repo $modPath) (Join-Path $stage $modPath)
  New-Item -ItemType Directory (Join-Path $stage "layouts") | Out-Null
  Write-Text (Join-Path $stage $layoutPath) (New-Layout $version)
  # The installed notes lead an agent back to the checkout they came from.
  Write-Text (Join-Path $stage $notesPath) ([IO.File]::ReadAllText((Join-Path $repo $notesPath), $utf8).Replace("`r`n", "`n").Replace("{{checkout}}", $repo))
}

function Test-SameFile([string]$a, [string]$b) {
  (Test-Path $a) -and (Test-Path $b) -and
    [Convert]::ToBase64String([IO.File]::ReadAllBytes($a)) -ceq [Convert]::ToBase64String([IO.File]::ReadAllBytes($b))
}

# Installed files somebody changed in the Herdr home. One that already equals what is about to
# be installed was carried into the repository, so nothing of it is lost.
function Assert-NoHomeEdits([string]$stage, [string]$script) {
  $paths = @($layoutPath, $notesPath)
  $mod = Join-Path $herdrHome $modPath
  if (Test-Path $mod) {
    $paths += Get-ChildItem $mod -Recurse -File | Where-Object { -not (Test-Generated $_.FullName) } |
      ForEach-Object { [IO.Path]::GetRelativePath($herdrHome, $_.FullName).Replace("\", "/") }
  }
  $edited = @($paths | Where-Object {
      $live = Join-Path $herdrHome $_
      (Test-Path $live) -and -not (Test-SameFile $live (Join-Path $installed $_)) -and -not (Test-SameFile $live (Join-Path $stage $_))
    })
  if ($edited) {
    throw (@("Edited in the Herdr home since the last install:") + @($edited | ForEach-Object { "  $_" }) +
      @("Nothing was changed. Carry the edits into the repository, or run $script -Force to overwrite them.")) -join "`n"
  }
}

# Replaces the three parts in the Herdr home; when one cannot be replaced, all go back.
function Copy-ToHome([string]$stage, [string]$backup) {
  $liveMod = Join-Path $herdrHome $modPath
  New-Item -ItemType Directory $backup | Out-Null
  $undo = [System.Collections.Generic.Stack[scriptblock]]::new()
  $current = $modPath
  try {
    $oldMod = Join-Path $backup "mod"
    if (Test-Path $liveMod) {
      # One rename: a file held open inside fails it before anything has moved.
      [IO.Directory]::Move($liveMod, $oldMod)
      $undo.Push({ [IO.Directory]::Move($oldMod, $liveMod) }.GetNewClosure())
    }
    $undo.Push({ if (Test-Path $liveMod) { Remove-Item $liveMod -Recurse -Force } }.GetNewClosure())
    [IO.Directory]::Move((Join-Path $stage $modPath), $liveMod)

    foreach ($current in $layoutPath, $notesPath) {
      $live = Join-Path $herdrHome $current
      if (Test-SameFile $live (Join-Path $stage $current)) { continue }
      $old = if (Test-Path $live) { , [IO.File]::ReadAllBytes($live) } else { $null }
      $undo.Push({ if ($null -eq $old) { if (Test-Path $live) { Remove-Item $live } } else { [IO.File]::WriteAllBytes($live, $old) } }.GetNewClosure())
      try { [IO.File]::WriteAllBytes($live, [IO.File]::ReadAllBytes((Join-Path $stage $current))) }
      catch { if (Test-SameBytes $live $old) { $null = $undo.Pop() }; throw }
    }
  } catch {
    $reason = $_.Exception.GetBaseException().Message
    while ($undo.Count) { & $undo.Pop() }
    throw "Could not install $current. The previous files are back.`n$reason"
  }
}

function Test-SameBytes([string]$path, $bytes) {
  if (-not (Test-Path $path)) { return $null -eq $bytes }
  $null -ne $bytes -and [Convert]::ToBase64String([IO.File]::ReadAllBytes($path)) -ceq [Convert]::ToBase64String($bytes)
}

function Install-Setup([string]$version, [bool]$force) {
  $built = (Get-Content (Join-Path $repo "$modPath/mod.json") -Raw | ConvertFrom-Json).cloned_from.version
  if ($built -ne $version) {
    $next = if ((Get-Branch) -eq "main") { "Run update.ps1." } else { "Run update.ps1 on main, merge main into this branch, then install again." }
    throw "The sidebar is built for Herdr $built, but $version is running. $next"
  }
  $work = New-WorkFolder
  $keepWork = $false
  try {
    $stage = Join-Path $work "stage"
    New-Stage $stage $version
    if (-not $force) { Assert-NoHomeEdits $stage "install.ps1" }
    $record = Join-Path $work "record"
    Copy-Item $stage $record -Recurse
    $check = Invoke-Native "herdr-app" @("check", (Join-Path $stage $modPath))
    if ($check.Code -ne 0) { throw [CheckFailed]::new($check.Output) }
    # Should putting the old files back fail too, the backup is all that is left of them.
    $keepWork = $true
    try { Copy-ToHome $stage (Join-Path $work "backup"); $keepWork = $false }
    catch { if ($_.Exception.Message -like "*The previous files are back.*") { $keepWork = $false }; throw }
    if (Test-Path $installed) { Remove-Item $installed -Recurse -Force }
    Copy-Item $record $installed -Recurse
  } finally {
    if ($keepWork) { [Console]::Error.WriteLine("The replaced sidebar is in $work.") }
    else { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }
  }
  Write-Host "Installed for Herdr $version."
}
