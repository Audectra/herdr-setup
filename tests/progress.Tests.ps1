# Runs the hook script with a stand-in "hc" that writes down its arguments.
BeforeAll {
  $script = (Join-Path (Split-Path $PSScriptRoot) "mods/my-sheet-side/progress.sh").Replace("\", "/")
  $names = "PATH", "HC_TERMINAL_ID", "CLAUDE_CODE_ENTRYPOINT", "HC_LOG", "HC_EXIT"
  $old = @{}
  foreach ($name in $names) { $old[$name] = [Environment]::GetEnvironmentVariable($name) }
  # Git's own bash: a plain "bash" can be the one of WSL.
  $bash = Join-Path (git --exec-path) "../../../bin/bash.exe"

  function Invoke-Hook([hashtable]$fields) {
    $output = $fields | ConvertTo-Json -Compress | & $bash $script 2>&1
    [pscustomobject]@{
      Code = $LASTEXITCODE
      Output = "$output"
      Labels = if (Test-Path $env:HC_LOG) { (Get-Content $env:HC_LOG) -join "`n" } else { "" }
    }
  }
}

AfterAll { foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $old[$name]) } }

Describe "ProgressHook" {
  BeforeEach {
    $bin = Join-Path $TestDrive ([guid]::NewGuid().ToString("n"))
    New-Item -ItemType Directory $bin | Out-Null
    [IO.File]::WriteAllText("$bin/hc", "#!/usr/bin/env bash`necho `"`$*`" >> `"`$HC_LOG`"`necho out; echo err >&2`nexit `$HC_EXIT`n")
    $env:PATH = "$bin$([IO.Path]::PathSeparator)$($old.PATH)"
    $env:HC_LOG = "$bin/log".Replace("\", "/")
    $env:HC_EXIT = "0"
    $env:HC_TERMINAL_ID = "t1"
    $env:CLAUDE_CODE_ENTRYPOINT = "cli"
  }

  It "Hook_<Case>_SetsOrRemovesOnlyThatLabel" -ForEach @(
    @{ Case = "SessionReports"; Label = "progress=3/7"
      Fields = @{ hook_event_name = "PreToolUse"; tool_input = @{ command = 'echo progress 3/7; echo "x"' } } }
    @{ Case = "SessionNamesStep"; Label = "progress=3/7 run the tests"
      Fields = @{ hook_event_name = "PreToolUse"; tool_input = @{ command = 'echo progress 3/7 run the tests ; echo "x"' } } }
    @{ Case = "StepEndsAtLineBreak"; Label = "progress=3/7 run the tests"
      Fields = @{ hook_event_name = "PreToolUse"; tool_input = @{ command = "echo progress 3/7 run the tests`nls" } } }
    @{ Case = "SubAgentReports"; Label = "progress.a0123456789abcdef=3/7"
      Fields = @{ hook_event_name = "PreToolUse"; agent_id = "a0123456789abcdef"; tool_input = @{ command = "echo progress 3/7" } } }
    @{ Case = "UserSendsMessage"; Label = "progress="
      Fields = @{ hook_event_name = "UserPromptSubmit"; prompt = "go on" } }
    @{ Case = "SubAgentEnds"; Label = "progress.a0123456789abcdef="
      Fields = @{ hook_event_name = "SubagentStop"; agent_id = "a0123456789abcdef" } }
  ) {
    # Arrange
    # Act
    $result = Invoke-Hook $Fields
    # Assert
    $result.Labels | Should -Be "label t1 $Label"
    $result.Output | Should -BeNullOrEmpty
  }

  It "Hook_<Case>_ChangesNoLabel" -ForEach @(
    @{ Case = "SubAgentResultArrives"; Variable = $null; Value = $null
      Fields = @{ hook_event_name = "UserPromptSubmit"; prompt = "<task-notification>`n<task-id>a1</task-id>" } }
    @{ Case = "SubAgentHandsBack"; Variable = $null; Value = $null
      Fields = @{ hook_event_name = "UserPromptSubmit"; prompt = '<agent-message from="a1">done</agent-message>' } }
    @{ Case = "HcNoteArrives"; Variable = $null; Value = $null
      Fields = @{ hook_event_name = "UserPromptSubmit"; prompt = "<hc>t2 is blocked (permission).</hc>" } }
    @{ Case = "NestedHeadlessSession"; Variable = "CLAUDE_CODE_ENTRYPOINT"; Value = "sdk-cli"
      Fields = @{ hook_event_name = "UserPromptSubmit"; prompt = "go on" } }
    @{ Case = "OutsideHerdr"; Variable = "HC_TERMINAL_ID"; Value = $null
      Fields = @{ hook_event_name = "UserPromptSubmit"; prompt = "go on" } }
  ) {
    # Arrange
    if ($Variable) { [Environment]::SetEnvironmentVariable($Variable, $Value) }
    # Act
    $result = Invoke-Hook $Fields
    # Assert
    $result.Labels | Should -BeNullOrEmpty
    $result.Code | Should -Be 0
    $result.Output | Should -BeNullOrEmpty
  }

  It "Hook_HcFails_StaysSilentAndSucceeds" {
    # Arrange
    $env:HC_EXIT = "1"
    # Act
    $result = Invoke-Hook @{ hook_event_name = "UserPromptSubmit"; prompt = "go on" }
    # Assert
    $result.Labels | Should -Be "label t1 progress="
    $result.Code | Should -Be 0
    $result.Output | Should -BeNullOrEmpty
  }
}
