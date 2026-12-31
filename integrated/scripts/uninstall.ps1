[CmdletBinding()]
param(
    [switch]$RemoveCrestData,
    [switch]$UninstallApps,
    [switch]$Full,
    [switch]$DryRun
)

$ProgressPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot 'lib.ps1')
$ErrorActionPreference = 'Stop'

# -Full = remover apps E arquivos (nao so desativar)
if ($Full) { $RemoveCrestData = $true; $UninstallApps = $true }

$DocsDir = [Environment]::GetFolderPath('MyDocuments')
if (-not $DocsDir) { $DocsDir = Join-Path $env:USERPROFILE 'Documents' }
$SkinsDst = Join-Path $DocsDir 'Rainmeter\Skins\EveryThing-UI'
$CrestDir = Join-Path $env:LOCALAPPDATA 'Programs\Crest'
$CrestData = Join-Path $env:APPDATA 'Crest'
$CrestUninst = Join-Path $CrestDir 'Uninstall.exe'
$VNotchUninst = Join-Path $env:LOCALAPPDATA 'Programs\V-Notch\uninstall.exe'
$IsletUninst = 'C:\Program Files\Islet\Uninstall Islet.exe'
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

Write-Host "`n=== Desinstalando Setup Windows ===" -ForegroundColor Cyan

# Antes de fechar o Rainmeter: tira os widgets do tema e restaura o wallpaper
& (Join-Path $PSScriptRoot 'theme.ps1') -Revert -DryRun:$DryRun

$toStop = @('Crest', 'V-Notch', 'Islet', 'TranslucentTB', 'Rainmeter')
foreach ($procName in $toStop) {
    $procs = Get-Process -Name $procName -ErrorAction SilentlyContinue
    if ($procs) {
        Invoke-Safe "Fechar processo $procName" {
            $procs | Stop-Process -Force -ErrorAction SilentlyContinue
            $procs | Wait-Process -Timeout 10 -ErrorAction SilentlyContinue
            Write-Host "  Processo $procName encerrado." -ForegroundColor Green
        }
    }
}

if (-not $DryRun) {
    Start-Sleep -Milliseconds 600
}

function Remove-DirWithRetry([string]$Path, [string]$Label) {
    for ($i = 1; $i -le 6; $i++) {
        try {
            if (Test-Path $Path) {
                Remove-Item $Path -Recurse -Force -ErrorAction Stop
            }
            Write-Host "  $Label removido." -ForegroundColor Green
            return
        } catch {
            if ($i -eq 6) {
                Write-Warning "Nao foi possivel remover $Path (arquivo em uso ou acesso negado): $($_.Exception.Message)"
                return
            }
            Start-Sleep -Seconds 1
        }
    }
}

try {
    if (Test-Path $CrestLnk) {
        Invoke-Safe "Remover atalho $CrestLnk" {
            Remove-Item $CrestLnk -Force
            Write-Host "  Atalho de inicializacao do Crest removido." -ForegroundColor Green
        }
    }
} catch { }

# o Crest do perfil completo tem desinstalador proprio (tira inicializacao e registro)
if (Test-Path $CrestUninst) {
    Invoke-Safe "Executar o desinstalador do Crest" {
        Start-Process -FilePath $CrestUninst -ArgumentList '/quiet' -PassThru | Wait-Process
        Start-Sleep -Seconds 4
    }
}

if (Test-Path $CrestDir) {
    Invoke-Safe "Remover pasta $CrestDir" {
        Remove-DirWithRetry -Path $CrestDir -Label "Crest ($CrestDir)"
    }
}

if ($RemoveCrestData -and (Test-Path $CrestData)) {
    Invoke-Safe "Remover dados em $CrestData" {
        Remove-Item $CrestData -Recurse -Force
        Write-Host "  Dados do Crest removidos." -ForegroundColor Green
    }
} elseif (Test-Path $CrestData) {
    Write-Host "  Dados mantidos em $CrestData (use -RemoveCrestData para apagar)." -ForegroundColor DarkYellow
}

