[CmdletBinding()]
param(
    [switch]$RemoveCrestData,
    [switch]$UninstallApps,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

$DocsDir = [Environment]::GetFolderPath('MyDocuments')
if (-not $DocsDir) { $DocsDir = Join-Path $env:USERPROFILE 'Documents' }
$SkinsDst = Join-Path $DocsDir 'Rainmeter\Skins\EveryThing-UI'
$CrestDir = Join-Path $env:LOCALAPPDATA 'Programs\Crest'
$CrestData = Join-Path $env:APPDATA 'Crest'
$StartupDir = [Environment]::GetFolderPath('Startup')
if (-not $StartupDir) { $StartupDir = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup' }
$CrestLnk = Join-Path $StartupDir 'Crest.lnk'

function Invoke-Safe([string]$Desc, [scriptblock]$Action) {
    if ($DryRun) {
        Write-Host "  [DryRun] $Desc" -ForegroundColor DarkGray
    } else {
        & $Action
    }
}

Write-Host "`n=== Desinstalando Setup Windows Leve ===" -ForegroundColor Cyan

# Parar processos em execucao
foreach ($procName in @('Crest', 'TranslucentTB', 'Rainmeter')) {
    $procs = Get-Process -Name $procName -ErrorAction SilentlyContinue
    if ($procs) {
        Invoke-Safe "Fechar processo $procName" {
            $procs | Stop-Process -Force
            Write-Host "  Processo $procName encerrado." -ForegroundColor Green
        }
    }
}

# Remover atalho de inicializacao do Crest
if (Test-Path $CrestLnk) {
    Invoke-Safe "Remover atalho $CrestLnk" {
        Remove-Item $CrestLnk -Force
        Write-Host "  Atalho de inicializacao do Crest removido." -ForegroundColor Green
    }
}

# Remover binario do Crest
if (Test-Path $CrestDir) {
    Invoke-Safe "Remover pasta $CrestDir" {
        Remove-Item $CrestDir -Recurse -Force
        Write-Host "  Crest removido de $CrestDir." -ForegroundColor Green
    }
}

# Opcional: remover dados/config do Crest
if ($RemoveCrestData -and (Test-Path $CrestData)) {
    Invoke-Safe "Remover dados em $CrestData" {
        Remove-Item $CrestData -Recurse -Force
        Write-Host "  Dados do Crest removidos." -ForegroundColor Green
    } elseif (Test-Path $CrestData) {
        Write-Host "  Dados mantidos em $CrestData (use -RemoveCrestData para apagar)." -ForegroundColor DarkYellow
    }
}

# Remover skins EveryThing-UI
if (Test-Path $SkinsDst) {
    Invoke-Safe "Remover skins em $SkinsDst" {
        Remove-Item $SkinsDst -Recurse -Force
        Write-Host "  Skins EveryThing-UI removidas." -ForegroundColor Green
    }
}

# Opcional: desinstalar Rainmeter e TranslucentTB via winget
if ($UninstallApps) {
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        Invoke-Safe "Desinstalar Rainmeter e TranslucentTB via winget" {
            winget uninstall --id Rainmeter.Rainmeter --exact
            winget uninstall --id CharlesMilette.TranslucentTB --exact
        }
    } else {
        Write-Host "  Para remover Rainmeter e TranslucentTB, use Configuracoes > Aplicativos." -ForegroundColor DarkYellow
    }
} else {
    Write-Host "`n  Rainmeter e TranslucentTB podem ser desinstalados em Configuracoes > Aplicativos" -ForegroundColor DarkYellow
    Write-Host "  (ou rode este script com -UninstallApps)." -ForegroundColor DarkYellow
}

Write-Host "`nPronto!" -ForegroundColor Cyan
