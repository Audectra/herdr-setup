#requires -Version 7
<#
.SYNOPSIS
Brings the running Herdr's sidebar in and installs it with the modifications.
.DESCRIPTION
Commits Herdr's sidebar to the branch "shipped", merges that into main and installs.
-Force overwrites installed files that were edited in the Herdr home.
#>
param([switch]$Force)
. (Join-Path $PSScriptRoot "common.ps1")

# Commits the running Herdr's sidebar to "shipped" without touching the checkout.
function Add-ShippedVersion([string]$version, [string]$work) {
  $manifest = Assert-Git @("show", "shipped:$modPath/mod.json") | ConvertFrom-Json
  if ($manifest.cloned_from.version -eq $version) { return }
  $tree = Join-Path $work "shipped"
  $null = Assert-Git @("worktree", "add", "--quiet", $tree, "shipped")
  try {
    Remove-Item (Join-Path $tree $modPath) -Recurse -Force
    Copy-Shipped (Join-Path $tree $modPath) $version
    $null = Assert-Git @("add", "--all", "--", $modPath) $tree
    $null = Assert-Git @("commit", "--quiet", "-m", "chore: add Herdr $version's sheet-side as my-sheet-side") $tree
  } finally { $null = Invoke-Git @("worktree", "remove", "--force", $tree) }
}

$work = New-WorkFolder
try {
  $version = Get-HerdrVersion
  if ((Get-Branch) -ne "main") { throw "update.ps1 runs on main, and another branch is checked out. Nothing was changed." }
  if ((Assert-Git @("status", "--porcelain")) -or (Invoke-Git @("rev-parse", "--quiet", "--verify", "MERGE_HEAD")).Code -eq 0) {
    throw "The repository has uncommitted changes. Nothing was changed."
  }
  $stage = Join-Path $work "stage"
  New-Stage $stage $version
  if (-not $Force) { Assert-NoHomeEdits $stage "update.ps1" }
  # A fresh clone has "shipped" only as the remote's branch.
  if ((Invoke-Git @("rev-parse", "--quiet", "--verify", "refs/heads/shipped")).Code -ne 0) {
    if ((Invoke-Git @("rev-parse", "--quiet", "--verify", "refs/remotes/origin/shipped")).Code -ne 0) {
      throw 'There is no branch "shipped", neither here nor as origin/shipped. It holds Herdr''s untouched sidebar and is needed for the merge. Run "git fetch origin shipped:shipped", then run update.ps1 again. Nothing was changed.'
    }
    $null = Assert-Git @("branch", "--no-track", "shipped", "refs/remotes/origin/shipped")
  }

  Add-ShippedVersion $version $work
  $merge = Invoke-Git @("merge", "--no-ff", "-m", "chore: merge Herdr $version's sidebar", "shipped")
  if ($merge.Code -ne 0) {
    $files = Assert-Git @("diff", "--name-only", "--diff-filter=U")
    if (-not $files) { throw "git merge failed: $($merge.Output)" }
    throw (@("Herdr $version clashes with your modifications in:") + @($files -split "`n" | ForEach-Object { "  $_" }) +
      @("Resolve them, commit, then run install.ps1. The running sidebar is unchanged.")) -join "`n"
  }
  Install-Setup $version $Force
}
catch [CheckFailed] {
  [Console]::Error.WriteLine("Herdr $version is merged into main, but herdr-app check failed. The running sidebar is unchanged. Fix it, commit, then run install.ps1.`n$($_.Exception.Message)")
  exit 1
}
catch {
  [Console]::Error.WriteLine($_.Exception.Message)
  exit 1
}
finally { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }
