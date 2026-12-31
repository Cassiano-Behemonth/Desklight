# Janela do setup. install/uninstall/status rodam aqui dentro, em segundo plano, sem abrir console.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework

$Root = Split-Path -Parent $PSScriptRoot
[xml]$xaml = Get-Content (Join-Path $Root 'ui\window.xaml') -Raw -Encoding UTF8
$window = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))

$ui = @{}
foreach ($n in 'Preview', 'Neon', 'Feudal', 'City', 'CityBox', 'CityHint', 'CityOk', 'CityStatus', 'CityPopup', 'Cities', 'Video', 'NoPreview', 'UninstallMenu', 'UninstallPopup', 'PickWall', 'GetLively', 'ModeFull', 'ModeApps', 'ModeTheme', 'ThemePanel', 'ProfilePanel', 'Page', 'Root', 'Mode', 'Running', 'RunText', 'RunStep', 'RunBar', 'RunLog', 'Details', 'LogPopup', 'StatusPopup', 'StatusList', 'WallInfo', 'Remove', 'Leve', 'Medio', 'Completo', 'Simulate', 'Install', 'RemoveTheme', 'Status', 'Uninstall', 'Dots', 'StepTitle', 'StepCount', 'StepMode', 'StepCity', 'StepReview', 'Summary', 'Back', 'Next', 'Overlay', 'UseDock') {
    $ui[$n] = $window.FindName($n)
}

# com wallpaper proprio nenhum modelo fica marcado; as cores dos widgets seguem o ultimo escolhido
$script:theme = 'neon'

$script:wallpaper = ''

function Set-PreviewImage([string]$File) {
    $img = New-Object Windows.Media.Imaging.BitmapImage
    $img.BeginInit()
    $img.CacheOption = 'OnLoad'   # nao prende o arquivo
    $img.DecodePixelWidth = 960
    $img.UriSource = [Uri]$File
    $img.EndInit()
    $ui.Preview.Source = $img
}

# ---------- Animacoes ----------
function New-Animation([double]$From, [double]$To, [int]$Ms) {
    $a = New-Object Windows.Media.Animation.DoubleAnimation $From, $To, (New-Object Windows.Duration ([TimeSpan]::FromMilliseconds($Ms)))
    $a.EasingFunction = New-Object Windows.Media.Animation.CubicEase -Property @{ EasingMode = 'EaseOut' }
    $a
}

# aparece deslizando de FromX ate o lugar
function Start-Enter($Element, [double]$FromX = 0, [int]$Ms = 240) {
    $Element.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Animation 0 1 $Ms))
    if ($FromX) {
        $Element.RenderTransform = New-Object Windows.Media.TranslateTransform
        $Element.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Animation $FromX 0 $Ms))
    }
}

# cartao cresce um pouco com o mouse em cima
function Add-Lift($Element) {
    $Element.RenderTransformOrigin = New-Object Windows.Point 0.5, 0.5
    $Element.RenderTransform = New-Object Windows.Media.ScaleTransform 1, 1
    $Element.Add_MouseEnter({ param($s) foreach ($p in [Windows.Media.ScaleTransform]::ScaleXProperty, [Windows.Media.ScaleTransform]::ScaleYProperty) { $s.RenderTransform.BeginAnimation($p, (New-Animation $s.RenderTransform.ScaleX 1.012 140)) } })
    $Element.Add_MouseLeave({ param($s) foreach ($p in [Windows.Media.ScaleTransform]::ScaleXProperty, [Windows.Media.ScaleTransform]::ScaleYProperty) { $s.RenderTransform.BeginAnimation($p, (New-Animation $s.RenderTransform.ScaleX 1 140)) } })
}

# widgets e dock desenhados sobre a previa
. (Join-Path $PSScriptRoot 'dock.ps1')
. (Join-Path $PSScriptRoot 'preview.ps1')

# Mostra o wallpaper que a pessoa carregou; sem ele, o modelo do tema
function Update-Preview {
    Update-Overlay
    Start-Enter $ui.Preview 0 350
    Start-Enter $ui.Overlay 0 350
    $ui.Video.Stop(); $ui.Video.Source = $null
    $ui.Video.Visibility = 'Collapsed'; $ui.NoPreview.Visibility = 'Collapsed'; $ui.Preview.Visibility = 'Visible'
    if ($script:wallpaper) {
        if ($script:wallpaper -match '\.(jpe?g|png|bmp)$') {
            try { Set-PreviewImage $script:wallpaper } catch { $ui.Preview.Visibility = 'Collapsed'; $ui.NoPreview.Visibility = 'Visible' }
        } else {
            $ui.Preview.Visibility = 'Collapsed'; $ui.Video.Visibility = 'Visible'
            $ui.Video.Source = [Uri]$script:wallpaper
            $ui.Video.Play()
        }
        return
    }
    $file = Get-TemplateImage
    if (Test-Path $file) { Set-PreviewImage $file }
}
$ui.UseDock.Add_Click({ Update-Overlay })
$ui.Video.Add_MediaEnded({ $ui.Video.Position = [TimeSpan]::Zero; $ui.Video.Play() })
$ui.Video.Add_MediaFailed({ $ui.Video.Visibility = 'Collapsed'; $ui.NoPreview.Visibility = 'Visible' })
function Select-Theme([string]$Theme) {
    $script:theme = $Theme
    $script:wallpaper = ''
    if (Get-Command Update-WallInfo -ErrorAction SilentlyContinue) { Update-WallInfo }
    Update-Preview
}
Start-DockLoad
$ui.Neon.Add_Checked({ Select-Theme 'neon' })
$ui.Feudal.Add_Checked({ Select-Theme 'feudal' })
Update-Preview

# mostra a cidade que esta em uso no widget
$weather = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Rainmeter\Skins\WinTheme\@Resources\Weather.inc'
if (Test-Path $weather) {
    $lines = Get-Content $weather
    if ($lines -contains 'WeatherOff=0') { $ui.City.Text = ($lines -match '^CityName=')[0] -replace '^CityName=', '' }
}
$script:loadedCity = $ui.City.Text
$script:cityData = ''
$script:picking = $false
$script:request = $null

function Update-CityBox {
    $ui.CityHint.Visibility = if ($ui.City.Text) { 'Collapsed' } else { 'Visible' }
    $confirmed = $ui.City.Text -and $ui.City.Text -eq $script:loadedCity
    $ui.CityOk.Visibility = if ($confirmed) { 'Visible' } else { 'Collapsed' }
}

# espera a pessoa parar de digitar e busca sem travar a janela
$typing = New-Object Windows.Threading.DispatcherTimer
$typing.Interval = [TimeSpan]::FromMilliseconds(400)
$waiting = New-Object Windows.Threading.DispatcherTimer
$waiting.Interval = [TimeSpan]::FromMilliseconds(100)

$typing.Add_Tick({
    $typing.Stop()
    $name = $ui.City.Text.Trim()
    if ($name.Length -lt 3) { return }
    $client = New-Object Net.WebClient
    $url = 'https://geocoding-api.open-meteo.com/v1/search?count=8&language=pt&name=' + [Uri]::EscapeDataString($name)
    $script:request = $client.DownloadDataTaskAsync($url)
    $ui.CityStatus.Text = 'Buscando...'
    $waiting.Start()
})

$waiting.Add_Tick({
    if (-not $script:request.IsCompleted) { return }
    $waiting.Stop()
    if ($script:request.IsFaulted) { $ui.CityStatus.Text = 'Sem conexao para buscar'; return }
    $hits = @(([Text.Encoding]::UTF8.GetString($script:request.Result) | ConvertFrom-Json).results | Where-Object { $_ })
    $ui.Cities.Items.Clear()
    $culture = [Globalization.CultureInfo]::InvariantCulture
    foreach ($hit in $hits) {
        $label = (@($hit.name, $hit.admin1) | Where-Object { $_ }) -join ', '
        $line = New-Object Windows.Controls.TextBlock
        [void]$line.Inlines.Add((New-Object Windows.Documents.Run ([string]$hit.name)))
        $detail = New-Object Windows.Documents.Run ('   ' + ((@($hit.admin1, $hit.country) | Where-Object { $_ }) -join ' - '))
        $detail.Foreground = $window.Resources['Muted']
        [void]$line.Inlines.Add($detail)
        $item = New-Object Windows.Controls.ListBoxItem
        $item.Content = $line
        $item.Tag = "$($hit.latitude.ToString($culture))|$($hit.longitude.ToString($culture))|$label - $($hit.country_code)"
        [void]$ui.Cities.Items.Add($item)
    }
    $ui.CityStatus.Text = if ($hits.Count) { 'Escolha na lista' } else { 'Nenhuma cidade encontrada' }
    $ui.CityPopup.IsOpen = [bool]$hits.Count
})

