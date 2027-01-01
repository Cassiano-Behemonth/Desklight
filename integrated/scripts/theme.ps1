[CmdletBinding()]
param(
    [ValidateSet('neon', 'feudal')]
    [string]$Name = 'neon',
    [string]$City,
    [string]$CityData,   # "lat|lon|rotulo" (escolha ja feita na janela)
    [string]$Wallpaper,   # arquivo proprio (video, gif ou imagem); vazio = modelo do tema
    [switch]$Revert,
    [switch]$NoDock,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

$ThemeSrc = Join-Path (Split-Path -Parent $PSScriptRoot) 'theme'
$DataDir = Join-Path $env:APPDATA 'win-setup-leve'
$BackupFile = Join-Path $DataDir 'theme-backup.json'
# Fora de DataDir de proposito: o wallpaper original sobrevive a desinstalacao
$KeepDir = Join-Path ([Environment]::GetFolderPath('MyPictures')) 'win-setup-leve'
$DocsDir = [Environment]::GetFolderPath('MyDocuments')
if (-not $DocsDir) { $DocsDir = Join-Path $env:USERPROFILE 'Documents' }
$SkinRoot = Join-Path $DocsDir 'Rainmeter\Skins'
$SkinDst = Join-Path $SkinRoot 'WinTheme'
$RmExe = 'C:\Program Files\Rainmeter\Rainmeter.exe'
$DeskKey = 'HKCU:\Control Panel\Desktop'
$TaskbarLnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'win-setup-leve-barra.lnk'
$RainmeterLnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'win-setup-leve-rainmeter.lnk'
$TaskbarScript = Join-Path $DataDir 'winbar.ps1'
$DockData = Join-Path $DataDir 'dock'
$CityFile = Join-Path $DataDir 'city.txt'
$TtbBackup = Join-Path $DataDir 'translucenttb.backup.json'
$TtbPaused = Join-Path $DataDir 'translucenttb.pausado.txt'
$SearchKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'
$SearchBackup = Join-Path $DataDir 'caixa-de-pesquisa.txt'

Add-Type -Namespace Win32 -Name Shell -MemberDefinition @'
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool SystemParametersInfo(uint a, uint b, string c, uint d);
[StructLayout(LayoutKind.Sequential)] public struct APPBARDATA { public int cbSize; public IntPtr hWnd; public int uCallbackMessage; public int uEdge; public int left, top, right, bottom; public IntPtr lParam; }
[DllImport("shell32.dll")] public static extern IntPtr SHAppBarMessage(int msg, ref APPBARDATA data);
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string cls, IntPtr title);
[DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int index);
[DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int index, int value);
[DllImport("user32.dll")] public static extern bool SetLayeredWindowAttributes(IntPtr h, uint key, byte alpha, uint flags);
'@

# ---------- Wallpaper do Windows ----------
function Set-Wallpaper([string]$Path, [string]$Style, [string]$Tile) {
    Set-ItemProperty $DeskKey -Name WallpaperStyle -Value $Style
    Set-ItemProperty $DeskKey -Name TileWallpaper -Value $Tile
    # SPI_SETDESKWALLPAPER = 0x14 ; grava no perfil e avisa o Explorer = 3
    [void][Win32.Shell]::SystemParametersInfo(0x14, 0, $Path, 3)
}

# Copia a imagem em si: o caminho salvo no registro pode nao existir mais
# (ex.: Area de Trabalho movida para fora do OneDrive). Nesse caso usa o cache do Windows.
function Save-OriginalImage([string]$RegistryPath) {
    $source = $RegistryPath
    if (-not $source -or -not (Test-Path -LiteralPath $source)) {
        $source = Join-Path $env:APPDATA 'Microsoft\Windows\Themes\TranscodedWallpaper'
    }
    if (-not (Test-Path -LiteralPath $source)) { return '' }
    $ext = [IO.Path]::GetExtension($source)
    if (-not $ext) { $ext = '.jpg' }
    New-Item -ItemType Directory -Force -Path $KeepDir | Out-Null
    $copy = Join-Path $KeepDir "wallpaper-original$ext"
    Copy-Item -LiteralPath $source -Destination $copy -Force
    return $copy
}

. (Join-Path $PSScriptRoot 'lib.ps1')
$VideoTypes = '.mp4', '.webm', '.mkv', '.mov', '.avi', '.gif'

