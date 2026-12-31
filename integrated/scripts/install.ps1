[CmdletBinding()]
param(
    [ValidateSet('leve', 'medio', 'completo')]
    [string]$Profile,
    [switch]$All,
    [switch]$CrestSmall,
    [switch]$Crest,
    [switch]$VNotch,
    [switch]$Rainmeter,
    [switch]$Skins,
    [switch]$TranslucentTB,
    [switch]$CrestStartup,
    [switch]$NoLaunch,
    [switch]$Theme,
    [switch]$NoTheme,
    [switch]$NoDock,
    [ValidateSet('neon', 'feudal')]
    [string]$ThemeName = 'neon',
    [string]$City,
    [string]$CityData,
    [string]$Wallpaper,
    [switch]$Lively,
    [ValidatePattern('^#?[0-9A-Fa-f]{6}$')]
    [string]$AccentColor,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot 'lib.ps1')

# Se -All for usado sem -Profile, mantem compatibilidade com o perfil medio (Crest standalone)
if ($All -and -not $Profile) {
    $Profile = 'medio'
}

# Menu interativo se nenhum perfil/flag for passado
$anyFlag = [bool]$Profile -or $CrestSmall -or $Crest -or $VNotch -or $Rainmeter -or $Skins -or $TranslucentTB -or $Theme -or $Lively
if (-not $anyFlag) {
    Write-Host "`n=== Setup Windows (Crest / V-Notch + Rainmeter + EveryThing-UI Slim + TranslucentTB) ===" -ForegroundColor Cyan
    Write-Host "Escolha o perfil:"
    Write-Host "  [1] LEVE   - Crest small (28 MB, requer .NET 8) + Rainmeter + Skins + TranslucentTB (abre ao finalizar)"
    Write-Host "  [2] MEDIO  - V-Notch (36 MB, letras, mixer por app, arquivos e busca) + Rainmeter + Skins + TranslucentTB (abre ao finalizar)"
    Write-Host "  [3] COMPLETO - Crest do Namanjeet13 (83 MB, sem .NET, Discord e widgets no notch) + Rainmeter + Skins + TranslucentTB (abre ao finalizar)"
    Write-Host "  [4] Apenas EveryThing-UI Slim (skins)"
    Write-Host "  [5] Apenas um tema (wallpaper + widgets; instala o Rainmeter se faltar)"
    Write-Host "  [6] Remover o tema (volta ao wallpaper anterior)"
    Write-Host "  [7] Desinstalar (remover setup)"
    Write-Host "  [0] Cancelar"
    $choice = Read-Host "Opcao"
    switch ($choice) {
        '1' { $Profile = 'leve' }
        '2' { $Profile = 'medio' }
        '3' { $Profile = 'completo' }
        '4' { $Skins = $true }
        '5' {
            $Rainmeter = $true
            $Theme = $true
        }
        '6' {
            & (Join-Path $PSScriptRoot 'theme.ps1') -Revert -DryRun:$DryRun
            exit 0
        }
        '7' {
            $uninst = Join-Path $PSScriptRoot 'uninstall.ps1'
            Write-Host "`nModo de desinstalacao:" -ForegroundColor Yellow
            Write-Host "  [1] Basico (remove Crest, skins e tema; mantem os outros apps)"
            Write-Host "  [2] Completo (desinstala TODOS os apps e apaga os arquivos)"
            Write-Host "  [0] Cancelar"
            $uChoice = Read-Host "Opcao"
            switch ($uChoice) {
                '1' { & $uninst -DryRun:$DryRun }
                '2' { & $uninst -Full -DryRun:$DryRun }
                default { Write-Host "Cancelado." }
            }
            exit 0
        }
        default { Write-Host "Cancelado."; exit 0 }
    }
    if ($Profile -and -not $NoTheme) {
        $answer = Read-Host "Aplicar um tema? [1] Neon City  [2] Japao Feudal  [n] Nenhum (Enter = 1)"
        if ($answer -match '^\s*[nN]') { $NoTheme = $true }
        elseif ($answer -match '^\s*2') { $ThemeName = 'feudal' }
    } elseif ($Theme) {
        $answer = Read-Host "Qual tema? [1] Neon City  [2] Japao Feudal (Enter = 1)"
        if ($answer -match '^\s*2') { $ThemeName = 'feudal' }
    }
    if ($Theme -or ($Profile -and -not $NoTheme)) {
        $City = Read-Host "Sua cidade, para o clima (Enter = manter a anterior ou sem clima)"

        Write-Host "`nWallpaper:" -ForegroundColor Cyan
        if (Get-Lively) {
            Write-Host "  [1] Modelo pronto do tema   [2] Carregar o meu arquivo (video, gif ou imagem)"
            $pick = Read-Host "Opcao (Enter = 1)"
        } else {
            Write-Host "  Lively Wallpaper nao encontrado (e ele que anima os videos)." -ForegroundColor DarkYellow
            Write-Host "  [1] Imagem do tema   [2] Carregar uma imagem minha   [3] Instalar o Lively agora"
            $pick = Read-Host "Opcao (Enter = 1)"
            if ($pick -eq '3') {
                $Lively = $true
                $pick = Read-Host "Depois de instalar: [1] Modelo do tema   [2] Carregar o meu arquivo (Enter = 1)"
            }
        }
        if ($pick -eq '2') {
            Add-Type -AssemblyName System.Windows.Forms
            $dialog = New-Object Windows.Forms.OpenFileDialog
            $dialog.Title = 'Escolha o wallpaper'
            $dialog.Filter = 'Video, gif ou imagem|*.mp4;*.webm;*.mkv;*.mov;*.avi;*.gif;*.jpg;*.jpeg;*.png;*.bmp'
            if ($dialog.ShowDialog() -eq 'OK') { $Wallpaper = $dialog.FileName; Write-Host "  $Wallpaper" }
            else { Write-Host "  Nenhum arquivo: usando o modelo do tema." }
        }
    }
}

