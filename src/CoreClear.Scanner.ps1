Set-StrictMode -Version Latest

function Test-CoreClearNeverTouch {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Name,

        [Parameter()]
        [AllowEmptyString()]
        [string]$Command = ''
    )

    $combined = ("{0} {1}" -f $Name, $Command).Trim()
    if ([string]::IsNullOrWhiteSpace($combined)) {
        return $false
    }

    $protectedPatterns = @(
        'Defender',
        'SecurityHealth',
        'WinDefend',
        'MSASCui',
        'Firewall',
        'mpssvc',
        'WindowsUpdate',
        'Windows Update',
        'wuauserv',
        'UsoClient',
        'wuauclt',
        'Recovery',
        'WinRE',
        'MicrosoftStore',
        'Microsoft Store',
        'WindowsStore',
        'MicrosoftEdge',
        'Microsoft Edge',
        'msedge',
        'WebView2',
        'Narrator',
        'Magnifier',
        'On-Screen Keyboard',
        '\bosk\.exe',
        'Touchpad',
        'Synaptics',
        'ELAN',
        'ALPS',
        'PrecisionTouchpad',
        'Hotkey',
        'FnKey',
        'Realtek',
        'RtkAud',
        'Dolby',
        'WavesMaxx',
        'Nahimic',
        'Battery',
        'PowerManager',
        'LenovoVantage',
        'DellPower',
        'HPSystemEvent',
        'Network',
        'Wlan',
        'Ethernet',
        'Wi-Fi',
        'Bluetooth',
        'Driver'
    )

    foreach ($pattern in $protectedPatterns) {
        if ($combined -match $pattern) {
            return $true
        }
    }

    return $false
}

function Get-CoreClearKeepList {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$BaseDir
    )

    $paths = Get-CoreClearPaths -BaseDir $BaseDir
    if (-not [System.IO.File]::Exists($paths.KeepListPath)) {
        return @()
    }

    try {
        $raw = [System.IO.File]::ReadAllText($paths.KeepListPath, [System.Text.Encoding]::UTF8)
        if ([string]::IsNullOrWhiteSpace($raw)) {
            return @()
        }

        $parsed = $raw | ConvertFrom-Json -ErrorAction Stop
        if ($null -eq $parsed -or $null -eq $parsed.Apps) {
            return @()
        }

        $items = @()
        foreach ($entry in @($parsed.Apps)) {
            $text = [string]$entry
            if (-not [string]::IsNullOrWhiteSpace($text)) {
                $items += $text.Trim()
            }
        }
        return @($items | Select-Object -Unique)
    }
    catch {
        throw "Keep list file at '$($paths.KeepListPath)' is invalid: $($_.Exception.Message)"
    }
}

function Save-CoreClearKeepList {
    [CmdletBinding()]
    param(
        [Parameter()]
        [AllowEmptyCollection()]
        [string[]]$Apps = @(),

        [Parameter()]
        [string]$BaseDir,

        [Parameter()]
        [switch]$Preview
    )

    $clean = @()
    foreach ($app in @($Apps)) {
        if (-not [string]::IsNullOrWhiteSpace($app)) {
            $clean += $app.Trim()
        }
    }
    $uniqueApps = @($clean | Select-Object -Unique)

    if ($Preview) {
        return [PSCustomObject]@{
            Saved   = $false
            Preview = $true
            Apps    = $uniqueApps
            Path    = $null
        }
    }

    $paths = Get-CoreClearPaths -BaseDir $BaseDir
    if (-not [System.IO.Directory]::Exists($paths.BaseDir)) {
        New-Item -ItemType Directory -Path $paths.BaseDir -Force | Out-Null
    }

    $payload = [ordered]@{
        SchemaVersion = 1
        Tool          = 'CoreClear'
        UpdatedUtc    = (Get-Date).ToUniversalTime().ToString('o')
        Apps          = @($uniqueApps)
    }

    $json = $payload | ConvertTo-Json -Depth 5
    [System.IO.File]::WriteAllText($paths.KeepListPath, $json, (New-Object System.Text.UTF8Encoding $false))

    return [PSCustomObject]@{
        Saved   = $true
        Preview = $false
        Apps    = $uniqueApps
        Path    = $paths.KeepListPath
    }
}