function Select-City($item) {
    if (-not $item) { return }
    $script:picking = $true
    $script:cityData = $item.Tag
    $script:loadedCity = ($item.Tag -split '\|', 3)[2]
    $ui.City.Text = $script:loadedCity
    $ui.City.CaretIndex = $ui.City.Text.Length
    $script:picking = $false
    $ui.CityPopup.IsOpen = $false
    $ui.CityStatus.Text = ''
    Update-CityBox
}

$ui.City.Add_TextChanged({
    Update-CityBox
    if ($script:picking) { return }
    $typing.Stop(); $waiting.Stop()
    $ui.CityPopup.IsOpen = $false
    $ui.CityStatus.Text = ''
    $typing.Start()
})
$ui.City.Add_PreviewKeyDown({
    if (-not $ui.CityPopup.IsOpen) { return }
    if ($_.Key -eq 'Down') { [void]$ui.Cities.Items[0].Focus(); $_.Handled = $true }
    elseif ($_.Key -eq 'Return') { Select-City $ui.Cities.Items[0]; $_.Handled = $true }
    elseif ($_.Key -eq 'Escape') { $ui.CityPopup.IsOpen = $false }
})
$ui.Cities.Add_PreviewKeyDown({ if ($_.Key -eq 'Return') { Select-City ([Windows.Input.Keyboard]::FocusedElement); $_.Handled = $true } })
$ui.Cities.Add_PreviewMouseLeftButtonUp({ Select-City $ui.Cities.SelectedItem })
Update-CityBox

# Wallpaper: modelo do tema ou arquivo da pessoa
. (Join-Path $PSScriptRoot 'lib.ps1')
function Update-WallInfo {
    # consultar o Lively custa 0,2 s: so repete enquanto nao estiver instalado
    if (-not $script:hasLively) { $script:hasLively = [bool](Get-Lively) }
    $has = $script:hasLively
    $ui.GetLively.Visibility = if ($has) { 'Collapsed' } else { 'Visible' }
    $ui.WallInfo.Text = if ($script:wallpaper) { Split-Path -Leaf $script:wallpaper }
        elseif ($has) { '' } else { 'Sem Lively: somente imagem parada' }
}

function Set-CustomWallpaper([string]$File) {
    $script:wallpaper = $File
    $ui.Neon.IsChecked = $false
    $ui.Feudal.IsChecked = $false
    Update-WallInfo
    Update-Preview
}

$ui.PickWall.Add_Click({
    $dialog = New-Object Microsoft.Win32.OpenFileDialog
    $images = '*.jpg;*.jpeg;*.png;*.bmp'
    $dialog.Filter = if (Get-Lively) { "Video, gif ou imagem|*.mp4;*.webm;*.mkv;*.mov;*.avi;*.gif;$images" } else { "Imagem|$images" }
    if ($dialog.ShowDialog($window)) { Set-CustomWallpaper $dialog.FileName }
})
$window.Add_Activated({ Update-WallInfo })
Update-WallInfo

function Get-ThemeArgs {
    $p = @{ ThemeName = $script:theme }
    $typed = $ui.City.Text.Trim()
    if ($script:cityData -and $ui.City.Text -eq $script:loadedCity) { $p.CityData = $script:cityData }
    elseif ($typed -and $ui.City.Text -ne $script:loadedCity) { $p.City = $typed }
    if ($script:wallpaper) { $p.Wallpaper = $script:wallpaper }
    if (-not $ui.UseDock.IsChecked) { $p.NoDock = $true }
    $p
}

# ---------- Execucao dentro da janela ----------
$script:job = $null
$runTimer = New-Object Windows.Threading.DispatcherTimer
$runTimer.Interval = [TimeSpan]::FromMilliseconds(150)