# Expande perfil escolhido
if ($Profile) {
    switch ($Profile) {
        'leve' {
            $CrestSmall = $true
            $Rainmeter = $true
            $Skins = $true
            $TranslucentTB = $true
        }
        'completo' {
            $Crest = $true
            $Rainmeter = $true
            $Skins = $true
            $TranslucentTB = $true
        }
        'medio' {
            $VNotch = $true
            $Rainmeter = $true
            $Skins = $true
            $TranslucentTB = $true
        }
    }
}

# Os perfis aplicam um tema por padrao (use -NoTheme para pular)
if ($Profile -and -not $NoTheme) { $Theme = $true }

# Um notch por vez
if (@($CrestSmall, $Crest, $VNotch | Where-Object { $_ }).Count -gt 1) {
    throw "Escolha apenas UM notch por vez: -CrestSmall, -Crest ou -VNotch."
}

$RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$SkinsSrc = Join-Path $RepoRoot 'integrated\skins\EveryThing-UI'
$DocsDir = [Environment]::GetFolderPath('MyDocuments')
if (-not $DocsDir) { $DocsDir = Join-Path $env:USERPROFILE 'Documents' }
$SkinsDst = Join-Path $DocsDir 'Rainmeter\Skins\EveryThing-UI'
$CrestDir = Join-Path $env:LOCALAPPDATA 'Programs\Crest'
$CrestExe = Join-Path $CrestDir 'Crest.exe'
$VNotchExe = Join-Path $env:LOCALAPPDATA 'Programs\V-Notch\V-Notch.exe'
$RmExe = 'C:\Program Files\Rainmeter\Rainmeter.exe'
$StartupDir = [Environment]::GetFolderPath('Startup')
if (-not $StartupDir) { $StartupDir = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup' }
$CrestLnk = Join-Path $StartupDir 'Crest.lnk'

function Write-Step([string]$Msg) {
    Write-Host "`n--> $Msg" -ForegroundColor Yellow
}

function Invoke-Safe([string]$Desc, [scriptblock]$Action) {
    if ($DryRun) {
        Write-Host "  [DryRun] $Desc" -ForegroundColor DarkGray
    } else {
        & $Action
    }
}

function Test-DotNet8Desktop {
    try {
        $runtimes = & dotnet --list-runtimes 2>$null
        return [bool]($runtimes | Where-Object { $_ -match '^Microsoft\.WindowsDesktop\.App 8\.' })
    } catch {
        return $false
    }
}

function Get-GitHubReleaseAsset {
    param(
        [string]$Repo,
        [string]$AssetName,
        [string]$FallbackTag,
        [string]$FallbackUrl,
        [int64]$FallbackSize,
        [string]$FallbackSha256
    )
    $headers = @{ 'User-Agent' = 'win-setup-leve-installer'; 'Accept' = 'application/vnd.github+json' }
    try {
        $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers $headers -TimeoutSec 15
        $asset = $rel.assets | Where-Object { $_.name -eq $AssetName } | Select-Object -First 1
        if ($asset) {
            $sha = $null
            if ($asset.digest -and $asset.digest -match '^sha256:([0-9a-fA-F]{64})$') {
                $sha = $Matches[1].ToUpperInvariant()
            }
            return [PSCustomObject]@{
                Tag    = $rel.tag_name
                Url    = $asset.browser_download_url
                Size   = [int64]$asset.size
                Sha256 = $sha
            }
        }
    } catch {
        Write-Warning "API do GitHub indisponivel/rate limit. Usando release verificada $FallbackTag (fallback direto)."
    }
    return [PSCustomObject]@{
        Tag    = $FallbackTag
        Url    = $FallbackUrl
        Size   = $FallbackSize
        Sha256 = $FallbackSha256
    }
}

function Download-VerifiedFile {
    param(
        [string]$Url,
        [string]$Dest,
        [int64]$ExpectedSize,
        [string]$ExpectedSha256
    )
    $dir = Split-Path -Parent $Dest
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    $tmp = "$Dest.download"
    Save-Url $Url $tmp "Baixando $(Split-Path -Leaf $Dest)" $ExpectedSize
    $actualSize = (Get-Item $tmp).Length
    if ($ExpectedSize -gt 0 -and $actualSize -ne $ExpectedSize) {
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        throw "Tamanho invalido ($actualSize != $ExpectedSize). Download abortado."
    }
    $hash = (Get-FileHash $tmp -Algorithm SHA256).Hash.ToUpperInvariant()
    if ($ExpectedSha256) {
        if ($hash -ne $ExpectedSha256) {
            Remove-Item $tmp -Force -ErrorAction SilentlyContinue
            throw "SHA-256 divergente! Esperado: $ExpectedSha256 | Recebido: $hash"
        }
        Write-Host "  SHA-256 verificado: $hash" -ForegroundColor Green
    } else {
        Write-Host "  SHA-256 local: $hash" -ForegroundColor DarkYellow
    }
    Move-Item $tmp $Dest -Force
}

# Fecha os outros notches e tira eles da inicializacao (evita dois empilhados)
function Disable-OtherNotch([string[]]$Names) {
    $run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
    $values = @{ 'Crest' = 'Crest'; 'V-Notch' = 'V-Notch'; 'Islet' = 'electron.app.Islet' }
    foreach ($name in $Names) {
        $running = Get-Process -Name $name -ErrorAction SilentlyContinue
        if ($running) { Invoke-Safe "Fechar $name (evitar 2 notches)" { $running | Stop-Process -Force } }
        if (Get-ItemProperty $run -Name $values[$name] -ErrorAction SilentlyContinue) {
            Invoke-Safe "Tirar $name da inicializacao" { Remove-ItemProperty $run -Name $values[$name] }
        }
        if ($name -eq 'Crest' -and (Test-Path $CrestLnk)) { Invoke-Safe "Remover $CrestLnk" { Remove-Item $CrestLnk -Force } }
    }
}

if ($Profile) {
    Write-Host "`n=== Instalando perfil: $($Profile.ToUpperInvariant()) ===" -ForegroundColor Cyan
}

# Os dois Crest usam a mesma pasta; so o do perfil completo traz Uninstall.exe
$CrestUninst = Join-Path $CrestDir 'Uninstall.exe'

# Os dois gravam settings.json com formatos diferentes: guarda o de um e devolve o do outro
function Switch-CrestSettings([string]$From, [string]$To) {
    $dir = Join-Path $env:APPDATA 'Crest'
    $current = Join-Path $dir 'settings.json'
    $saved = Join-Path $dir "settings.$To.json"
    if (Test-Path $current) { Invoke-Safe "Guardar os ajustes do Crest $From" { Move-Item $current (Join-Path $dir "settings.$From.json") -Force } }
    if (Test-Path $saved) { Invoke-Safe "Restaurar os ajustes do Crest $To" { Move-Item $saved $current -Force } }
}

# 1A. Crest small (leve)
if ($CrestSmall) {
    Write-Step 'Crest small (leve, requer .NET 8 Desktop Runtime)'

    if (Test-DotNet8Desktop) {
        Write-Host "  .NET 8 Desktop Runtime detectado." -ForegroundColor Green
    } else {
        Write-Host "  .NET 8 Desktop Runtime nao encontrado." -ForegroundColor DarkYellow
        if (Get-Command winget -ErrorAction SilentlyContinue) {
            Invoke-Safe "Instalar .NET 8 Desktop Runtime via winget (Microsoft.DotNet.DesktopRuntime.8)" {
                Invoke-Winget 'install' 'Microsoft.DotNet.DesktopRuntime.8' '.NET 8 Desktop Runtime' @('--silent')
            }
        } else {
            Write-Host "  Baixe manualmente em: https://dotnet.microsoft.com/download/dotnet/8.0" -ForegroundColor DarkYellow
        }
    }

    $assetName = 'Crest-win-x64-small.exe'
    $info = Get-GitHubReleaseAsset -Repo 'rishii-hub/crest' -AssetName $assetName -FallbackTag 'v1.8.2' `
        -FallbackUrl "https://github.com/rishii-hub/crest/releases/download/v1.8.2/$assetName" `
        -FallbackSize 29524584 -FallbackSha256 'BE61DC331D0E7C5E73884D4DDD5D4B0CB6C8896F288DEBCE50D76DB01A522026'
    Write-Host "  Release: $($info.Tag) ($([math]::Round($info.Size / 1MB, 2)) MB)"
    Write-Host "  Destino: $CrestExe"
    $wasFull = Test-Path $CrestUninst
    Invoke-Safe "Baixar $($info.Url) para $CrestExe" {
        $download = Join-Path $env:TEMP $assetName
        Download-VerifiedFile -Url $info.Url -Dest $download -ExpectedSize $info.Size -ExpectedSha256 $info.Sha256
        Get-Process -Name 'Crest' -ErrorAction SilentlyContinue | Stop-Process -Force
        if ($wasFull) {
            Start-Process -FilePath $CrestUninst -ArgumentList '/quiet' -PassThru | Wait-Process
            Start-Sleep -Seconds 4   # a pasta e apagada por um processo auxiliar
        }
        New-Item -ItemType Directory -Force -Path $CrestDir | Out-Null
        Move-Item $download $CrestExe -Force
        Write-Host "  Crest instalado em $CrestExe" -ForegroundColor Green
        Write-Host "  Aviso: Crest nao tem assinatura digital; o SmartScreen pode pedir confirmacao na 1a execucao." -ForegroundColor DarkYellow
    }
    if ($wasFull) { Switch-CrestSettings 'completo' 'leve' }
    # so depois de o novo estar no lugar
    Disable-OtherNotch 'V-Notch', 'Islet'

    if ($CrestStartup) {
        Invoke-Safe "Criar atalho de inicializacao em $CrestLnk" {
            if (Test-Path $CrestExe) {
                $ws = New-Object -ComObject WScript.Shell
                $sc = $ws.CreateShortcut($CrestLnk)
                $sc.TargetPath = $CrestExe
                $sc.WorkingDirectory = $CrestDir
                $sc.Save()
                Write-Host "  Atalho de inicializacao criado." -ForegroundColor Green
            }
        }
    }
}

# Ajustes mais contidos para a primeira execucao do V-Notch (um arquivo existente nao e alterado)
function Set-VNotchDefaults {
    $file = Join-Path $env:LOCALAPPDATA 'V-Notch\NativePreview\settings.json'
    if (Test-Path $file) {
        Write-Host "  Ajustes do V-Notch ja existem: mantidos como estao." -ForegroundColor DarkYellow
        return
    }
    Invoke-Safe "Gravar $file (Canvas, notificacoes, historico de copias e log desligados)" {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $file) | Out-Null
        $json = [ordered]@{
            SettingsVersion = 15
            EnableSpotifyCanvas = $false; AllowOnlineCanvas = $false; SpotifyCanvasConsentVersion = 0
            ShowSystemNotifications = $false
            ClipboardCaptureText = $false; ClipboardCaptureImages = $false; ClipboardCaptureFiles = $false
            EnableDiagnosticLogging = $false
        } | ConvertTo-Json
        [IO.File]::WriteAllText($file, $json)   # sem BOM
    }
}