function Add-CoreClearKeepApp {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$AppName,

        [Parameter()]
        [string]$BaseDir,

        [Parameter()]
        [switch]$Preview
    )

    if ([string]::IsNullOrWhiteSpace($AppName)) {
        throw 'AppName cannot be empty.'
    }

    $current = @(Get-CoreClearKeepList -BaseDir $BaseDir)
    $trimmed = $AppName.Trim()

    $alreadyPresent = $false
    foreach ($item in $current) {
        if ([string]::Equals($item, $trimmed, [System.StringComparison]::OrdinalIgnoreCase)) {
            $alreadyPresent = $true
            break
        }
    }

    if (-not $alreadyPresent) {
        $current += $trimmed
    }

    return (Save-CoreClearKeepList -Apps $current -BaseDir $BaseDir -Preview:$Preview)
}

function Remove-CoreClearKeepApp {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$AppName,

        [Parameter()]
        [string]$BaseDir,

        [Parameter()]
        [switch]$Preview
    )

    $current = @(Get-CoreClearKeepList -BaseDir $BaseDir)
    $trimmed = $AppName.Trim()
    $updated = @()

    foreach ($item in $current) {
        if (-not [string]::Equals($item, $trimmed, [System.StringComparison]::OrdinalIgnoreCase)) {
            $updated += $item
        }
    }

    return (Save-CoreClearKeepList -Apps $updated -BaseDir $BaseDir -Preview:$Preview)
}

function Test-CoreClearIsKept {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$AppName,

        [Parameter()]
        [AllowEmptyCollection()]
        [string[]]$KeepList = @()
    )

    if ([string]::IsNullOrWhiteSpace($AppName)) {
        return $false
    }

    $trimmed = $AppName.Trim()
    foreach ($kept in @($KeepList)) {
        if ([string]::Equals($trimmed, [string]$kept, [System.StringComparison]::OrdinalIgnoreCase)) {
            return $true
        }
    }

    return $false
}

function Get-CoreClearStartupApps {
    [CmdletBinding()]
    param(
        [Parameter()]
        [AllowEmptyCollection()]
        [string[]]$KeepList = @()
    )

    $results = @()

    $runLocations = @(
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; Scope = 'CurrentUser' },
        @{ Path = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run'; Scope = 'LocalMachine' }
    )

    foreach ($loc in $runLocations) {
        if (Test-Path -LiteralPath $loc.Path) {
            try {
                $props = Get-ItemProperty -LiteralPath $loc.Path -ErrorAction Stop
                foreach ($prop in $props.PSObject.Properties) {
                    if ($prop.Name -in @('PSPath', 'PSParentPath', 'PSChildName', 'PSDrive', 'PSProvider')) {
                        continue
                    }

                    $cmd = [string]$prop.Value
                    $neverTouch = Test-CoreClearNeverTouch -Name $prop.Name -Command $cmd
                    $isKept = Test-CoreClearIsKept -AppName $prop.Name -KeepList $KeepList

                    $results += [PSCustomObject]@{
                        Name         = $prop.Name
                        Command      = $cmd
                        Location     = $loc.Path
                        Scope        = $loc.Scope
                        SourceType   = 'RegistryRun'
                        NeverTouch   = $neverTouch
                        IsKept       = $isKept
                        CanSelect    = (-not $neverTouch) -and (-not $isKept)
                    }
                }
            }
            catch {
                # Skip inaccessible registry location cleanly
            }
        }
    }

    $startupFolder = [Environment]::GetFolderPath('Startup')
    if (-not [string]::IsNullOrWhiteSpace($startupFolder) -and [System.IO.Directory]::Exists($startupFolder)) {
        $files = Get-ChildItem -LiteralPath $startupFolder -File -ErrorAction SilentlyContinue
        foreach ($file in @($files)) {
            if ($file.Name -ieq 'desktop.ini') {
                continue
            }
            $baseName = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
            $neverTouch = Test-CoreClearNeverTouch -Name $baseName -Command $file.FullName
            $isKept = Test-CoreClearIsKept -AppName $baseName -KeepList $KeepList

            $results += [PSCustomObject]@{
                Name         = $baseName
                Command      = $file.FullName
                Location     = $startupFolder
                Scope        = 'CurrentUser'
                SourceType   = 'StartupFolder'
                NeverTouch   = $neverTouch
                IsKept       = $isKept
                CanSelect    = (-not $neverTouch) -and (-not $isKept)
            }
        }
    }

    return @($results)
}

