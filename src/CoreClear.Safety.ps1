Set-StrictMode -Version Latest

function Get-CoreClearPaths {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$BaseDir
    )

    if ([string]::IsNullOrWhiteSpace($BaseDir)) {
        if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
            throw 'LOCALAPPDATA environment variable is not set.'
        }
        $BaseDir = Join-Path -Path $env:LOCALAPPDATA -ChildPath 'CoreClear'
    }

    $logsDir = Join-Path -Path $BaseDir -ChildPath 'logs'
    $snapshotsDir = Join-Path -Path $BaseDir -ChildPath 'snapshots'

    return [PSCustomObject]@{
        BaseDir              = $BaseDir
        LogsDir              = $logsDir
        SnapshotsDir         = $snapshotsDir
        OriginalSnapshotPath = Join-Path -Path $snapshotsDir -ChildPath 'original-snapshot.json'
        KeepListPath         = Join-Path -Path $BaseDir -ChildPath 'keep-list.json'
        TermsAcceptedPath    = Join-Path -Path $BaseDir -ChildPath 'terms-accepted.json'
    }
}

function Test-CoreClearIsAdmin {
    [CmdletBinding()]
    param()

    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Write-CoreClearLog {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Message,

        [Parameter()]
        [ValidateSet('INFO', 'WARN', 'ERROR')]
        [string]$Level = 'INFO',

        [Parameter()]
        [string]$BaseDir,

        [Parameter()]
        [switch]$Preview
    )

    if ($Preview) {
        return $null
    }

    $paths = Get-CoreClearPaths -BaseDir $BaseDir
    if (-not [System.IO.Directory]::Exists($paths.LogsDir)) {
        New-Item -ItemType Directory -Path $paths.LogsDir -Force | Out-Null
    }

    $dateStamp = (Get-Date).ToString('yyyy-MM-dd')
    $timeStamp = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    $logFile = Join-Path -Path $paths.LogsDir -ChildPath ("coreclear-{0}.log" -f $dateStamp)
    $line = "[{0}] [{1}] {2}{3}" -f $timeStamp, $Level, $Message, [Environment]::NewLine

    [System.IO.File]::AppendAllText($logFile, $line, (New-Object System.Text.UTF8Encoding $false))
    return $logFile
}

