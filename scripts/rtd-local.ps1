<# Coleta local sob demanda. Start cria um processo; Stop o encerra (com a sessao RTD). #>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory=$true)][ValidateSet("Start", "Stop", "Status", "Shortcuts")][string]$Action)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "rtd-host-common.ps1")
$taskName = "ControleRendaVariavel Coletor Local"
switch ($Action) {
    "Start" {
        if ($PSCmdlet.ShouldProcess($taskName, "iniciar coleta local")) {
            $mutex = Enter-LocalCollectorMutation
            try {
                $task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
                $previousRunTime = [DateTime]::MinValue
                if ($null -eq $task -or $task.State -notin @("Running", "Queued")) {
                    Register-CollectorTask -Name $taskName -Destination local
                    $task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
                    if ($null -eq $task) { throw "A tarefa '$taskName' não foi registrada." }
                    $previousRunTime = ($task | Get-ScheduledTaskInfo).LastRunTime
                    Start-ScheduledTask -TaskName $taskName
                } else {
                    $previousRunTime = ($task | Get-ScheduledTaskInfo).LastRunTime
                }
                Wait-LocalCollectorStart -Name $taskName -PreviousRunTime $previousRunTime
                Get-CollectorStatus -Name $taskName
            } finally {
                Exit-LocalCollectorMutation -Mutex $mutex
            }
        }
    }
    "Stop" {
        if ($PSCmdlet.ShouldProcess($taskName, "encerrar a coleta local")) {
            $mutex = Enter-LocalCollectorMutation
            try {
                $task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
                if ($null -ne $task -and $task.State -eq "Queued") {
                    $task = Wait-LocalCollectorQueued -Name $taskName
                }
                if ($null -ne $task -and $task.State -eq "Running") {
                    Stop-CollectorTask -Name $taskName -Destination local
                }
                Get-CollectorStatus -Name $taskName
            } finally {
                Exit-LocalCollectorMutation -Mutex $mutex
            }
        }
    }
    "Shortcuts" {
        $directory = Join-Path $ProjectDir ".docker-local"
        if ($PSCmdlet.ShouldProcess($directory, "criar atalhos de coleta local")) {
            New-Item -ItemType Directory -Path $directory -Force | Out-Null
            $shell = New-Object -ComObject WScript.Shell
            try {
                foreach ($item in @(@{Name="Iniciar coleta local"; Action="Start"}, @{Name="Parar coleta local"; Action="Stop"})) {
                    $shortcut = $shell.CreateShortcut((Join-Path $directory ($item.Name + ".lnk")))
                    $shortcut.TargetPath = Join-Path $env:SystemRoot "System32\conhost.exe"
                    $shortcut.Arguments = '--headless "{0}" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "{1}" -Action {2}' -f (Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"), $PSCommandPath, $item.Action
                    $shortcut.WorkingDirectory = $ProjectDir
                    $shortcut.Description = $item.Name
                    $shortcut.Save()
                    [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($shortcut)
                }
            } finally { [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($shell) }
        }
    }
    "Status" { Get-CollectorStatus -Name $taskName }
}
