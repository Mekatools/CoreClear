Set-StrictMode -Version Latest

function Get-CoreClearRegValueInfo {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$Name
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return [PSCustomObject]@{ Exists = $false; Value = $null }
    }

    try {
        $item = Get-Item -LiteralPath $Path -ErrorAction Stop
        $val = $item.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        if ($null -eq $val) {
            return [PSCustomObject]@{ Exists = $false; Value = $null }
        }
        return [PSCustomObject]@{ Exists = $true; Value = $val }
    }
    catch {
        return [PSCustomObject]@{ Exists = $false; Value = $null }
    }
}

function Set-CoreClearRegValue {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$Name,

        [Parameter(Mandatory)]
        $Value,

        [Parameter(Mandatory)]
        [Microsoft.Win32.RegistryValueKind]$PropertyType
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        New-Item -Path $Path -Force | Out-Null
    }
    New-ItemProperty -LiteralPath $Path -Name $Name -Value $Value -PropertyType $PropertyType -Force | Out-Null
}

function Get-CoreClearPowerPlanInfo {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$PowerCfgOutputActive,

        [Parameter()]
        [string]$PowerCfgOutputList
    )

    $highPerfGuid = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
    $activeGuid = $null
    $highPerfAvailable = $false

    try {
        $activeText = if ($PSBoundParameters.ContainsKey('PowerCfgOutputActive')) {
            $PowerCfgOutputActive
        }
        else {
            (& powercfg.exe /getactivescheme 2>$null) -join "`n"
        }

        if ($activeText -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') {
            $activeGuid = $Matches[1].ToLowerInvariant()
        }
    }
    catch {
        $activeGuid = $null
    }

    try {
        $listText = if ($PSBoundParameters.ContainsKey('PowerCfgOutputList')) {
            $PowerCfgOutputList
        }
        else {
            (& powercfg.exe /list 2>$null) -join "`n"
        }

        if ($listText -match $highPerfGuid) {
            $highPerfAvailable = $true
        }
    }
    catch {
        $highPerfAvailable = $false
    }

    return [PSCustomObject]@{
        ActiveGuid        = $activeGuid
        HighPerfGuid      = $highPerfGuid
        HighPerfAvailable = $highPerfAvailable
    }
}

function Set-CoreClearActivePowerPlan {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$SchemeGuid
    )

    if ($SchemeGuid -notmatch '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$') {
        throw "Invalid power plan GUID: $SchemeGuid"
    }

    $output = & powercfg.exe /setactive $SchemeGuid 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "powercfg /setactive failed with exit code $LASTEXITCODE. $($output -join ' ')"
    }
    return $true
}

function New-CoreClearRestorePoint {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$Description = 'CoreClear Before Performance Changes',

        [Parameter()]
        [string]$BaseDir,

        [Parameter()]
        [switch]$Preview
    )

    if ($Preview) {
        return [PSCustomObject]@{
            Preview = $true
            Created = $false
            Reason  = 'Preview mode does not create a restore point.'
        }
    }

    if (-not (Test-CoreClearIsAdmin)) {
        Write-CoreClearLog -Message 'Restore point skipped: Administrator privileges are required.' -Level 'WARN' -BaseDir $BaseDir | Out-Null
        return [PSCustomObject]@{
            Preview = $false
            Created = $false
            Reason  = 'Administrator privileges are required to create a System Restore point.'
        }
    }

    try {
        Checkpoint-Computer -Description $Description -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        Write-CoreClearLog -Message 'System Restore point created successfully.' -BaseDir $BaseDir | Out-Null
        return [PSCustomObject]@{
            Preview = $false
            Created = $true
            Reason  = 'Restore point created.'
        }
    }
    catch {
        $msg = $_.Exception.Message
        Write-CoreClearLog -Message ("Restore point failed: {0}" -f $msg) -Level 'WARN' -BaseDir $BaseDir | Out-Null
        return [PSCustomObject]@{
            Preview = $false
            Created = $false
            Reason  = $msg
        }
    }
}

function Get-CoreClearVisualEffectPaths {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$RegistryRoot = 'HKCU:\'
    )

    $root = $RegistryRoot.TrimEnd('\')
    return [PSCustomObject]@{
        VisualEffectsKey = "$root\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects"
        PersonalizeKey   = "$root\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"
        WindowMetricsKey = "$root\Control Panel\Desktop\WindowMetrics"
        StartupApproved  = "$root\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run"
    }
}

