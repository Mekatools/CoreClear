[CmdletBinding()]
param(
    [Parameter()]
    [switch]$Preview,

    [Parameter()]
    [string]$BaseDir
)

Set-StrictMode -Version Latest

function Import-CoreClearModules {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$SourceDir = $PSScriptRoot
    )

    $modules = @(
        'CoreClear.Safety.ps1',
        'CoreClear.Scanner.ps1',
        'CoreClear.Cleanup.ps1',
        'CoreClear.Performance.ps1',
        'CoreClear.Extreme.ps1'
    )

    foreach ($mod in $modules) {
        $modPath = Join-Path -Path $SourceDir -ChildPath $mod
        if ([System.IO.File]::Exists($modPath)) {
            . $modPath
        }
    }
}

function Test-CoreClearTermsAccepted {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$BaseDir
    )

    $paths = Get-CoreClearPaths -BaseDir $BaseDir
    if (-not [System.IO.File]::Exists($paths.TermsAcceptedPath)) {
        return $false
    }

    try {
        $raw = [System.IO.File]::ReadAllText($paths.TermsAcceptedPath, [System.Text.Encoding]::UTF8)
        $parsed = $raw | ConvertFrom-Json -ErrorAction Stop
        return ($null -ne $parsed -and $parsed.Tool -eq 'CoreClear' -and $parsed.Accepted -eq $true)
    }
    catch {
        return $false
    }
}

function Save-CoreClearTermsAccepted {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$BaseDir,

        [Parameter()]
        [switch]$Preview
    )

    if ($Preview) {
        return [PSCustomObject]@{ Saved = $false; Preview = $true; Path = $null }
    }

    $paths = Get-CoreClearPaths -BaseDir $BaseDir
    if (-not [System.IO.Directory]::Exists($paths.BaseDir)) {
        New-Item -ItemType Directory -Path $paths.BaseDir -Force | Out-Null
    }

    $payload = [ordered]@{
        SchemaVersion = 1
        Tool          = 'CoreClear'
        Accepted      = $true
        AcceptedUtc   = (Get-Date).ToUniversalTime().ToString('o')
    }

    $json = $payload | ConvertTo-Json -Depth 4
    [System.IO.File]::WriteAllText($paths.TermsAcceptedPath, $json, (New-Object System.Text.UTF8Encoding $false))
    return [PSCustomObject]@{ Saved = $true; Preview = $false; Path = $paths.TermsAcceptedPath }
}

function Build-CoreClearSummaryModel {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Normal', 'Performance', 'Extreme')]
        [string]$Mode,

        [Parameter()]
        [AllowEmptyCollection()]
        [string[]]$ChangeItems = @(),

        [Parameter()]
        [AllowEmptyCollection()]
        [string[]]$IrreversibleItems = @(),

        [Parameter()]
        [AllowEmptyCollection()]
        [string[]]$KeptItems = @()
    )

    $turnOffText = if (@($ChangeItems).Count -gt 0) {
        ($ChangeItems | ForEach-Object { "- $_" }) -join "`n"
    }
    else {
        '- No reversible settings selected.'
    }

    $removeText = if (@($IrreversibleItems).Count -gt 0) {
        ($IrreversibleItems | ForEach-Object { "- $_" }) -join "`n"
    }
    else {
        '- Nothing permanent selected.'
    }

    $keptText = if (@($KeptItems).Count -gt 0) {
        ($KeptItems | ForEach-Object { "- $_" }) -join "`n"
    }
    else {
        '- No kept or protected items affected.'
    }

    return [PSCustomObject]@{
        Mode             = $Mode
        TurnOffText      = $turnOffText
        IrreversibleText = $removeText
        KeptText         = $keptText
        HasIrreversible  = (@($IrreversibleItems).Count -gt 0)
    }
}