function Add-Log([string]$Line) {
    $ui.RunLog.AppendText($Line + [Environment]::NewLine)
    $ui.RunLog.ScrollToEnd()
}

# enquanto uma tarefa roda, o proprio botao de instalar vira a barra de progresso
$locked = 'Back', 'Simulate', 'Status', 'UninstallMenu'

function Get-StepTotal([string]$Script, [hashtable]$Parameters) {
    if ($Script -ne 'install.ps1') { return 0 }   # desconhecido: a barra avanca devagar
    if ($Parameters.Lively) { return 1 }
    if (-not $Parameters.Profile) { return 3 }
    if ($Parameters.NoTheme) { return 5 } else { return 6 }
}

function Start-Setup([string]$Script, [hashtable]$Parameters, [string]$Title) {
    if ($script:job) { return }
    $simulated = [bool]$ui.Simulate.IsChecked
    if ($simulated) { $Parameters.DryRun = $true }

    $progress = [hashtable]::Synchronized(@{ Label = ''; Percent = -1; Note = '' })
    $runspace = [runspacefactory]::CreateRunspace()
    $runspace.Open()
    $runspace.SessionStateProxy.SetVariable('WslProgress', $progress)
    $shell = [powershell]::Create()
    $shell.Runspace = $runspace
    [void]$shell.AddScript('param($Path, $Parameters) & $Path @Parameters *>&1 | Out-String -Stream -Width 100')
    [void]$shell.AddArgument((Join-Path $PSScriptRoot $Script)).AddArgument($Parameters)

    $in = New-Object 'System.Management.Automation.PSDataCollection[psobject]'
    $in.Complete()
    $out = New-Object 'System.Management.Automation.PSDataCollection[psobject]'
    $script:job = @{
        Shell = $shell; Runspace = $runspace; Out = $out; Read = 0; Progress = $progress
        Title = $Title; Simulated = $simulated; Total = (Get-StepTotal $Script $Parameters)
        Step = 0; StepName = $Title; Value = 0.0; Warnings = $false
        Async = $shell.BeginInvoke($in, $out)
    }

    Show-Step 'StepReview'   # o progresso fica na ultima etapa
    $ui.RunLog.Clear()
    $ui.RunBar.Value = 0
    $ui.RunText.Text = "$Title..."
    $ui.RunStep.Text = "Se o Windows pedir permiss$([char]0x00E3)o de administrador, confirme."
    $ui.Details.Visibility = 'Visible'
    $ui.Install.Visibility = 'Hidden'
    $ui.Running.Visibility = 'Visible'
    foreach ($n in $locked) { $ui[$n].IsEnabled = $false }
    $runTimer.Start()
}

# le o que o script escreveu: guarda para os detalhes, conta as etapas e marca avisos
function Read-Output($job) {
    while ($job.Read -lt $job.Out.Count) {
        $line = ([string]$job.Out[$job.Read]).TrimEnd()
        $job.Read++
        Add-Log $line
        foreach ($match in [regex]::Matches($line, '(?m)^--> (.+?)\r?$')) {
            $job.Step++
            $job.StepName = $match.Groups[1].Value -replace ' \(.*$', ''
            $job.Progress.Percent = -1
        }
        if ($line -match '(?m)^(AVISO|WARNING):') { $job.Warnings = $true }
    }
}