function Get-CoreClearCurrentSettingsSnapshot {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$RegistryRoot = 'HKCU:\',

        [Parameter()]
        [AllowEmptyCollection()]
        [string[]]$StartupAppNames = @(),

        [Parameter()]
        [switch]$SkipPowerPlanQuery
    )

    $regPaths = Get-CoreClearVisualEffectPaths -RegistryRoot $RegistryRoot

    $vfx = Get-CoreClearRegValueInfo -Path $regPaths.VisualEffectsKey -Name 'VisualFXSetting'
    $transp = Get-CoreClearRegValueInfo -Path $regPaths.PersonalizeKey -Name 'EnableTransparency'
    $minAnim = Get-CoreClearRegValueInfo -Path $regPaths.WindowMetricsKey -Name 'MinAnimate'

    $powerGuid = $null
    if (-not $SkipPowerPlanQuery) {
        $powerInfo = Get-CoreClearPowerPlanInfo
        $powerGuid = $powerInfo.ActiveGuid
    }

    $startupStates = @{}
    foreach ($appName in @($StartupAppNames)) {
        if ([string]::IsNullOrWhiteSpace($appName)) {
            continue
        }
        $info = Get-CoreClearRegValueInfo -Path $regPaths.StartupApproved -Name $appName
        $bytesAsInt = $null
        if ($info.Exists -and $null -ne $info.Value) {
            $bytesAsInt = @($info.Value | ForEach-Object { [int]$_ })
        }
        $startupStates[$appName] = [ordered]@{
            Exists = [bool]$info.Exists
            Bytes  = $bytesAsInt
        }
    }

    return [ordered]@{
        VisualEffects = [ordered]@{
            VisualFXSetting    = [ordered]@{ Exists = [bool]$vfx.Exists; Value = $vfx.Value }
            EnableTransparency = [ordered]@{ Exists = [bool]$transp.Exists; Value = $transp.Value }
            MinAnimate         = [ordered]@{ Exists = [bool]$minAnim.Exists; Value = $minAnim.Value }
        }
        PowerPlan = [ordered]@{
            ActiveSchemeGuid = $powerGuid
        }
        StartupApproved = $startupStates
    }
}

