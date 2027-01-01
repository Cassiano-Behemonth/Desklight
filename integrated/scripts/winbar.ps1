# Dock proprio (WPF) no lugar da barra do Windows: apps fixos, apps abertos em tempo real,
# midia, rede, volume, bateria e relogio. Deixa a barra do Windows invisivel enquanto roda.
# Dados em dock\dock.json, ao lado deste script (gerado pelo theme.ps1).
# Para: theme.ps1 -Revert (sinaliza o evento abaixo e a barra volta).
param([string]$DataDir = $PSScriptRoot)
$ErrorActionPreference = 'Stop'

$created = $false
$stop = New-Object Threading.EventWaitHandle($false, [Threading.EventResetMode]::ManualReset, 'win-setup-leve-taskbar-stop', [ref]$created)
if (-not $created) { return }   # ja tem um rodando

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms
Add-Type @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public class WinInfo { public IntPtr Handle; public string Exe; public string AppId; public string Title; public string Class; }

public static class Shell {
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential, Pack = 4)] struct PKEY { public Guid id; public int pid; }
    [StructLayout(LayoutKind.Sequential)] struct PROPVARIANT { public ushort vt, r1, r2, r3; public IntPtr p, p2; }
    [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPropertyStore {
        [PreserveSig] int GetCount(out int count);
        [PreserveSig] int GetAt(int index, out PKEY key);
        [PreserveSig] int GetValue(ref PKEY key, out PROPVARIANT value);
    }

    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc p, IntPtr l);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr h, uint cmd);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int index);
    [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr h, int index, int value);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string cls, string title);
    [DllImport("user32.dll")] static extern bool SetLayeredWindowAttributes(IntPtr h, uint key, byte alpha, uint flags);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int attr, out int value, int size);
    [DllImport("shell32.dll")] static extern int SHGetPropertyStoreForWindow(IntPtr h, ref Guid iid, out IPropertyStore store);
    [DllImport("ole32.dll")] static extern int PropVariantClear(ref PROPVARIANT v);
    [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(uint access, bool inherit, uint pid);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32.dll")] public static extern bool FreeConsole();
    [DllImport("psapi.dll")] static extern bool EmptyWorkingSet(IntPtr process);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool QueryFullProcessImageName(IntPtr p, int flags, StringBuilder path, ref int size);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern int GetApplicationUserModelId(IntPtr p, ref int size, StringBuilder id);

    const int GWL_STYLE = -16, GWL_EXSTYLE = -20;
    const int WS_EX_TOOLWINDOW = 0x80, WS_EX_APPWINDOW = 0x40000, WS_EX_LAYERED = 0x80000, WS_EX_NOACTIVATE = 0x8000000;

    [DllImport("oleacc.dll")] static extern int AccessibleObjectFromWindow(IntPtr h, uint id, ref Guid iid, [MarshalAs(UnmanagedType.IUnknown)] out object acc);

    // janela principal do Discord, mesmo minimizada ou na bandeja
    public static IntPtr DiscordWindow() {
        var pids = new HashSet<uint>();
        foreach (var name in new[] { "Discord", "DiscordPTB", "DiscordCanary" })
            foreach (var p in System.Diagnostics.Process.GetProcessesByName(name)) { pids.Add((uint)p.Id); p.Dispose(); }
        IntPtr found = IntPtr.Zero;
        if (pids.Count == 0) return found;
        EnumWindows((h, l) => {
            uint pid; GetWindowThreadProcessId(h, out pid);
            if (!pids.Contains(pid) || Class(h) != "Chrome_WidgetWin_1") return true;
            var title = new StringBuilder(512); GetWindowText(h, title, 512);
            if (!title.ToString().EndsWith("Discord")) return true;
            found = h; return false;
        }, IntPtr.Zero);
        return found;
    }

    // o Chromium so monta a arvore de acessibilidade quando alguem pede
    public static void WakeAccessibility(IntPtr h) {
        Guid iid = new Guid("618736e0-3c3d-11cf-810c-00aa00389b71");
        object acc;
        if (AccessibleObjectFromWindow(h, 0xFFFFFFFC, ref iid, out acc) == 0 && acc != null) Marshal.ReleaseComObject(acc);
    }

    static string Class(IntPtr h) { var s = new StringBuilder(128); GetClassName(h, s, 128); return s.ToString(); }

    static string WindowAppId(IntPtr h) {
        Guid iid = new Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99");
        IPropertyStore store;
        if (SHGetPropertyStoreForWindow(h, ref iid, out store) != 0) return null;
        try {
            PKEY key = new PKEY { id = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), pid = 5 };
            PROPVARIANT v;
            if (store.GetValue(ref key, out v) != 0) return null;
            string result = v.vt == 31 ? Marshal.PtrToStringUni(v.p) : null;
            PropVariantClear(ref v);
            return result;
        } finally { Marshal.ReleaseComObject(store); }
    }

    // as mesmas janelas que a barra do Windows mostraria
    public static WinInfo[] List() {
        var list = new List<WinInfo>();
        uint self = (uint)System.Diagnostics.Process.GetCurrentProcess().Id;
        EnumWindows((h, l) => {
            if (!IsWindowVisible(h)) return true;
            int ex = GetWindowLong(h, GWL_EXSTYLE);
            if ((ex & WS_EX_TOOLWINDOW) != 0 || (ex & WS_EX_NOACTIVATE) != 0) return true;
            if (GetWindow(h, 4) != IntPtr.Zero && (ex & WS_EX_APPWINDOW) == 0) return true;
            int cloaked = 0; DwmGetWindowAttribute(h, 14, out cloaked, 4);
            if (cloaked != 0) return true;
            var title = new StringBuilder(260); GetWindowText(h, title, 260);
            string cls = Class(h);
            if (title.Length == 0 || cls == "Progman" || cls == "Windows.UI.Core.CoreWindow") return true;
            uint pid; GetWindowThreadProcessId(h, out pid);
            if (pid == self) return true;
            var info = new WinInfo { Handle = h, Title = title.ToString(), Class = cls, AppId = WindowAppId(h), Exe = "" };
            IntPtr p = OpenProcess(0x1000, false, pid);
            if (p != IntPtr.Zero) {
                var path = new StringBuilder(1024); int size = path.Capacity;
                if (QueryFullProcessImageName(p, 0, path, ref size)) info.Exe = path.ToString();
                if (info.AppId == null) {
                    var id = new StringBuilder(256); int n = id.Capacity;
                    if (GetApplicationUserModelId(p, ref n, id) == 0) info.AppId = id.ToString();
                }
                CloseHandle(p);
            }
            list.Add(info);
            return true;
        }, IntPtr.Zero);
        return list.ToArray();
    }

    public static void Activate(IntPtr h) { if (IsIconic(h)) ShowWindow(h, 9); SetForegroundWindow(h); }
    public static void Minimize(IntPtr h) { ShowWindow(h, 6); }
    public static void Close(IntPtr h) { PostMessage(h, 0x10, IntPtr.Zero, IntPtr.Zero); }
    public static bool Minimized(IntPtr h) { return IsIconic(h); }
    public static void Key(byte vk) { keybd_event(vk, 0, 0, UIntPtr.Zero); keybd_event(vk, 0, 2, UIntPtr.Zero); }

    // o dock nao rouba o foco nem aparece no Alt+Tab
    public static void NoActivate(IntPtr h) { SetWindowLong(h, GWL_EXSTYLE, GetWindowLong(h, GWL_EXSTYLE) | WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW); }

    // jogo ou video em tela cheia: cobre o monitor principal e nao tem barra de titulo
    public static bool Fullscreen() {
        IntPtr h = GetForegroundWindow();
        string cls = Class(h);
        if (cls == "Progman" || cls == "WorkerW" || cls == "Windows.UI.Core.CoreWindow" || cls.StartsWith("Xaml")) return false;
        RECT r; if (!GetWindowRect(h, out r)) return false;
        return r.L <= 0 && r.T <= 0 && r.R >= GetSystemMetrics(0) && r.B >= GetSystemMetrics(1) && (GetWindowLong(h, GWL_STYLE) & 0x00C00000) != 0x00C00000;
    }

    // devolve ao Windows a memoria usada so para iniciar; o que ainda for preciso volta sozinho
    public static void ReleaseStartupMemory() {
        GC.Collect(); GC.WaitForPendingFinalizers(); GC.Collect();
        using (var self = System.Diagnostics.Process.GetCurrentProcess()) EmptyWorkingSet(self.Handle);
    }

    // transparencia total em vez de esconder: a tecla Windows nao traz a barra de volta
    public static void Taskbar(bool hidden) {
        foreach (string cls in new[] { "Shell_TrayWnd", "Shell_SecondaryTrayWnd" }) {
            IntPtr h = IntPtr.Zero;
            while ((h = FindWindowEx(IntPtr.Zero, h, cls, null)) != IntPtr.Zero) {
                int style = GetWindowLong(h, GWL_EXSTYLE);
                if (hidden) {
                    SetWindowLong(h, GWL_EXSTYLE, style | WS_EX_LAYERED);
                    SetLayeredWindowAttributes(h, 0, 0, 2);
                } else if ((style & WS_EX_LAYERED) != 0) {
                    SetLayeredWindowAttributes(h, 0, 255, 2);
                    SetWindowLong(h, GWL_EXSTYLE, style & ~WS_EX_LAYERED);
                }
            }
        }
    }
}
'@