# 1B. V-Notch (medio): instalador com janela propria, versao analisada e hash conferido
if ($VNotch) {
    Write-Step 'V-Notch (letras, mixer por app, arquivos, busca)'
    Write-Host "  Avisos (ver analysis/V-Notch.md):" -ForegroundColor DarkYellow
    Write-Host "   - Instalador nao assinado (o SmartScreen pode avisar)."
    Write-Host "   - Usa um gancho global de teclado (busca em Alt+Space)."
    Write-Host "   - Verifica atualizacoes no GitHub; recursos como letras usam a internet."
    Set-VNotchDefaults
    $url = 'https://github.com/w0otdev/V-Notch/releases/download/v2.7.1/V-Notch-Setup.exe'
    $setup = Join-Path $env:TEMP 'V-Notch-Setup.exe'
    Invoke-Safe "Baixar $url e abrir o instalador do V-Notch" {
        Download-VerifiedFile -Url $url -Dest $setup -ExpectedSize 35615966 -ExpectedSha256 '82C63C68DC961CFCF0DFB75669CC1070765E6E72019289E5F9475027977BE491'
        Write-Host "  Abrindo o instalador do V-Notch (conclua na tela)..." -ForegroundColor Cyan
        # WaitForExit espera so o instalador; -Wait esperaria tambem o notch que ele abre
        $process = Start-Process -FilePath $setup -PassThru
        $process.WaitForExit()
        Remove-Item $setup -Force -ErrorAction SilentlyContinue
    }
    if ($DryRun -or (Test-Path $VNotchExe)) {
        Disable-OtherNotch 'Crest', 'Islet'
    } else {
        $notchMissing = $true
        Write-Warning 'O V-Notch nao foi instalado (instalador cancelado?). O notch anterior foi mantido.'
    }
}