function Get-CoreClearHealthSummary {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$BaseDir
    )

    $systemDrive = if ([string]::IsNullOrWhiteSpace($env:SystemDrive)) { 'C:' } else { $env:SystemDrive }
    $diskFreeGB = 0.0
    $diskTotalGB = 0.0
    $diskMediaType = 'Unknown'

    try {
        $driveLetter = $systemDrive.TrimEnd(':')
        $drive = Get-PSDrive -Name $driveLetter -PSProvider FileSystem -ErrorAction Stop
        $freeBytes = [double]$drive.Free
        $usedBytes = [double]$drive.Used
        $totalBytes = $freeBytes + $usedBytes
        $diskFreeGB = [Math]::Round($freeBytes / 1GB, 1)
        $diskTotalGB = [Math]::Round($totalBytes / 1GB, 1)
    }
    catch {
        # Keep default 0.0 if unreadable
    }

    try {
        if (Get-Command -Name Get-PhysicalDisk -ErrorAction SilentlyContinue) {
            $disks = @(Get-PhysicalDisk -ErrorAction Stop)
            if ($disks.Count -gt 0) {
                $types = @($disks | ForEach-Object { [string]$_.MediaType } | Where-Object { $_ -and $_ -ne 'Unspecified' } | Select-Object -Unique)
                if ($types.Count -gt 0) {
                    $diskMediaType = ($types -join ' / ')
                }
            }
        }
    }
    catch {
        $diskMediaType = 'Unknown'
    }

    $ramTotalGB = 0.0
    $ramFreeGB = 0.0
    $ramUsedPercent = 0

    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
        $ramTotalBytes = [double]$cs.TotalPhysicalMemory
        $ramFreeBytes = [double]$os.FreePhysicalMemory * 1KB
        $ramTotalGB = [Math]::Round($ramTotalBytes / 1GB, 1)
        $ramFreeGB = [Math]::Round($ramFreeBytes / 1GB, 1)
        if ($ramTotalBytes -gt 0) {
            $ramUsedPercent = [Math]::Round((($ramTotalBytes - $ramFreeBytes) / $ramTotalBytes) * 100, 0)
        }
    }
    catch {
        # Keep defaults if CIM fails
    }

    $keepList = @(Get-CoreClearKeepList -BaseDir $BaseDir)
    $startupApps = @(Get-CoreClearStartupApps -KeepList $keepList)

    return [PSCustomObject]@{
        IsSampleData    = $false
        SystemDrive     = $systemDrive
        DiskFreeGB      = $diskFreeGB
        DiskTotalGB     = $diskTotalGB
        DiskMediaType   = $diskMediaType
        RamTotalGB      = $ramTotalGB
        RamFreeGB       = $ramFreeGB
        RamUsedPercent  = $ramUsedPercent
        StartupAppCount = $startupApps.Count
        StartupApps     = $startupApps
        KeepList        = $keepList
    }
}

function Get-CoreClearDemoScanResult {
    [CmdletBinding()]
    param()

    $sampleKeepList = @('ShareX', 'Spotify')
    $sampleStartup = @(
        [PSCustomObject]@{
            Name       = 'OneDriveSetupDemo'
            Command    = 'C:\Program Files\SampleApp\OneDriveDemo.exe /background'
            Location   = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
            Scope      = 'CurrentUser'
            SourceType = 'RegistryRun'
            NeverTouch = $false
            IsKept     = $false
            CanSelect  = $true
        },
        [PSCustomObject]@{
            Name       = 'Spotify'
            Command    = 'C:\Users\Demo\AppData\Roaming\Spotify\Spotify.exe --autostart'
            Location   = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
            Scope      = 'CurrentUser'
            SourceType = 'RegistryRun'
            NeverTouch = $false
            IsKept     = $true
            CanSelect  = $false
        },
        [PSCustomObject]@{
            Name       = 'SecurityHealth'
            Command    = '%windir%\system32\SecurityHealthSystray.exe'
            Location   = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run'
            Scope      = 'LocalMachine'
            SourceType = 'RegistryRun'
            NeverTouch = $true
            IsKept     = $false
            CanSelect  = $false
        }
    )

    return [PSCustomObject]@{
        IsSampleData    = $true
        Label           = 'Sample data (Demo / Preview — no changes will be made)'
        SystemDrive     = 'C:'
        DiskFreeGB      = 38.4
        DiskTotalGB     = 237.8
        DiskMediaType   = 'SSD'
        RamTotalGB      = 8.0
        RamFreeGB       = 2.6
        RamUsedPercent  = 68
        StartupAppCount = $sampleStartup.Count
        StartupApps     = $sampleStartup
        KeepList        = $sampleKeepList
        EstimatedTempMB = 412.5
    }
}