if (Test-Path $VNotchUninst) {
    if ($UninstallApps) {
        Invoke-Safe "Executar o desinstalador do V-Notch" { Start-Process -FilePath $VNotchUninst -ArgumentList '/S' -Wait }
    } else {
        Write-Host "  V-Notch encontrado (use -UninstallApps ou Configuracoes > Aplicativos para remover)." -ForegroundColor DarkYellow
    }
}

if (Test-Path $IsletUninst) {
    if ($UninstallApps) {
        Invoke-Safe "Executar desinstalador oficial do Islet" {
            Start-Process -FilePath $IsletUninst -ArgumentList '/S' -Wait   # silencioso; pede UAC
        }
    } else {
        Write-Host "  Islet encontrado (use -UninstallApps ou Configuracoes > Aplicativos para remover)." -ForegroundColor DarkYellow
    }
}

try {
    if (Test-Path $SkinsDst) {
        Invoke-Safe "Remover skins em $SkinsDst" {
            Remove-DirWithRetry -Path $SkinsDst -Label "Skins EveryThing-UI"
        }
    }
} catch { }

function Remove-Folder([string]$Path) {
    if (Test-Path -LiteralPath $Path) {
        Invoke-Safe "Apagar $Path" { Remove-DirWithRetry -Path $Path -Label $Path }
    }
}

if ($UninstallApps) {
    # Apps da Store (MSIX): remover o pacote apaga tambem os dados dele
    foreach ($pattern in '*TranslucentTB*') {
        $pkg = Get-AppxPackage -Name $pattern -ErrorAction SilentlyContinue
        if ($pkg) {
            Invoke-Safe "Desinstalar $($pkg.Name)" {
                $pkg | Remove-AppxPackage
                Write-Host "  $($pkg.Name) desinstalado." -ForegroundColor Green
            }
        }
    }
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        $ids = @('Rainmeter.Rainmeter')
        foreach ($id in $ids) {
            Invoke-Safe "Desinstalar $id via winget" { Invoke-Winget 'uninstall' $id "Removendo $(($id -split '\.')[-1])" @('--silent') }
        }
    } else {
        Write-Host "  Para remover o Rainmeter, use Configuracoes > Aplicativos." -ForegroundColor DarkYellow
    }
} else {
    Write-Host "`n  Rainmeter, TranslucentTB e V-Notch continuam instalados." -ForegroundColor DarkYellow
    Write-Host "  Para remover apps e arquivos, rode com -Full." -ForegroundColor DarkYellow
}

if ($Full) {
    Remove-Folder (Join-Path $env:APPDATA 'Rainmeter')
    Remove-Folder (Join-Path $env:APPDATA 'Islet')
    Remove-Folder (Join-Path $env:APPDATA 'V-Notch')
    Remove-Folder (Join-Path $env:LOCALAPPDATA 'V-Notch')
    Remove-Folder (Join-Path $env:APPDATA 'win-setup-leve')
    # Da pasta de skins so sai o que veio deste setup; skins de outras origens ficam
    $skinRoot = Join-Path $DocsDir 'Rainmeter\Skins'
    Remove-Folder (Join-Path $skinRoot 'illustro')
    $vault = Join-Path $skinRoot '@Vault'
    if ((Test-Path $vault) -and -not (Get-ChildItem $vault -Recurse -File)) { Remove-Folder $vault }
    if ((Test-Path $skinRoot) -and -not (Get-ChildItem $skinRoot -ErrorAction SilentlyContinue)) {
        Remove-Folder (Join-Path $DocsDir 'Rainmeter')
    }
}

Write-Host "`nPronto!" -ForegroundColor Cyan

# Residuos: entradas de inicializacao que apontam para programas que ja nao existem
$runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
foreach ($name in 'Crest', 'V-Notch', 'electron.app.Islet') {
    $command = (Get-ItemProperty $runKey -Name $name -ErrorAction SilentlyContinue).$name
    if ($command -and $command -match '^"([^"]+)"' -and -not (Test-Path -LiteralPath $Matches[1])) {
        Invoke-Safe "Remover inicializacao orfa: $name" { Remove-ItemProperty $runKey -Name $name }
    }
}
