[CmdletBinding()]
param(
    [ValidateSet('leve', 'medio', 'islet')]
    [string]$Profile,
    [switch]$All,
    [switch]$Crest,
    [switch]$CrestSmall,
    [switch]$Islet,
    [switch]$Rainmeter,
    [switch]$Skins,
    [switch]$TranslucentTB,
    [switch]$CrestStartup,
    [switch]$NoLaunch,
    [switch]$Theme,
    [switch]$NoTheme,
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
$anyFlag = [bool]$Profile -or $Crest -or $CrestSmall -or $Islet -or $Rainmeter -or $Skins -or $TranslucentTB -or $Theme -or $Lively
if (-not $anyFlag) {
    Write-Host "`n=== Setup Windows (Crest / Islet + Rainmeter + EveryThing-UI Slim + TranslucentTB) ===" -ForegroundColor Cyan
    Write-Host "Escolha o perfil:"
    Write-Host "  [1] LEVE   - Crest small (28 MB, requer .NET 8) + Rainmeter + Skins + TranslucentTB (abre ao finalizar)"
    Write-Host "  [2] MEDIO  - Crest full standalone (70 MB, sem .NET) + Rainmeter + Skins + TranslucentTB (abre ao finalizar)"
    Write-Host "  [3] ISLET  - Islet (113 MB, Electron, mixer por app + OBS) + Rainmeter + Skins + TranslucentTB (abre ao finalizar)"
    Write-Host "  [4] Apenas EveryThing-UI Slim (skins)"
    Write-Host "  [5] Apenas um tema (wallpaper + widgets; instala o Rainmeter se faltar)"
    Write-Host "  [6] Remover o tema (volta ao wallpaper anterior)"
    Write-Host "  [7] Desinstalar (remover setup)"
    Write-Host "  [0] Cancelar"
    $choice = Read-Host "Opcao"
    switch ($choice) {
        '1' { $Profile = 'leve' }
        '2' { $Profile = 'medio' }
        '3' { $Profile = 'islet' }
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
        'medio' {
            $Crest = $true
            $Rainmeter = $true
            $Skins = $true
            $TranslucentTB = $true
        }
        'islet' {
            $Islet = $true
            $Rainmeter = $true
            $Skins = $true
            $TranslucentTB = $true
        }
    }
}

# Os perfis aplicam um tema por padrao (use -NoTheme para pular)
if ($Profile -and -not $NoTheme) { $Theme = $true }

# Impede rodar/instalar Crest e Islet no mesmo comando (dois notches empilhados)
if (($Crest -or $CrestSmall) -and $Islet) {
    throw "Escolha apenas UM notch por vez: Crest (-Crest / -CrestSmall) OU Islet (-Islet)."
}

$RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$SkinsSrc = Join-Path $RepoRoot 'integrated\skins\EveryThing-UI'
$DocsDir = [Environment]::GetFolderPath('MyDocuments')
if (-not $DocsDir) { $DocsDir = Join-Path $env:USERPROFILE 'Documents' }
$SkinsDst = Join-Path $DocsDir 'Rainmeter\Skins\EveryThing-UI'
$CrestDir = Join-Path $env:LOCALAPPDATA 'Programs\Crest'
$CrestExe = Join-Path $CrestDir 'Crest.exe'
$IsletExe = 'C:\Program Files\Islet\Islet.exe'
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

if ($Profile) {
    Write-Host "`n=== Instalando perfil: $($Profile.ToUpperInvariant()) ===" -ForegroundColor Cyan
}

# 1A. Crest (small / leve OU full / medio)
if ($Crest -or $CrestSmall) {
    $isSmall = [bool]$CrestSmall
    $assetName = if ($isSmall) { 'Crest-win-x64-small.exe' } else { 'Crest-win-x64.exe' }
    $label = if ($isSmall) { 'Crest small (leve, requer .NET 8 Desktop Runtime)' } else { 'Crest full standalone (sem precisar de .NET)' }
    Write-Step $label

    # Se estiver usando Crest, fecha Islet se estiver rodando
    $runningIslet = Get-Process -Name 'Islet' -ErrorAction SilentlyContinue
    if ($runningIslet) {
        Invoke-Safe "Fechar Islet em execucao (evitar 2 notches)" {
            $runningIslet | Stop-Process -Force
            Write-Host "  Islet encerrado para evitar conflito com o Crest." -ForegroundColor DarkYellow
        }
    }

    if ($isSmall) {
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
    }

    $fbSize = if ($isSmall) { 29524584 } else { 73975519 }
    $fbSha  = if ($isSmall) { 'BE61DC331D0E7C5E73884D4DDD5D4B0CB6C8896F288DEBCE50D76DB01A522026' } else { 'A32F7D7D16A990A597FE8D59B7B49ED3F514E325F6A0246BCBCC6127AD4321CC' }
    $fbUrl  = "https://github.com/rishii-hub/crest/releases/download/v1.8.2/$assetName"

    $info = Get-GitHubReleaseAsset -Repo 'rishii-hub/crest' -AssetName $assetName -FallbackTag 'v1.8.2' -FallbackUrl $fbUrl -FallbackSize $fbSize -FallbackSha256 $fbSha
    Write-Host "  Release: $($info.Tag) ($([math]::Round($info.Size / 1MB, 2)) MB)"
    Write-Host "  Destino: $CrestExe"
    Invoke-Safe "Baixar $($info.Url) para $CrestExe" {
        Download-VerifiedFile -Url $info.Url -Dest $CrestExe -ExpectedSize $info.Size -ExpectedSha256 $info.Sha256
        Write-Host "  Crest instalado em $CrestExe" -ForegroundColor Green
        Write-Host "  Aviso: Crest nao tem assinatura digital; o SmartScreen pode pedir confirmacao na 1a execucao." -ForegroundColor DarkYellow
    }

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

# 1B. Islet (perfil mais pesado / mais recursos)
if ($Islet) {
    Write-Step "Islet (Electron 45 - mixer por app, OBS, notificacoes com acoes)"
    Write-Host "  Avisos de auditoria (ver analysis/Islet.md):" -ForegroundColor DarkYellow
    Write-Host "   - Instalador nao assinado (SmartScreen/Smart App Control pode avisar)."
    Write-Host "   - Instala em Program Files (pede UAC/Admin)."
    Write-Host "   - Cria regra de firewall 'Islet Phone drop' (rede privada)."
    Write-Host "   - Envia 3 eventos minimos PostHog (start/update/quit)."

    $runningCrest = Get-Process -Name 'Crest' -ErrorAction SilentlyContinue
    if ($runningCrest) {
        Invoke-Safe "Fechar Crest em execucao (evitar 2 notches)" {
            $runningCrest | Stop-Process -Force
            Write-Host "  Crest encerrado para evitar conflito com o Islet." -ForegroundColor DarkYellow
        }
    }

    $info = Get-GitHubReleaseAsset -Repo 'goprocker/Islet' -AssetName 'Islet-Setup-2.6.21.exe' -FallbackTag 'v2.6.21' `
        -FallbackUrl 'https://github.com/goprocker/Islet/releases/download/v2.6.21/Islet-Setup-2.6.21.exe' `
        -FallbackSize 118890156 `
        -FallbackSha256 '7188E158EBDAA53A5F19B4F0C046365F5610D5C0C3E04685246E59B80DAB3E7A'

    $setupFile = Join-Path $env:TEMP 'Islet-Setup.exe'
    Write-Host "  Release: $($info.Tag) ($([math]::Round($info.Size / 1MB, 2)) MB)"
    Invoke-Safe "Baixar $($info.Url) e executar instalador oficial NSIS" {
        Download-VerifiedFile -Url $info.Url -Dest $setupFile -ExpectedSize $info.Size -ExpectedSha256 $info.Sha256
        Write-Host "  Abrindo instalador oficial do Islet (conclua o assistente na tela)..." -ForegroundColor Cyan
        Start-Process -FilePath $setupFile -Wait
        Remove-Item $setupFile -Force -ErrorAction SilentlyContinue
        if (Test-Path $IsletExe) {
            Write-Host "  Islet instalado em $IsletExe" -ForegroundColor Green
        }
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
if (-not $NoLaunch -and ($Crest -or $CrestSmall -or $Islet -or $Rainmeter -or $TranslucentTB)) {
    Write-Step "Iniciando apps instalados"

    if (($Crest -or $CrestSmall) -and (Test-Path $CrestExe)) {
        if (-not (Get-Process -Name 'Crest' -ErrorAction SilentlyContinue)) {
            Invoke-Safe "Abrir Crest ($CrestExe)" {
                Start-Process -FilePath $CrestExe -WorkingDirectory $CrestDir
                Write-Host "  Crest iniciado." -ForegroundColor Green
            }
        } else {
            Write-Host "  Crest ja esta rodando." -ForegroundColor Green
        }
    }

    if ($Islet -and (Test-Path $IsletExe)) {
        if (-not (Get-Process -Name 'Islet' -ErrorAction SilentlyContinue)) {
            Invoke-Safe "Abrir Islet ($IsletExe)" {
                Start-Process -FilePath $IsletExe
                Write-Host "  Islet iniciado." -ForegroundColor Green
            }
        } else {
            Write-Host "  Islet ja esta rodando." -ForegroundColor Green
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
    & (Join-Path $PSScriptRoot 'theme.ps1') -Name $ThemeName -City $City -CityData $CityData -Wallpaper $Wallpaper -DryRun:$DryRun
}

Write-Host "`nConcluido! Use .\integrated\scripts\status.ps1 para conferir o estado." -ForegroundColor Cyan
