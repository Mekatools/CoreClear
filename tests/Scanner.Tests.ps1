BeforeAll {
    $repoRoot = Split-Path -Path $PSScriptRoot -Parent
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Safety.ps1')
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Scanner.ps1')
}

Describe 'CoreClear.Scanner' {
    Context 'Test-CoreClearNeverTouch' {
        It 'protects critical Windows and laptop vendor items' {
            $protected = @(
                @{ Name = 'SecurityHealth'; Cmd = 'C:\Windows\System32\SecurityHealthSystray.exe' },
                @{ Name = 'Windows Defender'; Cmd = '' },
                @{ Name = 'Windows Firewall'; Cmd = 'mpssvc' },
                @{ Name = 'Windows Update'; Cmd = 'UsoClient.exe' },
                @{ Name = 'Realtek HD Audio'; Cmd = 'RtkAudUService64.exe' },
                @{ Name = 'Synaptics Touchpad'; Cmd = 'SynTPEnh.exe' },
                @{ Name = 'Microsoft Edge'; Cmd = 'msedge.exe' },
                @{ Name = 'Microsoft Edge WebView2'; Cmd = 'msedgewebview2.exe' },
                @{ Name = 'Microsoft Store'; Cmd = 'WinStore.App.exe' },
                @{ Name = 'Narrator'; Cmd = 'Narrator.exe' }
            )

            foreach ($item in $protected) {
                Test-CoreClearNeverTouch -Name $item.Name -Command $item.Cmd | Should -BeTrue
            }
        }

        It 'allows normal third-party user apps to be evaluated' {
            Test-CoreClearNeverTouch -Name 'Spotify' -Command 'C:\Users\Demo\Spotify.exe' | Should -BeFalse
            Test-CoreClearNeverTouch -Name 'Discord' -Command 'C:\Users\Demo\Update.exe' | Should -BeFalse
            Test-CoreClearNeverTouch -Name 'Steam' -Command 'C:\Program Files\Steam\steam.exe' | Should -BeFalse
        }
    }

    Context 'Keep List Management' {
        It 'returns empty array when keep-list.json does not exist' {
            $base = Join-Path -Path $TestDrive -ChildPath 'keep-empty'
            $list = @(Get-CoreClearKeepList -BaseDir $base)
            $list.Count | Should -Be 0
        }

        It 'writes nothing when -Preview is passed' {
            $base = Join-Path -Path $TestDrive -ChildPath 'keep-preview'
            $res = Add-CoreClearKeepApp -AppName 'Spotify' -BaseDir $base -Preview

            $res.Preview | Should -BeTrue
            $res.Saved | Should -BeFalse
            Test-Path -LiteralPath $base | Should -BeFalse
        }

        It 'adds, deduplicates case-insensitively, matches, and removes kept apps' {
            $base = Join-Path -Path $TestDrive -ChildPath 'keep-crud'

            Add-CoreClearKeepApp -AppName '  Spotify  ' -BaseDir $base | Out-Null
            Add-CoreClearKeepApp -AppName 'spotify' -BaseDir $base | Out-Null
            Add-CoreClearKeepApp -AppName 'ShareX' -BaseDir $base | Out-Null

            $list = @(Get-CoreClearKeepList -BaseDir $base)
            $list.Count | Should -Be 2
            Test-CoreClearIsKept -AppName 'SPOTIFY' -KeepList $list | Should -BeTrue
            Test-CoreClearIsKept -AppName 'ShareX' -KeepList $list | Should -BeTrue
            Test-CoreClearIsKept -AppName 'Steam' -KeepList $list | Should -BeFalse

            Remove-CoreClearKeepApp -AppName 'spotify' -BaseDir $base | Out-Null
            $afterRemove = @(Get-CoreClearKeepList -BaseDir $base)
            $afterRemove.Count | Should -Be 1
            $afterRemove[0] | Should -Be 'ShareX'
        }
    }

    Context 'Demo Sample Data & Health Summary' {
        It 'returns clearly labeled sample data for Demo / Preview' {
            $demo = Get-CoreClearDemoScanResult
            $demo.IsSampleData | Should -BeTrue
            $demo.Label | Should -Match 'Sample data'
            $demo.DiskTotalGB | Should -BeGreaterThan 0
            $demo.RamTotalGB | Should -BeGreaterThan 0
            $demo.StartupApps.Count | Should -BeGreaterThan 0

            $keptSample = @($demo.StartupApps | Where-Object { $_.IsKept })
            $keptSample.Count | Should -BeGreaterThan 0
            $keptSample[0].CanSelect | Should -BeFalse

            $neverTouchSample = @($demo.StartupApps | Where-Object { $_.NeverTouch })
            $neverTouchSample.Count | Should -BeGreaterThan 0
            $neverTouchSample[0].CanSelect | Should -BeFalse
        }

        It 'reads real health summary cleanly with KeepList applied' {
            $base = Join-Path -Path $TestDrive -ChildPath 'health-real'
            Add-CoreClearKeepApp -AppName 'MyFavoriteApp' -BaseDir $base | Out-Null

            $health = Get-CoreClearHealthSummary -BaseDir $base
            $health.IsSampleData | Should -BeFalse
            $health.DiskTotalGB | Should -BeGreaterThan 0
            $health.RamTotalGB | Should -BeGreaterThan 0
            $health.KeepList | Should -Contain 'MyFavoriteApp'
        }
    }
}
