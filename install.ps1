#Requires -Version 5.1
<#
.SYNOPSIS
    Installs this dotfiles checkout into the native Windows profile.

.DESCRIPTION
    This is the read-only mirror half of the setup. The WSL checkout is the
    source of truth: edit there, commit, push, then `git pull` here and re-run
    this script. Nothing in this repo should be edited from Windows.

    A second, native checkout is used rather than pointing Windows at
    \\wsl.localhost because everything read through that path crosses the 9p
    bridge -- roughly an order of magnitude slower per file operation. Neovim
    opens dozens of files at startup and lazy.nvim touches thousands during a
    sync, so the difference is plainly visible. The native clone also keeps
    Windows working while the WSL VM is stopped.

.NOTES
    Runs without elevation. Developer Mode improves the result but is not
    required; the script probes for symlink permission and adapts.

    Three linking mechanisms, chosen per target rather than uniformly:

      * Directories use junctions. A junction reads identically to a symlink
        but needs no privilege, so nvim and the rest keep working even if
        Developer Mode is later turned off by policy or a reset. There is no
        upside to a directory symlink here.

      * Read-only single files use symlinks when permitted, because a symlink
        is transparent: an editor opening the path sees the real config, and
        nothing depends on the consuming tool supporting an include syntax.
        When symlinks are unavailable these fall back to shims (below), so the
        install still completes on a locked-down machine.

      * .gitconfig always uses an [include] shim, deliberately, even when
        symlinks are available. Git writes config by write-and-rename, which
        would replace a symlink with a regular file and silently strand the
        mirror. [include] is git's own supported mechanism and survives that.
        A consequence worth knowing: `git config --global ...` appends to the
        shim after the [include] line, so machine-local settings override the
        repo and are not tracked. That is the intended behaviour for
        machine-local overrides, but it is not obvious.

    Hard links were deliberately NOT used anywhere. `git pull` writes a new
    file and renames it over the old one, which severs a hard link -- the
    mirror would silently stop updating.

    Removing a junction by hand needs care: Remove-Item -Recurse in
    PowerShell 5.1 follows a junction and deletes the TARGET's contents, which
    here means the repo itself. Use (Get-Item x -Force).Delete() instead --
    which is what Clear-Destination does.

.PARAMETER Force
    Overwrite existing real files without prompting. They are still backed up
    to <name>.bak first.
#>
[CmdletBinding()]
param(
    [switch]$Force
)

# Keep this file pure ASCII. PowerShell 5.1 decodes -File scripts as
# Windows-1252 when there is no BOM, so a UTF-8 em dash (E2 80 94) arrives as
# a right smart quote (0x94 in CP1252), which opens a string that never closes
# and produces parse errors pointing at unrelated lines further down.
$ErrorActionPreference = 'Stop'
$Dotfiles = $PSScriptRoot

# Forward slashes for the shims: bash and git both reject the backslashes of a
# native Windows path as escape sequences.
$DotfilesPosix = $Dotfiles -replace '\\', '/'

