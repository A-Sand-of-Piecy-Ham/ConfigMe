<#
.SYNOPSIS
    Register a logon task that runs `claude remote-control` inside WSL.

.DESCRIPTION
    Remote Control started on Windows serves Windows only. This task starts it
    in WSL at logon, so remote sessions get the WSL Claude configuration.
    The running wsl.exe also keeps the distro up. conhost --headless gives it
    a pseudo-console without a window. The loop restarts Remote Control if it
    exits.

    Re-running replaces the task. Remove it with:
        Unregister-ScheduledTask -TaskName ClaudeRemoteControlWSL

.PARAMETER Directory
    WSL path that Remote Control serves. No spaces or quotes.

.PARAMETER Name
    Name shown in claude.ai/code.
#>
param(
    [string]$Directory = '~/projects/AdaptiveDesign',
    [string]$Name = 'eledion-rc',
    [string]$Distro = 'Ubuntu'
)
$ErrorActionPreference = 'Stop'

$loop = "cd $Directory && while :; do claude remote-control --name $Name; sleep 60; done"
$action = New-ScheduledTaskAction -Execute 'conhost.exe' `
    -Argument "--headless wsl.exe -d $Distro -- bash -lc `"$loop`""

$user = "$env:USERDOMAIN\$env:USERNAME"
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive

# The defaults would stop the task after 3 days, or on battery power.
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) `
    -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -MultipleInstances IgnoreNew

Register-ScheduledTask -TaskName 'ClaudeRemoteControlWSL' -Force `
    -Action $action -Trigger $trigger -Principal $principal -Settings $settings
