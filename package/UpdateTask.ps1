param([ValidateSet('Enable','Disable','Remove','Status')][string]$Mode = 'Enable')
$ErrorActionPreference = 'Stop'
$config = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'update-config.json') -Raw | ConvertFrom-Json
$taskName = [string]$config.task
$disabled=Join-Path $PSScriptRoot 'auto-update-disabled.txt'
$task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
switch ($Mode) {
    'Enable' {
        $user = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
        $ps = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $script = Join-Path $PSScriptRoot 'AutoUpdate.ps1'
        $action = New-ScheduledTaskAction -Execute $ps -Argument ('-NoLogo -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + $script + '"')
        $logon = New-ScheduledTaskTrigger -AtLogOn -User $user
        $periodic = @(0,4,8,12,16,20 | ForEach-Object { New-ScheduledTaskTrigger -Daily -At ([datetime]::Today.AddHours($_)) })
        $principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
        $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 15)
        Register-ScheduledTask -TaskName $taskName -Action $action -Trigger (@($logon) + $periodic) -Principal $principal -Settings $settings -Description 'Checks the public Afterdark GitHub release for verified updates when the app is closed.' -Force | Out-Null
        if(Test-Path -LiteralPath $disabled){Remove-Item -LiteralPath $disabled -Force}
        Write-Host 'Automatic updates enabled.'
    }
    'Disable' { Set-Content -LiteralPath $disabled -Value 'disabled' -Encoding ASCII; if ($task) { Disable-ScheduledTask -TaskName $taskName | Out-Null }; Write-Host 'Automatic updates disabled.' }
    'Remove' { if ($task) { Unregister-ScheduledTask -TaskName $taskName -Confirm:$false }; Write-Host 'Update task removed.' }
    'Status' { if(Test-Path -LiteralPath $disabled){Write-Host 'Automatic updates disabled.'}elseif ($task) { $task | Select-Object TaskName,State | Format-Table } else {Write-Host 'Automatic update checks run on launch when due; the scheduled task is not registered.'} }
}