# 1C. Crest do Namanjeet13 (completo): instalador com janela propria
if ($Crest) {
    Write-Step 'Crest do Namanjeet13 (controles do Discord e widgets no notch)'
    Write-Host "  Avisos (ver analysis/Crest-Namanjeet13.md):" -ForegroundColor DarkYellow
    Write-Host "   - Instalador nao assinado (o SmartScreen pode avisar)."
    Write-Host "   - Atualiza sozinho; busca capas de musica no iTunes (desligavel nos ajustes)."
    $wasSmall = (Test-Path $CrestExe) -and -not (Test-Path $CrestUninst)
    $wasRunning = [bool](Get-Process -Name 'Crest' -ErrorAction SilentlyContinue)
    $url = 'https://github.com/Namanjeet13/Crest/releases/download/v1.0.4/CrestSetup-1.0.4.exe'
    $setup = Join-Path $env:TEMP 'CrestSetup-1.0.4.exe'
    Invoke-Safe "Baixar $url e abrir o instalador do Crest" {
        Download-VerifiedFile -Url $url -Dest $setup -ExpectedSize 82491904 -ExpectedSha256 '3CAE270E4AC12F66C94B532EDA014279FBBF4D8BCB3FC0E7BE8C9F6E2C18607E'
        Get-Process -Name 'Crest' -ErrorAction SilentlyContinue | Stop-Process -Force
        Write-Host "  Abrindo o instalador do Crest (conclua na tela)..." -ForegroundColor Cyan
        $process = Start-Process -FilePath $setup -PassThru
        $process.WaitForExit()
        Remove-Item $setup -Force -ErrorAction SilentlyContinue
    }
    if ($DryRun -or (Test-Path $CrestUninst)) {
        Disable-OtherNotch 'V-Notch', 'Islet'
        if ($wasSmall) {
            Switch-CrestSettings 'leve' 'completo'
            if (Test-Path $CrestLnk) { Invoke-Safe "Remover $CrestLnk" { Remove-Item $CrestLnk -Force } }
        }
    } else {
        $notchMissing = $true
        Write-Warning 'O Crest completo nao foi instalado (instalador cancelado?). O notch anterior foi mantido.'
        if ($wasRunning -and (Test-Path $CrestExe)) { Start-Process -FilePath $CrestExe }
    }
}

