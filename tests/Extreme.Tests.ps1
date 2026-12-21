BeforeAll {
    $repoRoot = Split-Path -Path $PSScriptRoot -Parent
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Safety.ps1')
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Scanner.ps1')
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Cleanup.ps1')
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Performance.ps1')
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Extreme.ps1')
}

Describe 'CoreClear.Extreme' {
    BeforeAll {
        $script:sandboxRegPath = "HKCU:\Software\CoreClearExtremeTest_" + [Guid]::NewGuid().ToString('N')
        New-Item -Path $script:sandboxRegPath -Force | Out-Null
    }

    AfterAll {
        if ($script:sandboxRegPath -and (Test-Path -LiteralPath $script:sandboxRegPath)) {
            Remove-Item -LiteralPath $script:sandboxRegPath -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    Context 'Strict Allowlist & Keep List Guards' {
        It 'does not contain protected or Store-risky packages in the allowlist' {
            $allow = @(Get-CoreClearExtremeAppAllowlist | ForEach-Object { $_.PackageName })
            $allow | Should -Not -Contain 'Microsoft.GamingApp'
            $allow | Should -Not -Contain 'Microsoft.GamingServices'
            $allow | Should -Not -Contain 'Microsoft.WindowsStore'
            $allow | Should -Not -Contain 'Microsoft.MicrosoftEdge'
            $allow | Should -Not -Contain 'Microsoft.Win32WebViewHost'
        }

        It 'scans only allowlisted installed apps and marks Keep list items as non-selectable' {
            $base = Join-Path -Path $TestDrive -ChildPath 'ext-scan'
            Add-CoreClearKeepApp -AppName 'Microsoft Clipchamp' -BaseDir $base | Out-Null

            $mockInstalled = @(
                'Clipchamp.Clipchamp',
                'Microsoft.BingNews',
                'Microsoft.WindowsStore',
                'Microsoft.GamingApp'
            )

            $scan = Invoke-CoreClearExtremeScan -BaseDir $base -InstalledPackages $mockInstalled
            $scan.InstalledApps.Count | Should -Be 2

            $clip = $scan.InstalledApps | Where-Object { $_.PackageName -eq 'Clipchamp.Clipchamp' }
            $clip.IsKept | Should -BeTrue
            $clip.CanSelect | Should -BeFalse

            $news = $scan.InstalledApps | Where-Object { $_.PackageName -eq 'Microsoft.BingNews' }
            $news.IsKept | Should -BeFalse
            $news.CanSelect | Should -BeTrue
        }

        It 'blocks non-allowlisted features/apps and skips Keep list apps during Apply' {
            $base = Join-Path -Path $TestDrive -ChildPath 'ext-guard'
            $regRoot = Join-Path -Path $script:sandboxRegPath -ChildPath 'GuardCase'
            Add-CoreClearKeepApp -AppName 'Clipchamp.Clipchamp' -BaseDir $base | Out-Null

            $script:removedLog = @()
            $mockRemover = { param($pkg) $script:removedLog += $pkg }

            $res = Invoke-CoreClearExtremeApply `
                -SelectedFeatureIds @('FakeDangerousFeature', 'TaskbarWidgetsButton') `
                -SelectedAppPackages @('Microsoft.WindowsStore', 'Microsoft.GamingApp', 'Clipchamp.Clipchamp', 'Microsoft.BingNews') `
                -IncludePerformance $false `
                -BaseDir $base `
                -RegistryRoot $regRoot `
                -PackageRemover $mockRemover

            $res.Applied | Should -BeTrue
            $script:removedLog.Count | Should -Be 1
            $script:removedLog[0] | Should -Be 'Microsoft.BingNews'
            ($res.SkippedItems -join ' ') | Should -Match 'Blocked non-allowlisted feature: FakeDangerousFeature'
            ($res.SkippedItems -join ' ') | Should -Match 'Blocked non-allowlisted app: Microsoft.WindowsStore'
            ($res.SkippedItems -join ' ') | Should -Match 'Blocked non-allowlisted app: Microsoft.GamingApp'
            ($res.SkippedItems -join ' ') | Should -Match 'on Keep list'
        }
    }

    Context 'Preview, Write-Once Snapshot & Restore' {
        It 'makes zero changes when -Preview is set' {
            $base = Join-Path -Path $TestDrive -ChildPath 'ext-preview'
            $regRoot = Join-Path -Path $script:sandboxRegPath -ChildPath 'PreviewCase'
            $script:previewRemoved = @()
            $mockRemover = { param($pkg) $script:previewRemoved += $pkg }

            $res = Invoke-CoreClearExtremeApply `
                -SelectedFeatureIds @('TaskbarWidgetsButton') `
                -SelectedAppPackages @('Microsoft.BingNews') `
                -BaseDir $base `
                -RegistryRoot $regRoot `
                -PackageRemover $mockRemover `
                -Preview

            $res.Preview | Should -BeTrue
            $res.Applied | Should -BeFalse
            $script:previewRemoved.Count | Should -Be 0
            Test-Path -LiteralPath $base | Should -BeFalse
            Test-Path -LiteralPath $regRoot | Should -BeFalse
        }

        It 'preserves original Extreme snapshot across runs and restores HKCU background settings' {
            $base = Join-Path -Path $TestDrive -ChildPath 'ext-restore'
            $regRoot = Join-Path -Path $script:sandboxRegPath -ChildPath 'RestoreCase'

            # Original state: TaskbarDa = 1, GlobalUserDisabled does not exist
            $advKey = "$regRoot\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
            $bgKey = "$regRoot\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications"
            Set-CoreClearRegValue -Path $advKey -Name 'TaskbarDa' -Value 1 -PropertyType ([Microsoft.Win32.RegistryValueKind]::DWord)

            # Run 1
            $r1 = Invoke-CoreClearExtremeApply `
                -SelectedFeatureIds @('TaskbarWidgetsButton', 'StoreBackgroundAccess') `
                -IncludePerformance $false `
                -BaseDir $base `
                -RegistryRoot $regRoot
            $r1.Applied | Should -BeTrue

            (Get-CoreClearRegValueInfo -Path $advKey -Name 'TaskbarDa').Value | Should -Be 0
            (Get-CoreClearRegValueInfo -Path $bgKey -Name 'GlobalUserDisabled').Value | Should -Be 1

            # Run 2 after changes already applied (snapshot must NOT be overwritten)
            $r2 = Invoke-CoreClearExtremeApply `
                -SelectedFeatureIds @('TaskbarWidgetsButton') `
                -IncludePerformance $false `
                -BaseDir $base `
                -RegistryRoot $regRoot
            $r2.Applied | Should -BeTrue

            # Restore
            $restore = Invoke-CoreClearExtremeRestore -BaseDir $base -RegistryRoot $regRoot
            $restore.Restored | Should -BeTrue
            (Get-CoreClearRegValueInfo -Path $advKey -Name 'TaskbarDa').Value | Should -Be 1
            (Get-CoreClearRegValueInfo -Path $bgKey -Name 'GlobalUserDisabled').Exists | Should -BeFalse
        }

        It 'aborts if existing Extreme snapshot is corrupted' {
            $base = Join-Path -Path $TestDrive -ChildPath 'ext-corrupt'
            $regRoot = Join-Path -Path $script:sandboxRegPath -ChildPath 'CorruptCase'
            $snapPath = Get-CoreClearExtremeSnapshotPath -BaseDir $base
            $snapDir = Split-Path -Path $snapPath -Parent
            New-Item -ItemType Directory -Path $snapDir -Force | Out-Null
            Set-Content -LiteralPath $snapPath -Value '{broken' -Encoding UTF8

            { Invoke-CoreClearExtremeApply -SelectedFeatureIds @('TaskbarWidgetsButton') -IncludePerformance $false -BaseDir $base -RegistryRoot $regRoot } | Should -Throw '*invalid or corrupted*'
            Test-Path -LiteralPath $regRoot | Should -BeFalse
        }
    }
}