function Invoke-Lively($Lively, [string]$Arguments) {
    Start-Process -FilePath $Lively.Exe -ArgumentList $Arguments
    Start-Sleep -Seconds 3
}

# A versao da Store enxerga a pasta dela como %LOCALAPPDATA%\Lively Wallpaper
function ConvertTo-RealLivelyPath($Lively, [string]$Path) {
    $virtual = Join-Path $env:LOCALAPPDATA 'Lively Wallpaper'
    if ($Path.StartsWith($virtual, [StringComparison]::OrdinalIgnoreCase)) { return $Lively.Data + $Path.Substring($virtual.Length) }
    return $Path
}

function Get-LivelyLayout($Lively) {
    $file = Join-Path $Lively.Data 'WallpaperLayout.json'
    if (-not (Get-Process -Name 'Lively' -ErrorAction SilentlyContinue) -or -not (Test-Path $file)) { return }
    foreach ($entry in (Get-Content $file -Raw -Encoding UTF8 | ConvertFrom-Json)) {
        [PSCustomObject]@{ Path = [string]$entry.LivelyInfoPath; Monitor = [int]$entry.LivelyScreen.Index }
    }
}

# Fecha os nossos wallpapers (o Lively segura o video enquanto toca)
function Close-OurLively($Lively) {
    foreach ($item in @(Get-LivelyLayout $Lively)) {
        if ($item.Path -like '*wsl-theme-*') { Invoke-Lively $Lively "closewp --monitor $($item.Monitor)" }
    }
}