function Get-CoreClearUiXaml {
    [CmdletBinding()]
    param()

    return @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="CoreClear — by Meka develops"
        Width="940" Height="650" MinWidth="780" MinHeight="560"
        WindowStartupLocation="CenterScreen"
        Background="#F6F6F7"
        FontFamily="Segoe UI">

    <Window.Resources>
        <Style x:Key="PrimaryBtn" TargetType="Button">
            <Setter Property="Background" Value="#111111"/>
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="18,10"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" CornerRadius="8" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#2D2D30"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Bd" Property="Background" Value="#D4D4D8"/>
                                <Setter Property="Foreground" Value="#71717A"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="SecondaryBtn" TargetType="Button">
            <Setter Property="Background" Value="#FFFFFF"/>
            <Setter Property="Foreground" Value="#111111"/>
            <Setter Property="BorderBrush" Value="#D4D4D8"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="16,9"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="8" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#F4F4F5"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="CardBorder" TargetType="Border">
            <Setter Property="Background" Value="#FFFFFF"/>
            <Setter Property="BorderBrush" Value="#E4E4E7"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="CornerRadius" Value="12"/>
            <Setter Property="Padding" Value="18"/>
        </Style>
    </Window.Resources>

    <Grid>
        <!-- 1. FIRST-RUN TERMS SCREEN -->
        <Grid x:Name="PanelTerms" Visibility="Collapsed" Margin="32">
            <Border Style="{StaticResource CardBorder}" MaxWidth="660" VerticalAlignment="Center" HorizontalAlignment="Center" Padding="28">
                <StackPanel>
                    <TextBlock Text="Welcome to CoreClear" FontSize="24" FontWeight="Bold" Foreground="#111111"/>
                    <TextBlock Text="by Meka develops — Free, Open-Source (MIT)" FontSize="13" Foreground="#52525B" Margin="0,4,0,16"/>

                    <TextBlock TextWrapping="Wrap" FontSize="13.5" Foreground="#27272A" LineHeight="20" Margin="0,0,0,12"
                               Text="CoreClear runs only when you open it. Before changing supported settings, it saves your original state so Normal mode can restore reversible items. Deleted temp files and removed apps may not come back. CoreClear never touches Defender, Windows Update, drivers, networking, Store, Edge, or laptop hardware utilities."/>

                    <Button x:Name="BtnToggleFullTerms" Content="Read full terms &amp; MIT license" Style="{StaticResource SecondaryBtn}" HorizontalAlignment="Left" Margin="0,4,0,12"/>

                    <Border x:Name="BoxFullTerms" Visibility="Collapsed" Background="#FAFAFA" BorderBrush="#E4E4E7" BorderThickness="1" CornerRadius="8" Padding="12" Margin="0,0,0,14" MaxHeight="150">
                        <ScrollViewer VerticalScrollBarVisibility="Auto">
                            <TextBlock TextWrapping="Wrap" FontSize="12" Foreground="#3F3F46"
                                       Text="MIT License — Copyright (c) 2026 Meka develops. Software is provided AS IS, without warranty of any kind. Always review the Summary screen before clicking Apply. CoreClear includes no telemetry, no background services, no scheduled tasks, and no auto-updates. Full license and source code are available in the CoreClear repository."/>
                        </ScrollViewer>
                    </Border>

                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,8,0,0">
                        <Button x:Name="BtnTermsExit" Content="Exit" Style="{StaticResource SecondaryBtn}" Margin="0,0,10,0"/>
                        <Button x:Name="BtnTermsAgree" Content="I Agree" Style="{StaticResource PrimaryBtn}"/>
                    </StackPanel>
                </StackPanel>
            </Border>
        </Grid>

        <!-- MAIN APP SHELL -->
        <Grid x:Name="PanelMainShell" Visibility="Visible" Margin="24">
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="*"/>
            </Grid.RowDefinitions>

            <!-- Top Bar -->
            <DockPanel Grid.Row="0" Margin="0,0,0,14">
                <StackPanel DockPanel.Dock="Left">
                    <TextBlock Text="CoreClear" FontSize="22" FontWeight="Bold" Foreground="#111111"/>
                    <TextBlock x:Name="TxtSubtitle" Text="Manual PC Optimizer — by Meka develops" FontSize="12" Foreground="#52525B"/>
                </StackPanel>
                <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="BtnKeepList" Content="Keep List" Style="{StaticResource SecondaryBtn}" Margin="0,0,10,0"/>
                    <Button x:Name="BtnTryDemo" Content="Try Demo" Style="{StaticResource SecondaryBtn}"/>
                </StackPanel>
            </DockPanel>

            <!-- Demo / Preview Banner -->
            <Border x:Name="BannerDemo" Grid.Row="1" Visibility="Collapsed" Background="#111111" CornerRadius="8" Padding="12,8" Margin="0,0,0,14">
                <TextBlock x:Name="TxtBannerDemo" Text="SAMPLE DATA (DEMO / PREVIEW) — Apply is disabled. Nothing on your PC will be saved or changed."
                           Foreground="#FFFFFF" FontSize="12.5" FontWeight="SemiBold" TextWrapping="Wrap"/>
            </Border>

            <!-- 2. HOME SCREEN -->
            <ScrollViewer x:Name="PanelHome" Grid.Row="2" VerticalScrollBarVisibility="Auto">
                <StackPanel>
                    <!-- PC Health Card -->
                    <Border Style="{StaticResource CardBorder}" Margin="0,0,0,16">
                        <StackPanel>
                            <DockPanel Margin="0,0,0,12">
                                <TextBlock Text="PC Health" FontSize="16" FontWeight="Bold" Foreground="#111111" DockPanel.Dock="Left"/>
                                <TextBlock x:Name="TxtHealthLabel" Text="Measured on this PC" FontSize="12" Foreground="#71717A" DockPanel.Dock="Right" VerticalAlignment="Center"/>
                            </DockPanel>
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <StackPanel Grid.Column="0" Margin="0,0,8,0">
                                    <TextBlock Text="DISK FREE" FontSize="11" FontWeight="SemiBold" Foreground="#71717A"/>
                                    <TextBlock x:Name="TxtHealthDisk" Text="— GB" FontSize="17" FontWeight="Bold" Foreground="#111111" Margin="0,4,0,0"/>
                                </StackPanel>
                                <StackPanel Grid.Column="1" Margin="0,0,8,0">
                                    <TextBlock Text="STORAGE TYPE" FontSize="11" FontWeight="SemiBold" Foreground="#71717A"/>
                                    <TextBlock x:Name="TxtHealthDriveType" Text="—" FontSize="17" FontWeight="Bold" Foreground="#111111" Margin="0,4,0,0"/>
                                </StackPanel>
                                <StackPanel Grid.Column="2" Margin="0,0,8,0">
                                    <TextBlock Text="RAM FREE" FontSize="11" FontWeight="SemiBold" Foreground="#71717A"/>
                                    <TextBlock x:Name="TxtHealthRam" Text="— GB" FontSize="17" FontWeight="Bold" Foreground="#111111" Margin="0,4,0,0"/>
                                </StackPanel>
                                <StackPanel Grid.Column="3">
                                    <TextBlock Text="STARTUP APPS" FontSize="11" FontWeight="SemiBold" Foreground="#71717A"/>
                                    <TextBlock x:Name="TxtHealthStartup" Text="0" FontSize="17" FontWeight="Bold" Foreground="#111111" Margin="0,4,0,0"/>
                                </StackPanel>
                            </Grid>
                        </StackPanel>
                    </Border>

                    <!-- Three Large Mode Cards -->
                    <TextBlock Text="Choose a Mode" FontSize="16" FontWeight="Bold" Foreground="#111111" Margin="0,0,0,10"/>
                    <Grid>
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="14"/>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="14"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>

                        <!-- Normal Card -->
                        <Border Grid.Column="0" Style="{StaticResource CardBorder}">
                            <DockPanel LastChildFill="True">
                                <Button x:Name="BtnSelectNormal" DockPanel.Dock="Bottom" Content="Review Normal" Style="{StaticResource SecondaryBtn}" Margin="0,16,0,0"/>
                                <StackPanel>
                                    <Border Background="#F4F4F5" CornerRadius="6" Padding="8,4" HorizontalAlignment="Left" Margin="0,0,0,10">
                                        <TextBlock Text="LOW RISK — RESTORE" FontSize="11" FontWeight="Bold" Foreground="#18181B"/>
                                    </Border>
                                    <TextBlock Text="Normal" FontSize="20" FontWeight="Bold" Foreground="#111111" Margin="0,0,0,6"/>
                                    <TextBlock TextWrapping="Wrap" FontSize="13" Foreground="#52525B" LineHeight="19"
                                               Text="Restores original settings saved before CoreClear made any changes."/>
                                </StackPanel>
                            </DockPanel>
                        </Border>

                        <!-- Performance Card -->
                        <Border Grid.Column="2" Style="{StaticResource CardBorder}">
                            <DockPanel LastChildFill="True">
                                <Button x:Name="BtnSelectPerformance" DockPanel.Dock="Bottom" Content="Scan Performance" Style="{StaticResource PrimaryBtn}" Margin="0,16,0,0"/>
                                <StackPanel>
                                    <Border Background="#FEF3C7" CornerRadius="6" Padding="8,4" HorizontalAlignment="Left" Margin="0,0,0,10">
                                        <TextBlock Text="MEDIUM RISK — TEMP &amp; SETTINGS" FontSize="11" FontWeight="Bold" Foreground="#92400E"/>
                                    </Border>
                                    <TextBlock Text="Performance" FontSize="20" FontWeight="Bold" Foreground="#111111" Margin="0,0,0,6"/>
                                    <TextBlock TextWrapping="Wrap" FontSize="13" Foreground="#52525B" LineHeight="19"
                                               Text="Cleans approved temp caches, lowers visual effects, uses High performance plan if available, disables selected startup apps."/>
                                </StackPanel>
                            </DockPanel>
                        </Border>

                        <!-- Extreme Card -->
                        <Border Grid.Column="4" Style="{StaticResource CardBorder}">
                            <DockPanel LastChildFill="True">
                                <Button x:Name="BtnSelectExtreme" DockPanel.Dock="Bottom" Content="Scan Extreme" Style="{StaticResource SecondaryBtn}" Margin="0,16,0,0"/>
                                <StackPanel>
                                    <Border Background="#FEE2E2" CornerRadius="6" Padding="8,4" HorizontalAlignment="Left" Margin="0,0,0,10">
                                        <TextBlock Text="HIGHER RISK — APP REMOVAL" FontSize="11" FontWeight="Bold" Foreground="#991B1B"/>
                                    </Border>
                                    <TextBlock Text="Extreme" FontSize="20" FontWeight="Bold" Foreground="#111111" Margin="0,0,0,6"/>
                                    <TextBlock TextWrapping="Wrap" FontSize="13" Foreground="#52525B" LineHeight="19"
                                               Text="Performance changes plus optional background features and allowlisted bloatware removal."/>
                                </StackPanel>
                            </DockPanel>
                        </Border>
                    </Grid>
                </StackPanel>
            </ScrollViewer>

            <!-- 3. CUSTOMIZE ITEMS SCREEN -->
            <Grid x:Name="PanelCustomize" Grid.Row="2" Visibility="Collapsed">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>

                <DockPanel Grid.Row="0" Margin="0,0,0,12">
                    <Button x:Name="BtnCustBack" Content="Back" Style="{StaticResource SecondaryBtn}" DockPanel.Dock="Left" Margin="0,0,12,0"/>
                    <StackPanel VerticalAlignment="Center">
                        <TextBlock x:Name="TxtCustTitle" Text="Customize" FontSize="18" FontWeight="Bold" Foreground="#111111"/>
                        <TextBlock x:Name="TxtCustSubtitle" Text="Tick or untick any item. Kept and protected items cannot be touched." FontSize="12" Foreground="#52525B"/>
                    </StackPanel>
                </DockPanel>

                <Border Grid.Row="1" Style="{StaticResource CardBorder}">
                    <ScrollViewer VerticalScrollBarVisibility="Auto">
                        <StackPanel x:Name="StackCustomizeItems"/>
                    </ScrollViewer>
                </Border>

                <DockPanel Grid.Row="2" Margin="0,12,0,0">
                    <CheckBox x:Name="ChkRestorePoint" Content="Create Windows Restore Point first (requires Admin)" VerticalAlignment="Center" FontSize="12.5" Foreground="#27272A" DockPanel.Dock="Left"/>
                    <Button x:Name="BtnGoSummary" Content="Review Summary" Style="{StaticResource PrimaryBtn}" DockPanel.Dock="Right"/>
                </DockPanel>
            </Grid>

            <!-- 4. SUMMARY SCREEN (CANCEL DEFAULT) -->
            <Grid x:Name="PanelSummary" Grid.Row="2" Visibility="Collapsed">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>

                <TextBlock Grid.Row="0" x:Name="TxtSummaryHeader" Text="Review Changes Before Applying" FontSize="18" FontWeight="Bold" Foreground="#111111" Margin="0,0,0,12"/>

                <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
                    <StackPanel>
                        <Border Style="{StaticResource CardBorder}" Margin="0,0,0,10">
                            <StackPanel>
                                <TextBlock Text="Will Turn Off / Change (Reversible in Normal Mode)" FontSize="13.5" FontWeight="Bold" Foreground="#111111" Margin="0,0,0,6"/>
                                <TextBlock x:Name="TxtSummaryTurnOff" TextWrapping="Wrap" FontSize="13" Foreground="#3F3F46"/>
                            </StackPanel>
                        </Border>

                        <Border Background="#FEF2F2" BorderBrush="#FECACA" BorderThickness="1" CornerRadius="12" Padding="18" Margin="0,0,0,10">
                            <StackPanel>
                                <TextBlock Text="Will Be Deleted / Removed (Cannot Be Undone by Normal Mode)" FontSize="13.5" FontWeight="Bold" Foreground="#991B1B" Margin="0,0,0,6"/>
                                <TextBlock x:Name="TxtSummaryRemove" TextWrapping="Wrap" FontSize="13" Foreground="#7F1D1D"/>
                            </StackPanel>
                        </Border>

                        <Border Style="{StaticResource CardBorder}">
                            <StackPanel>
                                <TextBlock Text="Kept &amp; Protected (Never Touched)" FontSize="13.5" FontWeight="Bold" Foreground="#111111" Margin="0,0,0,6"/>
                                <TextBlock x:Name="TxtSummaryKept" TextWrapping="Wrap" FontSize="13" Foreground="#3F3F46"/>
                            </StackPanel>
                        </Border>
                    </StackPanel>
                </ScrollViewer>

                <StackPanel Grid.Row="2" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,12,0,0">
                    <Button x:Name="BtnSummaryCancel" Content="Cancel" Style="{StaticResource SecondaryBtn}" IsDefault="True" IsCancel="True" Margin="0,0,10,0"/>
                    <Button x:Name="BtnSummaryApply" Content="Apply Changes" Style="{StaticResource PrimaryBtn}"/>
                </StackPanel>
            </Grid>

            <!-- 5. PROGRESS SCREEN -->
            <Grid x:Name="PanelProgress" Grid.Row="2" Visibility="Collapsed">
                <Border Style="{StaticResource CardBorder}" MaxWidth="540" VerticalAlignment="Center" HorizontalAlignment="Center" Padding="28">
                    <StackPanel>
                        <TextBlock Text="Working..." FontSize="19" FontWeight="Bold" Foreground="#111111" Margin="0,0,0,10"/>
                        <ProgressBar x:Name="PbApply" Height="12" Minimum="0" Maximum="100" Value="0" Foreground="#111111" Background="#E4E4E7" Margin="0,0,0,12"/>
                        <TextBlock x:Name="TxtProgressStatus" Text="Preparing..." FontSize="13" Foreground="#52525B" TextWrapping="Wrap"/>
                    </StackPanel>
                </Border>
            </Grid>

            <!-- 6. RESULTS SCREEN (MEASURED NUMBERS ONLY) -->
            <ScrollViewer x:Name="PanelResults" Grid.Row="2" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel>
                    <Border Style="{StaticResource CardBorder}" Margin="0,0,0,12">
                        <StackPanel>
                            <TextBlock x:Name="TxtResultsTitle" Text="Completed" FontSize="20" FontWeight="Bold" Foreground="#111111" Margin="0,0,0,6"/>
                            <TextBlock x:Name="TxtResultsSub" Text="Only real measured values are shown below." FontSize="12.5" Foreground="#52525B" Margin="0,0,0,12"/>

                            <Border x:Name="BoxErrorOfferRestore" Visibility="Collapsed" Background="#FEF2F2" BorderBrush="#FECACA" BorderThickness="1" CornerRadius="8" Padding="12" Margin="0,0,0,12">
                                <StackPanel>
                                    <TextBlock x:Name="TxtErrorDetails" TextWrapping="Wrap" FontSize="12.5" Foreground="#991B1B" Margin="0,0,0,8"/>
                                    <Button x:Name="BtnOfferRestore" Content="Restore Original Settings Now" Style="{StaticResource PrimaryBtn}" HorizontalAlignment="Left"/>
                                </StackPanel>
                            </Border>

                            <Grid Margin="0,4,0,8">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <Border Grid.Column="0" Background="#FAFAFA" BorderBrush="#E4E4E7" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,6,0">
                                    <StackPanel>
                                        <TextBlock Text="BEFORE (MEASURED)" FontSize="11" FontWeight="Bold" Foreground="#71717A" Margin="0,0,0,6"/>
                                        <TextBlock x:Name="TxtBeforeStats" FontSize="13" Foreground="#111111" TextWrapping="Wrap"/>
                                    </StackPanel>
                                </Border>
                                <Border Grid.Column="1" Background="#FAFAFA" BorderBrush="#E4E4E7" BorderThickness="1" CornerRadius="8" Padding="14" Margin="6,0,0,0">
                                    <StackPanel>
                                        <TextBlock Text="AFTER (MEASURED)" FontSize="11" FontWeight="Bold" Foreground="#71717A" Margin="0,0,0,6"/>
                                        <TextBlock x:Name="TxtAfterStats" FontSize="13" Foreground="#111111" TextWrapping="Wrap"/>
                                    </StackPanel>
                                </Border>
                            </Grid>

                            <TextBlock Text="Actions &amp; Notes" FontSize="13.5" FontWeight="Bold" Foreground="#111111" Margin="0,10,0,6"/>
                            <TextBlock x:Name="TxtResultsLog" TextWrapping="Wrap" FontSize="12.5" Foreground="#3F3F46"/>
                        </StackPanel>
                    </Border>
                    <Button x:Name="BtnResultsDone" Content="Done" Style="{StaticResource PrimaryBtn}" HorizontalAlignment="Right"/>
                </StackPanel>
            </ScrollViewer>

            <!-- 7. KEEP LIST MANAGER -->
            <Grid x:Name="PanelKeepList" Grid.Row="2" Visibility="Collapsed">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>

                <DockPanel Grid.Row="0" Margin="0,0,0,12">
                    <Button x:Name="BtnKeepBack" Content="Back" Style="{StaticResource SecondaryBtn}" DockPanel.Dock="Left" Margin="0,0,12,0"/>
                    <StackPanel VerticalAlignment="Center">
                        <TextBlock Text="Keep List" FontSize="18" FontWeight="Bold" Foreground="#111111"/>
                        <TextBlock Text="Apps on this list are never touched by CoreClear." FontSize="12" Foreground="#52525B"/>
                    </StackPanel>
                </DockPanel>

                <Border Grid.Row="1" Style="{StaticResource CardBorder}">
                    <ScrollViewer VerticalScrollBarVisibility="Auto">
                        <StackPanel x:Name="StackKeepListItems"/>
                    </ScrollViewer>
                </Border>

                <DockPanel Grid.Row="2" Margin="0,12,0,0">
                    <TextBox x:Name="TxtAddKeepApp" Width="280" Padding="8" FontSize="13" BorderBrush="#D4D4D8" BorderThickness="1" VerticalContentAlignment="Center" DockPanel.Dock="Left" Margin="0,0,10,0"/>
                    <Button x:Name="BtnAddKeepApp" Content="Add App to Keep List" Style="{StaticResource PrimaryBtn}" DockPanel.Dock="Left"/>
                </DockPanel>
            </Grid>
        </Grid>
    </Grid>
</Window>
'@
}

