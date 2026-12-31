[CmdletBinding()]
param()

$DocsDir = [Environment]::GetFolderPath('MyDocuments')
if (-not $DocsDir) { $DocsDir = Join-Path $env:USERPROFILE 'Documents' }
$SkinsDst = Join-Path $DocsDir 'Rainmeter\Skins\EveryThing-UI'
$CrestExe = Join-Path $env:LOCALAPPDATA 'Programs\Crest\Crest.exe'
$StartupDir = [Environment]::GetFolderPath('Startup')
if (-not $StartupDir) { $StartupDir = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup' }
$CrestLnk = Join-Path $StartupDir 'Crest.lnk'
$RmExe = 'C:\Program Files\Rainmeter\Rainmeter.exe'

$cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
Write-Host "`n=== Status — Setup Windows Leve ===" -ForegroundColor Cyan
if ($cv) {
    Write-Host "Sistema: Windows $($cv.DisplayVersion) Build $($cv.CurrentBuild).$($cv.UBR)"
}

$ttbPkg = try { Get-AppxPackage -Name '*TranslucentTB*' -ErrorAction SilentlyContinue } catch { $null }
$skinsSize = if (Test-Path $SkinsDst) {
    $bytes = (Get-ChildItem -Recurse -File $SkinsDst -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    "$([math]::Round($bytes / 1KB, 1)) KB"
} else { 'Nao instalado' }

$rows = @(
    [PSCustomObject]@{
        Componente = 'Crest'
        Instalado  = Test-Path $CrestExe
        Rodando    = [bool](Get-Process -Name 'Crest' -ErrorAction SilentlyContinue)
        Detalhe    = if (Test-Path $CrestLnk) { 'Startup: atalho ativo' } else { 'Startup: manual' }
    },
    [PSCustomObject]@{
        Componente = 'Rainmeter'
        Instalado  = Test-Path $RmExe
        Rodando    = [bool](Get-Process -Name 'Rainmeter' -ErrorAction SilentlyContinue)
        Detalhe    = if (Test-Path $RmExe) { $RmExe } else { 'Nao encontrado em Program Files' }
    },
    [PSCustomObject]@{
        Componente = 'EveryThing-UI Slim'
        Instalado  = Test-Path $SkinsDst
        Rodando    = '-'
        Detalhe    = $skinsSize
    },
    [PSCustomObject]@{
        Componente = 'TranslucentTB'
        Instalado  = [bool]$ttbPkg
        Rodando    = [bool](Get-Process -Name 'TranslucentTB' -ErrorAction SilentlyContinue)
        Detalhe    = if ($ttbPkg) { "Store v$($ttbPkg.Version)" } else { 'Nao instalado (ou portatil)' }
    }
)

$rows | Format-Table -AutoSize
