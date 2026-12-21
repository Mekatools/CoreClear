Set-StrictMode -Version Latest

function Get-CoreClearApprovedCleanupTargets {
    [CmdletBinding()]
    param(
        [Parameter()]
        [hashtable[]]$CustomTargets
    )

    $rawTargets = @()

    if ($null -ne $CustomTargets -and $CustomTargets.Count -gt 0) {
        $rawTargets = $CustomTargets
    }
    else {
        $userTemp = [System.IO.Path]::GetTempPath().TrimEnd('\')
        $winTemp = if ([string]::IsNullOrWhiteSpace($env:SystemRoot)) { '' } else { Join-Path -Path $env:SystemRoot -ChildPath 'Temp' }
        $werArchive = if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) { '' } else { Join-Path -Path $env:LOCALAPPDATA -ChildPath 'Microsoft\Windows\WER\ReportArchive' }
        $werQueue = if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) { '' } else { Join-Path -Path $env:LOCALAPPDATA -ChildPath 'Microsoft\Windows\WER\ReportQueue' }

        $rawTargets = @(
            @{
                Id              = 'UserTemp'
                Name            = 'User Temporary Files'
                Path            = $userTemp
                RequiresAdmin   = $false
                DefaultSelected = $true
                RiskNote        = 'Deleted temp files cannot be recovered. Files currently in use are skipped.'
            },
            @{
                Id              = 'WindowsTemp'
                Name            = 'Windows System Temp'
                Path            = $winTemp
                RequiresAdmin   = $true
                DefaultSelected = $true
                RiskNote        = 'Deleted temp files cannot be recovered. Requires Administrator for system-owned items.'
            },
            @{
                Id              = 'WERArchive'
                Name            = 'Windows Error Report Archive'
                Path            = $werArchive
                RequiresAdmin   = $false
                DefaultSelected = $true
                RiskNote        = 'Removes old crash report logs. Cannot be undone.'
            },
            @{
                Id              = 'WERQueue'
                Name            = 'Windows Error Report Queue'
                Path            = $werQueue
                RequiresAdmin   = $false
                DefaultSelected = $true
                RiskNote        = 'Removes queued crash report logs. Cannot be undone.'
            }
        )
    }

    $seenPaths = @{}
    $targets = @()

    foreach ($t in $rawTargets) {
        $pathVal = [string]$t.Path
        if ([string]::IsNullOrWhiteSpace($pathVal)) {
            continue
        }

        try {
            $fullPath = [System.IO.Path]::GetFullPath($pathVal).TrimEnd('\')
        }
        catch {
            continue
        }

        $driveRoot = [System.IO.Path]::GetPathRoot($fullPath).TrimEnd('\')
        if ([string]::Equals($fullPath, $driveRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
            continue
        }

        $lowerKey = $fullPath.ToLowerInvariant()
        if ($seenPaths.ContainsKey($lowerKey)) {
            continue
        }
        $seenPaths[$lowerKey] = $true

        $targets += [PSCustomObject]@{
            Id              = [string]$t.Id
            Name            = [string]$t.Name
            Path            = $fullPath
            RequiresAdmin   = [bool]$t.RequiresAdmin
            DefaultSelected = [bool]$t.DefaultSelected
            RiskNote        = [string]$t.RiskNote
        }
    }

    return @($targets)
}

function Get-CoreClearSafeFilesInRoot {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$RootPath
    )

    $files = New-Object System.Collections.Generic.List[string]
    $dirsBottomUp = New-Object System.Collections.Generic.List[string]
    $skippedLinks = 0
    $skippedAccess = 0

    if ([string]::IsNullOrWhiteSpace($RootPath) -or -not [System.IO.Directory]::Exists($RootPath)) {
        return [PSCustomObject]@{
            Files         = @()
            Directories   = @()
            SkippedLinks  = 0
            SkippedAccess = 0
            TotalBytes    = [int64]0
        }
    }

    try {
        $fullRoot = [System.IO.Path]::GetFullPath($RootPath).TrimEnd('\')
        $driveRoot = [System.IO.Path]::GetPathRoot($fullRoot).TrimEnd('\')
        if ([string]::Equals($fullRoot, $driveRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
            return [PSCustomObject]@{
                Files         = @()
                Directories   = @()
                SkippedLinks  = 0
                SkippedAccess = 0
                TotalBytes    = [int64]0
            }
        }

        $rootAttrs = [System.IO.File]::GetAttributes($fullRoot)
        if (($rootAttrs -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
            return [PSCustomObject]@{
                Files         = @()
                Directories   = @()
                SkippedLinks  = 1
                SkippedAccess = 0
                TotalBytes    = [int64]0
            }
        }
    }
    catch {
        return [PSCustomObject]@{
            Files         = @()
            Directories   = @()
            SkippedLinks  = 0
            SkippedAccess = 1
            TotalBytes    = [int64]0
        }
    }

    $queue = New-Object System.Collections.Generic.Queue[string]
    $queue.Enqueue($fullRoot)
    [int64]$totalBytes = 0

    while ($queue.Count -gt 0) {
        $currentDir = $queue.Dequeue()

        try {
            $subDirs = [System.IO.Directory]::GetDirectories($currentDir)
            foreach ($subDir in $subDirs) {
                if (-not (Test-CoreClearSafePath -Path $subDir -ApprovedRoots @($fullRoot) -MustExist)) {
                    $skippedLinks++
                    continue
                }
                $dirsBottomUp.Add($subDir)
                $queue.Enqueue($subDir)
            }
        }
        catch {
            $skippedAccess++
        }

        try {
            $dirFiles = [System.IO.Directory]::GetFiles($currentDir)
            foreach ($filePath in $dirFiles) {
                if (-not (Test-CoreClearSafePath -Path $filePath -ApprovedRoots @($fullRoot) -MustExist)) {
                    $skippedLinks++
                    continue
                }
                try {
                    $info = New-Object System.IO.FileInfo($filePath)
                    $totalBytes += $info.Length
                    $files.Add($filePath)
                }
                catch {
                    $skippedAccess++
                }
            }
        }
        catch {
            $skippedAccess++
        }
    }

    # Reverse directories so deepest folders come first for safe empty-folder cleanup
    $dirArray = $dirsBottomUp.ToArray()
    [Array]::Reverse($dirArray)

    return [PSCustomObject]@{
        Files         = $files.ToArray()
        Directories   = $dirArray
        SkippedLinks  = $skippedLinks
        SkippedAccess = $skippedAccess
        TotalBytes    = $totalBytes
    }
}

function Invoke-CoreClearCleanupScan {
    [CmdletBinding()]
    param(
        [Parameter()]
        [hashtable[]]$CustomTargets
    )

    $targets = @(Get-CoreClearApprovedCleanupTargets -CustomTargets $CustomTargets)
    $items = @()
    [int64]$grandTotalBytes = 0
    $grandTotalFiles = 0

    foreach ($target in $targets) {
        $scan = Get-CoreClearSafeFilesInRoot -RootPath $target.Path
        $mb = [Math]::Round($scan.TotalBytes / 1MB, 2)
        $grandTotalBytes += $scan.TotalBytes
        $grandTotalFiles += @($scan.Files).Count

        $items += [PSCustomObject]@{
            Id              = $target.Id
            Name            = $target.Name
            Path            = $target.Path
            RequiresAdmin   = $target.RequiresAdmin
            DefaultSelected = $target.DefaultSelected
            RiskNote        = $target.RiskNote
            FileCount       = @($scan.Files).Count
            SizeBytes       = $scan.TotalBytes
            SizeMB          = $mb
            SkippedLinks    = $scan.SkippedLinks
            SkippedAccess   = $scan.SkippedAccess
        }
    }

    return [PSCustomObject]@{
        Targets        = $items
        TotalFiles     = $grandTotalFiles
        TotalBytes     = $grandTotalBytes
        TotalMB        = [Math]::Round($grandTotalBytes / 1MB, 2)
    }
}

function Invoke-CoreClearCleanupApply {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string[]]$SelectedTargetIds,

        [Parameter()]
        [hashtable[]]$CustomTargets,

        [Parameter()]
        [string]$BaseDir,

        [Parameter()]
        [switch]$Preview
    )

    if ($Preview) {
        return [PSCustomObject]@{
            Preview         = $true
            Applied         = $false
            DeletedFiles    = 0
            FreedBytes      = [int64]0
            FreedMB         = 0.0
            SkippedLocked   = 0
            SkippedUnsafe   = 0
            TargetResults   = @()
        }
    }

    $targets = @(Get-CoreClearApprovedCleanupTargets -CustomTargets $CustomTargets)
    $deletedFiles = 0
    [int64]$freedBytes = 0
    $skippedLocked = 0
    $skippedUnsafe = 0
    $targetResults = @()

    foreach ($target in $targets) {
        $isSelected = $false
        foreach ($selId in @($SelectedTargetIds)) {
            if ([string]::Equals($target.Id, $selId, [System.StringComparison]::OrdinalIgnoreCase)) {
                $isSelected = $true
                break
            }
        }
        if (-not $isSelected) {
            continue
        }

        $scan = Get-CoreClearSafeFilesInRoot -RootPath $target.Path
        $tDeleted = 0
        [int64]$tFreed = 0
        $tLocked = 0
        $tUnsafe = $scan.SkippedLinks

        foreach ($filePath in @($scan.Files)) {
            if (-not (Test-CoreClearSafePath -Path $filePath -ApprovedRoots @($target.Path) -MustExist)) {
                $tUnsafe++
                continue
            }

            try {
                $info = New-Object System.IO.FileInfo($filePath)
                $len = $info.Length
                [System.IO.File]::Delete($filePath)
                $tDeleted++
                $tFreed += $len
            }
            catch {
                # Locked or in-use file: skip safely without force-closing apps
                $tLocked++
            }
        }

        foreach ($dirPath in @($scan.Directories)) {
            if (-not (Test-CoreClearSafePath -Path $dirPath -ApprovedRoots @($target.Path) -MustExist)) {
                continue
            }
            try {
                if ([System.IO.Directory]::GetFileSystemEntries($dirPath).Length -eq 0) {
                    [System.IO.Directory]::Delete($dirPath, $false)
                }
            }
            catch {
                # Ignore non-empty or locked folders
            }
        }

        $deletedFiles += $tDeleted
        $freedBytes += $tFreed
        $skippedLocked += $tLocked
        $skippedUnsafe += $tUnsafe

        $targetResults += [PSCustomObject]@{
            Id            = $target.Id
            Name          = $target.Name
            DeletedFiles  = $tDeleted
            FreedBytes    = $tFreed
            FreedMB       = [Math]::Round($tFreed / 1MB, 2)
            SkippedLocked = $tLocked
            SkippedUnsafe = $tUnsafe
        }
    }

    $freedMB = [Math]::Round($freedBytes / 1MB, 2)
    Write-CoreClearLog -Message ("Cleanup completed: DeletedFiles={0}, FreedMB={1}, SkippedLocked={2}, SkippedUnsafe={3}" -f $deletedFiles, $freedMB, $skippedLocked, $skippedUnsafe) -BaseDir $BaseDir | Out-Null

    return [PSCustomObject]@{
        Preview       = $false
        Applied       = $true
        DeletedFiles  = $deletedFiles
        FreedBytes    = $freedBytes
        FreedMB       = $freedMB
        SkippedLocked = $skippedLocked
        SkippedUnsafe = $skippedUnsafe
        TargetResults = $targetResults
    }
}