# PowerShell 5.1's New-Item -ItemType SymbolicLink calls CreateSymbolicLinkW
# WITHOUT SYMBOLIC_LINK_FLAG_ALLOW_UNPRIVILEGED_CREATE, so it fails for a
# non-elevated user even when Developer Mode is on -- Developer Mode is exactly
# what that flag unlocks. PowerShell 7 fixed this; 5.1 never will. Call the API
# directly so Developer Mode is actually usable.
Add-Type -Namespace ConfigMe -Name Native -MemberDefinition @'
[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
public static extern bool CreateSymbolicLinkW(string link, string target, int flags);
'@

function New-Symlink {
    param(
        [Parameter(Mandatory)][string]$Link,
        [Parameter(Mandatory)][string]$Target,
        [switch]$Directory
    )

    $base = if ($Directory) { 0x1 } else { 0x0 }

    # 0x2 is ALLOW_UNPRIVILEGED_CREATE. Windows builds without Developer Mode
    # support reject the unknown flag outright with ERROR_INVALID_PARAMETER, so
    # retry without it before giving up.
    if ([ConfigMe.Native]::CreateSymbolicLinkW($Link, $Target, $base -bor 0x2)) { return $true }
    if ([ConfigMe.Native]::CreateSymbolicLinkW($Link, $Target, $base)) { return $true }
    return $false
}

function Test-SymlinkCapability {
    # Probe with a real attempt rather than reading the Developer Mode registry
    # value: what matters is whether this process can actually create one, and
    # a failure is not an error condition -- it just selects the shim path.
    $probe = Join-Path $env:TEMP ('configme-symlink-probe-' + [guid]::NewGuid())
    if (New-Symlink -Link $probe -Target $env:TEMP -Directory) {
        (Get-Item $probe -Force).Delete()
        return $true
    }
    return $false
}

$CanSymlink = Test-SymlinkCapability

function Clear-Destination {
    # Returns $true if the caller should proceed with writing $Destination.
    param([Parameter(Mandatory)][string]$Destination)

    $parent = Split-Path -Parent $Destination
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }

    if (-not (Test-Path -LiteralPath $Destination)) { return $true }

    $item = Get-Item -LiteralPath $Destination -Force

    # ReparsePoint covers both symlinks and junctions; either way it is a link
    # a previous run made, so replace it silently rather than accumulating
    # .bak links pointing at old checkouts.
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        $item.Delete()
        return $true
    }

    # A shim we wrote previously is ours to replace too.
    if (-not $item.PSIsContainer) {
        # Match the marker without any comment prefix: the shims use whatever
        # comment syntax their consumer understands (#, --, <!--), so keying on
        # one of them makes the script fail to recognise its own output and
        # back a shim up over the genuine original on the next run.
        $existing = Get-Content -LiteralPath $Destination -Raw -EA SilentlyContinue
        if ($existing -and $existing.Contains('managed by ConfigMe')) {
            Remove-Item -LiteralPath $Destination -Force
            return $true
        }
    }

    $backup = "$Destination.bak"
    if (Test-Path -LiteralPath $backup) {
        if (-not $Force) {
            Write-Host "  SKIP $Destination - $backup already exists (use -Force)" -ForegroundColor Yellow
            return $false
        }
        Remove-Item -LiteralPath $backup -Recurse -Force
    }
    Write-Host "  backing up $Destination -> $backup" -ForegroundColor DarkYellow
    Move-Item -LiteralPath $Destination -Destination $backup -Force
    return $true
}

function New-DirLink {
    # Directory targets: a junction reads exactly like a symlink and needs no
    # privilege, so prefer it unconditionally over a symlink.
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Destination
    )

    if (-not (Test-Path -LiteralPath $Source)) {
        Write-Host "  skip $Destination (no $Source)" -ForegroundColor DarkGray
        return
    }
    if (-not (Clear-Destination $Destination)) { return }

    New-Item -ItemType Junction -Path $Destination -Target $Source | Out-Null
    Write-Host "  junction $Destination" -ForegroundColor Green
}

function New-Shim {
    # File targets: write a real file whose contents tell the consuming tool to
    # read the repo copy, using that tool's own include mechanism.
    param(
        [Parameter(Mandatory)][string]$Destination,
        [Parameter(Mandatory)][string]$Content
    )

    if (-not (Clear-Destination $Destination)) { return }

    # ASCII, LF, no BOM: bash chokes on CRLF and on a UTF-8 BOM at the top of a
    # sourced file, and git's config parser dislikes a BOM equally.
    $text = ($Content -replace "`r`n", "`n")
    [IO.File]::WriteAllText($Destination, $text, (New-Object Text.UTF8Encoding $false))
    Write-Host "  shim $Destination" -ForegroundColor Green
}

