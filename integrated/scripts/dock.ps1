# Dock do tema: apps instalados, icones do Windows e cores do wallpaper.
# Usado pelo theme.ps1, pelo ui.ps1 (previa) e pelo winbar.ps1 (o dock). Carregar com '. dock.ps1'.
Add-Type -AssemblyName PresentationCore, WindowsBase

if (-not ('Win32.ShellImage' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace Win32 {
    public static class ShellImage {
        [ComImport, Guid("bcc18b79-ba16-442f-80c4-8a59c30c463b"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IFactory { [PreserveSig] int GetImage(SIZE size, int flags, out IntPtr bitmap); }
        [StructLayout(LayoutKind.Sequential)] struct SIZE { public int cx, cy; }
        [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)]
        static extern void SHCreateItemFromParsingName(string path, IntPtr context, [MarshalAs(UnmanagedType.LPStruct)] Guid iid, out IFactory item);
        [DllImport("gdi32.dll")] public static extern bool DeleteObject(IntPtr handle);
        // flags: 0 = miniatura ou icone ; 8 = somente miniatura
        public static IntPtr Get(string path, int size, int flags) {
            IFactory item;
            SHCreateItemFromParsingName(path, IntPtr.Zero, typeof(IFactory).GUID, out item);
            IntPtr bitmap;
            SIZE s; s.cx = size; s.cy = size;
            int result = item.GetImage(s, flags, out bitmap);
            Marshal.ReleaseComObject(item);
            if (result != 0) Marshal.ThrowExceptionForHR(result);
            return bitmap;
        }
    }
}
'@
}

# icone de um app ou miniatura de um video, como imagem do WPF
function Get-ShellBitmap([string]$Path, [int]$Size, [int]$Flags = 0) {
    $handle = [Win32.ShellImage]::Get($Path, $Size, $Flags)
    try {
        $bitmap = [Windows.Interop.Imaging]::CreateBitmapSourceFromHBitmap($handle, [IntPtr]::Zero,
            [Windows.Int32Rect]::Empty, [Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions())
        $bitmap.Freeze()
        return $bitmap
    } finally { [void][Win32.ShellImage]::DeleteObject($handle) }
}

function Save-Png($Bitmap, [string]$File) {
    $encoder = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($Bitmap))
    $stream = [IO.File]::Create($File)
    try { $encoder.Save($stream) } finally { $stream.Close() }
}

# ---------- Apps ----------
# escolhidos no proprio dock (botao direito > fixar ou desafixar); sem o arquivo, valem os sugeridos abaixo
$DockPinsFile = Join-Path $env:APPDATA 'win-setup-leve\dock-fixos.json'

# somente os que existem neste PC entram no dock
function Get-DockApps {
    if (Test-Path -LiteralPath $DockPinsFile) {
        return (Get-Content -LiteralPath $DockPinsFile -Raw -Encoding UTF8 | ConvertFrom-Json).Apps
    }
    $wanted = @(
        @{ Match = '^Microsoft Edge$'; Process = 'msedge.exe' }
        @{ Match = '^Alienware Command Center$' }
        @{ Match = '^Discord$'; Process = 'Discord.exe' }
        @{ Match = 'Opera'; Process = 'opera.exe' }
        @{ Match = '^(Explorador de Arquivos|File Explorer)$' }
        @{ Match = '^Spotify$'; Process = 'Spotify.exe' }
        @{ Match = '^Crunchyroll$' }
        @{ Match = '^WhatsApp$' }
        @{ Match = '^Antigravity'; Process = 'Antigravity IDE.exe' }
        @{ Match = '^Microsoft Store$' }
    )
    $installed = @(Get-StartApps)
    foreach ($w in $wanted) {
        $app = $installed | Where-Object { $_.Name -match $w.Match } | Select-Object -First 1
        if (-not $app) { continue }
        $process = $w.Process
        if (-not $process -and $app.AppID -match '^(.+)_[^_!]+!(.+)$') {
            # app da Store: o nome do executavel vem do manifesto
            $id = $Matches[2]
            $pkg = Get-AppxPackage -Name $Matches[1] -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($pkg) {
                $manifest = Get-AppxPackageManifest $pkg
                $exe = @($manifest.Package.Applications.Application) | Where-Object { $_.Id -eq $id } | Select-Object -First 1
                if ($exe.Executable) { $process = Split-Path -Leaf $exe.Executable }
            }
        }
        [PSCustomObject]@{ Name = $app.Name; Target = "shell:AppsFolder\$($app.AppID)"; Process = $process }
    }
    [PSCustomObject]@{ Name = 'Lixeira'; Target = '::{645FF040-5081-101B-9F08-00AA002F954E}'; Process = $null }
}

# ---------- Cores ----------
function ConvertFrom-Hsv([double]$H, [double]$S, [double]$V) {
    $f = { param($n) $k = ($n + $H / 60) % 6; [int](255 * ($V - $V * $S * [math]::Max(0.0, [math]::Min([math]::Min($k, 4.0 - $k), 1.0)))) }
    @((& $f 5), (& $f 3), (& $f 1))
}

# Imagem: le direto. Video: usa a miniatura que o Windows gera.
# Devolve cores no formato do Rainmeter (R,G,B[,A]).
function Get-WallpaperPalette([string]$File) {
    if ($File -match '\.(mp4|webm|mkv|mov|avi)$') {
        $source = Get-ShellBitmap (Resolve-Path -LiteralPath $File).Path 256 8
    } else {
        $source = New-Object Windows.Media.Imaging.BitmapImage
        $source.BeginInit()
        $source.CacheOption = 'OnLoad'
        $source.DecodePixelWidth = 96
        $source.UriSource = [Uri](Resolve-Path -LiteralPath $File).Path
        $source.EndInit()
    }
    $rgb = New-Object Windows.Media.Imaging.FormatConvertedBitmap $source, ([Windows.Media.PixelFormats]::Bgra32), $null, 0
    $stride = $rgb.PixelWidth * 4
    $pixels = New-Object byte[] ($stride * $rgb.PixelHeight)
    $rgb.CopyPixels($pixels, $stride, 0)

    # agrupa por matiz, dando mais peso as cores vivas
    $weight = New-Object double[] 24
    $hueSum = New-Object double[] 24
    $satSum = New-Object double[] 24
    for ($i = 0; $i -lt $pixels.Length; $i += 4) {
        $b = $pixels[$i] / 255; $g = $pixels[$i + 1] / 255; $r = $pixels[$i + 2] / 255
        $max = [math]::Max($r, [math]::Max($g, $b)); $min = [math]::Min($r, [math]::Min($g, $b))
        $delta = $max - $min
        if ($delta -lt 0.08 -or $max -lt 0.2) { continue }
        $h = if ($max -eq $r) { 60 * ((($g - $b) / $delta + 6) % 6) }
            elseif ($max -eq $g) { 60 * (($b - $r) / $delta + 2) }
            else { 60 * (($r - $g) / $delta + 4) }
        $bin = [int][math]::Floor($h / 15) % 24
        $w = $delta * $delta * $max
        $weight[$bin] += $w; $hueSum[$bin] += $h * $w; $satSum[$bin] += ($delta / $max) * $w
    }
    $best = 0
    for ($i = 1; $i -lt 24; $i++) { if ($weight[$i] -gt $weight[$best]) { $best = $i } }

    if ($weight[$best] -gt 0) {
        $hue = $hueSum[$best] / $weight[$best]
        $sat = [math]::Max(0.45, [math]::Min(0.85, $satSum[$best] / $weight[$best]))
        $tint = 0.5
    } else {
        $hue = 220; $sat = 0.0; $tint = 0.0   # wallpaper sem cor: dock neutro
    }
    @{
        Panel  = ((ConvertFrom-Hsv $hue $tint 0.16) + 225) -join ','
        Border = ((ConvertFrom-Hsv $hue $sat 0.85) + 110) -join ','
        Accent = (ConvertFrom-Hsv $hue $sat 1.0) -join ','
        Text   = (ConvertFrom-Hsv $hue ($tint * 0.12) 0.97) -join ','
        Second = (ConvertFrom-Hsv (($hue + 35) % 360) $sat 1.0) -join ','
        Light  = (ConvertFrom-Hsv $hue ($sat * 0.4) 1.0) -join ','
        Muted  = (ConvertFrom-Hsv $hue ($tint * 0.3) 0.72) -join ','
    }
}

# Cores dos widgets: as do tema; com wallpaper proprio, as tiradas dele
function Get-WidgetColors([string]$ThemeInc, $Palette) {
    $colors = @{}
    foreach ($line in Get-Content -LiteralPath $ThemeInc) {
        if ($line -match '^(\w+)=(.*)$') { $colors[$Matches[1]] = $Matches[2] }
    }
    if ($Palette) {
        $colors.Cyan = $Palette.Accent
        $colors.Magenta = $Palette.Second
        $colors.Amber = $Palette.Light
        $colors.TextColor = $Palette.Text
        $colors.Muted = $Palette.Muted
        $colors.Panel = $Palette.Panel
        $colors.Border = $Palette.Border
        $colors.TaskbarColor = -join (($Palette.Panel -split ',')[0..2] | ForEach-Object { '{0:X2}' -f [int]$_ }) + '66'
    }
    $colors
}

# ---------- Dados do dock ----------
# icones e cores que o winbar.ps1 le
function Write-DockData([string]$Folder, $Palette) {
    New-Item -ItemType Directory -Force -Path (Join-Path $Folder 'icons') | Out-Null
    $i = 0
    $apps = @(foreach ($app in Get-DockApps) {
        try { Save-Png (Get-ShellBitmap $app.Target 80) (Join-Path $Folder "icons\$i.png") } catch { continue }
        $target = if ($app.Name -eq 'Lixeira') { 'shell:RecycleBinFolder' } else { $app.Target }
        [PSCustomObject]@{ Name = $app.Name; Target = $target; Process = $app.Process; Icon = "icons\$i.png" }
        $i++
    })
    $data = [PSCustomObject]@{ Palette = $Palette; Apps = $apps }
    Set-Content -LiteralPath (Join-Path $Folder 'dock.json') -Value ($data | ConvertTo-Json -Depth 4) -Encoding UTF8
}