# 2. Rainmeter
if ($Rainmeter) {
    Write-Step "Rainmeter (motor oficial assinado)"
    if (Test-Path $RmExe) {
        Write-Host "  Rainmeter ja esta instalado em $RmExe" -ForegroundColor Green
    } elseif (Get-Command winget -ErrorAction SilentlyContinue) {
        Invoke-Safe "Instalar Rainmeter via winget (Rainmeter.Rainmeter)" {
            Invoke-Winget 'install' 'Rainmeter.Rainmeter' 'Rainmeter' @('--silent')
        }
    } else {
        Write-Host "  winget nao disponivel. Baixe em: https://www.rainmeter.net/" -ForegroundColor DarkYellow
    }
}

# 3. EveryThing-UI Slim
if ($Skins) {
    Write-Step "EveryThing-UI Slim (sem Pet/Weather/Player/Taskbar/DLLs externas)"
    if (-not (Test-Path $SkinsSrc)) {
        throw "Pasta fonte nao encontrada: $SkinsSrc"
    }
    Invoke-Safe "Copiar $SkinsSrc -> $SkinsDst" {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $SkinsDst) | Out-Null
        if (Test-Path $SkinsDst) {
            Remove-Item $SkinsDst -Recurse -Force
        }
        Copy-Item -Path $SkinsSrc -Destination $SkinsDst -Recurse -Force
        if ($AccentColor) {
            $hex = $AccentColor.TrimStart('#').ToUpperInvariant()
            $varFile = Join-Path $SkinsDst '@Resources\Variables.inc'
            $content = Get-Content $varFile -Raw
            $content = $content -replace 'FillColor=[0-9A-Fa-f]{6}', "FillColor=$hex"
            Set-Content -Path $varFile -Value $content -NoNewline -Encoding UTF8
            Write-Host "  Cor de destaque ajustada para #$hex" -ForegroundColor Green
        }
        Write-Host "  Skins instaladas em: $SkinsDst" -ForegroundColor Green

        $rmProc = Get-Process Rainmeter -ErrorAction SilentlyContinue
        if ($rmProc) {
            Start-Process -FilePath $rmProc[0].MainModule.FileName -ArgumentList '!RefreshApp'
            Write-Host "  Rainmeter atualizado (!RefreshApp)." -ForegroundColor Green
        }
    }
}

