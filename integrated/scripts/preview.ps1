# Previa da janela: desenha os widgets e o dock sobre o wallpaper, numa tela de 1920x1080,
# com as mesmas posicoes das skins. Carregado pelo ui.ps1 (usa $Root, $ui e as variaveis de la).
$script:dockItems = $null

function ConvertTo-Brush([string]$Rgb) {
    $c = [byte[]]($Rgb -split ',')
    $alpha = if ($c.Count -gt 3) { $c[3] } else { [byte]255 }
    New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb($alpha, $c[0], $c[1], $c[2]))
}

# retangulo na posicao dada
function Add-Box($Canvas, [double]$X, [double]$Y, [double]$W, [double]$H, [string]$Color, [double]$Radius = 0, [string]$Border = '') {
    $box = New-Object Windows.Controls.Border
    $box.Width = $W; $box.Height = $H; $box.CornerRadius = $Radius
    $box.Background = ConvertTo-Brush $Color
    if ($Border) { $box.BorderBrush = ConvertTo-Brush $Border; $box.BorderThickness = 1 }
    [Windows.Controls.Canvas]::SetLeft($box, $X); [Windows.Controls.Canvas]::SetTop($box, $Y)
    [void]$Canvas.Children.Add($box)
}

# texto com tamanho em pontos, como no Rainmeter; Align diz onde fica o X
function Add-Text($Canvas, [string]$Text, [double]$X, [double]$Y, [double]$Points, [string]$Color, [string]$Font, [string]$Align = 'Left') {
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = $Text; $t.Foreground = ConvertTo-Brush $Color; $t.FontSize = $Points * 4 / 3
    $t.FontFamily = New-Object Windows.Media.FontFamily $Font
    if ($Align -ne 'Left') {
        $t.Measure((New-Object Windows.Size ([double]::PositiveInfinity), ([double]::PositiveInfinity)))
        $X -= $t.DesiredSize.Width / $(if ($Align -eq 'Center') { 2 } else { 1 })
    }
    [Windows.Controls.Canvas]::SetLeft($t, $X); [Windows.Controls.Canvas]::SetTop($t, $Y)
    [void]$Canvas.Children.Add($t)
}

function Add-Panel($Canvas, [double]$X, [double]$Y, [double]$W, [double]$H, $C, [string]$Stripe) {
    Add-Box $Canvas $X $Y $W $H $C.Panel ([double]$C.Radius) $C.Border
    Add-Box $Canvas ($X + 18) $Y 54 3 $Stripe 1
}

# clima, sistema e tarefas sao de exemplo; hora, data, cidade e tarefas salvas sao reais
function Add-Widgets($Canvas, $C) {
    $font = $C.Font; $num = $C.FontNum; $now = Get-Date
    $degree = [string][char]0x00B0

    Add-Panel $Canvas 40 40 340 302 $C $C.Magenta
    Add-Text $Canvas $now.ToString('HH:mm') 60 48 60 $C.TextColor $num
    Add-Text $Canvas $now.ToString('dddd, dd \d\e MMMM') 66 156 11 $C.Muted $font
    Add-Box $Canvas 60 186 300 1 $C.Border
    Add-Text $Canvas ([string][char]0x2600) 60 192 24 $C.Cyan 'Segoe UI Symbol'
    Add-Text $Canvas "24${degree}C" 114 195 20 $C.TextColor $num
    $city = if ($ui.City.Text.Trim()) { $ui.City.Text.Trim() } else { 'Definir cidade' }
    Add-Text $Canvas $city 360 196 9 $C.TextColor $font 'Right'
    for ($i = 1; $i -le 3; $i++) {
        $x = 10 + 100 * $i
        Add-Text $Canvas $now.AddDays($i).ToString('ddd') $x 248 9 $C.Muted $font 'Center'
        Add-Text $Canvas ([string][char]0x2600) $x 268 17 $C.Amber 'Segoe UI Symbol' 'Center'
        Add-Text $Canvas "31$degree / 22$degree" $x 308 9 $C.TextColor $font 'Center'
    }

    Add-Panel $Canvas 1580 40 300 236 $C $C.Cyan
    Add-Text $Canvas $C.SystemTitle 1600 54 9 $C.Cyan $font
    $y = 82
    foreach ($row in @(@('CPU', 12, $C.Cyan), @('GPU', 24, $C.Magenta), @('RAM', 58, $C.Magenta), @('DISCO C', 72, $C.Amber))) {
        Add-Text $Canvas $row[0] 1600 $y 10 $C.TextColor $font
        Add-Text $Canvas "$($row[1])%" 1860 $y 10 $C.TextColor $font 'Right'
        Add-Box $Canvas 1600 ($y + 22) 260 5 $C.Track 2
        Add-Box $Canvas 1600 ($y + 22) (2.6 * $row[1]) 5 $row[2] 2
        $y += 40
    }
    Add-Text $Canvas 'Down 17,2 kB/s    Up 19,4 kB/s' 1600 246 9 $C.Muted $font

    Add-Panel $Canvas 1580 292 300 186 $C $C.Magenta
    Add-Text $Canvas $C.TasksTitle 1600 306 9 $C.Cyan $font
    $saved = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Rainmeter\Skins\WinTheme\@Resources\Tasks.inc'
    if (-not (Test-Path -LiteralPath $saved)) { $saved = Join-Path $Root 'theme\skins\WinTheme\@Resources\Tasks.inc' }
    $lines = @(Get-Content -LiteralPath $saved)
    for ($i = 1; $i -le 5; $i++) {
        $task = [string]($lines -match "^Task$i=" | Select-Object -First 1) -replace "^Task$i=", ''
        $y = 338 + 26 * ($i - 1)
        Add-Box $Canvas 1601 ($y + 4) 10 10 '0,0,0,1' 5 $C.Magenta
        if ($task) { Add-Text $Canvas $task 1620 $y 10 $C.TextColor $font }
        else { Add-Text $Canvas '+ adicionar' 1620 $y 10 $C.Muted $font }
    }

    Add-Panel $Canvas 1620 936 260 104 $C $C.Amber
    Add-Text $Canvas 'ENERGIA' 1640 948 9 $C.Cyan $font
    $x = 1636
    foreach ($code in 0xE72E, 0xE708, 0xE777, 0xE7E8) {
        Add-Box $Canvas $x 980 52 46 '255,255,255,16' 10
        Add-Text $Canvas ([string][char]$code) ($x + 26) 992 15 $C.TextColor 'Segoe MDL2 Assets' 'Center'
        $x += 58
    }
}