function Set-LivelyVideo($Lively, [string]$Video, [string]$Title) {
    Close-OurLively $Lively
    $folder = 'wsl-theme-video'
    $dst = Join-Path $Lively.Data "Library\wallpapers\$folder"
    New-Item -ItemType Directory -Force -Path $dst | Out-Null
    Get-ChildItem $dst -File | Remove-Item -Force
    $main = 'video' + [IO.Path]::GetExtension($Video).ToLowerInvariant()
    $link = Join-Path $dst $main
    # hardlink evita duplicar o video no disco
    try { New-Item -ItemType HardLink -Path $link -Target $Video -ErrorAction Stop | Out-Null } catch { Copy-Item -LiteralPath $Video $link -Force }
    Copy-Item (Get-StaticWallpaper $Name) (Join-Path $dst 'thumbnail.png') -Force
    [ordered]@{
        AppVersion = '2.0.0.0'; Title = $Title; Thumbnail = 'thumbnail.png'; Preview = 'thumbnail.png'
        Desc = 'Setup Windows'; Type = 7; FileName = $main; IsAbsolutePath = $false
    } | ConvertTo-Json | Set-Content (Join-Path $dst 'LivelyInfo.json') -Encoding UTF8
    $virtual = Join-Path $env:LOCALAPPDATA "Lively Wallpaper\Library\wallpapers\$folder"
    Invoke-Lively $Lively "setwp --file `"$virtual`""
}

function Get-StaticWallpaper([string]$ThemeName) {
    $frame = Join-Path $ThemeSrc "$ThemeName\video.png"
    if (Test-Path $frame) { return $frame }
    return Join-Path $ThemeSrc "$ThemeName\wallpaper.png"
}

# ---------- Barra de tarefas ----------
function Get-TaskbarAutoHide {
    $d = New-Object Win32.Shell+APPBARDATA
    $d.cbSize = [Runtime.InteropServices.Marshal]::SizeOf($d)
    return ([Win32.Shell]::SHAppBarMessage(4, [ref]$d).ToInt64() -band 1) -eq 1   # ABM_GETSTATE
}

function Set-TaskbarAutoHide([bool]$On) {
    $d = New-Object Win32.Shell+APPBARDATA
    $d.cbSize = [Runtime.InteropServices.Marshal]::SizeOf($d)
    $d.lParam = [IntPtr]$(if ($On) { 1 } else { 2 })
    [void][Win32.Shell]::SHAppBarMessage(10, [ref]$d)   # ABM_SETSTATE
}

# Rainmeter instalado em silencio nao abre com o Windows: sem isto, a barra ficaria oculta e sem dock
function Enable-RainmeterStartup {
    $run = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'Rainmeter' -ErrorAction SilentlyContinue
    $others = foreach ($folder in 'Startup', 'CommonStartup') { Join-Path ([Environment]::GetFolderPath($folder)) 'Rainmeter.lnk' }
    if ($run -or ($others | Where-Object { Test-Path $_ })) { return }
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($RainmeterLnk)
    $shortcut.TargetPath = $RmExe
    $shortcut.Save()
}

# Desfaz a transparencia que o winbar.ps1 poe na barra (GWL_EXSTYLE = -20, WS_EX_LAYERED = 0x80000)
function Show-Taskbar {
    foreach ($class in 'Shell_TrayWnd', 'Shell_SecondaryTrayWnd') {
        $h = [IntPtr]::Zero
        while (($h = [Win32.Shell]::FindWindowEx([IntPtr]::Zero, $h, $class, [IntPtr]::Zero)) -ne [IntPtr]::Zero) {
            $style = [Win32.Shell]::GetWindowLong($h, -20)
            if (-not ($style -band 0x80000)) { continue }
            [void][Win32.Shell]::SetLayeredWindowAttributes($h, 0, 255, 2)
            [void][Win32.Shell]::SetWindowLong($h, -20, ($style -band -bnot 0x80000))
        }
    }
}

# Com a caixa de pesquisa na barra, a busca do Windows usa aquele campo, que ficaria embaixo do dock.
# Desligada (0), a janela da busca traz o proprio campo.
function Hide-SearchBox {
    if (-not (Test-Path $SearchKey)) { return }
    $mode = (Get-ItemProperty $SearchKey -Name SearchboxTaskbarMode -ErrorAction SilentlyContinue).SearchboxTaskbarMode
    if (-not (Test-Path $SearchBackup)) { Set-Content $SearchBackup "$mode" }   # vazio = nao definido
    Set-ItemProperty $SearchKey -Name SearchboxTaskbarMode -Value 0 -Type DWord
}

function Restore-SearchBox {
    if (-not (Test-Path $SearchBackup)) { return }
    $mode = "$(Get-Content $SearchBackup)".Trim()
    if ($mode) { Set-ItemProperty $SearchKey -Name SearchboxTaskbarMode -Value ([int]$mode) -Type DWord }
    else { Remove-ItemProperty $SearchKey -Name SearchboxTaskbarMode -ErrorAction SilentlyContinue }
    Remove-Item $SearchBackup -Force
}

function Stop-TaskbarHider {
    if (Test-Path $TaskbarLnk) { Remove-Item $TaskbarLnk -Force }
    # o evento some quando o dock termina (espera ate 3 s)
    $handle = $null
    for ($i = 0; $i -lt 30 -and [Threading.EventWaitHandle]::TryOpenExisting('win-setup-leve-taskbar-stop', [ref]$handle); $i++) {
        [void]$handle.Set()
        $handle.Dispose()
        Start-Sleep -Milliseconds 100
    }
    Show-Taskbar   # o dock encerrado a forca nao devolve a barra
    Restore-SearchBox
}

# Dock proprio: tambem deixa a barra invisivel (a auto-ocultacao nao segura a tecla Windows)
function Start-TaskbarHider {
    Copy-Item (Join-Path $PSScriptRoot 'winbar.ps1') $TaskbarScript -Force
    Copy-Item (Join-Path $PSScriptRoot 'dock.ps1') (Join-Path $DataDir 'dock.ps1') -Force
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($TaskbarLnk)
    # via conhost: direto no powershell.exe, o Windows Terminal abriria uma janela que fica na tela
    $powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $shortcut.TargetPath = Join-Path $env:SystemRoot 'System32\conhost.exe'
    $shortcut.Arguments = "`"$powershell`" -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$TaskbarScript`""
    $shortcut.WindowStyle = 7   # minimizado
    $shortcut.Save()
    Hide-SearchBox
    Start-Process -FilePath $TaskbarLnk
}

# ---------- TranslucentTB (pinta a barra original do Windows) ----------
function Get-TtbSettings {
    $pkg = Get-AppxPackage -Name '*TranslucentTB*' -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $pkg) { return $null }
    $file = Join-Path $env:LOCALAPPDATA "Packages\$($pkg.PackageFamilyName)\RoamingState\settings.json"
    $startup = "HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData\$($pkg.PackageFamilyName)\TranslucentTB"
    return [PSCustomObject]@{ File = $file; Family = $pkg.PackageFamilyName; Startup = $startup }
}

function Start-Ttb($Ttb) {
    if (Get-Process -Name 'TranslucentTB' -ErrorAction SilentlyContinue) { return }
    Start-Process explorer.exe -ArgumentList "shell:AppsFolder\$($Ttb.Family)!TranslucentTB"
    for ($i = 0; $i -lt 50 -and -not (Get-Process -Name 'TranslucentTB' -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 100 }
}

# Com o dock a barra fica invisivel, entao o TranslucentTB so ocuparia memoria:
# fecha e tira do inicio do Windows (State: 2 = ligado, 1 = desligado pelo usuario)
function Suspend-Ttb {
    $ttb = Get-TtbSettings
    if (-not $ttb) { return }
    $running = Get-Process -Name 'TranslucentTB' -ErrorAction SilentlyContinue
    $state = (Get-ItemProperty $ttb.Startup -Name State -ErrorAction SilentlyContinue).State
    if (-not $running -and $state -ne 2) { return }
    if (-not (Test-Path $TtbPaused)) { Set-Content $TtbPaused "$state" }
    if ($state -eq 2) { Set-ItemProperty $ttb.Startup -Name State -Value 1 }
    if ($running) { $running | Stop-Process -Force }
    Write-Host "  TranslucentTB pausado (o dock ja esconde a barra)." -ForegroundColor Green
}

# So religa o que o Suspend-Ttb desligou
function Resume-Ttb {
    if (-not (Test-Path $TtbPaused)) { return }
    $ttb = Get-TtbSettings
    if ($ttb) {
        if ("$(Get-Content $TtbPaused)".Trim() -eq '2') { Set-ItemProperty $ttb.Startup -Name State -Value 2 }
        Start-Ttb $ttb
    }
    Remove-Item $TtbPaused -Force
}

function Set-TaskbarColor([string]$Hex) {
    $ttb = Get-TtbSettings
    if (-not $ttb -or -not (Test-Path $ttb.File)) {
        Write-Host "  TranslucentTB nao encontrado (ou nunca aberto): barra sem cor do tema." -ForegroundColor DarkYellow
        return
    }
    if (-not (Test-Path $TtbBackup)) { Copy-Item $ttb.File $TtbBackup -Force }
    $text = (Get-Content $ttb.File -Raw -Encoding UTF8) -replace '(?m)^\s*//.*$', ''
    $json = $text | ConvertFrom-Json
    foreach ($section in 'desktop_appearance', 'visible_window_appearance', 'maximized_window_appearance') {
        $json.$section.accent = 'acrylic'
        $json.$section.color = "#$Hex"
        if ($section -ne 'desktop_appearance') { $json.$section.enabled = $true }
    }
    [IO.File]::WriteAllText($ttb.File, ($json | ConvertTo-Json -Depth 8))   # sem BOM
    Start-Ttb $ttb
    Write-Host "  Barra do Windows pintada com a cor do tema." -ForegroundColor Green
}

function Restore-TaskbarColor {
    $ttb = Get-TtbSettings
    if ($ttb -and (Test-Path $TtbBackup)) { Copy-Item $TtbBackup $ttb.File -Force }
    if (Test-Path $TtbBackup) { Remove-Item $TtbBackup -Force }
}

# ---------- Clima ----------
# A cidade so e enviada ao Open-Meteo (HTTPS) se voce informar uma
function Find-City([string]$Name) {
    try {
        $url = 'https://geocoding-api.open-meteo.com/v1/search?count=5&language=pt&name=' + [Uri]::EscapeDataString($Name)
        $reply = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 15
        $hits = @(([Text.Encoding]::UTF8.GetString($reply.RawContentStream.ToArray()) | ConvertFrom-Json).results | Where-Object { $_ })
    } catch {
        Write-Warning "Nao foi possivel consultar a cidade: $($_.Exception.Message)"
        return ''
    }
    if ($hits.Count -eq 0) { Write-Warning "Cidade '$Name' nao encontrada."; return '' }
    $pick = 0
    if ($hits.Count -gt 1) {
        Write-Host "  Varias cidades com esse nome:"
        for ($i = 0; $i -lt $hits.Count; $i++) {
            Write-Host "   [$($i + 1)] $($hits[$i].name), $($hits[$i].admin1) - $($hits[$i].country)"
        }
        try { $answer = Read-Host "  Qual? (Enter = 1)" } catch { $answer = '' }
        if ($answer -match '^[1-5]$' -and [int]$answer -le $hits.Count) { $pick = [int]$answer - 1 }
    }
    $hit = $hits[$pick]
    $culture = [Globalization.CultureInfo]::InvariantCulture
    $label = (@($hit.name, $hit.admin1) | Where-Object { $_ }) -join ', '
    if ($hit.country_code) { $label += " - $($hit.country_code)" }
    return "$($hit.latitude.ToString($culture))|$($hit.longitude.ToString($culture))|$label"
}

function Set-Weather([string]$ResourceDir) {
    $data = $CityData
    if (-not $data -and $City) { $data = Find-City $City }
    if (-not $data -and (Test-Path $CityFile)) {
        $data = (Get-Content $CityFile -Raw -Encoding UTF8).Trim()
        if ($data -and $data -notmatch '\|') { $data = Find-City $data }
    }
    $parts = "$data" -split '\|', 3
    if ($parts.Count -ne 3) {
        Write-Host "  Clima sem cidade: clique em 'Definir cidade' no relogio." -ForegroundColor DarkYellow
        return
    }
    Set-Content $CityFile $data -Encoding UTF8
    @('[Variables]', 'WeatherOff=0', "Lat=$($parts[0])", "Lon=$($parts[1])", "CityName=$($parts[2])") |
        Set-Content (Join-Path $ResourceDir 'Weather.inc') -Encoding Unicode
    Write-Host "  Clima: $($parts[2])" -ForegroundColor Green
}

# ---------- Rainmeter ----------
function Send-Bang([string[]]$BangArgs) {
    & $RmExe @BangArgs
    Start-Sleep -Milliseconds 400
}

function Remove-Skins {
    $running = (Test-Path $RmExe) -and (Get-Process Rainmeter -ErrorAction SilentlyContinue)
    foreach ($folder in 'WinTheme', 'NeonCity') {   # NeonCity = nome usado pela versao anterior
        $path = Join-Path $SkinRoot $folder
        if (-not (Test-Path $path)) { continue }
        if ($running) {
            foreach ($w in 'Clock', 'System', 'Tasks', 'Power', 'Dock', 'Bar') { Send-Bang @('!DeactivateConfig', "$folder\$w") }
        }
        Remove-Item $path -Recurse -Force
    }
}

# ---------- Reverter ----------
if ($Revert) {
    Write-Host "`n--> Removendo o tema" -ForegroundColor Yellow
    if ($DryRun) {
        Write-Host "  [DryRun] Restaurar a barra de tarefas, remover widgets e restaurar o wallpaper anterior (imagem)" -ForegroundColor DarkGray
        return
    }
    $backup = if (Test-Path $BackupFile) { Get-Content $BackupFile -Raw -Encoding UTF8 | ConvertFrom-Json } else { $null }

    # lembra a cidade escolhida no widget para a proxima vez
    $weather = Join-Path $SkinDst '@Resources\Weather.inc'
    if (Test-Path -LiteralPath $weather) {
        $values = @{}
        Get-Content -LiteralPath $weather | ForEach-Object { $k, $v = $_ -split '=', 2; if ($v) { $values[$k] = $v } }
        if ($values.WeatherOff -eq '0') {
            New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
            Set-Content $CityFile "$($values.Lat)|$($values.Lon)|$($values.CityName)" -Encoding UTF8
        }
    }
    Stop-TaskbarHider
    Restore-TaskbarColor
    Resume-Ttb
    if ($backup) { Set-TaskbarAutoHide ([bool]$backup.TaskbarAutoHide) }
    elseif (Test-Path $DockData) { Set-TaskbarAutoHide $false }
    if (Test-Path $RainmeterLnk) { Remove-Item $RainmeterLnk -Force }
    Remove-Skins
    $lively = Get-Lively
    if ($lively) { Close-OurLively $lively }

    if ($backup) {
        $image = [string]$backup.Wallpaper
        if (-not $image -or -not (Test-Path -LiteralPath $image)) { $image = [string]$backup.Copy }
        if ($image) {
            Set-Wallpaper $image $backup.Style $backup.Tile
            Write-Host "  Wallpaper do Windows restaurado: $image" -ForegroundColor Green
        } else {
            Write-Warning "Nao havia imagem de wallpaper para restaurar."
        }
        if ($lively) {
            foreach ($item in @($backup.Lively)) {
                if ($item -and (Test-Path -LiteralPath (ConvertTo-RealLivelyPath $lively $item.Path))) {
                    Invoke-Lively $lively "setwp --file `"$($item.Path)`" --monitor $($item.Monitor)"
                    Write-Host "  Wallpaper do Lively restaurado (monitor $($item.Monitor))." -ForegroundColor Green
                }
            }
        }
        Remove-Item $BackupFile -Force
    } else {
        Write-Host "  Sem backup do tema: wallpaper mantido como esta." -ForegroundColor DarkYellow
    }
    foreach ($item in $TaskbarScript, (Join-Path $DataDir 'dock.ps1'), (Join-Path $DataDir 'winbar.log'), $DockData) {
        if (Test-Path $item) { Remove-Item $item -Recurse -Force }
    }
    return
}

# ---------- Aplicar ----------
Write-Host "`n--> Aplicando tema $Name" -ForegroundColor Yellow
if ($DryRun) {
    Write-Host "  [DryRun] Salvar estado atual, aplicar o wallpaper, ativar widgets e o dock (esconde a barra) e pintar a barra do Windows" -ForegroundColor DarkGray
    return
}

New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
if ($Wallpaper -and -not (Test-Path -LiteralPath $Wallpaper)) { throw "Wallpaper nao encontrado: $Wallpaper" }
$lively = Get-Lively

# Guarda o estado original uma unica vez (trocar de tema nao sobrescreve)
if (-not (Test-Path $BackupFile)) {
    $desk = Get-ItemProperty $DeskKey
    [ordered]@{
        Wallpaper       = [string]$desk.WallPaper
        Copy            = Save-OriginalImage ([string]$desk.WallPaper)
        Style           = [string]$desk.WallpaperStyle
        Tile            = [string]$desk.TileWallpaper
        TaskbarAutoHide = [bool](Get-TaskbarAutoHide)
        Lively          = @(if ($lively) { Get-LivelyLayout $lively | Where-Object { $_.Path -notlike '*wsl-theme-*' } })
    } | ConvertTo-Json -Depth 4 | Set-Content $BackupFile -Encoding UTF8
}

# Wallpaper: arquivo escolhido ou modelo do tema
$source = $Wallpaper
$template = Join-Path $ThemeSrc "$Name\video.mp4"
if (-not $source -and $lively -and (Test-Path $template)) { $source = $template }
$animated = $source -and ($VideoTypes -contains [IO.Path]::GetExtension($source).ToLowerInvariant())

$image = if ($source -and -not $animated) { $source } else { Get-StaticWallpaper $Name }
$wall = Join-Path $DataDir ("tema-$Name" + [IO.Path]::GetExtension($image))
Copy-Item -LiteralPath $image $wall -Force
Set-Wallpaper $wall '10' '0'   # 10 = Preencher

if ($animated -and $lively) {
    Set-LivelyVideo $lively (Resolve-Path -LiteralPath $source).Path "Tema $Name"
    Write-Host "  Wallpaper animado enviado ao Lively." -ForegroundColor Green
} elseif ($animated) {
    Write-Warning "Video precisa do Lively Wallpaper (Microsoft Store). Ficou a imagem do tema."
} else {
    # imagem parada: fecha o wallpaper do Lively para ela aparecer (volta em 'remover tema')
    if ($lively -and (Get-Process -Name 'Lively' -ErrorAction SilentlyContinue)) { Invoke-Lively $lively 'closewp --monitor -1' }
    Write-Host "  Wallpaper aplicado." -ForegroundColor Green
}

if (-not (Test-Path $RmExe)) {
    Write-Host "  Rainmeter nao instalado: widgets pulados (a barra do Windows foi mantida)." -ForegroundColor DarkYellow
    # o Rainmeter pode ter sido removido por fora depois de o dock esconder a barra
    Stop-TaskbarHider
    Resume-Ttb
    Set-TaskbarAutoHide ([bool](Get-Content $BackupFile -Raw -Encoding UTF8 | ConvertFrom-Json).TaskbarAutoHide)
    if (Test-Path $RainmeterLnk) { Remove-Item $RainmeterLnk -Force }
    return
}
# Copia as skins preservando tarefas e cidade editadas no proprio widget
$res = Join-Path $SkinDst '@Resources'
$saved = @{}
foreach ($file in 'Tasks.inc', 'Weather.inc') {
    $path = Join-Path $res $file
    if (Test-Path -LiteralPath $path) { $saved[$file] = @(Get-Content -LiteralPath $path) }
}
Remove-Skins
New-Item -ItemType Directory -Force -Path $SkinRoot | Out-Null
Copy-Item (Join-Path $ThemeSrc 'skins\WinTheme') $SkinDst -Recurse -Force
Copy-Item (Join-Path $ThemeSrc "$Name\theme.inc") (Join-Path $res 'Theme.inc') -Force
if ($Wallpaper) {
    try {
        . (Join-Path $PSScriptRoot 'dock.ps1')
        $inc = Join-Path $res 'Theme.inc'
        $colors = Get-WidgetColors $inc (Get-WallpaperPalette $Wallpaper)
        Set-Content -LiteralPath $inc -Value (@('[Variables]') + @($colors.Keys | ForEach-Object { "$_=$($colors[$_])" })) -Encoding Unicode
    } catch {
        Write-Warning "Nao foi possivel tirar as cores do wallpaper: $($_.Exception.Message)"
    }
}
foreach ($file in $saved.Keys) {
    $lines = $saved[$file]
    if ($file -eq 'Tasks.inc') {
        $lines += @(1..5 | Where-Object { -not ($lines -match "^Done$_=") } | ForEach-Object { "Done$_=0" })
    }
    if ($file -eq 'Weather.inc' -and ($lines -contains 'WeatherOff=1')) { continue }
    Set-Content -LiteralPath (Join-Path $res $file) -Value $lines -Encoding Unicode
}
if ($City -or $CityData -or -not $saved.ContainsKey('Weather.inc')) { Set-Weather $res }

# So abre o Rainmeter depois das skins no lugar (evita o aviso "nao ha skins disponiveis")
if (-not (Get-Process Rainmeter -ErrorAction SilentlyContinue)) {
    Start-Process $RmExe
    Start-Sleep -Seconds 4
}

Send-Bang @('!RefreshApp')
Start-Sleep -Seconds 2
foreach ($s in 'illustro\Clock', 'illustro\Disk', 'illustro\System', 'illustro\Welcome') {
    Send-Bang @('!DeactivateConfig', $s)   # skins de exemplo que vem com o Rainmeter
}
foreach ($w in 'Clock', 'System', 'Tasks', 'Power') { Send-Bang @('!ActivateConfig', "WinTheme\$w", "$w.ini") }
Write-Host "  Widgets ativados." -ForegroundColor Green
Enable-RainmeterStartup
# Rainmeter recem-instalado abre skins de exemplo por cima do tema; a Welcome ativa indica isso
$rmIni = Join-Path $env:APPDATA 'Rainmeter\Rainmeter.ini'
if ((Test-Path $rmIni) -and ((Get-Content $rmIni -Raw) -match '\[illustro\\Welcome\]\s+Active=[1-9]')) {
    foreach ($skin in 'Clock', 'Disk', 'System', 'Welcome') { & $RmExe '!DeactivateConfig' "illustro\$skin" }
}

# Dock com as cores do wallpaper em uso (arquivo proprio ou modelo)
Send-Bang @('!DeactivateConfig', 'WinTheme\Dock')
$oldSkin = Join-Path $SkinDst 'Dock'
if (Test-Path $oldSkin) { Remove-Item $oldSkin -Recurse -Force }
$dock = $false
if (-not $NoDock) {
    try {
        . (Join-Path $PSScriptRoot 'dock.ps1')
        $colorsFrom = if ($source) { $source } else { $image }
        try { $palette = Get-WallpaperPalette $colorsFrom } catch { $palette = Get-WallpaperPalette $image }
        Write-DockData $DockData $palette
        Send-Bang @('!RefreshApp')
        Start-Sleep -Seconds 2
        $dock = $true
        Write-Host "  Dock ativado." -ForegroundColor Green
    } catch {
        Write-Warning "Nao foi possivel criar o dock: $($_.Exception.Message)"
    }
}

# Com o dock, a barra fica oculta automaticamente; sem ele, volta o ajuste original
Stop-TaskbarHider
if (Test-Path $TaskbarScript) { Remove-Item $TaskbarScript -Force }
$b = Get-Content $BackupFile -Raw -Encoding UTF8 | ConvertFrom-Json
Set-TaskbarAutoHide ($dock -or [bool]$b.TaskbarAutoHide)
if ($dock) {
    Start-TaskbarHider
    Suspend-Ttb
} else {
    $line = Get-Content -LiteralPath (Join-Path $res 'Theme.inc') | Where-Object { $_ -match '^TaskbarColor=([0-9A-Fa-f]{8})' } | Select-Object -First 1
    if ($line) { Set-TaskbarColor ($line -split '=')[1].Trim() }
    Resume-Ttb
}
