[CmdletBinding()]
param(
    [switch]$All,
    [switch]$Crest,
    [switch]$Rainmeter,
    [switch]$Skins,
    [switch]$TranslucentTB,
    [switch]$CrestStartup,
    [ValidatePattern('^#?[0-9A-Fa-f]{6}$')]
    [string]$AccentColor,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

# Se nenhum componente for especificado, assume o fluxo interativo ou -All
$anyFlag = $All -or $Crest -or $Rainmeter -or $Skins -or $TranslucentTB
if (-not $anyFlag) {
    Write-Host "`n=== Setup Windows Leve (Crest + Rainmeter + EveryThing-UI Slim + TranslucentTB) ===" -ForegroundColor Cyan
    Write-Host "Escolha o que deseja instalar:"
    Write-Host "  [1] Tudo (recomendado)"
    Write-Host "  [2] Apenas EveryThing-UI Slim (skins)"
    Write-Host "  [3] Apenas Crest"
    Write-Host "  [4] Apenas Rainmeter"
    Write-Host "  [5] Apenas TranslucentTB"
    Write-Host "  [0] Cancelar"
    $choice = Read-Host "Opcao"
    switch ($choice) {
        '1' { $All = $true }
        '2' { $Skins = $true }
        '3' { $Crest = $true }
        '4' { $Rainmeter = $true }
        '5' { $TranslucentTB = $true }
        default { Write-Host "Cancelado."; exit 0 }
    }
}

if ($All) {
    $Crest = $true
    $Rainmeter = $true
    $Skins = $true
    $TranslucentTB = $true
}

$RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$SkinsSrc = Join-Path $RepoRoot 'integrated\skins\EveryThing-UI'
$DocsDir = [Environment]::GetFolderPath('MyDocuments')
if (-not $DocsDir) { $DocsDir = Join-Path $env:USERPROFILE 'Documents' }
$SkinsDst = Join-Path $DocsDir 'Rainmeter\Skins\EveryThing-UI'
$CrestDir = Join-Path $env:LOCALAPPDATA 'Programs\Crest'
$CrestExe = Join-Path $CrestDir 'Crest.exe'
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

# 1. Crest
if ($Crest) {
    Write-Step "Crest (notch + musica, standalone sem .NET)"
    $headers = @{ 'User-Agent' = 'win-setup-leve-installer'; 'Accept' = 'application/vnd.github+json' }
    $downloadUrl = $null
    $expectedSize = 0
    $expectedSha256 = $null
    $tag = $null

    try {
        $rel = Invoke-RestMethod -Uri 'https://api.github.com/repos/rishii-hub/crest/releases/latest' -Headers $headers -TimeoutSec 15
        $tag = $rel.tag_name
        $asset = $rel.assets | Where-Object { $_.name -eq 'Crest-win-x64.exe' } | Select-Object -First 1
        if ($asset) {
            $downloadUrl = $asset.browser_download_url
            $expectedSize = [int64]$asset.size
            if ($asset.digest -and $asset.digest -match '^sha256:([0-9a-fA-F]{64})$') {
                $expectedSha256 = $Matches[1].ToUpperInvariant()
            }
        }
    } catch {
        Write-Warning "API do GitHub indisponivel/rate limit ($($_.Exception.Message)). Usando release verificada v1.8.2 (fallback direto)."
        $tag = 'v1.8.2'
        $downloadUrl = 'https://github.com/rishii-hub/crest/releases/download/v1.8.2/Crest-win-x64.exe'
        $expectedSize = 73975519
        $expectedSha256 = 'A32F7D7D16A990A597FE8D59B7B49ED3F514E325F6A0246BCBCC6127AD4321CC'
    }

    if ($downloadUrl) {
        Write-Host "  Release encontrada: $tag ($([math]::Round($expectedSize / 1MB, 1)) MB)"
        Write-Host "  Destino: $CrestExe"
        Invoke-Safe "Baixar $downloadUrl para $CrestExe" {
            New-Item -ItemType Directory -Force -Path $CrestDir | Out-Null
            $tmp = "$CrestExe.download"
            Invoke-WebRequest -Uri $downloadUrl -OutFile $tmp -UseBasicParsing
            $actualSize = (Get-Item $tmp).Length
            if ($expectedSize -gt 0 -and $actualSize -ne $expectedSize) {
                Remove-Item $tmp -Force -ErrorAction SilentlyContinue
                throw "Tamanho invalido ($actualSize != $expectedSize). Download abortado."
            }
            $hash = (Get-FileHash $tmp -Algorithm SHA256).Hash.ToUpperInvariant()
            if ($expectedSha256) {
                if ($hash -ne $expectedSha256) {
                    Remove-Item $tmp -Force -ErrorAction SilentlyContinue
                    throw "SHA-256 divergente! Esperado: $expectedSha256 | Recebido: $hash"
                }
                Write-Host "  SHA-256 verificado: $hash" -ForegroundColor Green
            } else {
                Write-Host "  SHA-256 local (GitHub nao informou digest): $hash" -ForegroundColor DarkYellow
            }
            Move-Item $tmp $CrestExe -Force
            Write-Host "  Crest instalado em $CrestExe" -ForegroundColor Green
            Write-Host "  Aviso: Crest nao tem assinatura digital; o SmartScreen pode pedir confirmacao na 1a execucao." -ForegroundColor DarkYellow
        }
    } else {
        Write-Host "  Abra manualmente a pagina oficial para baixar 'Crest-win-x64.exe':" -ForegroundColor DarkYellow
        Write-Host "  https://github.com/rishii-hub/crest/releases/latest"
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

# 2. Rainmeter
if ($Rainmeter) {
    Write-Step "Rainmeter (motor oficial assinado)"
    $rmExe = 'C:\Program Files\Rainmeter\Rainmeter.exe'
    if (Test-Path $rmExe) {
        Write-Host "  Rainmeter ja esta instalado em $rmExe" -ForegroundColor Green
    } elseif (Get-Command winget -ErrorAction SilentlyContinue) {
        Invoke-Safe "Instalar Rainmeter via winget (Rainmeter.Rainmeter)" {
            winget install --id Rainmeter.Rainmeter --exact --source winget
        }
    } else {
        Write-Host "  winget nao disponivel. Baixe o instalador oficial assinado em: https://www.rainmeter.net/" -ForegroundColor DarkYellow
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
        } elseif (Test-Path 'C:\Program Files\Rainmeter\Rainmeter.exe') {
            Write-Host "  Abra o Rainmeter e carregue 3-4 widgets: Clock, Date/Calendar, Battery, Utilities\WiFi ou Volume."
        }
    }
}

# 4. TranslucentTB
if ($TranslucentTB) {
    Write-Step "TranslucentTB (barra de tarefas transparente)"
    $ttbInstalled = try { Get-AppxPackage -Name '*TranslucentTB*' -ErrorAction SilentlyContinue } catch { $null }
    if ($ttbInstalled) {
        Write-Host "  TranslucentTB ja instalado (Store/MSIX)." -ForegroundColor Green
    } elseif (Get-Command winget -ErrorAction SilentlyContinue) {
        Invoke-Safe "Instalar TranslucentTB via winget (CharlesMilette.TranslucentTB)" {
            winget install --id CharlesMilette.TranslucentTB --exact --source winget
        }
    } else {
        Write-Host "  Recomendado (assinado): abra a Microsoft Store e procure 'TranslucentTB'" -ForegroundColor DarkYellow
        Write-Host "  Link direto: ms-windows-store://pdp/?ProductId=9PF4KZ2VN4W9"
        Write-Host "  Alternativa portatil (Windows 11): https://github.com/TranslucentTB/TranslucentTB/releases/latest"
    }
}

Write-Host "`nConcluido! Use .\integrated\scripts\status.ps1 para conferir o estado." -ForegroundColor Cyan