function Start-CoreClearApp {
    [CmdletBinding()]
    param(
        [Parameter()]
        [switch]$Preview,

        [Parameter()]
        [string]$BaseDir
    )

    if ([System.Threading.Thread]::CurrentThread.ApartmentState -ne [System.Threading.ApartmentState]::STA) {
        throw 'CoreClear UI requires STA mode. Launch using powershell.exe -STA.'
    }

    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    Import-CoreClearModules

    $xaml = Get-CoreClearUiXaml
    $window = [System.Windows.Markup.XamlReader]::Parse($xaml)

    $state = @{
        IsDemo          = [bool]$Preview
        BaseDir         = $BaseDir
        SelectedMode    = $null
        Health          = $null
        CleanupScan     = $null
        ExtremeScan     = $null
        Checkboxes      = @()
        PendingChanges  = @()
        PendingRemove   = @()
        PendingKept     = @()
        SelectedStartup = @()
        SelectedCleanup = @()
        SelectedExtFeat = @()
        SelectedExtApps = @()
        ApplyVisualFX   = $false
        ApplyPowerPlan  = $false
    }

    $panels = @(
        'PanelHome', 'PanelCustomize', 'PanelSummary',
        'PanelProgress', 'PanelResults', 'PanelKeepList'
    )

    $showScreen = {
        param([string]$TargetPanel)
        foreach ($p in $panels) {
            $ctrl = $window.FindName($p)
            $ctrl.Visibility = if ($p -eq $TargetPanel) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
        }
    }

    $refreshHome = {
        if ($state.IsDemo) {
            $demo = Get-CoreClearDemoScanResult
            $state.Health = $demo
            $window.FindName('BannerDemo').Visibility = [System.Windows.Visibility]::Visible
            $window.FindName('BtnTryDemo').Content = 'Exit Demo'
            $window.FindName('TxtHealthLabel').Text = 'Sample data (Demo)'
            $window.FindName('TxtHealthDisk').Text = ("{0} / {1} GB" -f $demo.DiskFreeGB, $demo.DiskTotalGB)
            $window.FindName('TxtHealthDriveType').Text = $demo.DiskMediaType
            $window.FindName('TxtHealthRam').Text = ("{0} / {1} GB" -f $demo.RamFreeGB, $demo.RamTotalGB)
            $window.FindName('TxtHealthStartup').Text = [string]$demo.StartupAppCount
        }
        else {
            $health = Get-CoreClearHealthSummary -BaseDir $state.BaseDir
            $state.Health = $health
            $window.FindName('BannerDemo').Visibility = [System.Windows.Visibility]::Collapsed
            $window.FindName('BtnTryDemo').Content = 'Try Demo'
            $window.FindName('TxtHealthLabel').Text = 'Measured on this PC'
            $window.FindName('TxtHealthDisk').Text = ("{0} / {1} GB" -f $health.DiskFreeGB, $health.DiskTotalGB)
            $window.FindName('TxtHealthDriveType').Text = $health.DiskMediaType
            $window.FindName('TxtHealthRam').Text = ("{0} / {1} GB" -f $health.RamFreeGB, $health.RamTotalGB)
            $window.FindName('TxtHealthStartup').Text = [string]$health.StartupAppCount
        }
    }

    $addCheckboxRow = {
        param([string]$Category, [string]$Id, [string]$Title, [string]$Note, [bool]$Checked, [bool]$Locked, [string]$KeepCandidateName)
        $stack = $window.FindName('StackCustomizeItems')
        $row = New-Object System.Windows.Controls.DockPanel
        $row.Margin = New-Object System.Windows.Thickness(0, 0, 0, 10)

        $cb = New-Object System.Windows.Controls.CheckBox
        $cb.Content = $Title
        $cb.IsChecked = if ($Locked) { $false } else { $Checked }
        $cb.IsEnabled = (-not $Locked)
        $cb.FontWeight = [System.Windows.FontWeights]::SemiBold
        $cb.FontSize = 13
        $cb.Tag = [PSCustomObject]@{ Category = $Category; Id = $Id; Title = $Title }

        if (-not [string]::IsNullOrWhiteSpace($KeepCandidateName) -and -not $Locked -and -not $state.IsDemo) {
            $keepBtn = New-Object System.Windows.Controls.Button
            $keepBtn.Content = 'Keep'
            $keepBtn.Padding = New-Object System.Windows.Thickness(10, 4, 10, 4)
            $keepBtn.Margin = New-Object System.Windows.Thickness(8, 0, 0, 0)
            $keepBtn.Tag = [PSCustomObject]@{ AppName = $KeepCandidateName; CheckBox = $cb }
            $keepBtn.Add_Click({
                param($sender, $e)
                $info = $sender.Tag
                Add-CoreClearKeepApp -AppName ([string]$info.AppName) -BaseDir $state.BaseDir | Out-Null
                $sender.IsEnabled = $false
                $sender.Content = 'Kept'
                $info.CheckBox.IsChecked = $false
                $info.CheckBox.IsEnabled = $false
            })
            [System.Windows.Controls.DockPanel]::SetDock($keepBtn, [System.Windows.Controls.Dock]::Right)
            $row.Children.Add($keepBtn) | Out-Null
        }

        $inner = New-Object System.Windows.Controls.StackPanel
        $inner.Children.Add($cb) | Out-Null
        if (-not [string]::IsNullOrWhiteSpace($Note)) {
            $nt = New-Object System.Windows.Controls.TextBlock
            $nt.Text = $Note
            $nt.FontSize = 11.5
            $nt.Foreground = [System.Windows.Media.Brushes]::DimGray
            $nt.Margin = New-Object System.Windows.Thickness(22, 2, 0, 0)
            $nt.TextWrapping = [System.Windows.TextWrapping]::Wrap
            $inner.Children.Add($nt) | Out-Null
        }
        $row.Children.Add($inner) | Out-Null
        $stack.Children.Add($row) | Out-Null
        $state.Checkboxes += $cb
    }

    $openCustomize = {
        param([string]$Mode)
        $state.SelectedMode = $Mode
        $state.Checkboxes = @()
        $window.FindName('StackCustomizeItems').Children.Clear()
        $window.FindName('TxtCustTitle').Text = "$Mode Mode — Select Items"

        $chkRp = $window.FindName('ChkRestorePoint')
        if ($Mode -eq 'Normal') {
            $chkRp.Visibility = [System.Windows.Visibility]::Collapsed
            $paths = Get-CoreClearPaths -BaseDir $state.BaseDir
            $hasSnap = $state.IsDemo -or (Test-CoreClearSnapshot -SnapshotPath $paths.OriginalSnapshotPath)
            $restoreNote = if ($hasSnap) {
                'Restores Visual Effects, Power Plan, Startup apps, and reversible Extreme background settings.'
            }
            else {
                'No saved snapshot found yet.'
            }
            & $addCheckboxRow 'Normal' 'RestoreAll' 'Restore original pre-CoreClear settings' $restoreNote $hasSnap (-not $hasSnap) ''
            & $showScreen 'PanelCustomize'
            return
        }

        $chkRp.Visibility = [System.Windows.Visibility]::Visible
        $chkRp.IsChecked = (Test-CoreClearIsAdmin) -and (-not $state.IsDemo)

        # Visual Effects & Power Plan
        & $addCheckboxRow 'Perf' 'VisualFX' 'Reduce visual effects (animations & transparency)' 'Reversible in Normal mode.' $true $false ''
        & $addCheckboxRow 'Perf' 'PowerPlan' 'Switch to High performance power plan (if available)' 'Skipped automatically if not supported on this PC. Reversible in Normal mode.' $true $false ''

        # Cleanup Targets
        if ($state.IsDemo) {
            & $addCheckboxRow 'Cleanup' 'UserTemp' 'User Temporary Files (~412.5 MB sample)' 'Deleted temp files cannot be recovered.' $true $false ''
        }
        else {
            $state.CleanupScan = Invoke-CoreClearCleanupScan
            foreach ($t in @($state.CleanupScan.Targets)) {
                & $addCheckboxRow 'Cleanup' $t.Id ("{0} ({1} MB, {2} files)" -f $t.Name, $t.SizeMB, $t.FileCount) $t.RiskNote $t.DefaultSelected $false ''
            }
        }

        # Startup Apps
        foreach ($app in @($state.Health.StartupApps)) {
            $locked = (-not $app.CanSelect)
            $note = if ($app.NeverTouch) { 'Protected (Never-Touch system/hardware item).' } elseif ($app.IsKept) { 'Protected (On your Keep list).' } else { 'Disable startup entry (reversible in Normal mode).' }
            & $addCheckboxRow 'Startup' $app.Name ("Startup: {0}" -f $app.Name) $note $false $locked $app.Name
        }

        # Extreme items
        if ($Mode -eq 'Extreme') {
            $extScan = if ($state.IsDemo) {
                Invoke-CoreClearExtremeScan -BaseDir $state.BaseDir -InstalledPackages @('Clipchamp.Clipchamp', 'Microsoft.BingNews', 'Microsoft.WindowsMaps')
            }
            else {
                Invoke-CoreClearExtremeScan -BaseDir $state.BaseDir
            }
            $state.ExtremeScan = $extScan

            foreach ($feat in @($extScan.Features)) {
                & $addCheckboxRow 'ExtFeature' $feat.Id $feat.Name $feat.RiskNote $feat.DefaultSelected $false ''
            }
            foreach ($pkg in @($extScan.InstalledApps)) {
                $locked = (-not $pkg.CanSelect)
                $note = if ($pkg.NeverTouch) { 'Protected (Never-Touch).' } elseif ($pkg.IsKept) { 'Protected (On your Keep list).' } else { $pkg.RiskNote }
                & $addCheckboxRow 'ExtApp' $pkg.PackageName ("Remove App: {0}" -f $pkg.DisplayName) $note $pkg.DefaultSelected $locked $pkg.DisplayName
            }
        }

        & $showScreen 'PanelCustomize'
    }

    # Wire Events
    $window.FindName('BtnToggleFullTerms').Add_Click({
        $box = $window.FindName('BoxFullTerms')
        $box.Visibility = if ($box.Visibility -eq [System.Windows.Visibility]::Visible) { [System.Windows.Visibility]::Collapsed } else { [System.Windows.Visibility]::Visible }
    })
    $window.FindName('BtnTermsExit').Add_Click({ $window.Close() })
    $window.FindName('BtnTermsAgree').Add_Click({
        Save-CoreClearTermsAccepted -BaseDir $state.BaseDir -Preview:$state.IsDemo | Out-Null
        $window.FindName('PanelTerms').Visibility = [System.Windows.Visibility]::Collapsed
        $window.FindName('PanelMainShell').Visibility = [System.Windows.Visibility]::Visible
        & $refreshHome
    })

    $window.FindName('BtnTryDemo').Add_Click({
        $state.IsDemo = (-not $state.IsDemo)
        & $refreshHome
        & $showScreen 'PanelHome'
    })

    $refreshKeepView = {
        $stack = $window.FindName('StackKeepListItems')
        $stack.Children.Clear()
        $list = if ($state.IsDemo) { @('ShareX', 'Spotify') } else { @(Get-CoreClearKeepList -BaseDir $state.BaseDir) }
        if ($list.Count -eq 0) {
            $empty = New-Object System.Windows.Controls.TextBlock
            $empty.Text = 'No apps on your Keep list yet.'
            $empty.Foreground = [System.Windows.Media.Brushes]::DimGray
            $stack.Children.Add($empty) | Out-Null
        }
        else {
            foreach ($appName in $list) {
                $dp = New-Object System.Windows.Controls.DockPanel
                $dp.Margin = New-Object System.Windows.Thickness(0, 0, 0, 8)
                $rm = New-Object System.Windows.Controls.Button
                $rm.Content = 'Remove'
                $rm.Padding = New-Object System.Windows.Thickness(10, 4, 10, 4)
                $rm.Tag = $appName
                $rm.IsEnabled = (-not $state.IsDemo)
                $rm.Add_Click({
                    param($s, $e)
                    Remove-CoreClearKeepApp -AppName ([string]$s.Tag) -BaseDir $state.BaseDir | Out-Null
                    & $refreshKeepView
                })
                [System.Windows.Controls.DockPanel]::SetDock($rm, [System.Windows.Controls.Dock]::Right)
                $lbl = New-Object System.Windows.Controls.TextBlock
                $lbl.Text = $appName
                $lbl.FontSize = 13.5
                $lbl.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
                $dp.Children.Add($rm) | Out-Null
                $dp.Children.Add($lbl) | Out-Null
                $stack.Children.Add($dp) | Out-Null
            }
        }
    }

    $window.FindName('BtnKeepList').Add_Click({
        $window.FindName('BtnAddKeepApp').IsEnabled = (-not $state.IsDemo)
        & $refreshKeepView
        & $showScreen 'PanelKeepList'
    })
    $window.FindName('BtnKeepBack').Add_Click({ & $refreshHome; & $showScreen 'PanelHome' })
    $window.FindName('BtnAddKeepApp').Add_Click({
        $box = $window.FindName('TxtAddKeepApp')
        if (-not [string]::IsNullOrWhiteSpace($box.Text)) {
            Add-CoreClearKeepApp -AppName $box.Text -BaseDir $state.BaseDir -Preview:$state.IsDemo | Out-Null
            $box.Text = ''
            & $refreshKeepView
        }
    })

    $window.FindName('BtnSelectNormal').Add_Click({ & $openCustomize 'Normal' })
    $window.FindName('BtnSelectPerformance').Add_Click({ & $openCustomize 'Performance' })
    $window.FindName('BtnSelectExtreme').Add_Click({ & $openCustomize 'Extreme' })
    $window.FindName('BtnCustBack').Add_Click({ & $showScreen 'PanelHome' })

    $window.FindName('BtnGoSummary').Add_Click({
        $changes = @()
        $irreversible = @()
        $kept = @()
        $state.SelectedStartup = @()
        $state.SelectedCleanup = @()
        $state.SelectedExtFeat = @()
        $state.SelectedExtApps = @()
        $state.ApplyVisualFX = $false
        $state.ApplyPowerPlan = $false

        foreach ($cb in $state.Checkboxes) {
            $meta = $cb.Tag
            if (-not $cb.IsEnabled) {
                $kept += $meta.Title
                continue
            }
            if ($cb.IsChecked -ne $true) { continue }

            switch ($meta.Category) {
                'Normal'     { $changes += $meta.Title }
                'Perf'       {
                    $changes += $meta.Title
                    if ($meta.Id -eq 'VisualFX') { $state.ApplyVisualFX = $true }
                    if ($meta.Id -eq 'PowerPlan') { $state.ApplyPowerPlan = $true }
                }
                'Startup'    { $changes += $meta.Title; $state.SelectedStartup += $meta.Id }
                'ExtFeature' { $changes += $meta.Title; $state.SelectedExtFeat += $meta.Id }
                'Cleanup'    { $irreversible += ("{0} (deleted temp files cannot be recovered)" -f $meta.Title); $state.SelectedCleanup += $meta.Id }
                'ExtApp'     { $irreversible += ("{0} (removed app must be reinstalled from Store)" -f $meta.Title); $state.SelectedExtApps += $meta.Id }
            }
        }

        $summary = Build-CoreClearSummaryModel -Mode $state.SelectedMode -ChangeItems $changes -IrreversibleItems $irreversible -KeptItems $kept
        $window.FindName('TxtSummaryHeader').Text = "$($state.SelectedMode) Mode — Review Summary"
        $window.FindName('TxtSummaryTurnOff').Text = $summary.TurnOffText
        $window.FindName('TxtSummaryRemove').Text = $summary.IrreversibleText
        $window.FindName('TxtSummaryKept').Text = $summary.KeptText

        $applyBtn = $window.FindName('BtnSummaryApply')
        if ($state.IsDemo) {
            $applyBtn.IsEnabled = $false
            $applyBtn.Content = 'Apply Disabled (Demo)'
        }
        else {
            $applyBtn.IsEnabled = ($changes.Count -gt 0 -or $irreversible.Count -gt 0)
            $applyBtn.Content = 'Apply Changes'
        }
        & $showScreen 'PanelSummary'
    })

    $window.FindName('BtnSummaryCancel').Add_Click({ & $showScreen 'PanelHome' })

    $window.FindName('BtnSummaryApply').Add_Click({
        if ($state.IsDemo) { return }

        $beforeHealth = Get-CoreClearHealthSummary -BaseDir $state.BaseDir
        & $showScreen 'PanelProgress'
        $pb = $window.FindName('PbApply')
        $status = $window.FindName('TxtProgressStatus')
        $pb.Value = 20
        $status.Text = 'Saving original snapshot and preparing...'
        $window.Dispatcher.Invoke([Action]{}, [System.Windows.Threading.DispatcherPriority]::Background)

        $offerRestore = $false
        $errMsgs = @()
        $notes = @()
        $title = "$($state.SelectedMode) Mode Completed"

        try {
            $pb.Value = 55
            $status.Text = "Applying $($state.SelectedMode) changes..."
            $window.Dispatcher.Invoke([Action]{}, [System.Windows.Threading.DispatcherPriority]::Background)

            $useRp = ($window.FindName('ChkRestorePoint').IsChecked -eq $true)
            if ($state.SelectedMode -eq 'Normal') {
                $r1 = Invoke-CoreClearNormalRestore -BaseDir $state.BaseDir
                $r2 = Invoke-CoreClearExtremeRestore -BaseDir $state.BaseDir
                $notes += @($r1.RestoredItems) + @($r2.RestoredItems) + @($r2.Note)
                $errMsgs += @($r1.Errors) + @($r2.Errors)
            }
            elseif ($state.SelectedMode -eq 'Performance') {
                $res = Invoke-CoreClearPerformanceApply `
                    -ApplyVisualEffects $state.ApplyVisualFX `
                    -ApplyHighPerformancePowerPlan $state.ApplyPowerPlan `
                    -StartupAppsToDisable $state.SelectedStartup `
                    -CleanupTargetIds $state.SelectedCleanup `
                    -CreateRestorePoint:$useRp `
                    -BaseDir $state.BaseDir
                $notes += @($res.ChangedItems) + @($res.SkippedItems)
                if ($null -ne $res.RestorePointResult) { $notes += "Restore point: $($res.RestorePointResult.Reason)" }
                $errMsgs += @($res.Errors)
                $offerRestore = $res.OfferRestore
            }
            else {
                $res = Invoke-CoreClearExtremeApply `
                    -SelectedFeatureIds $state.SelectedExtFeat `
                    -SelectedAppPackages $state.SelectedExtApps `
                    -ApplyVisualEffects $state.ApplyVisualFX `
                    -ApplyHighPerformancePowerPlan $state.ApplyPowerPlan `
                    -StartupAppsToDisable $state.SelectedStartup `
                    -CleanupTargetIds $state.SelectedCleanup `
                    -CreateRestorePoint:$useRp `
                    -BaseDir $state.BaseDir
                $notes += @($res.ChangedItems) + @($res.SkippedItems)
                $errMsgs += @($res.Errors)
                $offerRestore = $res.OfferRestore
            }
            $pb.Value = 100
        }
        catch {
            $errMsgs += $_.Exception.Message
            $title = 'Stopped Due to Error'
        }

        $afterHealth = Get-CoreClearHealthSummary -BaseDir $state.BaseDir
        $window.FindName('TxtResultsTitle').Text = if ($errMsgs.Count -gt 0) { 'Completed With Errors' } else { $title }
        $window.FindName('TxtBeforeStats').Text = ("Disk Free: {0} GB`nRAM Free: {1} GB ({2}% used)`nStartup Apps: {3}" -f $beforeHealth.DiskFreeGB, $beforeHealth.RamFreeGB, $beforeHealth.RamUsedPercent, $beforeHealth.StartupAppCount)
        $window.FindName('TxtAfterStats').Text = ("Disk Free: {0} GB`nRAM Free: {1} GB ({2}% used)`nStartup Apps: {3}" -f $afterHealth.DiskFreeGB, $afterHealth.RamFreeGB, $afterHealth.RamUsedPercent, $afterHealth.StartupAppCount)
        $window.FindName('TxtResultsLog').Text = if ($notes.Count -gt 0) { ($notes | ForEach-Object { "- $_" }) -join "`n" } else { '- No changes made.' }

        $errBox = $window.FindName('BoxErrorOfferRestore')
        if ($errMsgs.Count -gt 0) {
            $errBox.Visibility = [System.Windows.Visibility]::Visible
            $window.FindName('TxtErrorDetails').Text = ($errMsgs -join "`n")
            $window.FindName('BtnOfferRestore').Visibility = if ($offerRestore) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
        }
        else {
            $errBox.Visibility = [System.Windows.Visibility]::Collapsed
        }

        & $showScreen 'PanelResults'
    })

    $window.FindName('BtnOfferRestore').Add_Click({
        $r1 = Invoke-CoreClearNormalRestore -BaseDir $state.BaseDir
        $r2 = Invoke-CoreClearExtremeRestore -BaseDir $state.BaseDir
        $window.FindName('TxtResultsTitle').Text = 'Original Settings Restored'
        $window.FindName('BoxErrorOfferRestore').Visibility = [System.Windows.Visibility]::Collapsed
        $window.FindName('TxtResultsLog').Text = ((@($r1.RestoredItems) + @($r2.RestoredItems)) | ForEach-Object { "- $_" }) -join "`n"
    })

    $window.FindName('BtnResultsDone').Add_Click({ & $refreshHome; & $showScreen 'PanelHome' })

    # Initial Screen Routing
    if (-not $state.IsDemo -and -not (Test-CoreClearTermsAccepted -BaseDir $state.BaseDir)) {
        $window.FindName('PanelMainShell').Visibility = [System.Windows.Visibility]::Collapsed
        $window.FindName('PanelTerms').Visibility = [System.Windows.Visibility]::Visible
    }
    else {
        & $refreshHome
        & $showScreen 'PanelHome'
    }

    $window.ShowDialog() | Out-Null
}

if ($MyInvocation.InvocationName -ne '.') {
    Start-CoreClearApp -Preview:$Preview -BaseDir $BaseDir
}
