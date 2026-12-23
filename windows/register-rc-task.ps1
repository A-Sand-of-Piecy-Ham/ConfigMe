<#
.SYNOPSIS
    Register a logon task that runs `claude remote-control` inside WSL.

.DESCRIPTION
    Remote Control started on Windows serves Windows only. This task starts it
    in WSL at logon, so remote sessions get the WSL Claude configuration.
    The running wsl.exe also keeps the distro up. conhost --headless gives it
    a pseudo-console without a window. The loop restarts Remote Control if it
    exits.

    One server serves one folder, so each further project gets a task of its
    own: run this again with -Directory and -Name. Trust the folder first
    (run `claude` in it once), because nobody sees the prompt here.

    The default name's task is ClaudeRemoteControlWSL; any other is
    ClaudeRemoteControlWSL-NAME. Re-running with the same name replaces that
    task. List and remove them with:
        Get-ScheduledTask -TaskName ClaudeRemoteControlWSL*
        Unregister-ScheduledTask -TaskName TASKNAME

.PARAMETER Directory
    WSL path that Remote Control serves. No spaces or quotes.

.PARAMETER Name
    Name shown in claude.ai/code. No spaces or quotes.

.PARAMETER OnDemand
    Start with no session open, to save memory; sessions start when asked for.
#>
param(
    [string]$Directory = '~/projects/AdaptiveDesign',
    [string]$Name = 'eledion-rc',
    [string]$Distro = 'Ubuntu',
    [switch]$OnDemand
)
$ErrorActionPreference = 'Stop'

$taskName = 'ClaudeRemoteControlWSL'
if ($Name -ne 'eledion-rc') { $taskName += "-$Name" }

$command = "claude remote-control --name $Name"
# An explicit spawn mode, so that a first start has nothing to ask.
if ($OnDemand) { $command += ' --spawn same-dir --no-create-session-in-dir' }

$loop = "cd $Directory && while :; do $command; sleep 60; done"
$action = New-ScheduledTaskAction -Execute 'conhost.exe' `
    -Argument "--headless wsl.exe -d $Distro -- bash -lc `"$loop`""

$user = "$env:USERDOMAIN\$env:USERNAME"
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive

# The defaults would stop the task after 3 days, or on battery power.
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) `
    -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -MultipleInstances IgnoreNew

Register-ScheduledTask -TaskName $taskName -Force `
    -Action $action -Trigger $trigger -Principal $principal -Settings $settings