function New-FileLink {
    # Read-only file targets. Prefers a transparent symlink; falls back to the
    # supplied shim text when symlinks are not permitted, so the install still
    # completes without Developer Mode.
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Destination,
        [Parameter(Mandatory)][string]$Shim
    )

    if (-not (Test-Path -LiteralPath $Source)) {
        Write-Host "  skip $Destination (no $Source)" -ForegroundColor DarkGray
        return
    }

    if ($script:CanSymlink) {
        if (-not (Clear-Destination $Destination)) { return }
        if (New-Symlink -Link $Destination -Target $Source) {
            Write-Host "  symlink $Destination" -ForegroundColor Green
        } else {
            # Privilege was probed successfully, so a failure here is specific
            # to this path. Fall back rather than aborting the whole install.
            Write-Host "  symlink failed, using shim: $Destination" -ForegroundColor Yellow
            New-Shim -Destination $Destination -Content $Shim
        }
    } else {
        New-Shim -Destination $Destination -Content $Shim
    }
}

# Optional features: the same files and rules as install.sh. features.md holds
# the defaults, the per-machine copy overrides them line by line, and an id
# neither file mentions counts as on. %USERPROFILE%\.config is also where
# Neovim's features.lua looks on Windows, since it falls back to ~/.config.
$FeaturesLocal = if ($env:CONFIGME_FEATURES) { $env:CONFIGME_FEATURES } `
                 else { Join-Path $env:USERPROFILE '.config\configme\features.md' }

function Read-Features {
    param([string]$Path, [hashtable]$Into)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    foreach ($line in Get-Content -LiteralPath $Path) {
        if ($line -match '^\s*[-*]\s+\[([ xX])\]\s+([a-z][a-z0-9-]*)') {
            $Into[$Matches[2]] = ($Matches[1] -ne ' ')
        }
    }
}

$Features = @{}
Read-Features -Path (Join-Path $Dotfiles 'features.md') -Into $Features
Read-Features -Path $FeaturesLocal -Into $Features

function Test-Feature {
    param([string]$Name)
    -not $Features.ContainsKey($Name) -or $Features[$Name]
}

Write-Host "==> dotfiles: $Dotfiles"
Write-Host "==> target:   $env:USERPROFILE"
Write-Host ("==> file links: " + $(if ($CanSymlink) { 'symlinks' } else { 'shims (no symlink privilege)' }))
Write-Host ''

Write-Host '==> nvim'
New-DirLink -Source (Join-Path $Dotfiles 'nvim') -Destination (Join-Path $env:LOCALAPPDATA 'nvim')

Write-Host '==> bash (Git Bash / MinGW)'
# The whole bash/ directory is junctioned into place, which is what makes
# ~/.config/dotfiles/common.sh resolve -- the same path the Linux and macOS
# installs use, so common.sh needs no per-platform lookup logic.
New-DirLink -Source (Join-Path $Dotfiles 'bash') -Destination (Join-Path $env:USERPROFILE '.config\dotfiles')
New-FileLink -Source (Join-Path $Dotfiles 'bash\bashrc.windows') `
             -Destination (Join-Path $env:USERPROFILE '.bashrc') `
             -Shim @"
# managed by ConfigMe -- edit $DotfilesPosix/bash/bashrc.windows instead
. "$DotfilesPosix/bash/bashrc.windows"
"@
New-FileLink -Source (Join-Path $Dotfiles 'bash\bash_profile.windows') `
             -Destination (Join-Path $env:USERPROFILE '.bash_profile') `
             -Shim @"
# managed by ConfigMe -- edit $DotfilesPosix/bash/bash_profile.windows instead
. "$DotfilesPosix/bash/bash_profile.windows"
"@

Write-Host '==> git'
# Deliberately a shim even when symlinks are available: git writes config by
# write-and-rename, which would replace a symlink with a regular file and
# strand the mirror. See .NOTES.
#
# core.excludesfile is re-pointed after the include so it resolves to the repo
# copy; the shared config sets it to ~/.gitignore_global, which does not exist
# on this side.
New-Shim -Destination (Join-Path $env:USERPROFILE '.gitconfig') -Content @"
# managed by ConfigMe -- edit $DotfilesPosix/git/config instead
[include]
	path = $DotfilesPosix/git/config
[core]
	excludesfile = $DotfilesPosix/git/gitignore_global
"@

Write-Host '==> wezterm'
if (Test-Feature 'wezterm') {
    New-FileLink -Source (Join-Path $Dotfiles 'wezterm\wezterm.lua') `
                 -Destination (Join-Path $env:USERPROFILE '.wezterm.lua') `
                 -Shim @"
-- managed by ConfigMe -- edit $DotfilesPosix/wezterm/wezterm.lua instead
return dofile("$DotfilesPosix/wezterm/wezterm.lua")
"@
} else {
    Write-Host '  skipped -- wezterm feature off (features.md)' -ForegroundColor DarkGray
}

Write-Host '==> claude'
if (Test-Feature 'claude') {
    # The Claude configuration (CLAUDE.md, settings.json, rules, skills, hooks)
    # lives in AdaptiveDesign, cloned beside this repo. Its install.ps1 does all
    # the linking, including replacing the junctions and 'managed by ConfigMe'
    # shims this script used to make, and leaves foreign skill links (the
    # %USERPROFILE%\.agents ones) alone. It takes no arguments: this section
    # only decides whether it runs. The personal skills are kept in this repo
    # (claude\skills) and junctioned by the loop after it, as install.sh does.
    $AdDir = if ($env:ADAPTIVE_DESIGN_DIR) { $env:ADAPTIVE_DESIGN_DIR } `
             else { Join-Path (Split-Path -Parent $Dotfiles) 'AdaptiveDesign' }
    $AdUrl = 'https://github.com/A-Sand-of-Piecy-Ham/AdaptiveDesign'
    $adScript = Join-Path $AdDir 'install.ps1'

    if (-not (Test-Path -LiteralPath $AdDir) -and -not $env:CONFIGME_NO_CLONE `
            -and (Get-Command git -ErrorAction SilentlyContinue)) {
        Write-Host "  cloning $AdUrl into $AdDir"
        # git's stderr is not redirected: under $ErrorActionPreference Stop,
        # PowerShell 5.1 turns redirected native stderr into a terminating error.
        git clone --quiet $AdUrl $AdDir
        if ($LASTEXITCODE -ne 0) { Write-Host "  git clone exited $LASTEXITCODE" -ForegroundColor Yellow }
    }

    if (Test-Path -LiteralPath $adScript) {
        # In-process, so it runs under this process's execution policy. Its
        # `exit` ends only that script and sets $LASTEXITCODE; reset it first so
        # a stale code from git is not read as AdaptiveDesign's.
        $global:LASTEXITCODE = 0
        $adFailed = $false
        try {
            & $adScript
            $adFailed = ($LASTEXITCODE -ne 0)
        } catch {
            Write-Host "  $_" -ForegroundColor Red
            $adFailed = $true
        }
        if ($adFailed) {
            Write-Host "  bad  AdaptiveDesign's install.ps1 failed -- the Claude config may be partly linked" -ForegroundColor Red
            Write-Host "      fix: read its output above, then $adScript"
        }
    } else {
        Write-Host "  bad  AdaptiveDesign not found at $AdDir -- the Claude config is not installed" -ForegroundColor Red
        Write-Host "      fix: git clone $AdUrl `"$AdDir`" (needs git on PATH), or set ADAPTIVE_DESIGN_DIR to a clone; then re-run this script"
    }

    # The personal skills: a junction per skill whose box is on, and the link
    # of each one that is off removed -- but only a link into this checkout or
    # into AdaptiveDesign's old includes\, where the skills lived before. A
    # real directory or a link to anywhere else is never touched, and is
    # reported when it stands in the way of a box that is on. Not
    # Clear-Destination: that would back a foreign directory up and replace it.
    $skillsDir = Join-Path $env:USERPROFILE '.claude\skills'
    $oldIncludes = Join-Path $AdDir 'includes'
    $claudeSkills = [ordered]@{
        'claude-calendar' = 'calendar-check'
        'claude-ticktick' = 'todo-capture'
        'claude-phone' = 'phone-bridge'
        'claude-dotfiles' = 'dotfiles-change'
    }
    $skillsItem = Get-Item -LiteralPath $skillsDir -Force -ErrorAction SilentlyContinue
    if ($skillsItem -and ($skillsItem.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        Write-Host "  bad  $skillsDir is a link, not a directory -- the personal skills were not linked" -ForegroundColor Red
        Write-Host "      fix: re-run this script once AdaptiveDesign's installer has made it a directory"
    } else {
        foreach ($box in $claudeSkills.Keys) {
            $skill = $claudeSkills[$box]
            $dst = Join-Path $skillsDir $skill
            $src = Join-Path $Dotfiles "claude\skills\$skill"
            # Get-Item rather than Test-Path, which is false for a dangling link.
            $item = Get-Item -LiteralPath $dst -Force -ErrorAction SilentlyContinue
            $state = 'absent'
            if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                # A junction's target can come back with the NT prefix \??\.
                $target = [string](@($item.Target)[0]) -replace '^\\\?\?\\', ''
                $ic = [StringComparison]::OrdinalIgnoreCase
                if ($target.TrimEnd('\').Equals($src, $ic)) { $state = 'current' }
                elseif ($target.StartsWith("$Dotfiles\", $ic)) { $state = 'ours' }
                elseif ($target.StartsWith("$oldIncludes\", $ic)) { $state = 'old-include' }
                else { $state = 'foreign' }
            } elseif ($item) {
                $state = 'foreign'
            }

            if (Test-Feature $box) {
                switch ($state) {
                    'current' { }
                    'foreign' {
                        Write-Host "  ! $dst is not a link into ConfigMe -- left alone, so the $skill skill is not this repo's" -ForegroundColor Yellow
                        Write-Host "      fix: move it aside, then re-run this script"
                    }
                    default {
                        if ($item) { $item.Delete() }
                        New-Item -ItemType Directory -Path $skillsDir -Force | Out-Null
                        New-Item -ItemType Junction -Path $dst -Target $src | Out-Null
                        Write-Host "  junction $dst" -ForegroundColor Green
                    }
                }
            } elseif ($state -in 'current', 'ours', 'old-include') {
                $item.Delete()
                Write-Host "  removed $dst ($box off)"
            }
        }
    }
} else {
    Write-Host '  skipped -- claude feature off (features.md)' -ForegroundColor DarkGray
}

Write-Host '==> features'
# Created with only a header, as install.sh does, so it is there to find.
if (-not (Test-Path -LiteralPath $FeaturesLocal)) {
    New-Item -ItemType Directory -Path (Split-Path $FeaturesLocal) -Force | Out-Null
    Set-Content -LiteralPath $FeaturesLocal -Encoding ASCII -Value @"
# Feature overrides for this machine

Lines here override $DotfilesPosix/features.md on this machine only.
Copy a feature's line from that file and change its box: [x] on, [ ] off.
"@
    Write-Host "  created $FeaturesLocal"
}
$off = @($Features.Keys | Where-Object { -not $Features[$_] } | Sort-Object)
Write-Host ("  off: " + $(if ($off.Count) { $off -join ' ' } else { 'none' }) + "   (edit $FeaturesLocal to change)")

Write-Host ''
Write-Host 'Done.' -ForegroundColor Green
Write-Host 'This clone is a read-only mirror. Edit in WSL, push, then pull here.' -ForegroundColor DarkGray