function Invoke-CoreClearPerformanceApply {
    [CmdletBinding()]
    param(
        [Parameter()]
        [bool]$ApplyVisualEffects = $true,

        [Parameter()]
        [bool]$ApplyHighPerformancePowerPlan = $true,

        [Parameter()]
        [AllowEmptyCollection()]
        [string[]]$StartupAppsToDisable = @(),

        [Parameter()]
        [AllowEmptyCollection()]
        [string[]]$CleanupTargetIds = @(),

        [Parameter()]
        [switch]$CreateRestorePoint,

        [Parameter()]
        [string]$BaseDir,

        [Parameter()]
        [string]$RegistryRoot = 'HKCU:\',

        [Parameter()]
        [hashtable[]]$CustomCleanupTargets,

        [Parameter()]
        [switch]$SkipPowerPlanChanges,

        [Parameter()]
        [switch]$Preview
    )

    if ($Preview) {
        return [PSCustomObject]@{
            Preview            = $true
            Applied            = $false
            Aborted            = $false
            OfferRestore       = $false
            ChangedItems       = @()
            SkippedItems       = @()
            Errors             = @()
            RestorePointResult = [PSCustomObject]@{ Preview = $true; Created = $false; Reason = 'Preview mode' }
            CleanupResult      = $null
        }
    }

    $keepList = @(Get-CoreClearKeepList -BaseDir $BaseDir)
    $regPaths = Get-CoreClearVisualEffectPaths -RegistryRoot $RegistryRoot

    # Filter startup apps through Keep List and Never-Touch BEFORE snapshotting/changing
    $allowedStartupApps = @()
    $skippedItems = @()
    foreach ($appName in @($StartupAppsToDisable)) {
        if ([string]::IsNullOrWhiteSpace($appName)) {
            continue
        }
        if (Test-CoreClearNeverTouch -Name $appName) {
            $skippedItems += "Startup '$appName' skipped (Never-Touch protected)."
            continue
        }
        if (Test-CoreClearIsKept -AppName $appName -KeepList $keepList) {
            $skippedItems += "Startup '$appName' skipped (on Keep list)."
            continue
        }
        $allowedStartupApps += $appName
    }

    # 1. Capture and save original snapshot BEFORE making any changes; abort if saving fails
    $snapshotData = Get-CoreClearCurrentSettingsSnapshot -RegistryRoot $RegistryRoot -StartupAppNames $allowedStartupApps -SkipPowerPlanQuery:$SkipPowerPlanChanges
    Save-CoreClearOriginalSnapshot -Settings $snapshotData -BaseDir $BaseDir | Out-Null

    $restorePointResult = $null
    if ($CreateRestorePoint) {
        $restorePointResult = New-CoreClearRestorePoint -BaseDir $BaseDir
    }

    $changedItems = @()
    $errors = @()
    $aborted = $false
    $cleanupResult = $null

    # 2. Visual Effects
    if ($ApplyVisualEffects -and -not $aborted) {
        try {
            Set-CoreClearRegValue -Path $regPaths.VisualEffectsKey -Name 'VisualFXSetting' -Value 2 -PropertyType ([Microsoft.Win32.RegistryValueKind]::DWord)
            Set-CoreClearRegValue -Path $regPaths.PersonalizeKey -Name 'EnableTransparency' -Value 0 -PropertyType ([Microsoft.Win32.RegistryValueKind]::DWord)
            Set-CoreClearRegValue -Path $regPaths.WindowMetricsKey -Name 'MinAnimate' -Value '0' -PropertyType ([Microsoft.Win32.RegistryValueKind]::String)
            $changedItems += 'Visual Effects set to performance mode'
        }
        catch {
            $errors += "Visual Effects failed: $($_.Exception.Message)"
            $aborted = $true
        }
    }

    # 3. High Performance Power Plan (if available)
    if ($ApplyHighPerformancePowerPlan -and -not $SkipPowerPlanChanges -and -not $aborted) {
        try {
            $powerInfo = Get-CoreClearPowerPlanInfo
            if ($powerInfo.HighPerfAvailable) {
                Set-CoreClearActivePowerPlan -SchemeGuid $powerInfo.HighPerfGuid | Out-Null
                $changedItems += 'Power plan switched to High performance'
            }
            else {
                $skippedItems += 'High performance power plan not available on this PC (skipped).'
            }
        }
        catch {
            $errors += "Power plan switch failed: $($_.Exception.Message)"
            $aborted = $true
        }
    }

    # 4. Startup Apps (reversible StartupApproved\Run binary flag)
    if ($allowedStartupApps.Count -gt 0 -and -not $aborted) {
        try {
            $disabledBytes = [byte[]](0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00)
            foreach ($appName in $allowedStartupApps) {
                Set-CoreClearRegValue -Path $regPaths.StartupApproved -Name $appName -Value $disabledBytes -PropertyType ([Microsoft.Win32.RegistryValueKind]::Binary)
                $changedItems += "Disabled startup item: $appName"
            }
        }
        catch {
            $errors += "Startup disable failed: $($_.Exception.Message)"
            $aborted = $true
        }
    }

    # 5. Temp / Cache Cleanup
    if ($CleanupTargetIds.Count -gt 0 -and -not $aborted) {
        try {
            $cleanupResult = Invoke-CoreClearCleanupApply -SelectedTargetIds $CleanupTargetIds -CustomTargets $CustomCleanupTargets -BaseDir $BaseDir
            $changedItems += "Cleaned $($cleanupResult.DeletedFiles) temp files ($($cleanupResult.FreedMB) MB)"
        }
        catch {
            $errors += "Cleanup failed: $($_.Exception.Message)"
            $aborted = $true
        }
    }

    if ($aborted) {
        Write-CoreClearLog -Message ("Performance mode stopped due to error. Changed={0}; Errors={1}" -f ($changedItems -join '; '), ($errors -join '; ')) -Level 'ERROR' -BaseDir $BaseDir | Out-Null
    }
    else {
        Write-CoreClearLog -Message ("Performance mode completed. Changed={0}" -f ($changedItems -join '; ')) -BaseDir $BaseDir | Out-Null
    }

    return [PSCustomObject]@{
        Preview            = $false
        Applied            = (-not $aborted)
        Aborted            = $aborted
        OfferRestore       = ($aborted -and $changedItems.Count -gt 0)
        ChangedItems       = $changedItems
        SkippedItems       = $skippedItems
        Errors             = $errors
        RestorePointResult = $restorePointResult
        CleanupResult      = $cleanupResult
    }
}

