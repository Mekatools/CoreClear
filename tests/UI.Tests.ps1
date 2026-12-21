BeforeAll {
    $repoRoot = Split-Path -Path $PSScriptRoot -Parent
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Safety.ps1')
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Scanner.ps1')
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Cleanup.ps1')
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Performance.ps1')
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.Extreme.ps1')
    . (Join-Path -Path $repoRoot -ChildPath 'src\CoreClear.UI.ps1')
}

Describe 'CoreClear.UI' {
    Context 'XAML Structure & WPF Parse' {
        It 'produces valid XAML containing all required screens and controls' {
            $xaml = Get-CoreClearUiXaml
            [xml]$xmlDoc = $xaml
            $xmlDoc.Window | Should -Not -BeNullOrEmpty

            $requiredNames = @(
                'PanelTerms', 'BtnTermsAgree', 'BtnTermsExit', 'BtnToggleFullTerms',
                'PanelHome', 'BtnTryDemo', 'BtnKeepList',
                'BtnSelectNormal', 'BtnSelectPerformance', 'BtnSelectExtreme',
                'PanelCustomize', 'BtnGoSummary',
                'PanelSummary', 'BtnSummaryCancel', 'BtnSummaryApply',
                'PanelProgress', 'PbApply',
                'PanelResults', 'BtnOfferRestore',
                'PanelKeepList'
            )

            foreach ($name in $requiredNames) {
                $xaml | Should -Match ("x:Name=`"{0}`"" -f [regex]::Escape($name))
            }
        }

        It 'parses cleanly in WPF XamlReader and sets Cancel as default on Summary' {
            if ($PSVersionTable.PSEdition -ne 'Desktop' -or
                [System.Threading.Thread]::CurrentThread.ApartmentState -ne [System.Threading.ApartmentState]::STA) {
                Set-ItResult -Skipped -Because 'WPF XamlReader test requires Windows PowerShell 5.1 STA host'
                return
            }

            Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
            $xaml = Get-CoreClearUiXaml
            $win = [System.Windows.Markup.XamlReader]::Parse($xaml)
            try {
                $win | Should -Not -BeNullOrEmpty
                $cancelBtn = $win.FindName('BtnSummaryCancel')
                $cancelBtn | Should -Not -BeNullOrEmpty
                $cancelBtn.IsDefault | Should -BeTrue
                $cancelBtn.IsCancel | Should -BeTrue
            }
            finally {
                if ($null -ne $win) {
                    $win.Close()
                }
            }
        }
    }

    Context 'Terms Acceptance & Preview Mode' {
        It 'does not write terms-accepted.json when -Preview is set' {
            $base = Join-Path -Path $TestDrive -ChildPath 'ui-terms-preview'
            $res = Save-CoreClearTermsAccepted -BaseDir $base -Preview

            $res.Preview | Should -BeTrue
            $res.Saved | Should -BeFalse
            Test-CoreClearTermsAccepted -BaseDir $base | Should -BeFalse
            Test-Path -LiteralPath $base | Should -BeFalse
        }

        It 'saves and verifies first-run terms acceptance when accepted normally' {
            $base = Join-Path -Path $TestDrive -ChildPath 'ui-terms-save'
            Test-CoreClearTermsAccepted -BaseDir $base | Should -BeFalse

            $res = Save-CoreClearTermsAccepted -BaseDir $base
            $res.Saved | Should -BeTrue
            Test-CoreClearTermsAccepted -BaseDir $base | Should -BeTrue
        }
    }

    Context 'Summary Model Builder' {
        It 'separates reversible changes, irreversible removals, and kept items' {
            $sum = Build-CoreClearSummaryModel `
                -Mode 'Extreme' `
                -ChangeItems @('Reduce visual effects') `
                -IrreversibleItems @('User Temporary Files (cannot be recovered)') `
                -KeptItems @('Spotify (On your Keep list)')

            $sum.Mode | Should -Be 'Extreme'
            $sum.HasIrreversible | Should -BeTrue
            $sum.TurnOffText | Should -Match 'Reduce visual effects'
            $sum.IrreversibleText | Should -Match 'cannot be recovered'
            $sum.KeptText | Should -Match 'Spotify'
        }
    }
}