$runTimer.Add_Tick({
    $job = $script:job
    $done = $job.Async.IsCompleted
    Read-Output $job
    $percent = $job.Progress.Percent
    $part = if ($percent -ge 0 -and $percent -lt 100) { $percent / 100 } else { 0 }
    if ($job.Total -gt 0) {
        $target = 100 * ([math]::Max($job.Step - 1, 0) + $part) / $job.Total
    } else {
        $target = $job.Value + (90 - $job.Value) * 0.02
    }
    $job.Value = [math]::Min(99, [math]::Max($job.Value, $target))
    $ui.RunBar.Value = $job.Value
    $ui.RunText.Text = if ($part) { "$($job.Progress.Label)  $percent%" } else { "$($job.StepName)  $([int]$job.Value)%" }
    if (-not $done) { return }

    $runTimer.Stop()
    $failed = $false
    try { [void]$job.Shell.EndInvoke($job.Async) } catch { $failed = $true; Add-Log "ERRO: $($_.Exception.Message)" }
    Read-Output $job
    $job.Shell.Dispose(); $job.Runspace.Dispose()
    $script:job = $null
    $ui.Running.Visibility = 'Collapsed'
    $ui.Install.Visibility = 'Visible'
    foreach ($n in $locked) { $ui[$n].IsEnabled = $true }
    Update-Mode
    $ui.RunStep.Text = if ($failed) { "Algo deu errado em: $($job.Title)" }
        elseif ($job.Warnings) { "$($job.Title): terminou com avisos" }
        elseif ($job.Simulated) { "$($job.Title): simula$([char]0x00E7)$([char]0x00E3)o conclu$([char]0x00ED)da, nada mudou" }
        else { "$($job.Title): conclu$([char]0x00ED)do" }
    Update-WallInfo
})

# ---------- Status em um bloco pequeno ----------
function Show-Status {
    $rows = @(& (Join-Path $PSScriptRoot 'status.ps1') -AsObject 6>$null)
    $skin = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Rainmeter\Skins\WinTheme'
    $rows += [pscustomobject]@{ Componente = 'Tema (widgets)'; Instalado = (Test-Path $skin); Rodando = '-' }
    $converter = New-Object Windows.Media.BrushConverter
    $ui.StatusList.Children.Clear()
    foreach ($row in $rows) {
        $line = New-Object Windows.Controls.DockPanel
        $line.Margin = '0,3,0,3'
        $state = New-Object Windows.Controls.TextBlock
        $state.Text = if (-not $row.Instalado) { "n$([char]0x00E3)o instalado" } elseif ($row.Rodando -eq $true) { 'instalado, aberto' } else { 'instalado' }
        $state.Foreground = $converter.ConvertFromString($(if ($row.Instalado) { '#30A46C' } else { '#8E8E97' }))
        [Windows.Controls.DockPanel]::SetDock($state, 'Right')
        $name = New-Object Windows.Controls.TextBlock
        $name.Text = $row.Componente
        $name.Foreground = $window.Resources['Fg']
        [void]$line.Children.Add($state)
        [void]$line.Children.Add($name)
        [void]$ui.StatusList.Children.Add($line)
    }
    $ui.StatusPopup.IsOpen = $true
}
$ui.Details.Add_Click({ $ui.LogPopup.IsOpen = $true })

$window.Add_Closing({
    if ($script:job) {
        $_.Cancel = $true
        [void][Windows.MessageBox]::Show($window, 'Ainda ha uma tarefa em andamento. Aguarde terminar.', 'Aguarde')
    }
})

# ---------- Etapas ----------
# uma decisao por tela; o modo escolhido define quais etapas aparecem
$titles = @{
    StepMode = 'O que instalar?'; ThemePanel = 'Escolha o visual'; StepCity = 'Cidade do clima'
    ProfilePanel = 'Escolha o notch'; StepReview = 'Revisar e instalar'
}
$script:step = 'StepMode'

function Get-Steps {
    'StepMode'
    if (-not $ui.ModeApps.IsChecked) { 'ThemePanel'; 'StepCity' }
    if (-not $ui.ModeTheme.IsChecked) { 'ProfilePanel' }
    'StepReview'
}