function Invoke-CoreClearNormalRestore {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$BaseDir,

        [Parameter()]
        [string]$RegistryRoot = 'HKCU:\',

        [Parameter()]
        [switch]$SkipPowerPlanRestore,

        [Parameter()]
        [switch]$Preview
    )

    if ($Preview) {
        return [PSCustomObject]@{
            Preview       = $true
            Restored      = $false
            RestoredItems = @()
            Errors        = @()
        }
    }

    $snapshot = Get-CoreClearOriginalSnapshot -BaseDir $BaseDir
    $settings = $snapshot.Settings
    $regPaths = Get-CoreClearVisualEffectPaths -RegistryRoot $RegistryRoot
    $restoredItems = @()
    $errors = @()

    # 1. Restore Visual Effects
    if ($null -ne $settings.VisualEffects) {
        $vfxMap = @(
            @{ Key = $regPaths.VisualEffectsKey; Name = 'VisualFXSetting'; Entry = $settings.VisualEffects.VisualFXSetting; Type = [Microsoft.Win32.RegistryValueKind]::DWord },
            @{ Key = $regPaths.PersonalizeKey; Name = 'EnableTransparency'; Entry = $settings.VisualEffects.EnableTransparency; Type = [Microsoft.Win32.RegistryValueKind]::DWord },
            @{ Key = $regPaths.WindowMetricsKey; Name = 'MinAnimate'; Entry = $settings.VisualEffects.MinAnimate; Type = [Microsoft.Win32.RegistryValueKind]::String }
        )

        foreach ($item in $vfxMap) {
            if ($null -eq $item.Entry) {
                continue
            }
            try {
                if ($item.Entry.Exists) {
                    Set-CoreClearRegValue -Path $item.Key -Name $item.Name -Value $item.Entry.Value -PropertyType $item.Type
                }
                else {
                    if (Test-Path -LiteralPath $item.Key) {
                        Remove-ItemProperty -LiteralPath $item.Key -Name $item.Name -ErrorAction SilentlyContinue
                    }
                }
                $restoredItems += "Restored $($item.Name)"
            }
            catch {
                $errors += "Failed restoring $($item.Name): $($_.Exception.Message)"
            }
        }
    }

    # 2. Restore Power Plan
    if (-not $SkipPowerPlanRestore -and $null -ne $settings.PowerPlan -and -not [string]::IsNullOrWhiteSpace([string]$settings.PowerPlan.ActiveSchemeGuid)) {
        try {
            Set-CoreClearActivePowerPlan -SchemeGuid ([string]$settings.PowerPlan.ActiveSchemeGuid) | Out-Null
            $restoredItems += "Restored power plan ($($settings.PowerPlan.ActiveSchemeGuid))"
        }
        catch {
            $errors += "Failed restoring power plan: $($_.Exception.Message)"
        }
    }

    # 3. Restore StartupApproved entries
    if ($null -ne $settings.StartupApproved) {
        foreach ($prop in $settings.StartupApproved.PSObject.Properties) {
            $appName = $prop.Name
            $entry = $prop.Value
            try {
                if ($entry.Exists -and $null -ne $entry.Bytes) {
                    $byteArr = [byte[]]@($entry.Bytes | ForEach-Object { [byte]$_ })
                    Set-CoreClearRegValue -Path $regPaths.StartupApproved -Name $appName -Value $byteArr -PropertyType ([Microsoft.Win32.RegistryValueKind]::Binary)
                }
                else {
                    if (Test-Path -LiteralPath $regPaths.StartupApproved) {
                        Remove-ItemProperty -LiteralPath $regPaths.StartupApproved -Name $appName -ErrorAction SilentlyContinue
                    }
                }
                $restoredItems += "Restored startup item: $appName"
            }
            catch {
                $errors += "Failed restoring startup '$appName': $($_.Exception.Message)"
            }
        }
    }

    Write-CoreClearLog -Message ("Normal restore completed. Restored={0}; Errors={1}" -f ($restoredItems -join '; '), ($errors -join '; ')) -BaseDir $BaseDir | Out-Null

    return [PSCustomObject]@{
        Preview       = $false
        Restored      = ($errors.Count -eq 0)
        RestoredItems = $restoredItems
        Errors        = $errors
    }
}
