#requires -Version 7
<#
.SYNOPSIS
Installs the checked-out sidebar, its layout and AGENTS.local.md into the Herdr home.
.DESCRIPTION
Installs the working tree, committed or not. Stops when an installed file was edited in the
Herdr home since the last install; -Force overwrites such edits.
#>
param([switch]$Force)
. (Join-Path $PSScriptRoot "common.ps1")

try { Install-Setup (Get-HerdrVersion) $Force }
catch [CheckFailed] {
  [Console]::Error.WriteLine("herdr-app check failed. Nothing was changed.`n$($_.Exception.Message)")
  exit 1
}
catch {
  [Console]::Error.WriteLine($_.Exception.Message)
  exit 1
}
