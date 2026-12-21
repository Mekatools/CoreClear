Set-StrictMode -Version Latest

function Get-CoreClearExtremeFeatureAllowlist {
    [CmdletBinding()]
    param()

    return @(
        [PSCustomObject]@{
            Id              = 'StoreBackgroundAccess'
            Name            = 'Disable Store Apps Running in Background'
            Description     = 'Stops Microsoft Store/UWP apps from waking up silently in the background.'
            RiskNote        = 'Low risk (reversible in Normal mode). Store apps will not sync or push notifications until opened.'
            DefaultSelected = $true
            Values          = @(
                @{ SubKey = 'Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'; Name = 'GlobalUserDisabled'; Value = 1; Type = 'DWord' }
            )
        },
        [PSCustomObject]@{
            Id              = 'WindowsSuggestionsAndTips'
            Name            = 'Disable Windows Tips, Suggestions & Promoted Apps'
            Description     = 'Turns off Start menu suggestions, tips, and silent promoted app installs.'
            RiskNote        = 'Low risk (reversible in Normal mode). Hides Windows feature tips and app recommendations.'
            DefaultSelected = $true
            Values          = @(
                @{ SubKey = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-338388Enabled'; Value = 0; Type = 'DWord' },
                @{ SubKey = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-338389Enabled'; Value = 0; Type = 'DWord' },
                @{ SubKey = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-310093Enabled'; Value = 0; Type = 'DWord' },
                @{ SubKey = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SoftLandingEnabled'; Value = 0; Type = 'DWord' },
                @{ SubKey = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SilentInstalledAppsEnabled'; Value = 0; Type = 'DWord' }
            )
        },
        [PSCustomObject]@{
            Id              = 'TaskbarWidgetsButton'
            Name            = 'Hide Windows 11 Taskbar Widgets Button'
            Description     = 'Hides the news/weather Widgets icon on the Windows 11 taskbar (no-op on Windows 10).'
            RiskNote        = 'Very low risk (reversible in Normal mode). Only hides the taskbar Widgets button.'
            DefaultSelected = $true
            Values          = @(
                @{ SubKey = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarDa'; Value = 0; Type = 'DWord' }
            )
        },
        [PSCustomObject]@{
            Id              = 'SearchHighlightsAndWeb'
            Name            = 'Hide Search Highlights & Reduce Web Suggestions (Best-Effort)'
            Description     = 'Reduces Start search highlight banners and web suggestion lookups.'
            RiskNote        = 'Low risk (reversible in Normal mode). Best-effort: some Windows builds may still show web results.'
            DefaultSelected = $true
            Values          = @(
                @{ SubKey = 'Software\Microsoft\Windows\CurrentVersion\SearchSettings'; Name = 'IsDynamicSearchBoxEnabled'; Value = 0; Type = 'DWord' },
                @{ SubKey = 'Software\Microsoft\Windows\CurrentVersion\Search'; Name = 'BingSearchEnabled'; Value = 0; Type = 'DWord' }
            )
        }
    )
}

function Get-CoreClearExtremeAppAllowlist {
    [CmdletBinding()]
    param()

    return @(
        [PSCustomObject]@{ PackageName = 'Clipchamp.Clipchamp'; DisplayName = 'Microsoft Clipchamp'; RiskNote = 'Cannot be undone by Normal mode. Reinstall from Microsoft Store if needed.'; DefaultSelected = $false },
        [PSCustomObject]@{ PackageName = 'Microsoft.BingNews'; DisplayName = 'Microsoft News'; RiskNote = 'Cannot be undone by Normal mode. Reinstall from Microsoft Store if needed.'; DefaultSelected = $true },
        [PSCustomObject]@{ PackageName = 'Microsoft.BingWeather'; DisplayName = 'MSN Weather'; RiskNote = 'Cannot be undone by Normal mode. Reinstall from Microsoft Store if needed.'; DefaultSelected = $false },
        [PSCustomObject]@{ PackageName = 'Microsoft.MicrosoftSolitaireCollection'; DisplayName = 'Microsoft Solitaire Collection'; RiskNote = 'Cannot be undone by Normal mode. Local non-cloud game progress may be lost.'; DefaultSelected = $true },
        [PSCustomObject]@{ PackageName = 'Microsoft.Getstarted'; DisplayName = 'Windows Tips (Get Started)'; RiskNote = 'Cannot be undone by Normal mode. Reinstall from Microsoft Store if needed.'; DefaultSelected = $true },
        [PSCustomObject]@{ PackageName = 'Microsoft.WindowsFeedbackHub'; DisplayName = 'Feedback Hub'; RiskNote = 'Cannot be undone by Normal mode. Reinstall from Microsoft Store if needed.'; DefaultSelected = $true },
        [PSCustomObject]@{ PackageName = 'Microsoft.MicrosoftOfficeHub'; DisplayName = 'Microsoft 365 (Office) Hub'; RiskNote = 'Cannot be undone by Normal mode. Removes promo hub only (keeps desktop Word/Excel).'; DefaultSelected = $true },
        [PSCustomObject]@{ PackageName = 'Microsoft.People'; DisplayName = 'Microsoft People'; RiskNote = 'Cannot be undone by Normal mode. Legacy contacts component (not standalone on newer Win 11).'; DefaultSelected = $true },
        [PSCustomObject]@{ PackageName = 'Microsoft.PowerAutomateDesktop'; DisplayName = 'Power Automate Desktop'; RiskNote = 'Cannot be undone by Normal mode. Do not remove if you run desktop automation flows.'; DefaultSelected = $false },
        [PSCustomObject]@{ PackageName = 'Microsoft.WindowsMaps'; DisplayName = 'Windows Maps'; RiskNote = 'Cannot be undone by Normal mode. Deprecated legacy Maps app.'; DefaultSelected = $true },
        [PSCustomObject]@{ PackageName = 'Microsoft.XboxApp'; DisplayName = 'Xbox Console Companion (Legacy)'; RiskNote = 'Cannot be undone by Normal mode. Legacy Xbox companion only (Store & modern Gaming Services untouched).'; DefaultSelected = $false }
    )
}

function Get-CoreClearExtremeSnapshotPath {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$BaseDir
    )

    $paths = Get-CoreClearPaths -BaseDir $BaseDir
    return (Join-Path -Path $paths.SnapshotsDir -ChildPath 'original-extreme-snapshot.json')
}

function Test-CoreClearExtremeSnapshot {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$SnapshotPath
    )

    if (-not [System.IO.File]::Exists($SnapshotPath)) {
        return $false
    }

    try {
        $raw = [System.IO.File]::ReadAllText($SnapshotPath, [System.Text.Encoding]::UTF8)
        if ([string]::IsNullOrWhiteSpace($raw)) {
            return $false
        }
        $parsed = $raw | ConvertFrom-Json -ErrorAction Stop
        if ($null -eq $parsed) {
            return $false
        }
        $props = $parsed.PSObject.Properties.Name
        if ($props -notcontains 'SchemaVersion' -or
            $props -notcontains 'Tool' -or
            $props -notcontains 'Kind' -or
            $props -notcontains 'CreatedUtc' -or
            $props -notcontains 'Settings') {
            return $false
        }
        if ($parsed.SchemaVersion -ne 1 -or
            $parsed.Tool -ne 'CoreClear' -or
            $parsed.Kind -ne 'ExtremeBackground' -or
            [string]::IsNullOrWhiteSpace([string]$parsed.CreatedUtc) -or
            $null -eq $parsed.Settings) {
            return $false
        }
        return $true
    }
    catch {
        return $false
    }
}

function Get-CoreClearExtremeBackgroundState {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$RegistryRoot = 'HKCU:\'
    )

    $root = $RegistryRoot.TrimEnd('\')
    $features = @(Get-CoreClearExtremeFeatureAllowlist)
    $captured = @()

    foreach ($feature in $features) {
        foreach ($v in $feature.Values) {
            $fullKey = "{0}\{1}" -f $root, $v.SubKey
            $info = Get-CoreClearRegValueInfo -Path $fullKey -Name $v.Name
            $captured += [ordered]@{
                FeatureId = $feature.Id
                SubKey    = $v.SubKey
                Name      = $v.Name
                Type      = $v.Type
                Exists    = [bool]$info.Exists
                Value     = $info.Value
            }
        }
    }

    return $captured
}

function Save-CoreClearExtremeOriginalSnapshot {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [array]$BackgroundEntries,

        [Parameter()]
        [string]$BaseDir,

        [Parameter()]
        [switch]$Preview
    )

    if ($Preview) {
        return [PSCustomObject]@{ Saved = $false; AlreadyExists = $false; Preview = $true; Path = $null }
    }

    $paths = Get-CoreClearPaths -BaseDir $BaseDir
    $snapPath = Get-CoreClearExtremeSnapshotPath -BaseDir $BaseDir

    if ([System.IO.File]::Exists($snapPath)) {
        if (-not (Test-CoreClearExtremeSnapshot -SnapshotPath $snapPath)) {
            throw "Aborting: existing Extreme snapshot at '$snapPath' is invalid or corrupted."
        }
        return [PSCustomObject]@{ Saved = $false; AlreadyExists = $true; Preview = $false; Path = $snapPath }
    }

    if (-not [System.IO.Directory]::Exists($paths.SnapshotsDir)) {
        New-Item -ItemType Directory -Path $paths.SnapshotsDir -Force | Out-Null
    }

    $envelope = [ordered]@{
        SchemaVersion = 1
        Tool          = 'CoreClear'
        Kind          = 'ExtremeBackground'
        CreatedUtc    = (Get-Date).ToUniversalTime().ToString('o')
        ComputerName  = $env:COMPUTERNAME
        Settings      = [ordered]@{
            RegistryEntries = @($BackgroundEntries)
        }
    }

    $json = $envelope | ConvertTo-Json -Depth 10
    $tempPath = "{0}.tmp.{1}" -f $snapPath, [Guid]::NewGuid().ToString('N')

    try {
        [System.IO.File]::WriteAllText($tempPath, $json, (New-Object System.Text.UTF8Encoding $false))
        if (-not (Test-CoreClearExtremeSnapshot -SnapshotPath $tempPath)) {
            throw 'Extreme snapshot validation failed after serialization.'
        }
        [System.IO.File]::Move($tempPath, $snapPath)
    }
    catch {
        if ([System.IO.File]::Exists($tempPath)) {
            Remove-Item -LiteralPath $tempPath -Force -ErrorAction SilentlyContinue
        }
        throw "Failed to save Extreme snapshot. Aborting changes. Error: $($_.Exception.Message)"
    }

    return [PSCustomObject]@{ Saved = $true; AlreadyExists = $false; Preview = $false; Path = $snapPath }
}

function Invoke-CoreClearExtremeScan {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$BaseDir,

        [Parameter()]
        [AllowEmptyCollection()]
        [string[]]$InstalledPackages
    )

    $keepList = @(Get-CoreClearKeepList -BaseDir $BaseDir)
    $features = @(Get-CoreClearExtremeFeatureAllowlist)
    $allowApps = @(Get-CoreClearExtremeAppAllowlist)

    $installedSet = @{}
    if ($PSBoundParameters.ContainsKey('InstalledPackages')) {
        foreach ($p in @($InstalledPackages)) {
            if (-not [string]::IsNullOrWhiteSpace($p)) {
                $installedSet[$p.Trim().ToLowerInvariant()] = $true
            }
        }
    }
    else {
        try {
            if (Get-Command -Name Get-AppxPackage -ErrorAction SilentlyContinue) {
                $pkgs = @(Get-AppxPackage -ErrorAction Stop)
                foreach ($pkg in $pkgs) {
                    if (-not [string]::IsNullOrWhiteSpace([string]$pkg.Name)) {
                        $installedSet[$pkg.Name.Trim().ToLowerInvariant()] = $true
                    }
                }
            }
        }
        catch {
            # If Appx cmdlet cannot run in this host, return zero installed apps cleanly
        }
    }

    $detectedApps = @()
    foreach ($app in $allowApps) {
        $isInstalled = $installedSet.ContainsKey($app.PackageName.ToLowerInvariant())
        if (-not $isInstalled) {
            continue
        }

        $neverTouch = (Test-CoreClearNeverTouch -Name $app.PackageName) -or (Test-CoreClearNeverTouch -Name $app.DisplayName)
        $isKept = (Test-CoreClearIsKept -AppName $app.PackageName -KeepList $keepList) -or (Test-CoreClearIsKept -AppName $app.DisplayName -KeepList $keepList)

        $detectedApps += [PSCustomObject]@{
            PackageName     = $app.PackageName
            DisplayName     = $app.DisplayName
            RiskNote        = $app.RiskNote
            DefaultSelected = $app.DefaultSelected
            IsInstalled     = $true
            NeverTouch      = $neverTouch
            IsKept          = $isKept
            CanSelect       = (-not $neverTouch) -and (-not $isKept)
        }
    }

    return [PSCustomObject]@{
        Features      = $features
        InstalledApps = $detectedApps
        KeepList      = $keepList
    }
}

function Invoke-CoreClearExtremeApply {
    [CmdletBinding()]
    param(
        [Parameter()]
        [AllowEmptyCollection()]
        [string[]]$SelectedFeatureIds = @(),

        [Parameter()]
        [AllowEmptyCollection()]
        [string[]]$SelectedAppPackages = @(),

        [Parameter()]
        [bool]$IncludePerformance = $true,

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
        [scriptblock]$PackageRemover,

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
            RemovedApps        = @()
            SkippedItems       = @()
            Errors             = @()
            PerformanceResult  = $null
        }
    }

    $featureAllowlist = @(Get-CoreClearExtremeFeatureAllowlist)
    $appAllowlist = @(Get-CoreClearExtremeAppAllowlist)
    $keepList = @(Get-CoreClearKeepList -BaseDir $BaseDir)
    $root = $RegistryRoot.TrimEnd('\')

    $featureById = @{}
    foreach ($f in $featureAllowlist) {
        $featureById[$f.Id.ToLowerInvariant()] = $f
    }

    $appByPkg = @{}
    foreach ($a in $appAllowlist) {
        $appByPkg[$a.PackageName.ToLowerInvariant()] = $a
    }

    $changedItems = @()
    $removedApps = @()
    $skippedItems = @()
    $errors = @()
    $aborted = $false
    $perfResult = $null

    # 1. Run Performance Mode first if requested
    if ($IncludePerformance) {
        $perfResult = Invoke-CoreClearPerformanceApply `
            -ApplyVisualEffects $ApplyVisualEffects `
            -ApplyHighPerformancePowerPlan $ApplyHighPerformancePowerPlan `
            -StartupAppsToDisable $StartupAppsToDisable `
            -CleanupTargetIds $CleanupTargetIds `
            -CreateRestorePoint:$CreateRestorePoint `
            -BaseDir $BaseDir `
            -RegistryRoot $RegistryRoot `
            -CustomCleanupTargets $CustomCleanupTargets `
            -SkipPowerPlanChanges:$SkipPowerPlanChanges

        $changedItems += @($perfResult.ChangedItems)
        $skippedItems += @($perfResult.SkippedItems)
        $errors += @($perfResult.Errors)

        if ($perfResult.Aborted) {
            return [PSCustomObject]@{
                Preview           = $false
                Applied           = $false
                Aborted           = $true
                OfferRestore      = ($changedItems.Count -gt 0)
                ChangedItems      = $changedItems
                RemovedApps       = $removedApps
                SkippedItems      = $skippedItems
                Errors            = $errors
                PerformanceResult = $perfResult
            }
        }
    }

    # 2. Capture and save Extreme HKCU snapshot BEFORE modifying any Extreme feature
    $bgState = @(Get-CoreClearExtremeBackgroundState -RegistryRoot $RegistryRoot)
    Save-CoreClearExtremeOriginalSnapshot -BackgroundEntries $bgState -BaseDir $BaseDir | Out-Null

    # 3. Apply strictly allowlisted Background Features
    foreach ($reqFeatureId in @($SelectedFeatureIds)) {
        if ([string]::IsNullOrWhiteSpace($reqFeatureId)) {
            continue
        }
        $key = $reqFeatureId.Trim().ToLowerInvariant()
        if (-not $featureById.ContainsKey($key)) {
            $skippedItems += "Blocked non-allowlisted feature: $reqFeatureId"
            continue
        }

        $feature = $featureById[$key]
        try {
            foreach ($v in $feature.Values) {
                $fullKey = "{0}\{1}" -f $root, $v.SubKey
                $kind = if ($v.Type -eq 'String') { [Microsoft.Win32.RegistryValueKind]::String } else { [Microsoft.Win32.RegistryValueKind]::DWord }
                Set-CoreClearRegValue -Path $fullKey -Name $v.Name -Value $v.Value -PropertyType $kind
            }
            $changedItems += "Applied background feature: $($feature.Name)"
        }
        catch {
            $errors += "Feature '$($feature.Name)' failed: $($_.Exception.Message)"
            $aborted = $true
            break
        }
    }

    # 4. Remove strictly allowlisted Appx apps (Current User ONLY, Keep List & Never-Touch guarded)
    if (-not $aborted) {
        foreach ($reqPkg in @($SelectedAppPackages)) {
            if ([string]::IsNullOrWhiteSpace($reqPkg)) {
                continue
            }
            $pkgKey = $reqPkg.Trim().ToLowerInvariant()
            if (-not $appByPkg.ContainsKey($pkgKey)) {
                $skippedItems += "Blocked non-allowlisted app: $reqPkg"
                continue
            }

            $appInfo = $appByPkg[$pkgKey]
            if ((Test-CoreClearNeverTouch -Name $appInfo.PackageName) -or (Test-CoreClearNeverTouch -Name $appInfo.DisplayName)) {
                $skippedItems += "App '$($appInfo.PackageName)' skipped (Never-Touch protected)."
                continue
            }
            if ((Test-CoreClearIsKept -AppName $appInfo.PackageName -KeepList $keepList) -or (Test-CoreClearIsKept -AppName $appInfo.DisplayName -KeepList $keepList)) {
                $skippedItems += "App '$($appInfo.DisplayName)' skipped (on Keep list)."
                continue
            }

            try {
                if ($null -ne $PackageRemover) {
                    & $PackageRemover $appInfo.PackageName
                }
                else {
                    $installed = @(Get-AppxPackage -Name $appInfo.PackageName -ErrorAction Stop)
                    if ($installed.Count -eq 0) {
                        $skippedItems += "App '$($appInfo.PackageName)' not installed for current user."
                        continue
                    }
                    foreach ($pkgObj in $installed) {
                        Remove-AppxPackage -Package $pkgObj.PackageFullName -ErrorAction Stop
                    }
                }
                $removedApps += $appInfo.PackageName
                $changedItems += "Removed app (current user): $($appInfo.DisplayName)"
            }
            catch {
                $errors += "Failed removing '$($appInfo.PackageName)': $($_.Exception.Message)"
                $aborted = $true
                break
            }
        }
    }

    $logLevel = if ($aborted) { 'ERROR' } else { 'INFO' }
    Write-CoreClearLog -Message ("Extreme mode finished. Aborted={0}; Changed={1}; RemovedApps={2}; Skipped={3}" -f $aborted, ($changedItems -join '; '), ($removedApps -join ', '), ($skippedItems -join '; ')) -Level $logLevel -BaseDir $BaseDir | Out-Null

    return [PSCustomObject]@{
        Preview           = $false
        Applied           = (-not $aborted)
        Aborted           = $aborted
        OfferRestore      = ($aborted -and $changedItems.Count -gt 0)
        ChangedItems      = $changedItems
        RemovedApps       = $removedApps
        SkippedItems      = $skippedItems
        Errors            = $errors
        PerformanceResult = $perfResult
    }
}

function Invoke-CoreClearExtremeRestore {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$BaseDir,

        [Parameter()]
        [string]$RegistryRoot = 'HKCU:\',

        [Parameter()]
        [switch]$Preview
    )

    if ($Preview) {
        return [PSCustomObject]@{
            Preview       = $true
            Restored      = $false
            RestoredItems = @()
            Errors        = @()
            Note          = 'Preview mode does not restore settings.'
        }
    }

    $snapPath = Get-CoreClearExtremeSnapshotPath -BaseDir $BaseDir
    if (-not [System.IO.File]::Exists($snapPath)) {
        return [PSCustomObject]@{
            Preview       = $false
            Restored      = $true
            RestoredItems = @()
            Errors        = @()
            Note          = 'No Extreme background snapshot existed to restore.'
        }
    }

    if (-not (Test-CoreClearExtremeSnapshot -SnapshotPath $snapPath)) {
        throw "Extreme snapshot at '$snapPath' is invalid or corrupted."
    }

    $raw = [System.IO.File]::ReadAllText($snapPath, [System.Text.Encoding]::UTF8)
    $parsed = $raw | ConvertFrom-Json -ErrorAction Stop
    $root = $RegistryRoot.TrimEnd('\')
    $restoredItems = @()
    $errors = @()

    foreach ($entry in @($parsed.Settings.RegistryEntries)) {
        $fullKey = "{0}\{1}" -f $root, $entry.SubKey
        try {
            if ($entry.Exists) {
                $kind = if ($entry.Type -eq 'String') { [Microsoft.Win32.RegistryValueKind]::String } else { [Microsoft.Win32.RegistryValueKind]::DWord }
                Set-CoreClearRegValue -Path $fullKey -Name $entry.Name -Value $entry.Value -PropertyType $kind
            }
            else {
                if (Test-Path -LiteralPath $fullKey) {
                    Remove-ItemProperty -LiteralPath $fullKey -Name $entry.Name -ErrorAction SilentlyContinue
                }
            }
            $restoredItems += "Restored Extreme setting: $($entry.Name)"
        }
        catch {
            $errors += "Failed restoring $($entry.Name): $($_.Exception.Message)"
        }
    }

    Write-CoreClearLog -Message ("Extreme background restore completed. RestoredCount={0}; Errors={1}" -f $restoredItems.Count, $errors.Count) -BaseDir $BaseDir | Out-Null

    return [PSCustomObject]@{
        Preview       = $false
        Restored      = ($errors.Count -eq 0)
        RestoredItems = $restoredItems
        Errors        = $errors
        Note          = 'Reversible background settings restored. Any previously removed Microsoft Store apps must be reinstalled from Microsoft Store if needed.'
    }
}