# Solta o console: se sobrar uma janela de terminal, fechar ela mataria o dock
# sem passar pelo finally (a barra do Windows ficaria invisivel).
[void][Shell]::FreeConsole()

$Log = Join-Path $DataDir 'winbar.log'
function Write-Fault($Record) { try { Set-Content -LiteralPath $Log -Value "$(Get-Date -Format s) $Record $($Record.ScriptStackTrace)" } catch { } }

$dockDir = Join-Path $DataDir 'dock'
$data = Get-Content -LiteralPath (Join-Path $dockDir 'dock.json') -Raw -Encoding UTF8 | ConvertFrom-Json

# cores no formato do Rainmeter: R,G,B[,A]
function New-Brush([string]$Value) {
    $c = [byte[]]($Value -split ',')
    $a = if ($c.Count -gt 3) { $c[3] } else { 255 }
    $brush = New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb($a, $c[0], $c[1], $c[2]))
    $brush.Freeze()
    $brush
}
$panel = New-Brush $data.Palette.Panel
$border = New-Brush $data.Palette.Border
$accent = New-Brush $data.Palette.Accent
$text = New-Brush $data.Palette.Text

$window = [Windows.Markup.XamlReader]::Parse(@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="win-setup-leve dock" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        ResizeMode="NoResize" ShowInTaskbar="False" ShowActivated="False" Topmost="True" SizeToContent="WidthAndHeight"
        FontFamily="Segoe UI" UseLayoutRounding="True">
  <Grid Margin="8,20,8,6">
    <Border x:Name="Back" Height="62" VerticalAlignment="Bottom" CornerRadius="18" BorderThickness="1"/>
    <StackPanel x:Name="Items" Orientation="Horizontal" Margin="10,0" Height="62" VerticalAlignment="Bottom"/>
  </Grid>
</Window>
'@)
$back = $window.FindName('Back')
$back.Background = $panel
$back.BorderBrush = $border
$items = $window.FindName('Items')

function New-Duration([int]$Ms) { New-Object Windows.Duration ([TimeSpan]::FromMilliseconds($Ms)) }
function Start-Animation($Target, $Property, [double]$To, [int]$Ms = 120) {
    $a = New-Object Windows.Media.Animation.DoubleAnimation $To, (New-Duration $Ms)
    $a.EasingFunction = New-Object Windows.Media.Animation.QuadraticEase
    $Target.BeginAnimation($Property, $a)
}

# cresce para cima quando o mouse passa
function Add-Hover($Element, [double]$Factor) {
    $Element.RenderTransformOrigin = New-Object Windows.Point 0.5, 1
    $Element.RenderTransform = New-Object Windows.Media.ScaleTransform 1, 1
    $Element.Resources['factor'] = $Factor
    $Element.Add_MouseEnter({ param($s) $f = $s.Resources['factor']
        Start-Animation $s.RenderTransform ([Windows.Media.ScaleTransform]::ScaleXProperty) $f
        Start-Animation $s.RenderTransform ([Windows.Media.ScaleTransform]::ScaleYProperty) $f })
    $Element.Add_MouseLeave({ param($s)
        Start-Animation $s.RenderTransform ([Windows.Media.ScaleTransform]::ScaleXProperty) 1
        Start-Animation $s.RenderTransform ([Windows.Media.ScaleTransform]::ScaleYProperty) 1 })
}

function Start-Target([string]$Target) { try { Start-Process $Target } catch { Write-Fault $_ } }

# ---------- Iniciar ----------
$start = New-Object Windows.Controls.Border
$start.Width = 40; $start.Height = 40; $start.CornerRadius = 9; $start.Background = $accent
$start.Margin = '2,0,6,0'; $start.ToolTip = 'Iniciar'; $start.Cursor = 'Hand'
$squares = New-Object Windows.Controls.Primitives.UniformGrid
$squares.Rows = 2; $squares.Columns = 2; $squares.Width = 18; $squares.Height = 18
foreach ($n in 1..4) {
    $sq = New-Object Windows.Shapes.Rectangle
    $sq.Width = 8; $sq.Height = 8; $sq.Fill = $panel
    [void]$squares.Children.Add($sq)
}
$start.Child = $squares
Add-Hover $start 1.15
$start.Add_MouseLeftButtonUp({ [Shell]::Key(0x5B) })
[void]$items.Children.Add($start)

# ---------- Apps ----------
# cada entrada: fixo ou aberto, com as janelas dele agora
function New-Entry($Key, [string]$Name, [string]$Target, $Icon, $App) {
    $cell = New-Object Windows.Controls.Grid
    $cell.Width = 48; $cell.Height = 62; $cell.ToolTip = $Name; $cell.Cursor = 'Hand'
    $cell.Background = [Windows.Media.Brushes]::Transparent
    $image = New-Object Windows.Controls.Image
    $image.Width = 40; $image.Height = 40; $image.Source = $Icon
    [Windows.Media.RenderOptions]::SetBitmapScalingMode($image, 'HighQuality')
    Add-Hover $image 1.3
    # o zoom segue o mouse na celula inteira, nao so em cima do desenho
    $cell.Tag = $Key
    $cell.Resources['image'] = $image
    $cell.Add_MouseEnter({ param($s) $t = $s.Resources['image'].RenderTransform
        Start-Animation $t ([Windows.Media.ScaleTransform]::ScaleXProperty) 1.3
        Start-Animation $t ([Windows.Media.ScaleTransform]::ScaleYProperty) 1.3 })
    $cell.Add_MouseLeave({ param($s) $t = $s.Resources['image'].RenderTransform
        Start-Animation $t ([Windows.Media.ScaleTransform]::ScaleXProperty) 1
        Start-Animation $t ([Windows.Media.ScaleTransform]::ScaleYProperty) 1 })
    $dot = New-Object Windows.Shapes.Rectangle
    $dot.Height = 3; $dot.Width = 6; $dot.RadiusX = 1.5; $dot.RadiusY = 1.5; $dot.Fill = $accent
    $dot.VerticalAlignment = 'Bottom'; $dot.Margin = '0,0,0,4'; $dot.Visibility = 'Hidden'
    [void]$cell.Children.Add($image)
    [void]$cell.Children.Add($dot)

    $cell.Add_MouseLeftButtonUp({ param($s) try { Invoke-Entry $script:entries[$s.Tag] } catch { Write-Fault $_ } })
    $cell.Add_MouseDown({ param($s, $e) if ($e.ChangedButton -eq 'Middle') { Start-Target $script:entries[$s.Tag].Target } })

    $menu = New-Object Windows.Controls.ContextMenu
    $open = New-Object Windows.Controls.MenuItem
    $open.Header = 'Abrir nova janela'; $open.Tag = $Key
    $open.Add_Click({ param($s) Start-Target $script:entries[$s.Tag].Target })
    $close = New-Object Windows.Controls.MenuItem
    $close.Header = 'Fechar'; $close.Tag = $Key
    $close.Add_Click({ param($s) foreach ($w in @($script:entries[$s.Tag].Windows)) { [Shell]::Close($w.Handle) } })
    [void]$menu.Items.Add($open)
    [void]$menu.Items.Add($close)
    $cell.ContextMenu = $menu

    [PSCustomObject]@{ Key = $Key; Target = $Target; App = $App; Cell = $cell; Dot = $dot; Windows = @() }
}

function Invoke-Entry($Entry) {
    $open = @($Entry.Windows)
    if (-not $open.Count) { Start-Target $Entry.Target; return }
    $front = [Shell]::GetForegroundWindow()
    $index = -1
    for ($i = 0; $i -lt $open.Count; $i++) { if ($open[$i].Handle -eq $front) { $index = $i } }
    if ($index -lt 0) { [Shell]::Activate($open[0].Handle) }
    elseif ($open.Count -eq 1) { [Shell]::Minimize($front) }
    else { [Shell]::Activate($open[$open.Count - 1].Handle) }   # alterna entre as janelas
}

function Get-Icon([string]$File) {
    $bitmap = New-Object Windows.Media.Imaging.BitmapImage
    $bitmap.BeginInit(); $bitmap.CacheOption = 'OnLoad'; $bitmap.UriSource = [Uri]$File; $bitmap.EndInit()
    $bitmap
}

function New-Separator {
    $line = New-Object Windows.Shapes.Rectangle
    $line.Width = 1; $line.Height = 30; $line.Fill = $border; $line.Margin = '5,0'
    $line
}

$script:entries = @{}
$pinned = @()
foreach ($app in $data.Apps) {
    $key = "pin:$($app.Name)"
    $entry = New-Entry $key $app.Name $app.Target (Get-Icon (Join-Path $dockDir $app.Icon)) $app
    $script:entries[$key] = $entry
    $pinned += $entry
    [void]$items.Children.Add($entry.Cell)
}

# os abertos que nao sao fixos entram aqui
$separator = New-Separator
$separator.Visibility = 'Collapsed'
[void]$items.Children.Add($separator)
$others = New-Object Windows.Controls.StackPanel
$others.Orientation = 'Horizontal'
[void]$items.Children.Add($others)

# ---------- Midia, sistema e relogio ----------
function New-Glyph([int]$Code, [string]$Tip, [scriptblock]$Click, $Parent = $items) {
    $block = New-Object Windows.Controls.TextBlock
    $block.Text = [string][char]$Code
    $block.FontFamily = 'Segoe MDL2 Assets'; $block.FontSize = 16; $block.Foreground = $text
    $block.HorizontalAlignment = 'Center'; $block.VerticalAlignment = 'Center'
    $box = New-Object Windows.Controls.Border
    $box.Width = 30; $box.Height = 40; $box.Background = [Windows.Media.Brushes]::Transparent
    $box.Child = $block; $box.ToolTip = $Tip; $box.Cursor = 'Hand'
    if ($Click) { $box.Add_MouseLeftButtonUp($Click) }
    Add-Hover $box 1.2
    [void]$Parent.Children.Add($box)
    $box
}

# ---------- Voz do Discord ----------
# so aparece durante uma chamada; aperta os botoes do proprio Discord (nao usa conta nem token)
$script:discord = [hashtable]::Synchronized(@{ InCall = $false; Muted = $false; Deaf = $false; Stop = $false
    Commands = [Collections.Queue]::Synchronized((New-Object Collections.Queue)) })

$worker = {
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
    $isButton = New-Object Windows.Automation.PropertyCondition([Windows.Automation.AutomationElement]::ControlTypeProperty, [Windows.Automation.ControlType]::Button)
    # nomes dos botoes em portugues e em ingles
    $names = @{ voice = 'Voz conectada|Voice Connected'; mute = '^(Silenciar|Mute)$'; deafen = '^(Desativar \u00e1udio|Deafen)$'; leave = '^(Desconectar|Disconnect)$' }
    function Get-Toggle($Element) {
        $pattern = $null
        if ($Element.TryGetCurrentPattern([Windows.Automation.TogglePattern]::Pattern, [ref]$pattern)) { $pattern }
    }
    $found = @{}
    $awake = [IntPtr]::Zero
    while (-not $state.Stop) {
        $wait = 800
        try {
            $hwnd = [Shell]::DiscordWindow()
            if ($hwnd -eq [IntPtr]::Zero) { $found = @{}; $state.InCall = $false; $wait = 4000 }
            else {
                if ($hwnd -ne $awake) { [Shell]::WakeAccessibility($hwnd); $awake = $hwnd; $found = @{} }
                if (-not ($found.voice -and $found.voice.Current.Name -match $names.voice)) {
                    $found = @{}
                    $all = [Windows.Automation.AutomationElement]::FromHandle($hwnd).FindAll([Windows.Automation.TreeScope]::Descendants, $isButton)
                    foreach ($e in $all) {
                        $n = $e.Current.Name
                        if (-not $found.voice) { if ($n -match $names.voice) { $found.voice = $e } }
                        elseif (-not $found.leave -and $n -cmatch $names.leave) { $found.leave = $e }
                        if (-not $found.mute -and $n -cmatch $names.mute -and (Get-Toggle $e)) { $found.mute = $e }
                        if (-not $found.deafen -and $n -cmatch $names.deafen -and (Get-Toggle $e)) { $found.deafen = $e }
                    }
                }
                if ($found.voice -and $found.mute -and $found.deafen) {
                    while ($state.Commands.Count) {
                        $command = $state.Commands.Dequeue()
                        if ($command -eq 'leave') {
                            if ($found.leave) { $found.leave.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke() }
                        } else { (Get-Toggle $found[$command]).Toggle() }
                        Start-Sleep -Milliseconds 250
                    }
                    $state.Muted = (Get-Toggle $found.mute).Current.ToggleState -eq 'On'
                    $state.Deaf = (Get-Toggle $found.deafen).Current.ToggleState -eq 'On'
                    $state.InCall = $true
                } else { $found = @{}; $state.InCall = $false; $state.Commands.Clear(); $wait = 3000 }
            }
        } catch { $found = @{}; $state.InCall = $false; $wait = 2000 }
        for ($i = 0; $i -lt $wait -and -not $state.Stop -and -not $state.Commands.Count; $i += 100) { Start-Sleep -Milliseconds 100 }
    }
}

$voicePanel = New-Object Windows.Controls.StackPanel
$voicePanel.Orientation = 'Horizontal'; $voicePanel.Visibility = 'Collapsed'
[void]$items.Children.Add($voicePanel)
[void]$voicePanel.Children.Add((New-Separator))
$micButton = New-Glyph 0xE720 'Silenciar no Discord' { $script:discord.Commands.Enqueue('mute') } $voicePanel
$deafButton = New-Glyph 0xE7F6 "Desativar $([char]0x00E1)udio no Discord" { $script:discord.Commands.Enqueue('deafen') } $voicePanel
$leaveButton = New-Glyph 0xE717 'Sair da chamada' { $script:discord.Commands.Enqueue('leave') } $voicePanel
$red = New-Brush '255,69,58'
$leaveButton.Child.Foreground = $red

function Update-Voice {
    $voicePanel.Visibility = if ($script:discord.InCall) { 'Visible' } else { 'Collapsed' }
    $micButton.Child.Foreground = if ($script:discord.Muted) { $red } else { $text }
    $deafButton.Child.Foreground = if ($script:discord.Deaf) { $red } else { $text }
    $micButton.ToolTip = if ($script:discord.Muted) { 'Voltar a falar no Discord' } else { 'Silenciar no Discord' }
}

[void]$items.Children.Add((New-Separator))
$null = New-Glyph 0xE892 'Anterior' { [Shell]::Key(0xB1) }
$null = New-Glyph 0xE768 'Tocar / pausar' { [Shell]::Key(0xB3) }
$null = New-Glyph 0xE893 "Pr$([char]0x00F3)xima" { [Shell]::Key(0xB0) }
[void]$items.Children.Add((New-Separator))
$null = New-Glyph 0xE701 'Rede' { Start-Target 'ms-settings:network' }
$volume = New-Glyph 0xE767 'Volume (role a rodinha)' { Start-Target 'ms-settings:sound' }
$volume.Add_MouseWheel({ param($s, $e) $vk = if ($e.Delta -gt 0) { 0xAF } else { 0xAE }; [Shell]::Key($vk); [Shell]::Key($vk) })
$battery = New-Glyph 0xE83F 'Bateria' { Start-Target 'ms-settings:batterysaver' }
[void]$items.Children.Add((New-Separator))

$clock = New-Object Windows.Controls.StackPanel
$clock.VerticalAlignment = 'Center'; $clock.Margin = '2,0,4,0'; $clock.MinWidth = 70
$time = New-Object Windows.Controls.TextBlock
$time.FontSize = 16; $time.FontWeight = 'Bold'; $time.Foreground = $text; $time.HorizontalAlignment = 'Right'
$date = New-Object Windows.Controls.TextBlock
$date.FontSize = 11.5; $date.Foreground = $accent; $date.HorizontalAlignment = 'Right'
[void]$clock.Children.Add($time)
[void]$clock.Children.Add($date)
[void]$items.Children.Add($clock)

# ---------- Atualizacao ----------
function Test-Match($Window, $App) {
    $appId = $App.Target -replace '^shell:AppsFolder\\', ''
    if ($Window.AppId -and $Window.AppId -eq $appId) { return $true }
    if ($appId -eq 'Microsoft.Windows.Explorer') { return $Window.Class -eq 'CabinetWClass' }
    return [bool]($App.Process -and $Window.Exe -and (Split-Path -Leaf $Window.Exe) -eq $App.Process)
}

$script:iconCache = @{}
function Add-Other([string]$Key, $Window) {
    $target = $Window.Exe
    $name = $Window.Title
    $icon = $null
    if ($Window.AppId) {
        try {
            $icon = Get-ShellBitmap "shell:AppsFolder\$($Window.AppId)" 80
            $target = "shell:AppsFolder\$($Window.AppId)"
        } catch { }
    }
    if (-not $icon -and $Window.Exe) { try { $icon = Get-ShellBitmap $Window.Exe 80 } catch { } }
    if ($Window.Exe -and (Split-Path -Leaf $Window.Exe) -ne 'ApplicationFrameHost.exe') {
        $description = [Diagnostics.FileVersionInfo]::GetVersionInfo($Window.Exe).FileDescription
        if ($description) { $name = $description }
    }
    $entry = New-Entry $Key $name $target $icon $null
    $script:entries[$Key] = $entry
    [void]$others.Children.Add($entry.Cell)
    # entra abrindo espaco
    $entry.Cell.Width = 0
    Start-Animation $entry.Cell ([Windows.FrameworkElement]::WidthProperty) 48 180
    $entry
}

function Update-Windows {
    $found = @{}
    foreach ($w in [Shell]::List()) {
        $entry = $pinned | Where-Object { Test-Match $w $_.App } | Select-Object -First 1
        $key = if ($entry) { $entry.Key } elseif ($w.AppId) { "app:$($w.AppId)" } else { "exe:$($w.Exe)" }
        if (-not $found.ContainsKey($key)) { $found[$key] = New-Object Collections.Generic.List[object] }
        $found[$key].Add($w)
    }
    foreach ($key in @($found.Keys)) {
        if (-not $script:entries.ContainsKey($key)) { $null = Add-Other $key $found[$key][0] }
    }
    $front = [Shell]::GetForegroundWindow()
    foreach ($entry in @($script:entries.Values)) {
        # ordem fixa pelo identificador, para alternar sempre na mesma sequencia
        $list = @(if ($found.ContainsKey($entry.Key)) { $found[$entry.Key] | Sort-Object { $_.Handle.ToInt64() } })
        if (-not $list.Count -and -not $entry.App) {
            $others.Children.Remove($entry.Cell)
            $script:entries.Remove($entry.Key)
            continue
        }
        # a janela em uso vai para a frente da lista
        $active = @($list | Where-Object { $_.Handle -eq $front })
        if ($active.Count) { $list = @($active) + @($list | Where-Object { $_.Handle -ne $front }) }
        $entry.Windows = $list
        $entry.Dot.Visibility = if ($list.Count) { 'Visible' } else { 'Hidden' }
        $entry.Dot.Width = if ($active.Count) { 16 } else { 6 }
    }
    $separator.Visibility = if ($others.Children.Count) { 'Visible' } else { 'Collapsed' }
}

function Update-Status {
    $now = Get-Date
    $time.Text = $now.ToString('HH:mm')
    $date.Text = $now.ToString('dd/MM/yyyy')
    $level = [Windows.Forms.SystemInformation]::PowerStatus.BatteryLifePercent
    $battery.ToolTip = if ($level -le 1) { "Bateria: $([int]($level * 100))%" } else { 'Sem bateria' }
}

# Get-ShellBitmap: o mesmo leitor de icones do dock.ps1
. (Join-Path $DataDir 'dock.ps1')

function Set-Position {
    $window.Left = [math]::Round(([Windows.SystemParameters]::PrimaryScreenWidth - $window.ActualWidth) / 2)
    $window.Top = [Windows.SystemParameters]::PrimaryScreenHeight - $window.ActualHeight
}
$window.Add_SizeChanged({ Set-Position })
$window.Add_SourceInitialized({ [Shell]::NoActivate((New-Object Windows.Interop.WindowInteropHelper $window).Handle) })
$window.Add_Closed({ $window.Dispatcher.InvokeShutdown() })

$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(300)
$timer.Add_Tick({
    try {
        if ($stop.WaitOne(0)) { $timer.Stop(); $window.Close(); return }
        [Shell]::Taskbar($true)   # repete para cobrir reinicio do Explorer
        $hide = [Shell]::Fullscreen()
        $window.Visibility = if ($hide) { 'Hidden' } else { 'Visible' }
        Update-Windows
        Update-Status
        Update-Voice
    } catch { Write-Fault $_ }
})

# uma vez so: repetir trocaria memoria por CPU
$trim = New-Object Windows.Threading.DispatcherTimer
$trim.Interval = [TimeSpan]::FromSeconds(15)
$trim.Add_Tick({ $trim.Stop(); try { [Shell]::ReleaseStartupMemory() } catch { Write-Fault $_ } })

try {
    Update-Status
    Update-Windows
    $window.Show()
    Set-Position
    [Shell]::Taskbar($true)
    $timer.Start()
    $trim.Start()
    $runspace = [runspacefactory]::CreateRunspace()
    $runspace.ApartmentState = 'MTA'
    $runspace.Open()
    $runspace.SessionStateProxy.SetVariable('state', $script:discord)
    $voiceJob = [powershell]::Create()
    $voiceJob.Runspace = $runspace
    $null = $voiceJob.AddScript($worker.ToString()).BeginInvoke()
    [Windows.Threading.Dispatcher]::Run()
} catch {
    Write-Fault $_
    throw
} finally {
    $script:discord.Stop = $true
    [Shell]::Taskbar($false)
    $stop.Dispose()
}
