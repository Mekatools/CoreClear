BeforeAll {
    $repoRoot = Split-Path -Path $PSScriptRoot -Parent
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Safety.ps1')
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Scanner.ps1')
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Cleanup.ps1')
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Performance.ps1')
}

Describe 'CoreClear.Performance & Normal Restore' {
    BeforeAll {
        $script:sandboxRegPath = "HKCU:\Software\CoreClearTestSandbox_" + [Guid]::NewGuid().ToString('N')
        New-Item -Path $script:sandboxRegPath -Force | Out-Null
    }

    AfterAll {
        if ($script:sandboxRegPath -and (Test-Path -LiteralPath $script:sandboxRegPath)) {
            Remove-Item -LiteralPath $script:sandboxRegPath -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    Context 'Preview and Abort Safety' {
        It 'writes nothing and changes no registry keys when -Preview is set' {
            $base = Join-Path -Path $TestDrive -ChildPath 'perf-preview'
            $regRoot = Join-Path -Path $script:sandboxRegPath -ChildPath 'PreviewCase'

            $res = Invoke-CoreClearPerformanceApply -BaseDir $base -RegistryRoot $regRoot -StartupAppsToDisable @('Discord') -SkipPowerPlanChanges -Preview

            $res.Preview | Should -BeTrue
            $res.Applied | Should -BeFalse
            Test-Path -LiteralPath $base | Should -BeFalse
            Test-Path -LiteralPath $regRoot | Should -BeFalse
        }

        It 'aborts without changing settings if existing original snapshot is corrupted' {
            $base = Join-Path -Path $TestDrive -ChildPath 'perf-abort'
            $regRoot = Join-Path -Path $script:sandboxRegPath -ChildPath 'AbortCase'
            $paths = Get-CoreClearPaths -BaseDir $base
            New-Item -ItemType Directory -Path $paths.SnapshotsDir -Force | Out-Null
            Set-Content -LiteralPath $paths.OriginalSnapshotPath -Value '{corrupt' -Encoding UTF8

            { Invoke-CoreClearPerformanceApply -BaseDir $base -RegistryRoot $regRoot -SkipPowerPlanChanges } | Should -Throw '*invalid or corrupted*'
            Test-Path -LiteralPath $regRoot | Should -BeFalse
        }
    }

    Context 'Keep List, Never-Touch, Multi-Run Snapshot & Normal Restore' {
        It 'protects Keep list & Never-Touch items, preserves first snapshot across runs, and restores original values in Normal mode' {
            $base = Join-Path -Path $TestDrive -ChildPath 'perf-restore'
            $regRoot = Join-Path -Path $script:sandboxRegPath -ChildPath 'RestoreCase'
            $regPaths = Get-CoreClearVisualEffectPaths -RegistryRoot $regRoot

            # Set up original user state: VisualFX=0, EnableTransparency=1, MinAnimate absent, Discord enabled
            Set-CoreClearRegValue -Path $regPaths.VisualEffectsKey -Name 'VisualFXSetting' -Value 0 -PropertyType ([Microsoft.Win32.RegistryValueKind]::DWord)
            Set-CoreClearRegValue -Path $regPaths.PersonalizeKey -Name 'EnableTransparency' -Value 1 -PropertyType ([Microsoft.Win32.RegistryValueKind]::DWord)

            $enabledBytes = [byte[]](0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00)
            Set-CoreClearRegValue -Path $regPaths.StartupApproved -Name 'Discord' -Value $enabledBytes -PropertyType ([Microsoft.Win32.RegistryValueKind]::Binary)

            # Put Spotify on Keep list
            Add-CoreClearKeepApp -AppName 'Spotify' -BaseDir $base | Out-Null

            # Run 1: Performance Mode tries to disable Discord (allowed), Spotify (kept), and SecurityHealth (NeverTouch)
            $run1 = Invoke-CoreClearPerformanceApply `
                -BaseDir $base `
                -RegistryRoot $regRoot `
                -StartupAppsToDisable @('Discord', 'Spotify', 'SecurityHealth') `
                -SkipPowerPlanChanges

            $run1.Applied | Should -BeTrue
            ($run1.SkippedItems -join ' ') | Should -Match 'Keep list'
            ($run1.SkippedItems -join ' ') | Should -Match 'Never-Touch'

            # Verify Performance settings were applied
            (Get-CoreClearRegValueInfo -Path $regPaths.VisualEffectsKey -Name 'VisualFXSetting').Value | Should -Be 2
            (Get-CoreClearRegValueInfo -Path $regPaths.PersonalizeKey -Name 'EnableTransparency').Value | Should -Be 0
            (Get-CoreClearRegValueInfo -Path $regPaths.WindowMetricsKey -Name 'MinAnimate').Value | Should -Be '0'
            (Get-CoreClearRegValueInfo -Path $regPaths.StartupApproved -Name 'Discord').Value[0] | Should -Be 3
            (Get-CoreClearRegValueInfo -Path $regPaths.StartupApproved -Name 'Spotify').Exists | Should -BeFalse
            (Get-CoreClearRegValueInfo -Path $regPaths.StartupApproved -Name 'SecurityHealth').Exists | Should -BeFalse

            # Run 2: Run Performance Mode again AFTER settings were already modified
            $run2 = Invoke-CoreClearPerformanceApply -BaseDir $base -RegistryRoot $regRoot -SkipPowerPlanChanges
            $run2.Applied | Should -BeTrue

            # Original snapshot must still hold VisualFXSetting = 0 (never overwritten!)
            $origSnap = Get-CoreClearOriginalSnapshot -BaseDir $base
            $origSnap.Settings.VisualEffects.VisualFXSetting.Value | Should -Be 0
            $origSnap.Settings.VisualEffects.MinAnimate.Exists | Should -BeFalse

            # Normal Mode: Restore everything back to pre-CoreClear original state
            $restore = Invoke-CoreClearNormalRestore -BaseDir $base -RegistryRoot $regRoot -SkipPowerPlanRestore
            $restore.Restored | Should -BeTrue

            (Get-CoreClearRegValueInfo -Path $regPaths.VisualEffectsKey -Name 'VisualFXSetting').Value | Should -Be 0
            (Get-CoreClearRegValueInfo -Path $regPaths.PersonalizeKey -Name 'EnableTransparency').Value | Should -Be 1
            (Get-CoreClearRegValueInfo -Path $regPaths.WindowMetricsKey -Name 'MinAnimate').Exists | Should -BeFalse
            (Get-CoreClearRegValueInfo -Path $regPaths.StartupApproved -Name 'Discord').Value[0] | Should -Be 2
        }
    }

    Context 'Power Plan Availability Parsing' {
        It 'detects active GUID and High performance availability accurately' {
            $activeOut = 'Power Scheme GUID: 381b4222-f694-41f0-9685-ff5bb260df2e  (Balanced)'
            $listWithHigh = @"
Existing Power Schemes (* Active)
-----------------------------------
Power Scheme GUID: 381b4222-f694-41f0-9685-ff5bb260df2e  (Balanced) *
Power Scheme GUID: 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c  (High performance)
"@
            $listWithoutHigh = @"
Existing Power Schemes (* Active)
-----------------------------------
Power Scheme GUID: 381b4222-f694-41f0-9685-ff5bb260df2e  (Balanced) *
"@

            $info1 = Get-CoreClearPowerPlanInfo -PowerCfgOutputActive $activeOut -PowerCfgOutputList $listWithHigh
            $info1.ActiveGuid | Should -Be '381b4222-f694-41f0-9685-ff5bb260df2e'
            $info1.HighPerfAvailable | Should -BeTrue

            $info2 = Get-CoreClearPowerPlanInfo -PowerCfgOutputActive $activeOut -PowerCfgOutputList $listWithoutHigh
            $info2.HighPerfAvailable | Should -BeFalse
        }
    }
}
