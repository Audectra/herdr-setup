# Runs both scripts against a throwaway repository and Herdr home. "herdr-app" is a stand-in
# whose version and check result a test sets.
BeforeAll {
  $source = Split-Path $PSScriptRoot
  $oldPath = $env:PATH
  $oldHome = $env:HERDR_APP_HOME
  $utf8 = [System.Text.UTF8Encoding]::new($false)

  function Write-Lines([string]$path, [string[]]$lines, [string]$nl = "`n") {
    New-Item -ItemType Directory -Force (Split-Path $path) | Out-Null
    [IO.File]::WriteAllText($path, (($lines -join $nl) + $nl), $utf8)
  }
  function Invoke-RepoGit { $out = git -C $repo -c user.name=t -c user.email=t@t @args 2>&1; if ($LASTEXITCODE) { throw "git $args`: $out" }; $out }
  function Set-Herdr([string]$version, [int]$check = 0) {
    Write-Lines "$bin/herdr-app.ps1" @("if (`$args[0] -eq '--version') { 'herdr-app $version'; exit 0 }", "'check output'; exit $check")
  }
  function Set-Shipped([string[]]$agents) { Write-Lines "$herdr/mods/sheet-side/agents.js" $agents "`r`n" }
  function Invoke-Script([string]$name, [string[]]$arguments = @()) {
    $output = & pwsh -NoProfile -File "$repo/$name" @arguments 2>&1 | ForEach-Object { "$_" }
    [pscustomobject]@{ Code = $LASTEXITCODE; Output = $output -join "`n" }
  }
  # Every file with its content: equal snapshots mean nothing changed.
  function Get-Snapshot([string]$folder) {
    (Get-ChildItem $folder -Recurse -File | Sort-Object FullName | ForEach-Object { "$($_.FullName) $((Get-FileHash $_.FullName).Hash)" }) -join "`n"
  }
  # As in a fresh clone.
  function Set-OnlyOriginShipped {
    Invoke-RepoGit update-ref refs/remotes/origin/shipped shipped
    Invoke-RepoGit branch -q -D shipped
  }
  function Get-Refs { (Invoke-RepoGit for-each-ref "--format=%(refname) %(objectname)") -join "`n" }
}

AfterAll { $env:PATH = $oldPath; $env:HERDR_APP_HOME = $oldHome }

