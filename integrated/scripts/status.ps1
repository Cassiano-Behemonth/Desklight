[CmdletBinding()]
param([switch]$AsObject)   # AsObject: devolve as linhas (usado pela janela)

$DocsDir = [Environment]::GetFolderPath('MyDocuments')
if (-not $DocsDir) { $DocsDir = Join-Path $env:USERPROFILE 'Documents' }
$SkinsDst = Join-Path $DocsDir 'Rainmeter\Skins\EveryThing-UI'
$CrestExe = Join-Path $env:LOCALAPPDATA 'Programs\Crest\Crest.exe'
$VNotchExe = Join-Path $env:LOCALAPPDATA 'Programs\V-Notch\V-Notch.exe'
$StartupDir = [Environment]::GetFolderPath('Startup')
if (-not $StartupDir) { $StartupDir = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Startup' }
$CrestLnk = Join-Path $StartupDir 'Crest.lnk'
$RmExe = 'C:\Program Files\Rainmeter\Rainmeter.exe'

$cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
Write-Host "`n=== Status - Setup Windows ===" -ForegroundColor Cyan
if ($cv) {
    Write-Host "Sistema: Windows $($cv.DisplayVersion) Build $($cv.CurrentBuild).$($cv.UBR)"
}

$hasDotNet8 = $false
try {
    $rt = & dotnet --list-runtimes 2>$null
    $hasDotNet8 = [bool]($rt | Where-Object { $_ -match '^Microsoft\.WindowsDesktop\.App 8\.' })
} catch { }
Write-Host ".NET 8 Desktop Runtime: $(if ($hasDotNet8) { 'Instalado' } else { 'Nao instalado' })"

$crestDetail = if (Test-Path $CrestExe) {
    $mb = [math]::Round((Get-Item $CrestExe).Length / 1MB, 1)
    $kind = if (Test-Path (Join-Path (Split-Path -Parent $CrestExe) 'Uninstall.exe')) { 'completo, Namanjeet13' } else { 'leve, small' }
    $st = try { if (Test-Path $CrestLnk) { 'startup ativo' } else { 'startup manual' } } catch { 'startup ?' }
    "$mb MB ($kind, $st)"
} else {
    'Nao instalado'
}

$ttbPkg = try { Get-AppxPackage -Name '*TranslucentTB*' -ErrorAction SilentlyContinue } catch { $null }
$skinsInstalled = try { Test-Path $SkinsDst } catch { $false }
$skinsSize = if ($skinsInstalled) {
    $bytes = (Get-ChildItem -Recurse -File $SkinsDst -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    "$([math]::Round($bytes / 1KB, 1)) KB"
} else {
    'Nao instalado'
}

$rows = @(
    [PSCustomObject]@{
        Componente = 'Crest'
        Instalado  = Test-Path $CrestExe
        Rodando    = [bool](Get-Process -Name 'Crest' -ErrorAction SilentlyContinue)
        Detalhe    = $crestDetail
    },
    [PSCustomObject]@{
        Componente = 'V-Notch'
        Instalado  = Test-Path $VNotchExe
        Rodando    = [bool](Get-Process -Name 'V-Notch' -ErrorAction SilentlyContinue)
        Detalhe    = if (Test-Path $VNotchExe) { $VNotchExe } else { 'Nao instalado' }
    },
    [PSCustomObject]@{
        Componente = 'Rainmeter'
        Instalado  = Test-Path $RmExe
        Rodando    = [bool](Get-Process -Name 'Rainmeter' -ErrorAction SilentlyContinue)
        Detalhe    = if (Test-Path $RmExe) { $RmExe } else { 'Nao encontrado em Program Files' }
    },
    [PSCustomObject]@{
        Componente = 'EveryThing-UI Slim'
        Instalado  = $skinsInstalled
        Rodando    = '-'
        Detalhe    = $skinsSize
    },
    [PSCustomObject]@{
        Componente = 'TranslucentTB'
        Instalado  = [bool]$ttbPkg
        Rodando    = [bool](Get-Process -Name 'TranslucentTB' -ErrorAction SilentlyContinue)
        Detalhe    = if (-not $ttbPkg) { 'Nao instalado (ou portatil)' }
            elseif (Test-Path (Join-Path $env:APPDATA 'win-setup-leve\translucenttb.pausado.txt')) { "Store v$($ttbPkg.Version) (pausado: o dock ja esconde a barra)" }
            else { "Store v$($ttbPkg.Version)" }
    }
)

if ($AsObject) { $rows } else { $rows | Format-Table -AutoSize }