# procurar os apps leva cerca de 1 s: roda em segundo plano para a janela nao travar
function Start-DockLoad {
    $runspace = [runspacefactory]::CreateRunspace()
    $runspace.ApartmentState = 'STA'
    $runspace.Open()
    $script:dockJob = [powershell]::Create()
    $script:dockJob.Runspace = $runspace
    $null = $script:dockJob.AddScript({ param($file) . $file
        foreach ($app in Get-DockApps) { try { Get-ShellBitmap $app.Target 80 } catch { } } }).AddArgument((Join-Path $PSScriptRoot 'dock.ps1'))
    $script:dockResult = $script:dockJob.BeginInvoke()
    $script:dockTimer = New-Object Windows.Threading.DispatcherTimer
    $script:dockTimer.Interval = [TimeSpan]::FromMilliseconds(100)
    $script:dockTimer.Add_Tick({
        if (-not $script:dockResult.IsCompleted) { return }
        $script:dockTimer.Stop()
        try { $script:dockItems = @($script:dockJob.EndInvoke($script:dockResult)) } catch { $script:dockItems = @() }
        $script:dockJob.Runspace.Dispose(); $script:dockJob.Dispose()
        Update-Overlay
        Start-Enter $ui.Overlay 0 300
    })
    $script:dockTimer.Start()
}

function Add-Dock($Canvas, $Palette) {
    if ($null -eq $script:dockItems) { return }   # ainda carregando
    # mesmas medidas do dock (winbar.ps1)
    $count = $script:dockItems.Count
    $width = 94 + 48 * $count + 9 + 96 + 9 + 126 + 9 + 88
    $left = (1920 - $width) / 2; $top = 1010
    Add-Box $Canvas $left $top $width 62 $Palette.Panel 18 $Palette.Border

    Add-Box $Canvas ($left + 12) ($top + 11) 40 40 $Palette.Accent 9
    foreach ($pos in @(@(23, 22), @(33, 22), @(23, 32), @(33, 32))) { Add-Box $Canvas ($left + $pos[0]) ($top + $pos[1]) 8 8 '20,20,28' }

    Add-Text $Canvas ([string][char]0xE721) ($left + 75) ($top + 23) 12 $Palette.Text 'Segoe MDL2 Assets' 'Center'

    $x = $left + 94
    foreach ($bitmap in $script:dockItems) {
        $icon = New-Object Windows.Controls.Image
        $icon.Source = $bitmap; $icon.Width = 40; $icon.Height = 40
        [Windows.Controls.Canvas]::SetLeft($icon, $x); [Windows.Controls.Canvas]::SetTop($icon, $top + 11)
        [void]$Canvas.Children.Add($icon)
        $x += 48
    }
    foreach ($group in @(@(0xE892, 0xE768, 0xE893), @(0xE70E, 0xE701, 0xE767, 0xE83F))) {
        Add-Box $Canvas $x ($top + 16) 1 30 $Palette.Border
        $x += 9
        foreach ($code in $group) {
            Add-Text $Canvas ([string][char]$code) ($x + 15) ($top + 23) 12 $Palette.Text 'Segoe MDL2 Assets' 'Center'
            $x += 30
        }
        $x += 6
    }
    Add-Box $Canvas $x ($top + 16) 1 30 $Palette.Border
    $x += 9
    Add-Text $Canvas (Get-Date -Format 'HH:mm') ($x + 74) ($top + 11) 12 $Palette.Text 'Segoe UI' 'Right'
    Add-Text $Canvas (Get-Date -Format 'dd/MM/yyyy') ($x + 74) ($top + 33) 9 $Palette.Accent 'Segoe UI' 'Right'
}