function Update-Summary {
    $rows = [ordered]@{}
    $rows['Instalar'] = if ($ui.ModeApps.IsChecked) { "S$([char]0x00F3) aplicativos" }
        elseif ($ui.ModeTheme.IsChecked) { "S$([char]0x00F3) o tema" } else { 'Tudo' }
    if (-not $ui.ModeApps.IsChecked) {
        $rows['Wallpaper'] = if ($script:wallpaper) { Split-Path -Leaf $script:wallpaper }
            elseif ($script:theme -eq 'feudal') { "Jap$([char]0x00E3)o Feudal" } else { 'Neon City' }
        $rows['Dock'] = if ($ui.UseDock.IsChecked) { 'Sim, barra de tarefas oculta' } else { "N$([char]0x00E3)o" }
        $rows['Cidade'] = if ($ui.City.Text.Trim()) { $ui.City.Text.Trim() } else { "n$([char]0x00E3)o informada" }
    }
    if (-not $ui.ModeTheme.IsChecked) {
        $rows['Notch'] = if ($ui.Leve.IsChecked) { 'Leve (Crest small)' }
            elseif ($ui.Completo.IsChecked) { 'Completo (Crest novo)' } else { "M$([char]0x00E9)dio (V-Notch)" }
    }
    $ui.Summary.Children.Clear()
    foreach ($key in $rows.Keys) {
        $line = New-Object Windows.Controls.DockPanel
        $line.Margin = '0,0,0,10'
        $label = New-Object Windows.Controls.TextBlock
        $label.Text = $key
        $label.Style = $window.Resources['Label']
        $value = New-Object Windows.Controls.TextBlock
        $value.Text = $rows[$key]
        $value.TextTrimming = 'CharacterEllipsis'
        [void]$line.Children.Add($label)
        [void]$line.Children.Add($value)
        [void]$ui.Summary.Children.Add($line)
    }
}

function Show-Step([string]$Name) {
    $previous = $script:step
    $script:step = $Name
    $steps = @(Get-Steps)
    $index = [array]::IndexOf($steps, $Name)
    $direction = [math]::Sign($index - [array]::IndexOf($steps, $previous))
    foreach ($key in $titles.Keys) { $ui[$key].Visibility = if ($key -eq $Name) { 'Visible' } else { 'Collapsed' } }
    $ui.CityPopup.IsOpen = $false
    $ui.StepTitle.Text = $titles[$Name]
    $ui.StepCount.Text = "Etapa $($index + 1) de $($steps.Count)"
    $ui.Back.Visibility = if ($index -gt 0) { 'Visible' } else { 'Hidden' }
    $ui.Next.Visibility = if ($index -lt $steps.Count - 1) { 'Visible' } else { 'Hidden' }
    $ui.Dots.Children.Clear()
    for ($i = 0; $i -lt $steps.Count; $i++) {
        $dot = New-Object Windows.Controls.Border
        $dot.Width = (680 - 8 * ($steps.Count - 1)) / $steps.Count
        $dot.Height = 3
        $dot.Margin = if ($i -lt $steps.Count - 1) { '0,0,8,0' } else { '0' }
        $dot.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, $(if ($i -le $index) { 'Fg' } else { 'Line' }))
        [void]$ui.Dots.Children.Add($dot)
        if ($direction -gt 0 -and $i -eq $index) { Start-Enter $dot 0 450 }
    }
    if ($Name -eq 'ThemePanel') { Update-Overlay }
    if ($Name -eq 'StepReview') { Update-Summary }
    if ($direction) { Start-Enter $ui[$Name] (32 * $direction); Start-Enter $ui.StepTitle (16 * $direction) }
}

function Move-Step([int]$Delta) {
    $steps = @(Get-Steps)
    $index = [array]::IndexOf($steps, $script:step) + $Delta
    if ($index -ge 0 -and $index -lt $steps.Count) { Show-Step $steps[$index] }
}
$ui.Back.Add_Click({ Move-Step -1 })
$ui.Next.Add_Click({ Move-Step 1 })

function Update-Mode {
    $ui.Install.Content = if ($ui.ModeApps.IsChecked) { 'Instalar somente os aplicativos' }
        elseif ($ui.ModeTheme.IsChecked) { 'Aplicar somente o tema' } else { 'Instalar tudo' }
    Show-Step $script:step
}
foreach ($n in 'ModeFull', 'ModeApps', 'ModeTheme') { $ui[$n].Add_Checked({ Update-Mode }) }
Show-Step 'StepMode'
foreach ($n in 'ModeFull', 'ModeApps', 'ModeTheme', 'Leve', 'Medio', 'Completo') { Add-Lift $ui[$n] }
$window.Add_Loaded({ Start-Enter $ui.Root 0 320 })