# 4. TranslucentTB
if ($TranslucentTB) {
    Write-Step "TranslucentTB (barra de tarefas transparente)"
    $ttbInstalled = try { Get-AppxPackage -Name '*TranslucentTB*' -ErrorAction SilentlyContinue } catch { $null }
    if ($ttbInstalled) {
        Write-Host "  TranslucentTB ja instalado (Store/MSIX v$($ttbInstalled.Version))." -ForegroundColor Green
    } elseif (Get-Command winget -ErrorAction SilentlyContinue) {
        Invoke-Safe "Instalar TranslucentTB via winget (CharlesMilette.TranslucentTB)" {
            Invoke-Winget 'install' 'CharlesMilette.TranslucentTB' 'TranslucentTB' @('--silent')
        }
    } else {
        Write-Host "  Recomendado (assinado): Microsoft Store -> 'TranslucentTB'" -ForegroundColor DarkYellow
        Write-Host "  Link direto: ms-windows-store://pdp/?ProductId=9PF4KZ2VN4W9"
    }
}

# 5. Abrir os apps automaticamente ao finalizar (a menos que -NoLaunch seja passado)
if (-not $NoLaunch -and ($CrestSmall -or $Crest -or $VNotch -or $Rainmeter -or $TranslucentTB)) {
    Write-Step "Iniciando apps instalados"

    if (($CrestSmall -or ($Crest -and -not $notchMissing)) -and (Test-Path $CrestExe)) {
        if (-not (Get-Process -Name 'Crest' -ErrorAction SilentlyContinue)) {
            Invoke-Safe "Abrir Crest ($CrestExe)" {
                Start-Process -FilePath $CrestExe -WorkingDirectory $CrestDir
                Write-Host "  Crest iniciado." -ForegroundColor Green
            }
        } else {
            Write-Host "  Crest ja esta rodando." -ForegroundColor Green
        }
    }

    if ($VNotch -and (Test-Path $VNotchExe)) {
        if (-not (Get-Process -Name 'V-Notch' -ErrorAction SilentlyContinue)) {
            Invoke-Safe "Abrir V-Notch ($VNotchExe)" {
                Start-Process -FilePath $VNotchExe
                Write-Host "  V-Notch iniciado." -ForegroundColor Green
            }
        } else {
            Write-Host "  V-Notch ja esta rodando." -ForegroundColor Green
        }
    }

    if ($Rainmeter -and (Test-Path $RmExe)) {
        if (-not (Get-Process -Name 'Rainmeter' -ErrorAction SilentlyContinue)) {
            Invoke-Safe "Abrir Rainmeter ($RmExe)" {
                Start-Process -FilePath $RmExe
                Write-Host "  Rainmeter iniciado." -ForegroundColor Green
            }
        } else {
            Write-Host "  Rainmeter ja esta rodando." -ForegroundColor Green
        }
    }

    if ($TranslucentTB) {
        if (-not (Get-Process -Name 'TranslucentTB' -ErrorAction SilentlyContinue)) {
            $ttbPkg = try { Get-AppxPackage -Name '*TranslucentTB*' -ErrorAction SilentlyContinue } catch { $null }
            if ($ttbPkg) {
                Invoke-Safe "Abrir TranslucentTB (Store app)" {
                    Start-Process "explorer.exe" -ArgumentList "shell:AppsFolder\$($ttbPkg.PackageFamilyName)!TranslucentTB"
                    Write-Host "  TranslucentTB iniciado." -ForegroundColor Green
                }
            }
        } else {
            Write-Host "  TranslucentTB ja esta rodando." -ForegroundColor Green
        }
    }
}

# Lively (opcional, so quando pedido)
if ($Lively) {
    Write-Step "Lively Wallpaper"
    if (Get-Lively) {
        Write-Host "  Lively ja esta instalado." -ForegroundColor Green
    } else {
        Invoke-Safe "Instalar Lively Wallpaper via winget" { Invoke-Winget 'install' 'rocksdanister.LivelyWallpaper' 'Lively Wallpaper' @('--silent') }
    }
}

# 6. Tema (wallpaper + widgets). Vem depois de abrir o Rainmeter.
if ($Theme -and -not $NoTheme) {
    if (-not $DryRun -and -not $NoLaunch -and (Test-Path $RmExe)) { Start-Sleep -Seconds 3 }
    & (Join-Path $PSScriptRoot 'theme.ps1') -Name $ThemeName -City $City -CityData $CityData -Wallpaper $Wallpaper -NoDock:$NoDock -DryRun:$DryRun
}

if ($notchMissing) { Write-Warning "Terminou sem o notch: rode de novo e conclua o instalador do notch." }
Write-Host "`nConcluido! Use .\integrated\scripts\status.ps1 para conferir o estado." -ForegroundColor Cyan