# desenho simplificado do notch de cada perfil, com dados de exemplo
function Add-Notch($Canvas, [string]$Name, $Palette) {
    $width, $height = switch ($Name) { 'leve' { 230, 34 } 'completo' { 520, 52 } default { 380, 42 } }
    $left = (1920 - $width) / 2
    $pill = New-Object Windows.Controls.Border
    $pill.Width = $width; $pill.Height = $height
    $pill.CornerRadius = New-Object Windows.CornerRadius 0, 0, 20, 20
    $pill.Background = ConvertTo-Brush '6,6,8'
    [Windows.Controls.Canvas]::SetLeft($pill, $left); [Windows.Controls.Canvas]::SetTop($pill, 0)
    [void]$Canvas.Children.Add($pill)

    $white = '244,244,245'; $muted = '142,142,151'
    if ($Name -eq 'leve') {
        Add-Box $Canvas ($left + 20) 13 8 8 $Palette.Accent 4
        Add-Text $Canvas (Get-Date -Format 'HH:mm') 960 7 11 $white 'Segoe UI' 'Center'
        return
    }
    $middle = $height / 2
    Add-Box $Canvas ($left + 16) ($middle - 13) 26 26 $Palette.Accent 7
    Add-Text $Canvas ([string][char]0xE8D6) ($left + 29) ($middle - 8) 11 '20,20,28' 'Segoe MDL2 Assets' 'Center'
    Add-Text $Canvas 'Faixa de exemplo' ($left + 52) ($middle - 10) 11 $white 'Segoe UI'
    # barras do equalizador, no canto direito
    $x = $left + $width - 44
    foreach ($bar in 10, 18, 13, 22, 8) {
        Add-Box $Canvas $x ($middle - $bar / 2) 3 $bar $Palette.Accent 1
        $x += 6
    }
    if ($Name -eq 'completo') {
        $x = $left + 270
        foreach ($code in 0xE720, 0xE7F6, 0xE717) {
            Add-Box $Canvas $x ($middle - 15) 30 30 '255,255,255,22' 15
            Add-Text $Canvas ([string][char]$code) ($x + 15) ($middle - 8) 11 $white 'Segoe MDL2 Assets' 'Center'
            $x += 38
        }
        Add-Text $Canvas "24$([char]0x00B0)" ($left + 410) ($middle - 10) 11 $muted 'Segoe UI'
    }
}

function Update-Overlay {
    # no modo "so o tema" nenhum notch e instalado
    $notch = if ($ui.ModeTheme.IsChecked) { '' } elseif ($ui.Leve.IsChecked) { 'leve' }
        elseif ($ui.Completo.IsChecked) { 'completo' } else { 'medio' }
    # nada mudou: nao redesenha (a troca de etapa fica lisa)
    $key = "$notch|$script:theme|$script:wallpaper|$($ui.UseDock.IsChecked)|$($ui.City.Text)|$($null -ne $script:dockItems)|$(Get-Date -Format HH:mm)"
    if ($ui.Overlay.Child -and $key -eq $script:overlayKey) { return }
    $script:overlayKey = $key
    $ui.Overlay.Child = $null
    $file = if ($script:wallpaper) { $script:wallpaper } else { Get-TemplateImage }
    try { $palette = Get-WallpaperPalette $file } catch { $palette = Get-WallpaperPalette (Get-TemplateImage) }

    $canvas = New-Object Windows.Controls.Canvas
    $canvas.Width = 1920; $canvas.Height = 1080
    $inc = Join-Path $Root "theme\$script:theme\theme.inc"
    $custom = if ($script:wallpaper) { $palette } else { $null }
    Add-Widgets $canvas (Get-WidgetColors $inc $custom)
    if ($ui.UseDock.IsChecked) { Add-Dock $canvas $palette }
    if ($notch) { Add-Notch $canvas $notch $palette }
    $ui.Overlay.Child = $canvas
}

function Get-TemplateImage {
    $file = Join-Path $Root "theme\$script:theme\video.png"
    if (-not (Test-Path $file)) { $file = Join-Path $Root "theme\$script:theme\wallpaper.png" }
    $file
}