function Get-InstallArgs {
    $name = if ($ui.Leve.IsChecked) { 'leve' } elseif ($ui.Completo.IsChecked) { 'completo' } else { 'medio' }
    if ($ui.ModeTheme.IsChecked) { $p = Get-ThemeArgs; $p.Rainmeter = $true; $p.Theme = $true }
    elseif ($ui.ModeApps.IsChecked) { $p = @{ Profile = $name; NoTheme = $true } }
    else { $p = Get-ThemeArgs; $p.Profile = $name }
    $p
}
$ui.Install.Add_Click({ Start-Setup 'install.ps1' (Get-InstallArgs) ([string]$ui.Install.Content) })
$ui.GetLively.Add_Click({ Start-Setup 'install.ps1' @{ Lively = $true } 'Instalar Lively Wallpaper' })
$ui.RemoveTheme.Add_Click({ Start-Setup 'theme.ps1' @{ Revert = $true } 'Remover tema' })
$ui.UninstallMenu.Add_Click({ $ui.UninstallPopup.IsOpen = $true })
foreach ($n in 'RemoveTheme', 'Remove', 'Uninstall') { $ui[$n].Add_Click({ $ui.UninstallPopup.IsOpen = $false }) }
$ui.Status.Add_Click({ Show-Status })
function Confirm-Action([string]$Text) {
    [Windows.MessageBox]::Show($window, $Text, 'Confirmar', 'YesNo', 'Warning', 'No') -eq 'Yes'
}
$ui.Remove.Add_Click({
    $text = 'Remover o Crest, as skins e o tema e restaurar o wallpaper? Os outros apps continuam instalados.'
    if (Confirm-Action $text) { Start-Setup 'uninstall.ps1' @{} 'Remover tema, Crest e skins' }
})
$ui.Uninstall.Add_Click({
    $text = 'DESINSTALAR Crest, V-Notch, Rainmeter e TranslucentTB e APAGAR os arquivos e ajustes deles. Continuar?'
    if (Confirm-Action $text) { Start-Setup 'uninstall.ps1' @{ Full = $true } 'Desinstalar tudo' }
})

# ---------- Modo claro / escuro ----------
$palettes = @{
    dark  = @{ Bg = '#0C0C0D'; Surface = '#161618'; Hover = '#222226'; Line = '#2C2C30'; Fg = '#F4F4F5'; Fg2 = '#BDBDC5'; Muted = '#8E8E97' }
    light = @{ Bg = '#FAFAFA'; Surface = '#FFFFFF'; Hover = '#EFEFF1'; Line = '#DCDCE0'; Fg = '#17171A'; Fg2 = '#45454D'; Muted = '#6F6F78' }
}
$modeFile = Join-Path $env:APPDATA 'win-setup-leve\ui-mode.txt'
$script:mode = 'dark'

function Set-TitleBar {
    try {
        if (-not ('Win32.Dwm' -as [type])) {
            Add-Type -Namespace Win32 -Name Dwm -MemberDefinition '[DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int s);'
        }
        $on = [int]($script:mode -eq 'dark')
        $handle = (New-Object Windows.Interop.WindowInteropHelper $window).Handle
        [void][Win32.Dwm]::DwmSetWindowAttribute($handle, 20, [ref]$on, 4)
    } catch { }
}

function Set-Mode([string]$Name) {
    $script:mode = $Name
    $converter = New-Object Windows.Media.BrushConverter
    foreach ($key in $palettes[$Name].Keys) { $window.Resources[$key] = $converter.ConvertFromString($palettes[$Name][$key]) }
    $ui.Mode.Content = if ($Name -eq 'dark') { 'Modo claro' } else { 'Modo escuro' }
    Set-TitleBar
}
$ui.Mode.Add_Click({
    Set-Mode $(if ($script:mode -eq 'dark') { 'light' } else { 'dark' })
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $modeFile) | Out-Null
    Set-Content $modeFile $script:mode
})
if ((Test-Path $modeFile) -and (Get-Content $modeFile -First 1) -eq 'light') { Set-Mode 'light' }

$window.Add_SourceInitialized({ Set-TitleBar })

# O Setup.cmd inicia o PowerShell minimizado e a janela herda isso: restaura ao abrir
$window.Add_ContentRendered({
    $window.WindowState = 'Normal'
    [void]$window.Activate()
})

# carregado com '. .\ui.ps1' (para conferir o comportamento) nao abre a janela
if ($MyInvocation.InvocationName -ne '.') { [void]$window.ShowDialog() }
