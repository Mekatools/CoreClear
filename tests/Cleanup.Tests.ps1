BeforeAll {
    $repoRoot = Split-Path -Path $PSScriptRoot -Parent
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Safety.ps1')
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Cleanup.ps1')
}

Describe 'CoreClear.Cleanup' {
    Context 'Get-CoreClearApprovedCleanupTargets' {
        It 'rejects drive roots and deduplicates identical paths' {
            $dirA = Join-Path -Path $TestDrive -ChildPath 'dedup-temp'
            New-Item -ItemType Directory -Path $dirA -Force | Out-Null
            $driveRoot = [System.IO.Path]::GetPathRoot($dirA)

            $custom = @(
                @{ Id = 'Root'; Name = 'Drive Root'; Path = $driveRoot; RequiresAdmin = $false; DefaultSelected = $true; RiskNote = '' },
                @{ Id = 'One'; Name = 'Temp One'; Path = $dirA; RequiresAdmin = $false; DefaultSelected = $true; RiskNote = '' },
                @{ Id = 'Two'; Name = 'Temp Two'; Path = ($dirA + '\'); RequiresAdmin = $false; DefaultSelected = $true; RiskNote = '' }
            )

            $targets = @(Get-CoreClearApprovedCleanupTargets -CustomTargets $custom)
            $targets.Count | Should -Be 1
            $targets[0].Id | Should -Be 'One'
        }
    }

    Context 'Scan, Preview, and Selective Apply' {
        It 'scans file counts and sizes without deleting anything' {
            $tempDir = Join-Path -Path $TestDrive -ChildPath 'scan-only\temp'
            $subDir = Join-Path -Path $tempDir -ChildPath 'sub'
            New-Item -ItemType Directory -Path $subDir -Force | Out-Null

            $f1 = Join-Path -Path $tempDir -ChildPath 'a.tmp'
            $f2 = Join-Path -Path $subDir -ChildPath 'b.tmp'
            [System.IO.File]::WriteAllBytes($f1, (New-Object byte[] 100))
            [System.IO.File]::WriteAllBytes($f2, (New-Object byte[] 250))

            $targets = @(@{ Id = 'T1'; Name = 'Test Temp'; Path = $tempDir; RequiresAdmin = $false; DefaultSelected = $true; RiskNote = 'Test' })
            $scan = Invoke-CoreClearCleanupScan -CustomTargets $targets

            $scan.TotalFiles | Should -Be 2
            $scan.TotalBytes | Should -Be 350
            Test-Path -LiteralPath $f1 | Should -BeTrue
            Test-Path -LiteralPath $f2 | Should -BeTrue
        }

        It 'deletes nothing and writes no logs when -Preview is passed' {
            $base = Join-Path -Path $TestDrive -ChildPath 'preview-base'
            $tempDir = Join-Path -Path $TestDrive -ChildPath 'preview-temp'
            New-Item -ItemType Directory -Path $tempDir -Force | Out-Null

            $f1 = Join-Path -Path $tempDir -ChildPath 'keepme.tmp'
            [System.IO.File]::WriteAllBytes($f1, (New-Object byte[] 128))

            $targets = @(@{ Id = 'T1'; Name = 'Test Temp'; Path = $tempDir; RequiresAdmin = $false; DefaultSelected = $true; RiskNote = 'Test' })
            $res = Invoke-CoreClearCleanupApply -SelectedTargetIds @('T1') -CustomTargets $targets -BaseDir $base -Preview

            $res.Preview | Should -BeTrue
            $res.Applied | Should -BeFalse
            $res.DeletedFiles | Should -Be 0
            $res.FreedBytes | Should -Be 0
            Test-Path -LiteralPath $f1 | Should -BeTrue
            Test-Path -LiteralPath $base | Should -BeFalse
        }

        It 'only cleans selected targets and leaves unselected targets untouched' {
            $base = Join-Path -Path $TestDrive -ChildPath 'selective-base'
            $dirA = Join-Path -Path $TestDrive -ChildPath 'sel-a'
            $dirB = Join-Path -Path $TestDrive -ChildPath 'sel-b'
            New-Item -ItemType Directory -Path $dirA -Force | Out-Null
            New-Item -ItemType Directory -Path $dirB -Force | Out-Null

            $fileA = Join-Path -Path $dirA -ChildPath 'a.tmp'
            $fileB = Join-Path -Path $dirB -ChildPath 'b.tmp'
            [System.IO.File]::WriteAllBytes($fileA, (New-Object byte[] 512))
            [System.IO.File]::WriteAllBytes($fileB, (New-Object byte[] 512))

            $targets = @(
                @{ Id = 'TargetA'; Name = 'A'; Path = $dirA; RequiresAdmin = $false; DefaultSelected = $true; RiskNote = '' },
                @{ Id = 'TargetB'; Name = 'B'; Path = $dirB; RequiresAdmin = $false; DefaultSelected = $true; RiskNote = '' }
            )

            $res = Invoke-CoreClearCleanupApply -SelectedTargetIds @('TargetA') -CustomTargets $targets -BaseDir $base

            $res.Applied | Should -BeTrue
            $res.DeletedFiles | Should -Be 1
            $res.FreedBytes | Should -Be 512
            Test-Path -LiteralPath $fileA | Should -BeFalse
            Test-Path -LiteralPath $fileB | Should -BeTrue
        }
    }

    Context 'Cleanup Boundaries (Junctions & Locked Files)' {
        BeforeAll {
            $script:jBase = Join-Path -Path $TestDrive -ChildPath 'junc-base'
            $script:jTemp = Join-Path -Path $TestDrive -ChildPath 'junc-temp'
            $script:jPersonal = Join-Path -Path $TestDrive -ChildPath 'junc-personal'
            New-Item -ItemType Directory -Path $script:jTemp -Force | Out-Null
            New-Item -ItemType Directory -Path $script:jPersonal -Force | Out-Null

            $script:safeTempFile = Join-Path -Path $script:jTemp -ChildPath 'safe.tmp'
            [System.IO.File]::WriteAllBytes($script:safeTempFile, (New-Object byte[] 64))

            $script:personalFile = Join-Path -Path $script:jPersonal -ChildPath 'family-photo.jpg'
            [System.IO.File]::WriteAllBytes($script:personalFile, (New-Object byte[] 256))

            $script:jLink = Join-Path -Path $script:jTemp -ChildPath 'PersonalLink'
            New-Item -ItemType Junction -Path $script:jLink -Target $script:jPersonal | Out-Null
        }

        AfterAll {
            if ($script:jLink -and [System.IO.Directory]::Exists($script:jLink)) {
                [System.IO.Directory]::Delete($script:jLink)
            }
        }

        It 'never follows NTFS junctions into personal folders during scan or apply' {
            $targets = @(@{ Id = 'JTest'; Name = 'JTest'; Path = $script:jTemp; RequiresAdmin = $false; DefaultSelected = $true; RiskNote = '' })

            $scan = Invoke-CoreClearCleanupScan -CustomTargets $targets
            $scan.TotalFiles | Should -Be 1
            $scan.TotalBytes | Should -Be 64
            $scan.Targets[0].SkippedLinks | Should -BeGreaterOrEqual 1

            $res = Invoke-CoreClearCleanupApply -SelectedTargetIds @('JTest') -CustomTargets $targets -BaseDir $script:jBase
            $res.DeletedFiles | Should -Be 1
            $res.SkippedUnsafe | Should -BeGreaterOrEqual 1
            Test-Path -LiteralPath $script:safeTempFile | Should -BeFalse
            Test-Path -LiteralPath $script:personalFile | Should -BeTrue
        }

        It 'skips locked in-use files safely without throwing' {
            $base = Join-Path -Path $TestDrive -ChildPath 'lock-base'
            $lockDir = Join-Path -Path $TestDrive -ChildPath 'lock-temp'
            New-Item -ItemType Directory -Path $lockDir -Force | Out-Null

            $unlocked = Join-Path -Path $lockDir -ChildPath 'free.tmp'
            $locked = Join-Path -Path $lockDir -ChildPath 'inuse.tmp'
            [System.IO.File]::WriteAllBytes($unlocked, (New-Object byte[] 100))
            [System.IO.File]::WriteAllBytes($locked, (New-Object byte[] 200))

            $targets = @(@{ Id = 'LockTest'; Name = 'LockTest'; Path = $lockDir; RequiresAdmin = $false; DefaultSelected = $true; RiskNote = '' })

            $stream = [System.IO.File]::Open($locked, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
            try {
                $res = Invoke-CoreClearCleanupApply -SelectedTargetIds @('LockTest') -CustomTargets $targets -BaseDir $base
            }
            finally {
                $stream.Dispose()
            }

            $res.DeletedFiles | Should -Be 1
            $res.FreedBytes | Should -Be 100
            $res.SkippedLocked | Should -Be 1
            Test-Path -LiteralPath $unlocked | Should -BeFalse
            Test-Path -LiteralPath $locked | Should -BeTrue
        }
    }
}