function Test-CoreClearSafePath {
    [CmdletBinding()]
    param(
        [Parameter()]
        [AllowEmptyString()]
        [string]$Path,

        [Parameter(Mandatory)]
        [string[]]$ApprovedRoots,

        [Parameter()]
        [switch]$MustExist
    )

    if ([string]::IsNullOrWhiteSpace($Path)) {
        return $false
    }

    if ($null -eq $ApprovedRoots -or $ApprovedRoots.Count -eq 0) {
        return $false
    }

    try {
        $normalizedTarget = [System.IO.Path]::GetFullPath($Path).TrimEnd('\')
    }
    catch {
        return $false
    }

    if ([string]::IsNullOrWhiteSpace($normalizedTarget)) {
        return $false
    }

    if ($MustExist -and -not ([System.IO.File]::Exists($normalizedTarget) -or [System.IO.Directory]::Exists($normalizedTarget))) {
        return $false
    }

    $matchedRoot = $null
    foreach ($root in $ApprovedRoots) {
        if ([string]::IsNullOrWhiteSpace($root)) {
            continue
        }

        try {
            $normalizedRoot = [System.IO.Path]::GetFullPath($root).TrimEnd('\')
        }
        catch {
            continue
        }

        # Never allow an approved root to be a drive root like C:\
        $driveRoot = [System.IO.Path]::GetPathRoot($normalizedRoot).TrimEnd('\')
        if ([string]::Equals($normalizedRoot, $driveRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
            continue
        }

        $rootPrefix = $normalizedRoot + '\'
        if ($normalizedTarget.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase) -and
            $normalizedTarget.Length -gt $rootPrefix.Length) {
            $matchedRoot = $normalizedRoot
            break
        }
    }

    if ($null -eq $matchedRoot) {
        return $false
    }

    # Check the matched root and every segment down to target for symlinks/junctions (ReparsePoint)
    $relative = $normalizedTarget.Substring($matchedRoot.Length).TrimStart('\')
    $segments = $relative.Split('\')

    $current = $matchedRoot
    if ([System.IO.Directory]::Exists($current) -or [System.IO.File]::Exists($current)) {
        $attrs = [System.IO.File]::GetAttributes($current)
        if (($attrs -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
            return $false
        }
    }

    foreach ($segment in $segments) {
        if ([string]::IsNullOrWhiteSpace($segment)) {
            return $false
        }
        $current = Join-Path -Path $current -ChildPath $segment
        if ([System.IO.Directory]::Exists($current) -or [System.IO.File]::Exists($current)) {
            $attrs = [System.IO.File]::GetAttributes($current)
            if (($attrs -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
                return $false
            }
        }
    }

    return $true
}

function Test-CoreClearSnapshot {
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

        $propNames = $parsed.PSObject.Properties.Name
        if ($propNames -notcontains 'SchemaVersion' -or
            $propNames -notcontains 'Tool' -or
            $propNames -notcontains 'CreatedUtc' -or
            $propNames -notcontains 'Settings') {
            return $false
        }

        if ($parsed.SchemaVersion -ne 1) {
            return $false
        }
        if ($parsed.Tool -ne 'CoreClear') {
            return $false
        }
        if ([string]::IsNullOrWhiteSpace([string]$parsed.CreatedUtc)) {
            return $false
        }
        if ($null -eq $parsed.Settings) {
            return $false
        }

        return $true
    }
    catch {
        return $false
    }
}

function Save-CoreClearOriginalSnapshot {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable]$Settings,

        [Parameter()]
        [string]$BaseDir,

        [Parameter()]
        [switch]$Preview
    )

    if ($Preview) {
        return [PSCustomObject]@{
            Saved         = $false
            AlreadyExists = $false
            Preview       = $true
            Path          = $null
        }
    }

    $paths = Get-CoreClearPaths -BaseDir $BaseDir

    # Never overwrite the first original snapshot
    if ([System.IO.File]::Exists($paths.OriginalSnapshotPath)) {
        if (-not (Test-CoreClearSnapshot -SnapshotPath $paths.OriginalSnapshotPath)) {
            throw "Aborting: existing original snapshot at '$($paths.OriginalSnapshotPath)' is invalid or corrupted."
        }

        return [PSCustomObject]@{
            Saved         = $false
            AlreadyExists = $true
            Preview       = $false
            Path          = $paths.OriginalSnapshotPath
        }
    }

    if (-not [System.IO.Directory]::Exists($paths.SnapshotsDir)) {
        New-Item -ItemType Directory -Path $paths.SnapshotsDir -Force | Out-Null
    }

    $envelope = [ordered]@{
        SchemaVersion = 1
        Tool          = 'CoreClear'
        CreatedUtc    = (Get-Date).ToUniversalTime().ToString('o')
        ComputerName  = $env:COMPUTERNAME
        Settings      = $Settings
    }

    $json = $envelope | ConvertTo-Json -Depth 10
    $tempPath = "{0}.tmp.{1}" -f $paths.OriginalSnapshotPath, [Guid]::NewGuid().ToString('N')

    try {
        [System.IO.File]::WriteAllText($tempPath, $json, (New-Object System.Text.UTF8Encoding $false))
        if (-not (Test-CoreClearSnapshot -SnapshotPath $tempPath)) {
            throw 'Snapshot validation failed after serialization.'
        }
        [System.IO.File]::Move($tempPath, $paths.OriginalSnapshotPath)
    }
    catch {
        if ([System.IO.File]::Exists($tempPath)) {
            Remove-Item -LiteralPath $tempPath -Force -ErrorAction SilentlyContinue
        }
        throw "Failed to save original snapshot. Aborting changes. Error: $($_.Exception.Message)"
    }

    if (-not (Test-CoreClearSnapshot -SnapshotPath $paths.OriginalSnapshotPath)) {
        throw 'Original snapshot failed final validation after save.'
    }

    return [PSCustomObject]@{
        Saved         = $true
        AlreadyExists = $false
        Preview       = $false
        Path          = $paths.OriginalSnapshotPath
    }
}

function Get-CoreClearOriginalSnapshot {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$BaseDir
    )

    $paths = Get-CoreClearPaths -BaseDir $BaseDir
    if (-not (Test-CoreClearSnapshot -SnapshotPath $paths.OriginalSnapshotPath)) {
        throw "Original snapshot is missing or invalid at '$($paths.OriginalSnapshotPath)'."
    }

    $raw = [System.IO.File]::ReadAllText($paths.OriginalSnapshotPath, [System.Text.Encoding]::UTF8)
    return ($raw | ConvertFrom-Json -ErrorAction Stop)
}
