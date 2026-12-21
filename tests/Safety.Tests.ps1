BeforeAll {
    $repoRoot = Split-Path -Path $PSScriptRoot -Parent
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Safety.ps1')
}

Describe 'CoreClear.Safety' {
    Context 'Get-CoreClearPaths' {
        It 'returns expected paths under custom BaseDir' {
            $base = Join-Path -Path $TestDrive -ChildPath 'cc-paths'
            $paths = Get-CoreClearPaths -BaseDir $base

            $paths.BaseDir | Should -Be $base
            $paths.LogsDir | Should -Be (Join-Path -Path $base -ChildPath 'logs')
            $paths.OriginalSnapshotPath | Should -Be (Join-Path -Path $base -ChildPath 'snapshots\original-snapshot.json')
            $paths.KeepListPath | Should -Be (Join-Path -Path $base -ChildPath 'keep-list.json')
            $paths.TermsAcceptedPath | Should -Be (Join-Path -Path $base -ChildPath 'terms-accepted.json')
        }
    }

    Context 'Write-CoreClearLog' {
        It 'does not create directories or write files when -Preview is set' {
            $base = Join-Path -Path $TestDrive -ChildPath 'cc-log-preview'
            $result = Write-CoreClearLog -Message 'Preview test' -BaseDir $base -Preview

            $result | Should -BeNullOrEmpty
            Test-Path -LiteralPath $base | Should -BeFalse
        }

        It 'writes a formatted log entry when -Preview is not set' {
            $base = Join-Path -Path $TestDrive -ChildPath 'cc-log-write'
            $logPath = Write-CoreClearLog -Message 'Safety check OK' -Level 'INFO' -BaseDir $base

            Test-Path -LiteralPath $logPath | Should -BeTrue
            $content = Get-Content -LiteralPath $logPath -Raw
            $content | Should -Match '\[INFO\] Safety check OK'
        }
    }

    Context 'Test-CoreClearSafePath (Cleanup Boundaries)' {
        BeforeAll {
            $script:safeSandbox = Join-Path -Path $TestDrive -ChildPath 'boundary-box'
            $script:approvedRoot = Join-Path -Path $script:safeSandbox -ChildPath 'ApprovedTemp'
            $script:siblingRoot = Join-Path -Path $script:safeSandbox -ChildPath 'ApprovedTemp2'
            $script:personalDir = Join-Path -Path $script:safeSandbox -ChildPath 'PersonalDocs'

            New-Item -ItemType Directory -Path (Join-Path -Path $script:approvedRoot -ChildPath 'sub') -Force | Out-Null
            New-Item -ItemType Directory -Path $script:siblingRoot -Force | Out-Null
            New-Item -ItemType Directory -Path $script:personalDir -Force | Out-Null

            $script:validFile = Join-Path -Path $script:approvedRoot -ChildPath 'sub\cache.tmp'
            Set-Content -LiteralPath $script:validFile -Value 'temp' -Encoding UTF8

            $script:personalFile = Join-Path -Path $script:personalDir -ChildPath 'resume.docx'
            Set-Content -LiteralPath $script:personalFile -Value 'important' -Encoding UTF8

            $script:siblingFile = Join-Path -Path $script:siblingRoot -ChildPath 'other.tmp'
            Set-Content -LiteralPath $script:siblingFile -Value 'other' -Encoding UTF8

            # Create an NTFS directory junction inside ApprovedTemp pointing to PersonalDocs
            $script:junctionPath = Join-Path -Path $script:approvedRoot -ChildPath 'LinkedPersonal'
            New-Item -ItemType Junction -Path $script:junctionPath -Target $script:personalDir | Out-Null
        }

        AfterAll {
            if ($script:junctionPath -and [System.IO.Directory]::Exists($script:junctionPath)) {
                [System.IO.Directory]::Delete($script:junctionPath)
            }
        }

        It 'allows a normal file inside an approved root' {
            Test-CoreClearSafePath -Path $script:validFile -ApprovedRoots @($script:approvedRoot) -MustExist | Should -BeTrue
        }

        It 'rejects empty paths' {
            Test-CoreClearSafePath -Path '' -ApprovedRoots @($script:approvedRoot) | Should -BeFalse
        }

        It 'rejects the approved root folder itself' {
            Test-CoreClearSafePath -Path $script:approvedRoot -ApprovedRoots @($script:approvedRoot) | Should -BeFalse
        }

        It 'rejects a drive root as an approved root' {
            $driveRoot = [System.IO.Path]::GetPathRoot($script:validFile)
            Test-CoreClearSafePath -Path $script:validFile -ApprovedRoots @($driveRoot) | Should -BeFalse
        }

        It 'rejects sibling folders sharing the same prefix' {
            Test-CoreClearSafePath -Path $script:siblingFile -ApprovedRoots @($script:approvedRoot) | Should -BeFalse
        }

        It 'rejects dot-dot path traversal outside the approved root' {
            $traversal = Join-Path -Path $script:approvedRoot -ChildPath '..\PersonalDocs\resume.docx'
            Test-CoreClearSafePath -Path $traversal -ApprovedRoots @($script:approvedRoot) | Should -BeFalse
        }

        It 'rejects personal folders outside approved roots' {
            Test-CoreClearSafePath -Path $script:personalFile -ApprovedRoots @($script:approvedRoot) | Should -BeFalse
        }

        It 'rejects NTFS junctions (reparse points) inside approved roots' {
            Test-CoreClearSafePath -Path $script:junctionPath -ApprovedRoots @($script:approvedRoot) | Should -BeFalse
        }

        It 'rejects files reached through an NTFS junction' {
            $throughJunction = Join-Path -Path $script:junctionPath -ChildPath 'resume.docx'
            Test-CoreClearSafePath -Path $throughJunction -ApprovedRoots @($script:approvedRoot) | Should -BeFalse
        }
    }

    Context 'Snapshots (Write-Once & Validation)' {
        It 'writes nothing when -Preview is set' {
            $base = Join-Path -Path $TestDrive -ChildPath 'cc-snap-preview'
            $res = Save-CoreClearOriginalSnapshot -Settings @{ VisualEffects = 'Default' } -BaseDir $base -Preview

            $res.Preview | Should -BeTrue
            $res.Saved | Should -BeFalse
            Test-Path -LiteralPath $base | Should -BeFalse
        }

        It 'saves original snapshot and refuses to overwrite it on later runs' {
            $base = Join-Path -Path $TestDrive -ChildPath 'cc-snap-once'
            $first = Save-CoreClearOriginalSnapshot -Settings @{ PowerPlan = 'Balanced'; VisualFX = 1 } -BaseDir $base
            $first.Saved | Should -BeTrue
            $first.AlreadyExists | Should -BeFalse

            $second = Save-CoreClearOriginalSnapshot -Settings @{ PowerPlan = 'HighPerformance'; VisualFX = 2 } -BaseDir $base
            $second.Saved | Should -BeFalse
            $second.AlreadyExists | Should -BeTrue

            $loaded = Get-CoreClearOriginalSnapshot -BaseDir $base
            $loaded.Tool | Should -Be 'CoreClear'
            $loaded.SchemaVersion | Should -Be 1
            $loaded.Settings.PowerPlan | Should -Be 'Balanced'
            $loaded.Settings.VisualFX | Should -Be 1
        }

        It 'fails validation on malformed or incomplete snapshot files' {
            $badJson = Join-Path -Path $TestDrive -ChildPath 'bad.json'
            Set-Content -LiteralPath $badJson -Value '{ not valid json' -Encoding UTF8
            Test-CoreClearSnapshot -SnapshotPath $badJson | Should -BeFalse

            $wrongTool = Join-Path -Path $TestDrive -ChildPath 'wrong-tool.json'
            '{"SchemaVersion":1,"Tool":"Other","CreatedUtc":"2026-01-01T00:00:00Z","Settings":{}}' | Set-Content -LiteralPath $wrongTool -Encoding UTF8
            Test-CoreClearSnapshot -SnapshotPath $wrongTool | Should -BeFalse
        }

        It 'aborts instead of overwriting a corrupted original snapshot' {
            $base = Join-Path -Path $TestDrive -ChildPath 'cc-snap-corrupt'
            $paths = Get-CoreClearPaths -BaseDir $base
            New-Item -ItemType Directory -Path $paths.SnapshotsDir -Force | Out-Null
            Set-Content -LiteralPath $paths.OriginalSnapshotPath -Value '{corrupt' -Encoding UTF8

            { Save-CoreClearOriginalSnapshot -Settings @{ PowerPlan = 'Balanced' } -BaseDir $base } | Should -Throw '*invalid or corrupted*'
            { Get-CoreClearOriginalSnapshot -BaseDir $base } | Should -Throw '*missing or invalid*'
        }
    }
}