Describe "Scripts" {
  BeforeEach {
    $root = Join-Path $TestDrive ([guid]::NewGuid().ToString("n"))
    $repo = "$root/repo"; $herdr = "$root/home"; $bin = "$root/bin"
    New-Item -ItemType Directory $repo, $herdr, $bin | Out-Null
    $env:HERDR_APP_HOME = $herdr
    $env:PATH = "$bin$([IO.Path]::PathSeparator)$oldPath"
    Set-Herdr "1.0"

    $shipped = "one", "two", "three", "four", "five", "six", "seven", "eight"
    Set-Shipped $shipped
    Write-Lines "$herdr/mods/sheet-side/mod.json" '{ "place": "none" }'
    Write-Lines "$herdr/layouts/main.json" '{', '  "content": { "mod": "sheet-side" }', '}' "`r`n"

    # "shipped" holds version 1.0; main changes line two.
    Invoke-RepoGit init -q -b shipped
    Invoke-RepoGit config user.name t
    Invoke-RepoGit config user.email t@t
    Write-Lines "$repo/mods/my-sheet-side/agents.js" $shipped
    Write-Lines "$repo/mods/my-sheet-side/mod.json" '{ "place": "none", "cloned_from": { "name": "sheet-side", "version": "1.0" } }'
    Invoke-RepoGit add .
    Invoke-RepoGit commit -q -m shipped
    Invoke-RepoGit switch -q -c main
    Write-Lines "$repo/mods/my-sheet-side/agents.js" (@("one", "two modified") + $shipped[2..7])
    Write-Lines "$repo/mods/my-sheet-side/README.md" "notes"
    Copy-Item "$source/*.ps1", "$source/.gitignore", "$source/.gitattributes" $repo
    Invoke-RepoGit add .
    Invoke-RepoGit commit -q -m modified

    (Invoke-Script "install.ps1").Output | Should -Be "Installed for Herdr 1.0."
  }

  Context "install.ps1" {
    It "Install_CheckFails_LeavesHomeUnchanged" {
      # Arrange
      Set-Herdr "1.0" -check 1
      Write-Lines "$repo/mods/my-sheet-side/agents.js" "broken"
      $before = Get-Snapshot $herdr
      # Act
      $result = Invoke-Script "install.ps1"
      # Assert
      $result.Code | Should -Be 1
      $result.Output | Should -Match "herdr-app check failed. Nothing was changed.\s+check output"
      Get-Snapshot $herdr | Should -Be $before
    }

    It "Install_OtherHerdrVersionOn<Branch>_RefusesAndNamesTheWay" -ForEach @(
      @{ Branch = "main"; Next = "Run update.ps1." }
      @{ Branch = "change"; Next = "Run update.ps1 on main, merge main into this branch, then install again." }
    ) {
      # Arrange
      if ($Branch -ne "main") { Invoke-RepoGit switch -q -c $Branch }
      Set-Herdr "1.1"
      $before = Get-Snapshot $herdr
      # Act
      $result = Invoke-Script "install.ps1"
      # Assert
      $result.Code | Should -Be 1
      $result.Output | Should -Be "The sidebar is built for Herdr 1.0, but 1.1 is running. $Next"
      Get-Snapshot $herdr | Should -Be $before
    }

    It "Install_EditedInHome_<Path>_StopsAndNamesIt" -ForEach @(
      @{ Path = "mods/my-sheet-side/agents.js" }
      @{ Path = "mods/my-sheet-side/README.md" }
      @{ Path = "layouts/my-main.json" }
    ) {
      # Arrange
      Write-Lines "$herdr/$Path" "edited here"
      $before = Get-Snapshot $herdr
      # Act
      $result = Invoke-Script "install.ps1"
      # Assert
      $result.Code | Should -Be 1
      $result.Output | Should -Match ([regex]::Escape($Path))
      Get-Snapshot $herdr | Should -Be $before
    }

    It "Install_HomeEditCarriedIntoRepository_Installs" {
      # Arrange
      Write-Lines "$herdr/mods/my-sheet-side/README.md" "edited here"
      Write-Lines "$repo/mods/my-sheet-side/README.md" "edited here"
      # Act
      $result = Invoke-Script "install.ps1"
      # Assert
      $result.Code | Should -Be 0
    }

    It "Install_NotesNameTheCheckout_FillsInItsPath" {
      # Arrange
      Write-Lines "$repo/mods/my-sheet-side/README.md" "source: {{checkout}}"
      # Act
      $result = Invoke-Script "install.ps1"
      # Assert
      $result.Code | Should -Be 0
      Get-Content "$herdr/mods/my-sheet-side/README.md" | Should -Be "source: $((Get-Item $repo).FullName)"
    }

    It "Install_EditedInHomeWithForce_Overwrites" {
      # Arrange
      Write-Lines "$herdr/mods/my-sheet-side/README.md" "edited here"
      # Act
      $result = Invoke-Script "install.ps1" "-Force"
      # Assert
      $result.Code | Should -Be 0
      Get-Content "$herdr/mods/my-sheet-side/README.md" | Should -Be "notes"
    }

    It "Install_PersonsOwnNotes<Case>_LeavesThemAsTheyWere" -ForEach @(
      @{ Case = ""; Arguments = @() }
      @{ Case = "WithForce"; Arguments = @("-Force") }
    ) {
      # Arrange
      Write-Lines "$herdr/AGENTS.local.md" "my own", "notes" "`r`n"
      $before = (Get-FileHash "$herdr/AGENTS.local.md").Hash
      # Act
      $result = Invoke-Script "install.ps1" $Arguments
      # Assert
      $result.Code | Should -Be 0
      (Get-FileHash "$herdr/AGENTS.local.md").Hash | Should -Be $before
    }

    It "Install_NoNotesOfThePerson_CreatesNone" {
      # Arrange
      # Act
      $result = Invoke-Script "install.ps1"
      # Assert
      $result.Code | Should -Be 0
      Test-Path "$herdr/AGENTS.local.md" | Should -BeFalse
    }

    It "Install_<Held>HeldOpen_PutsEverythingBack" -ForEach @(
      @{ Held = "mods/my-sheet-side/agents.js" }
      @{ Held = "layouts/my-main.json" }
    ) {
      # Arrange
      Write-Lines "$repo/mods/my-sheet-side/agents.js" "new"
      Write-Lines "$herdr/layouts/main.json" '{ "content": { "mod": "sheet-side" }, "new": true }'
      $before = Get-Snapshot $herdr
      $handle = [IO.File]::Open("$herdr/$Held", "Open", "Read", "Read")
      # Act
      try { $result = Invoke-Script "install.ps1" } finally { $handle.Dispose() }
      # Assert
      $result.Code | Should -Be 1
      $result.Output | Should -Match "The previous files are back."
      Get-Snapshot $herdr | Should -Be $before
    }
  }

  Context "update.ps1" {
    It "Update_NoClash_InstallsNewVersionWithModifications" {
      # Arrange
      Set-Herdr "1.1"
      Set-Shipped ($shipped + "nine")
      # Act
      $result = Invoke-Script "update.ps1"
      # Assert
      $result.Code | Should -Be 0
      Get-Content "$herdr/mods/my-sheet-side/agents.js" | Should -Be (@("one", "two modified") + $shipped[2..7] + "nine")
      (Get-Content "$herdr/mods/my-sheet-side/mod.json" -Raw | ConvertFrom-Json).cloned_from.version | Should -Be "1.1"
      (Get-Content "$herdr/layouts/my-main.json" -Raw | ConvertFrom-Json).cloned_from.version | Should -Be "1.1"
      Invoke-RepoGit status --porcelain | Should -BeNullOrEmpty
    }

    It "Update_ShippedOnlyOnOrigin_CreatesItAndInstalls" {
      # Arrange
      Set-OnlyOriginShipped
      $origin = Invoke-RepoGit rev-parse origin/shipped
      Set-Herdr "1.1"
      Set-Shipped ($shipped + "nine")
      # Act
      $result = Invoke-Script "update.ps1"
      # Assert
      $result.Code | Should -Be 0
      Invoke-RepoGit rev-parse shipped~1 | Should -Be $origin
      Get-Content "$herdr/mods/my-sheet-side/agents.js" | Should -Contain "nine"
    }

    It "Update_Clash_NamesFilesAndLeavesHomeUnchanged" {
      # Arrange
      Set-Herdr "1.1"
      Set-Shipped (@("one", "two from Herdr") + $shipped[2..7])
      $before = Get-Snapshot $herdr
      # Act
      $result = Invoke-Script "update.ps1"
      # Assert
      $result.Code | Should -Be 1
      $result.Output | Should -Match "Herdr 1.1 clashes with your modifications in:\s+mods/my-sheet-side/agents.js\s+Resolve them"
      Get-Snapshot $herdr | Should -Be $before
    }

    It "Update_CheckFailsAfterMerge_LeavesHomeUnchangedAndSaysMerged" {
      # Arrange
      Set-Herdr "1.1" -check 1
      Set-Shipped ($shipped + "nine")
      $before = Get-Snapshot $herdr
      # Act
      $result = Invoke-Script "update.ps1"
      # Assert
      $result.Code | Should -Be 1
      $result.Output | Should -Match "Herdr 1.1 is merged into main, but herdr-app check failed."
      Get-Snapshot $herdr | Should -Be $before
      Invoke-RepoGit show "main:mods/my-sheet-side/agents.js" | Should -Contain "nine"
    }

    It "Update_<Case>_ChangesNothing" -ForEach @(
      @{ Case = "OtherBranch"; Prepare = { Invoke-RepoGit switch -q -c change }; Says = "another branch" }
      @{ Case = "Uncommitted"; Prepare = { Write-Lines "$repo/mods/my-sheet-side/README.md" "open work" }; Says = "uncommitted changes" }
      @{ Case = "EditedInHome"; Prepare = { Write-Lines "$herdr/mods/my-sheet-side/README.md" "edited here" }; Says = "update.ps1 -Force" }
      @{ Case = "UncommittedInFreshClone"; Says = "uncommitted changes"
        Prepare = { Set-OnlyOriginShipped; Write-Lines "$repo/mods/my-sheet-side/README.md" "open work" } }
      @{ Case = "NoShippedAnywhere"; Prepare = { Invoke-RepoGit branch -q -D shipped }; Says = 'no branch "shipped", neither here nor as origin/shipped' }
    ) {
      # Arrange
      . $Prepare
      Set-Herdr "1.1"
      Set-Shipped ($shipped + "nine")
      $homeBefore = Get-Snapshot $herdr
      $refsBefore = Get-Refs
      # Act
      $result = Invoke-Script "update.ps1"
      # Assert
      $result.Code | Should -Be 1
      $result.Output | Should -Match $Says
      $result.Output | Should -Match "Nothing was changed"
      Get-Snapshot $herdr | Should -Be $homeBefore
      Get-Refs | Should -Be $refsBefore
    }

    It "Update_SameVersionAgain_MakesNoCommit" {
      # Arrange
      Set-Herdr "1.1"
      Set-Shipped ($shipped + "nine")
      $null = Invoke-Script "update.ps1"
      $before = Get-Refs
      # Act
      $result = Invoke-Script "update.ps1"
      # Assert
      $result.Code | Should -Be 0
      Get-Refs | Should -Be $before
    }
  }
}
