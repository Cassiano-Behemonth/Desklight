# Dock proprio (WPF) no lugar da barra do Windows, um em cada monitor: apps fixos, apps abertos em
# tempo real, midia, rede, volume, bateria e relogio. Deixa a barra do Windows invisivel enquanto roda.
# Dados em dock\dock.json, ao lado deste script (gerado pelo theme.ps1).
# Para: theme.ps1 -Revert (sinaliza o evento abaixo e a barra volta).
param([string]$DataDir = $PSScriptRoot)
$ErrorActionPreference = 'Stop'

$created = $false
$stop = New-Object Threading.EventWaitHandle($false, [Threading.EventResetMode]::ManualReset, 'win-setup-leve-taskbar-stop', [ref]$created)
if (-not $created) { return }   # ja tem um rodando

Add-Type @'
using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;
using System.Text;

public class WinInfo { public IntPtr Handle; public string Exe; public string AppId; public string Title; public string Class; }
public class ScreenInfo { public string Name; public IntPtr Handle; public int L, T, R, B; }

[StructLayout(LayoutKind.Sequential, Pack = 4)] struct PKEY { public Guid id; public int pid; }
[StructLayout(LayoutKind.Sequential)] struct PROPVARIANT { public ushort vt, r1, r2, r3; public IntPtr p, p2; }
[ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IPropertyStore {
    [PreserveSig] int GetCount(out int count);
    [PreserveSig] int GetAt(int index, out PKEY key);
    [PreserveSig] int GetValue(ref PKEY key, out PROPVARIANT value);
}

public static class Shell {
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }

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
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct MONITORINFO { public int Size; public RECT Area, Work; public uint Flags; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string Name; }
    delegate bool MonitorProc(IntPtr monitor, IntPtr dc, IntPtr area, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumDisplayMonitors(IntPtr dc, IntPtr clip, MonitorProc p, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool GetMonitorInfo(IntPtr monitor, ref MONITORINFO info);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromWindow(IntPtr h, uint flags);
    [DllImport("shcore.dll")] static extern int GetDpiForMonitor(IntPtr monitor, int type, out uint x, out uint y);
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr context);
    [StructLayout(LayoutKind.Sequential)] struct POINT { public int X, Y; }
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int t, uint flags);
    [DllImport("user32.dll")] static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern void mouse_event(uint flags, int x, int y, uint data, UIntPtr extra);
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
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int PrivateExtractIcons(string file, int index, int w, int h, IntPtr[] icons, int[] ids, int count, int flags);
    [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr icon);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool QueryFullProcessImageName(IntPtr p, int flags, StringBuilder path, ref int size);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern int GetApplicationUserModelId(IntPtr p, ref int size, StringBuilder id);

    const int GWL_STYLE = -16, GWL_EXSTYLE = -20;
    const int WS_EX_TOPMOST = 0x8, WS_EX_TRANSPARENT = 0x20, WS_EX_TOOLWINDOW = 0x80, WS_EX_APPWINDOW = 0x40000, WS_EX_LAYERED = 0x80000, WS_EX_NOACTIVATE = 0x8000000;

    // cada monitor pode ter uma escala; sem isto o dock ficaria borrado nos que diferem do principal. Antes de carregar o WPF.
    public static void PerMonitorScale() { SetProcessDpiAwarenessContext((IntPtr)(-4)); }

    public static ScreenInfo[] Screens() {
        var list = new List<ScreenInfo>();
        EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, (m, dc, area, l) => {
            var i = new MONITORINFO(); i.Size = Marshal.SizeOf(i);
            if (GetMonitorInfo(m, ref i)) list.Add(new ScreenInfo { Name = i.Name, Handle = m, L = i.Area.L, T = i.Area.T, R = i.Area.R, B = i.Area.B });
            return true;
        }, IntPtr.Zero);
        return list.ToArray();
    }

    // no meio da borda de baixo do monitor
    public static void Place(IntPtr h, ScreenInfo s) {
        RECT r; if (!GetWindowRect(h, out r)) return;
        int left = s.L + (s.R - s.L - (r.R - r.L)) / 2, top = s.B - (r.B - r.T);
        if (r.L != left || r.T != top) SetWindowPos(h, IntPtr.Zero, left, top, 0, 0, 0x15);
    }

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
    // Iniciar ou pesquisa em uso neste monitor
    public static bool StartOpen(ScreenInfo s) {
        IntPtr h = GetForegroundWindow(); int cloaked = 0;
        if (Class(h) != "Windows.UI.Core.CoreWindow" || MonitorFromWindow(h, 2) != s.Handle) return false;
        DwmGetWindowAttribute(h, 14, out cloaked, 4);
        return cloaked == 0;
    }
    public static void Focus(IntPtr h) { SetForegroundWindow(h); }
    public static IntPtr LoadIcon(string file, int index, int size) {
        var icons = new IntPtr[1];
        return PrivateExtractIcons(file, index, size, size, icons, new int[1], 1, 0) > 0 ? icons[0] : IntPtr.Zero;
    }
    public static void Minimize(IntPtr h) { ShowWindow(h, 6); }
    public static void Close(IntPtr h) { PostMessage(h, 0x10, IntPtr.Zero, IntPtr.Zero); }
    public static bool Minimized(IntPtr h) { return IsIconic(h); }
    public static void Key(byte vk) { keybd_event(vk, 0, 0, UIntPtr.Zero); keybd_event(vk, 0, 2, UIntPtr.Zero); }
    public static void Combo(byte hold, byte vk) { keybd_event(hold, 0, 0, UIntPtr.Zero); Key(vk); keybd_event(hold, 0, 2, UIntPtr.Zero); }

    // o dock nao rouba o foco nem aparece no Alt+Tab
    public static void NoActivate(IntPtr h) { SetWindowLong(h, GWL_EXSTYLE, GetWindowLong(h, GWL_EXSTYLE) | WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW); }

    // janelinha dos icones ocultos e a area da barra onde fica a setinha original
    static IntPtr TrayWindow() { return FindWindowEx(IntPtr.Zero, IntPtr.Zero, "TopLevelWindowForOverflowXamlIsland", null); }
    public static bool TrayOpen() { return IsWindowVisible(TrayWindow()); }
    static IntPtr Buttons(IntPtr bar) { return FindWindowEx(bar, IntPtr.Zero, "Windows.UI.Composition.DesktopWindowContentBridge", null); }
    public static IntPtr TrayButtons() { return Buttons(FindWindowEx(IntPtr.Zero, IntPtr.Zero, "Shell_TrayWnd", null)); }
    // area dos botoes da barra que o Windows poe nos outros monitores; zero no principal
    public static IntPtr SecondaryButtons(ScreenInfo s) {
        IntPtr bar = IntPtr.Zero;
        while ((bar = FindWindowEx(IntPtr.Zero, bar, "Shell_SecondaryTrayWnd", null)) != IntPtr.Zero) if (MonitorFromWindow(bar, 2) == s.Handle) return Buttons(bar);
        return IntPtr.Zero;
    }
    // o Windows abre no canto original: fica transparente ate chegar no lugar, para nao dar para ver o pulo
    public static void TrayHidden(bool hidden) { Transparent(TrayWindow(), hidden); }
    // centraliza em X, logo acima do dock; true quando ja esta la
    public static bool PlaceTray(IntPtr dock, int x, ScreenInfo s) {
        IntPtr h = TrayWindow(); RECT r, d;
        if (!GetWindowRect(h, out r) || !GetWindowRect(dock, out d)) return true;
        int width = r.R - r.L, height = r.B - r.T;
        // noutro monitor o conteudo segue a escala de la, mas a janela nao: sem ajustar, ele sai cortado
        IntPtr from = MonitorFromWindow(h, 2); uint was, now, y;
        if (from != s.Handle && GetDpiForMonitor(from, 0, out was, out y) == 0 && GetDpiForMonitor(s.Handle, 0, out now, out y) == 0) {
            width = (int)(width * now / was); height = (int)(height * now / was);
        }
        int left = Math.Max(s.L, Math.Min(x - width / 2, s.R - width)), top = d.T + (d.B - d.T) / 4 - height;
        if (r.L == left && r.T == top) return true;
        SetWindowPos(h, IntPtr.Zero, left, top, width, height, 0x14);   // sem mexer na ordem nem no foco
        return false;
    }

    static bool IsTaskbar(IntPtr h) { string cls = Class(h); return cls == "Shell_TrayWnd" || cls == "Shell_SecondaryTrayWnd"; }
    // ao fechar, o Windows poe o foco no botao da barra invisivel (a setinha entao mostra o nome dela no canto original);
    // devolve o foco para a janela de antes (ou para o dock, se ela nao existe mais)
    public static bool LeaveTaskbar(IntPtr back, IntPtr dock) {
        if (!IsTaskbar(GetForegroundWindow())) return false;
        mouse_event(0, 0, 0, 0, UIntPtr.Zero);   // evento vazio: sem ele o Windows recusa a troca quando ela fecha com Esc
        if (back == IntPtr.Zero || IsTaskbar(back) || !IsWindowVisible(back) || !SetForegroundWindow(back)) SetForegroundWindow(dock);
        return true;
    }

    // sem contar a faixa transparente de cima, onde os icones crescem
    public static bool MouseOver(IntPtr h) {
        POINT p; RECT r;
        return GetCursorPos(out p) && GetWindowRect(h, out r) && p.X >= r.L && p.X < r.R && p.Y >= r.T + (r.B - r.T) / 6 && p.Y < r.B;
    }

    public static bool MouseAtBottom(ScreenInfo s) {
        POINT p;
        return GetCursorPos(out p) && p.X >= s.L && p.X < s.R && p.Y >= s.B - 2 && p.Y < s.B;
    }

    // cobre o monitor inteiro e nao tem barra de titulo
    static bool Covers(IntPtr h, ScreenInfo s) {
        RECT r;
        return GetWindowRect(h, out r) && r.L <= s.L && r.T <= s.T && r.R >= s.R && r.B >= s.B && (GetWindowLong(h, GWL_STYLE) & 0x00C00000) != 0x00C00000;
    }

    // jogo ou video em tela cheia neste monitor, mesmo com o foco em outro. windows: a lista de List(), da frente para o fundo
    public static bool Fullscreen(ScreenInfo s, WinInfo[] windows) {
        IntPtr front = GetForegroundWindow();
        string cls = Class(front);
        if (cls != "Progman" && cls != "WorkerW" && !IsTaskbar(front) && MonitorFromWindow(front, 2) == s.Handle)
            return cls != "Windows.UI.Core.CoreWindow" && !cls.StartsWith("Xaml") && Covers(front, s);
        foreach (var w in windows) {
            int ex = GetWindowLong(w.Handle, GWL_EXSTYLE);
            if (IsIconic(w.Handle) || (ex & WS_EX_TRANSPARENT) != 0 || MonitorFromWindow(w.Handle, 2) != s.Handle) continue;
            if (Covers(w.Handle, s)) return true;
            if ((ex & WS_EX_TOPMOST) == 0) return false;   // janelinha sempre visivel (ex.: video flutuante) nao conta
        }
        return false;
    }

    // devolve ao Windows a memoria usada so para iniciar; o que ainda for preciso volta sozinho
    public static void ReleaseStartupMemory() {
        GC.Collect(); GC.WaitForPendingFinalizers(); GC.Collect();
        using (var self = System.Diagnostics.Process.GetCurrentProcess()) EmptyWorkingSet(self.Handle);
    }

    static void Transparent(IntPtr h, bool on) {
        int style = GetWindowLong(h, GWL_EXSTYLE);
        if (on) {
            SetWindowLong(h, GWL_EXSTYLE, style | WS_EX_LAYERED);
            SetLayeredWindowAttributes(h, 0, 0, 2);
        } else if ((style & WS_EX_LAYERED) != 0) {
            SetLayeredWindowAttributes(h, 0, 255, 2);
            SetWindowLong(h, GWL_EXSTYLE, style & ~WS_EX_LAYERED);
        }
    }

    // transparencia total em vez de esconder: a tecla Windows nao traz a barra de volta
    public static void Taskbar(bool hidden) {
        foreach (string cls in new[] { "Shell_TrayWnd", "Shell_SecondaryTrayWnd" }) {
            IntPtr h = IntPtr.Zero;
            while ((h = FindWindowEx(IntPtr.Zero, h, cls, null)) != IntPtr.Zero) Transparent(h, hidden);
        }
    }
}

// um item da lista de atalhos que o Windows mostra com o botao direito
public class JumpItem { public string Group; public string Title; public string Path; public string IconFile; public int IconIndex; public string AppId; public string Context; public object Link; }

public static class JumpList {
    [ComImport, Guid("000214F9-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IShellLink {
        [PreserveSig] int GetPath([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder file, int size, IntPtr data, uint flags);
        [PreserveSig] int GetIDList(out IntPtr pidl);
        [PreserveSig] int SetIDList(IntPtr pidl);
        [PreserveSig] int GetDescription([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder name, int size);
        [PreserveSig] int SetDescription([MarshalAs(UnmanagedType.LPWStr)] string name);
        [PreserveSig] int GetWorkingDirectory([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder dir, int size);
        [PreserveSig] int SetWorkingDirectory([MarshalAs(UnmanagedType.LPWStr)] string dir);
        [PreserveSig] int GetArguments([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder args, int size);
        [PreserveSig] int SetArguments([MarshalAs(UnmanagedType.LPWStr)] string args);
        [PreserveSig] int GetHotkey(out short key);
        [PreserveSig] int SetHotkey(short key);
        [PreserveSig] int GetShowCmd(out int cmd);
        [PreserveSig] int SetShowCmd(int cmd);
        [PreserveSig] int GetIconLocation([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder file, int size, out int index);
    }
    [ComImport, Guid("00000109-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPersistStream {
        void GetClassID(out Guid id);
        [PreserveSig] int IsDirty();
        [PreserveSig] int Load(IStream stream);
    }
    [ComImport, Guid("43826D1E-E718-42EE-BC55-A1E261C37BFE"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IShellItem {
        void BindToHandler(IntPtr context, ref Guid handler, ref Guid iid, out IntPtr result);
        void GetParent(out IShellItem parent);
        [PreserveSig] int GetDisplayName(uint form, [MarshalAs(UnmanagedType.LPWStr)] out string name);
    }
    [ComImport, Guid("92CA9DCD-5622-4BBA-A805-5E9F541BD8C9"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IObjectArray {
        [PreserveSig] int GetCount(out int count);
        [PreserveSig] int GetAt(int index, ref Guid iid, [MarshalAs(UnmanagedType.IUnknown)] out object item);
    }
    [ComImport, Guid("3C594F9F-9F30-47A1-979A-C9E83D3D0A06"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IApplicationDocumentLists {
        [PreserveSig] int SetAppID([MarshalAs(UnmanagedType.LPWStr)] string id);
        [PreserveSig] int GetList(int type, int max, ref Guid iid, [MarshalAs(UnmanagedType.IUnknown)] out object list);
    }

    [ComImport, Guid("2E941141-7F97-4756-BA1D-9DECDE894A3D"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IApplicationActivationManager {
        void ActivateApplication([MarshalAs(UnmanagedType.LPWStr)] string id, [MarshalAs(UnmanagedType.LPWStr)] string args, int options, out int pid);
    }

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern int GetPackagesByPackageFamily(string family, ref int count, IntPtr[] names, ref int length, IntPtr buffer);
    [DllImport("shlwapi.dll")] static extern IStream SHCreateMemStream(byte[] data, int size);
    [DllImport("shlwapi.dll", CharSet = CharSet.Unicode)] static extern int SHLoadIndirectString(string source, StringBuilder text, int size, IntPtr reserved);
    [DllImport("ole32.dll")] static extern int PropVariantClear(ref PROPVARIANT v);
    static readonly Guid Unknown = new Guid("00000000-0000-0000-C000-000000000046");

    // nome do arquivo da lista: CRC-64 do identificador do app em maiusculas
    public static string Hash(string appId) {
        ulong crc = ulong.MaxValue;
        foreach (byte b in Encoding.Unicode.GetBytes(appId.ToUpperInvariant())) {
            crc ^= b;
            for (int i = 0; i < 8; i++) crc = (crc & 1) != 0 ? (crc >> 1) ^ 0x92C64265D32139A4UL : crc >> 1;
        }
        return crc.ToString("x");
    }

    static string Property(object link, string id, int pid) {
        var store = link as IPropertyStore;
        if (store == null) return null;
        var key = new PKEY { id = new Guid(id), pid = pid };
        PROPVARIANT v;
        if (store.GetValue(ref key, out v) != 0) return null;
        string text = v.vt == 31 || v.vt == 8 ? Marshal.PtrToStringUni(v.p) : v.vt == 11 ? ((v.p.ToInt64() & 0xFFFF) != 0 ? "1" : null) : null;
        PropVariantClear(ref v);
        return text;
    }

    const string AppModel = "9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3";

    static string PackageName(string appId) {
        string family = appId.Split('!')[0]; int count = 0, length = 0;
        GetPackagesByPackageFamily(family, ref count, null, ref length, IntPtr.Zero);
        if (count == 0) return null;
        IntPtr buffer = Marshal.AllocHGlobal(length * 2);
        try { var names = new IntPtr[count]; return GetPackagesByPackageFamily(family, ref count, names, ref length, buffer) == 0 ? Marshal.PtrToStringUni(names[0]) : null; }
        finally { Marshal.FreeHGlobal(buffer); }
    }

    // textos "@..." e "ms-resource:" apontam para dentro do programa
    static string Resolve(string source, string appId) {
        if (source.StartsWith("ms-resource:") && appId != null) source = "@{" + PackageName(appId) + "?" + source + "}";
        if (!source.StartsWith("@")) return source;
        var text = new StringBuilder(1024);
        return SHLoadIndirectString(source, text, text.Capacity, IntPtr.Zero) == 0 ? text.ToString() : "";
    }

    // imagem de um app da Store: fica nos dados ou na instalacao dele
    static string Logo(string uri, string appId) {
        if (string.IsNullOrEmpty(uri)) return "";
        string rest = Uri.UnescapeDataString(uri.Substring(uri.IndexOf(":///") + 4)).Replace('/', '\\');
        if (uri.StartsWith("ms-appdata:///local/")) return System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Packages", appId.Split('!')[0], "LocalState", rest.Substring(6));
        if (!uri.StartsWith("ms-appx:///")) return "";
        string file = System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), "WindowsApps", PackageName(appId) ?? "", rest);
        if (File.Exists(file)) return file;
        // o arquivo real leva o tamanho no nome: games.scale-200.png
        string folder = System.IO.Path.GetDirectoryName(file);
        if (!Directory.Exists(folder)) return "";
        string[] found = Directory.GetFiles(folder, System.IO.Path.GetFileNameWithoutExtension(file) + ".*" + System.IO.Path.GetExtension(file));
        return found.Length > 0 ? found[0] : "";
    }

    static JumpItem FromLink(object raw, string group) {
        var item = new JumpItem { Group = group };
        var link = raw as IShellLink;
        if (link != null) {
            if (Property(raw, AppModel, 6) != null) return null;   // separador
            var text = new StringBuilder(2048);
            string id = Property(raw, AppModel, 5);
            if (id != null && id.Contains("!")) {   // app da Store
                item.AppId = id;
                item.Context = Property(raw, AppModel, 20) ?? "";
                item.Title = Resolve(Property(raw, AppModel, 27) ?? "", id);
                item.IconFile = Logo(Property(raw, AppModel, 29), id);
                return item.Title.Length == 0 ? null : item;
            }
            link.GetPath(text, text.Capacity, IntPtr.Zero, 0); item.Path = text.ToString();
            item.Title = Property(raw, "F29F85E0-4FF9-1068-AB91-08002B27B3D9", 2);
            if (string.IsNullOrEmpty(item.Title)) { text.Length = 0; link.GetDescription(text, text.Capacity); item.Title = text.ToString(); }
            item.Title = Resolve(item.Title, null);
            if (item.Title.Length == 0 && item.Path.Length > 0) item.Title = System.IO.Path.GetFileName(item.Path.TrimEnd('\\'));
            text.Length = 0; link.GetIconLocation(text, text.Capacity, out item.IconIndex); item.IconFile = Environment.ExpandEnvironmentVariables(text.ToString());
            item.Link = raw;
        } else {
            var shell = raw as IShellItem;
            if (shell == null) return null;
            shell.GetDisplayName(0, out item.Title);
            shell.GetDisplayName(0x80028000, out item.Path);
        }
        return string.IsNullOrEmpty(item.Title) ? null : item;
    }

    // type: 0 = recentes, 1 = frequentes
    static void AddKnown(List<JumpItem> list, string appId, int type, string group, int max) {
        var lists = (IApplicationDocumentLists)Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("86BEC222-30F2-47E0-9F25-60D11CD75C28")));
        if (lists.SetAppID(appId) != 0) return;
        Guid iid = typeof(IObjectArray).GUID; object found;
        if (lists.GetList(type, max, ref iid, out found) != 0 || found == null) return;
        var array = (IObjectArray)found; int count; array.GetCount(out count);
        for (int i = 0; i < count && i < max; i++) {
            Guid any = Unknown; object raw;
            if (array.GetAt(i, ref any, out raw) != 0) continue;
            var item = FromLink(raw, group);
            if (item != null) list.Add(item);
        }
    }

    public static JumpItem[] Read(string appId, int max) {
        var list = new List<JumpItem>();
        string file = System.IO.Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Recent), "CustomDestinations", Hash(appId) + ".customDestinations-ms");
        if (!File.Exists(file)) { AddKnown(list, appId, 0, "Recentes", max); return list.ToArray(); }

        byte[] data = File.ReadAllBytes(file);
        if (data.Length < 12) return list.ToArray();
        int groups = BitConverter.ToInt32(data, 4), at = 12;
        var tasks = new List<JumpItem>();
        for (int g = 0; g < groups && at + 8 <= data.Length; g++) {
            int kind = BitConverter.ToInt32(data, at); at += 4;
            if (kind == 1) {
                int known = BitConverter.ToInt32(data, at); at += 4;
                if (known == 1) AddKnown(list, appId, 1, "Frequentes", max); else if (known == 2) AddKnown(list, appId, 0, "Recentes", max);
            } else {
                string name = "Tarefas";
                if (kind == 0) { int length = BitConverter.ToUInt16(data, at); at += 2; name = Encoding.Unicode.GetString(data, at, length * 2); at += length * 2; }
                else if (kind != 2) break;
                name = Resolve(name, appId);
                int count = BitConverter.ToInt32(data, at), shown = 0; at += 4;
                for (int i = 0; i < count; i++) {
                    var id = new byte[16]; Array.Copy(data, at, id, 0, 16); at += 16;
                    var rest = new byte[data.Length - at]; Array.Copy(data, at, rest, 0, rest.Length);
                    IStream stream = SHCreateMemStream(rest, rest.Length);
                    object raw = Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid(id)));
                    if (((IPersistStream)raw).Load(stream) < 0) return Join(list, tasks);
                    IntPtr position = Marshal.AllocHGlobal(8);
                    try { stream.Seek(0, 1, position); at += (int)Marshal.ReadInt64(position); } finally { Marshal.FreeHGlobal(position); Marshal.ReleaseComObject(stream); }
                    var item = FromLink(raw, name);
                    if (item == null) continue;
                    if (kind == 2) tasks.Add(item); else if (shown++ < max) list.Add(item);
                }
            }
            if (at + 4 <= data.Length && BitConverter.ToUInt32(data, at) == 0xBABFFBAB) at += 4; else break;
        }
        return Join(list, tasks);
    }

    static JumpItem[] Join(List<JumpItem> list, List<JumpItem> tasks) { list.AddRange(tasks); return list.ToArray(); }   // tarefas por ultimo, como no Windows

    public static void Open(JumpItem item, string temp) {
        if (item.AppId != null) {
            int pid;
            ((IApplicationActivationManager)Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("45BA127D-10A8-46EA-8AB7-56EA9078943C")))).ActivateApplication(item.AppId, item.Context, 0, out pid);
        } else if (item.Link != null) {
            ((IPersistFile)item.Link).Save(temp, false);   // o Windows abre o atalho inteiro: argumentos, pasta, administrador
            System.Diagnostics.Process.Start(temp);
        } else System.Diagnostics.Process.Start(item.Path);
    }
}
'@
[Shell]::PerMonitorScale()
[AppContext]::SetSwitch('Switch.System.Windows.DoNotScaleForDpiChanges', $false)
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

# Solta o console: se sobrar uma janela de terminal, fechar ela mataria o dock
# sem passar pelo finally (a barra do Windows ficaria invisivel).
[void][Shell]::FreeConsole()

$Log = Join-Path $DataDir 'winbar.log'
function Write-Fault($Record) { try { Set-Content -LiteralPath $Log -Value "$(Get-Date -Format s) $Record $($Record.ScriptStackTrace)" } catch { } }

# leitor de icones, apps e dados do dock
. (Join-Path $DataDir 'dock.ps1')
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

$windowXaml = @'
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
'@
# um por monitor; todos mostram os mesmos apps, na mesma ordem
$script:docks = @()
function Get-Dock($Element) {
    $window = [Windows.Window]::GetWindow($Element)
    foreach ($dock in $script:docks) { if ($dock.Window -eq $window) { return $dock } }
}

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

function New-Glyph($Parent, [int]$Code, [string]$Tip, [scriptblock]$Click) {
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

# ---------- Iniciar e pesquisa ----------
# botoes da barra invisivel do Windows
function Find-BarButton($Area, $Property, [string]$Value) {
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
    $wanted = New-Object Windows.Automation.PropertyCondition([Windows.Automation.AutomationElement]::"$($Property)Property", $Value)
    [Windows.Automation.AutomationElement]::FromHandle($Area).FindAll([Windows.Automation.TreeScope]::Descendants, $wanted)
}

# a tecla Windows abre sempre no monitor principal; nos outros, aciona o botao da barra de la.
# a busca do proprio Windows (Win+S: apps, arquivos e configuracoes, sem gastar memoria a mais) abre onde o Iniciar estiver
function Open-Start($Dock, [bool]$Search) {
    $area = [Shell]::SecondaryButtons($Dock.Screen)
    $button = if ($area -ne [IntPtr]::Zero) { Find-BarButton $area AutomationId 'StartButton' | Select-Object -First 1 }
    if (-not $button) { if ($Search) { [Shell]::Combo(0x5B, 0x53) } else { [Shell]::Key(0x5B) }; return }
    $closeTimer.Stop()
    $open = [Shell]::StartOpen($Dock.Screen)
    if (-not $open) { $script:barFront = [Shell]::GetForegroundWindow() }
    $script:barDock = $Dock
    $script:startSearch = $Search
    $script:startTries = 0
    # com um jogo em foco, o Windows nega o foco ao Iniciar e ele fica preso, invisivel; ao dock, que acabou de ser clicado, nao nega
    if (-not $open) { [Shell]::Focus($Dock.Handle) }
    # com ele ja aberto, o botao fecha; a pesquisa so troca o que ele mostra
    if (-not ($open -and $Search)) { $button.GetCurrentPattern([Windows.Automation.TogglePattern]::Pattern).Toggle() }
    $startTimer.Start()
}
$startTimer = New-Object Windows.Threading.DispatcherTimer
$startTimer.Interval = [TimeSpan]::FromMilliseconds(50)
$startTimer.Add_Tick({
    $script:startTries++
    if (-not [Shell]::StartOpen($script:barDock.Screen) -and $script:startTries -lt 20) { return }
    $startTimer.Stop()
    if ($script:startSearch) { [Shell]::Combo(0x5B, 0x53) }
    $script:closedTicks = -4   # folga para a troca do Iniciar pela busca
    $closeTimer.Start()
})

function Add-Start($Parent) {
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
    $start.Add_MouseLeftButtonUp({ param($s) try { Open-Start (Get-Dock $s) $false } catch { Write-Fault $_ } })
    [void]$Parent.Children.Add($start)
    $search = New-Glyph $Parent 0xE721 'Pesquisar apps e arquivos' { param($s) try { Open-Start (Get-Dock $s) $true } catch { Write-Fault $_ } }
    $search.Margin = '0,0,4,0'
}

# ---------- Apps ----------
# cada entrada: fixo ou aberto, com as janelas dele agora e o desenho dele em cada dock
function New-Entry($Key, [string]$Name, [string]$Target, $Icon, $App) {
    [PSCustomObject]@{ Key = $Key; Name = $Name; Target = $Target; App = $App; Icon = $Icon; Cells = @{}; Windows = @() }
}

$CellWidth = 48
function New-Cell($Entry) {
    $cell = New-Object Windows.Controls.Grid
    $cell.Width = $CellWidth; $cell.Height = 62; $cell.ToolTip = $Entry.Name; $cell.Cursor = 'Hand'
    $cell.Background = [Windows.Media.Brushes]::Transparent
    $image = New-Object Windows.Controls.Image
    $image.Width = 40; $image.Height = 40; $image.Source = $Entry.Icon
    [Windows.Media.RenderOptions]::SetBitmapScalingMode($image, 'HighQuality')
    Add-Hover $image 1.3
    # o zoom segue o mouse na celula inteira, nao so em cima do desenho
    $cell.Tag = $Entry.Key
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
    $cell.Resources['dot'] = $dot
    [void]$cell.Children.Add($image)
    [void]$cell.Children.Add($dot)

    # clique abre; segurar e mover muda de lugar
    $cell.Add_MouseLeftButtonDown({ param($s, $e) try { Start-Press $s $e } catch { Write-Fault $_ } })
    $cell.Add_MouseMove({ param($s, $e) if ($script:drag) { try { Move-Drag $e.GetPosition($script:drag.Dock.Items).X } catch { Write-Fault $_ } } })
    $cell.Add_MouseLeftButtonUp({ param($s, $e) try { if (-not (Stop-Drag) -and $s.InputHitTest($e.GetPosition($s))) { Invoke-Entry $script:entries[$s.Tag] } } catch { Write-Fault $_ } })
    $cell.Add_LostMouseCapture({ if ($script:drag) { Undo-Drag } })
    $cell.Add_MouseDown({ param($s, $e) if ($e.ChangedButton -eq 'Middle') { Start-Target $script:entries[$s.Tag].Target } })

    $cell.Add_MouseRightButtonUp({ param($s, $e) $e.Handled = $true; try { Open-EntryMenu $script:entries[$s.Tag] $s } catch { Write-Fault $_ } })
    if (-not $Entry.App) {   # entra abrindo espaco
        $cell.Width = 0
        Start-Animation $cell ([Windows.FrameworkElement]::WidthProperty) $CellWidth 180
    }
    $cell
}

# poe os filhos na ordem pedida mexendo so no que mudou: tirar e por tudo faria os icones piscarem
function Set-Children($Parent, [object[]]$Cells) {
    foreach ($cell in @($Parent.Children)) { if ($Cells -notcontains $cell) { $Parent.Children.Remove($cell) } }
    for ($i = 0; $i -lt $Cells.Count; $i++) {
        if ($i -lt $Parent.Children.Count -and $Parent.Children[$i] -eq $Cells[$i]) { continue }
        if ($Cells[$i].Parent) { $Cells[$i].Parent.Children.Remove($Cells[$i]) }
        $Parent.Children.Insert($i, $Cells[$i])
    }
}

# leva a ordem de $script:pinned e $script:loose para todos os docks
function Update-Order {
    foreach ($dock in $script:docks) {
        $name = $dock.Screen.Name
        foreach ($entry in @($script:pinned) + @($script:loose)) { if (-not $entry.Cells[$name]) { $entry.Cells[$name] = New-Cell $entry } }
        Set-Children $dock.Pins @($script:pinned | ForEach-Object { $_.Cells[$name] })
        Set-Children $dock.Others @($script:loose | ForEach-Object { $_.Cells[$name] })
        $dock.Separator.Visibility = if (@($script:loose).Count) { 'Visible' } else { 'Collapsed' }
    }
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

# ---------- Arrastar para mudar a ordem ----------
# durante o arrasto so o desenho anda (os vizinhos abrem espaco); a ordem muda ao soltar.
# um app aberto solto no meio dos fixos passa a ser fixo ali
$script:drag = $null

function Start-Press($Cell, $Mouse) {
    $dock = Get-Dock $Cell
    $script:drag = @{ Dock = $dock; Cell = $Cell; Entry = $script:entries[$Cell.Tag]; X = $Mouse.GetPosition($dock.Items).X; Moving = $false }
    [void]$Cell.CaptureMouse()
}

function Get-Left($Element, $Dock) { $Element.TranslatePoint((New-Object Windows.Point 0, 0), $Dock.Items).X }

function Move-Drag([double]$X) {
    $d = $script:drag
    $delta = $X - $d.X
    if (-not $d.Moving) {
        if ([math]::Abs($delta) -lt 6) { return }   # clique com a mao tremida
        $d.Moving = $true
        $d.Row = @($d.Dock.Pins.Children) + $d.Dock.Separator + @($d.Dock.Others.Children)
        $d.Lefts = @($d.Row | ForEach-Object { Get-Left $_ $d.Dock })
        $d.From = [array]::IndexOf($d.Row, $d.Cell)
        $d.To = $d.From
        # os fixos ficam entre os fixos
        $d.Last = if ($d.Entry.App) { $d.Dock.Pins.Children.Count - 1 } else { $d.Row.Count - 1 }
        foreach ($element in $d.Row) { $element.RenderTransform = New-Object Windows.Media.TranslateTransform }
        [Windows.Controls.Panel]::SetZIndex($d.Cell, 1)
    }
    $left = [math]::Max($d.Lefts[0], [math]::Min($d.Lefts[$d.From] + $delta, $d.Lefts[$d.Last]))
    $d.Cell.RenderTransform.X = $left - $d.Lefts[$d.From]
    # troca de lugar ao passar da metade do vizinho
    $to = $d.From
    for ($i = 0; $i -le $d.Last; $i++) {
        $middle = $d.Lefts[$i] + $d.Row[$i].ActualWidth / 2
        if ($i -lt $d.From -and $left -lt $middle) { $to-- }
        elseif ($i -gt $d.From -and $left + $CellWidth -gt $middle) { $to++ }
    }
    if ($to -eq $d.To) { return }
    $d.To = $to
    for ($i = 0; $i -lt $d.Row.Count; $i++) {
        if ($i -eq $d.From) { continue }
        $shift = if ($i -gt $d.From -and $i -le $to) { -$CellWidth } elseif ($i -lt $d.From -and $i -ge $to) { $CellWidth } else { 0 }
        Start-Animation $d.Row[$i].RenderTransform ([Windows.Media.TranslateTransform]::XProperty) $shift
    }
}

function Clear-Drag($Drag) {
    $script:drag = $null
    $Drag.Cell.ReleaseMouseCapture()
    if (-not $Drag.Moving) { return }
    foreach ($element in $Drag.Row) { $element.ClearValue([Windows.UIElement]::RenderTransformProperty) }
    $Drag.Cell.ClearValue([Windows.Controls.Panel]::ZIndexProperty)
}

# perdeu o mouse no meio do caminho: tudo volta para o lugar
function Undo-Drag { Clear-Drag $script:drag }

# $true se era um arrasto; $false se foi so um clique
function Stop-Drag {
    $d = $script:drag
    if (-not $d) { return $false }
    $seen = Get-Left $d.Cell $d.Dock
    Clear-Drag $d
    if (-not $d.Moving) { return $false }
    if ($d.To -ne $d.From) { Move-Entry $d.Entry $d.To }
    # termina de deslizar ate o lugar novo
    $d.Dock.Items.UpdateLayout()
    $slideIn = New-Object Windows.Media.TranslateTransform ($seen - (Get-Left $d.Cell $d.Dock)), 0
    $d.Cell.RenderTransform = $slideIn
    Start-Animation $slideIn ([Windows.Media.TranslateTransform]::XProperty) 0
    return $true
}

# $To conta os fixos, o separador e os abertos, nesta ordem
function Move-Entry($Entry, [int]$To) {
    $row = New-Object Collections.Generic.List[object]
    foreach ($e in @($script:pinned) + '|' + @($script:loose)) { if ($e -ne $Entry) { $row.Add($e) } }
    $row.Insert($To, $Entry)
    $middle = $row.IndexOf('|')
    $script:pinned = @($row.GetRange(0, $middle))
    $script:loose = @($row.GetRange($middle + 1, $row.Count - $middle - 1))
    if ($To -lt $middle) { Set-PinApp $Entry }
    Update-Order
    if ($Entry.App) { Save-Pins }
}

function Get-Icon([string]$File, [int]$Width = 0) {
    $bitmap = New-Object Windows.Media.Imaging.BitmapImage
    $bitmap.BeginInit(); $bitmap.CacheOption = 'OnLoad'; $bitmap.CreateOptions = 'IgnoreImageCache'
    $bitmap.DecodePixelWidth = $Width; $bitmap.UriSource = [Uri]$File; $bitmap.EndInit()
    $bitmap
}

function New-Separator {
    $line = New-Object Windows.Shapes.Rectangle
    $line.Width = 1; $line.Height = 30; $line.Fill = $border; $line.Margin = '5,0'
    $line
}

# ---------- Menu do botao direito ----------
# lista de atalhos do app (a mesma da barra do Windows), fixar e fechar; montado na hora e descartado ao fechar
$menuLook = [Windows.Markup.XamlReader]::Parse(@'
<ResourceDictionary xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml">
  <Style x:Key="Menu" TargetType="ContextMenu">
    <Setter Property="OverridesDefaultStyle" Value="True"/>
    <Setter Property="Width" Value="300"/>
    <Setter Property="FontFamily" Value="Segoe UI"/>
    <Setter Property="FontSize" Value="13"/>
    <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ContextMenu">
      <Grid Margin="10">
        <Border CornerRadius="14" Background="{DynamicResource Panel}">
          <Border.Effect><DropShadowEffect BlurRadius="10" ShadowDepth="0" Opacity="0.5"/></Border.Effect>
        </Border>
        <Border CornerRadius="14" Padding="6" BorderThickness="1" Background="{DynamicResource Panel}" BorderBrush="{DynamicResource Line}">
          <ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel IsItemsHost="True"/></ScrollViewer>
        </Border>
      </Grid>
    </ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style x:Key="Item" TargetType="MenuItem">
    <Setter Property="OverridesDefaultStyle" Value="True"/>
    <Setter Property="Foreground" Value="{DynamicResource Text}"/>
    <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="MenuItem">
      <Grid Height="32" Background="Transparent">
        <Border x:Name="Hover" CornerRadius="8" Background="{DynamicResource Accent}" Opacity="0"/>
        <DockPanel Margin="10,0">
          <ContentPresenter ContentSource="Icon" Width="18" Height="18" Margin="0,0,10,0" VerticalAlignment="Center"/>
          <TextBlock Text="{Binding Header, RelativeSource={RelativeSource TemplatedParent}}" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
        </DockPanel>
      </Grid>
      <ControlTemplate.Triggers>
        <Trigger Property="IsHighlighted" Value="True"><Setter TargetName="Hover" Property="Opacity" Value="0.22"/></Trigger>
      </ControlTemplate.Triggers>
    </ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style x:Key="Head" TargetType="MenuItem">
    <Setter Property="OverridesDefaultStyle" Value="True"/>
    <Setter Property="IsHitTestVisible" Value="False"/>
    <Setter Property="Focusable" Value="False"/>
    <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="MenuItem">
      <TextBlock Text="{Binding Header, RelativeSource={RelativeSource TemplatedParent}}" Margin="10,7,10,4" FontSize="11" FontWeight="SemiBold" Foreground="{DynamicResource Accent}" TextTrimming="CharacterEllipsis"/>
    </ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style x:Key="Line1" TargetType="Separator">
    <Setter Property="OverridesDefaultStyle" Value="True"/>
    <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Separator">
      <Border Height="1" Margin="10,6" Background="{DynamicResource Line}"/>
    </ControlTemplate></Setter.Value></Setter>
  </Style>
</ResourceDictionary>
'@)
$menuLook.Add('Panel', (New-Brush ((($data.Palette.Panel -split ',')[0..2] + 250) -join ',')))
$menuLook.Add('Line', $border)
$menuLook.Add('Accent', $accent)
$menuLook.Add('Text', $text)

function New-Menu($Dock, $Owner) {
    $menu = New-Object Windows.Controls.ContextMenu
    $menu.Resources = $menuLook
    $menu.Style = $menuLook['Menu']
    $menu.MaxHeight = ($Dock.Screen.B - $Dock.Screen.T) / [Windows.Media.VisualTreeHelper]::GetDpi($Dock.Window).DpiScaleY - 100
    $menu.PlacementTarget = $Owner
    $menu.Placement = 'Top'
    $menu.HorizontalOffset = ($Owner.ActualWidth - $menu.Width) / 2
    $menu
}

function Show-Menu($Dock, $Menu) {
    # o dock nunca fica em foco, mas sem foco o menu nao percebe o clique fora dele; depois de aberto seria tarde: ele fecharia
    [Shell]::Focus($Dock.Handle)
    $Dock.Menu = $Menu
    $Menu.IsOpen = $true
}

function Add-MenuItem($Menu, [string]$Text, $Icon, [scriptblock]$Action, $Argument) {
    $item = New-Object Windows.Controls.MenuItem
    $item.Style = $menuLook['Item']
    $item.Header = $Text
    if ($Icon -is [int]) {
        $glyph = New-Object Windows.Controls.TextBlock
        $glyph.Text = [string][char]$Icon; $glyph.FontFamily = 'Segoe MDL2 Assets'; $glyph.FontSize = 14
        $glyph.HorizontalAlignment = 'Center'; $glyph.VerticalAlignment = 'Center'
        $item.Icon = $glyph
    } elseif ($Icon) {
        $image = New-Object Windows.Controls.Image
        $image.Source = $Icon
        [Windows.Media.RenderOptions]::SetBitmapScalingMode($image, 'HighQuality')
        $item.Icon = $image
    }
    $item.Tag = @{ Action = $Action; Argument = $Argument }
    $item.Add_Click({ param($s) try { & $s.Tag.Action $s.Tag.Argument } catch { Write-Fault $_ } })
    [void]$Menu.Items.Add($item)
}

function Add-MenuHead($Menu, [string]$Text) {
    $item = New-Object Windows.Controls.MenuItem
    $item.Style = $menuLook['Head']
    $item.Header = $Text
    [void]$Menu.Items.Add($item)
}

function Get-JumpIcon($Item) {
    try {
        if ($Item.IconFile -match '\.(png|jpe?g)$') { if (Test-Path -LiteralPath $Item.IconFile) { return Get-Icon $Item.IconFile 36 } }
        elseif ($Item.IconFile) {
            $handle = [Shell]::LoadIcon($Item.IconFile, $Item.IconIndex, 32)
            if ($handle -ne [IntPtr]::Zero) {
                try { return [Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($handle, [Windows.Int32Rect]::Empty, [Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions()) }
                finally { [void][Shell]::DestroyIcon($handle) }
            }
        }
        # pasta de rede fora do ar travaria o dock
        if ($Item.Path -and -not $Item.Path.StartsWith('\\')) { return Get-ShellBitmap $Item.Path 32 4 }
    } catch { }
}

# identificadores que o Windows pode ter usado para guardar a lista deste app
function Get-AppIds($Entry) {
    foreach ($w in @($Entry.Windows)) { if ($w.AppId) { $w.AppId } }
    if ($Entry.Target -match '^shell:AppsFolder\\(.+)$') { $Matches[1] }
    $exe = if ($Entry.Target -like '*.exe') { $Entry.Target } else { $Entry.Windows | ForEach-Object { $_.Exe } | Select-Object -First 1 }
    if (-not $exe) { return }
    foreach ($folder in @(@("$env:SystemRoot\System32", '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}'), @("$env:SystemRoot\SysWOW64", '{D65231B0-B2F1-4857-A4CE-A8E7C6EA7D27}'),
            @($env:SystemRoot, '{F38BF404-1D43-42F2-9305-67DE0B28FC23}'), @(${env:ProgramFiles(x86)}, '{7C5A40EF-A0FB-4BFC-874A-C0F2E0B9FA8E}'), @($env:ProgramFiles, '{6D809377-6AF0-444B-8957-A3773F02200E}'))) {
        if ($folder[0] -and $exe.StartsWith("$($folder[0])\", [StringComparison]::OrdinalIgnoreCase)) { $folder[1] + $exe.Substring($folder[0].Length); return }
    }
    $exe
}

function Open-EntryMenu($Entry, $Cell) {
    $dock = Get-Dock $Cell
    $menu = New-Menu $dock $Cell
    $jumps = @()
    try {
        foreach ($id in @(Get-AppIds $Entry | Select-Object -Unique)) {
            # pula arquivos que ja foram apagados
            $jumps = @([JumpList]::Read($id, 8) | Where-Object { $_.Path -notmatch '^[A-Za-z]:\\' -or (Test-Path -LiteralPath $_.Path) })
            if ($jumps.Count) { break }
        }
    } catch { Write-Fault $_ }
    $group = $null
    foreach ($jump in $jumps) {
        if ($jump.Group -ne $group) { $group = $jump.Group; Add-MenuHead $menu $group }
        Add-MenuItem $menu $jump.Title (Get-JumpIcon $jump) { param($j) [JumpList]::Open($j, (Join-Path $dockDir 'atalho.lnk')) } $jump
    }
    if ($jumps.Count) { $line = New-Object Windows.Controls.Separator; $line.Style = $menuLook['Line1']; [void]$menu.Items.Add($line) }

    Add-MenuItem $menu $Entry.Name $Entry.Icon { param($e) Start-Target $e.Target } $Entry
    if ($Entry.App) { Add-MenuItem $menu 'Desafixar do dock' 0xE77A { param($e) Remove-Pin $e } $Entry }
    else { Add-MenuItem $menu 'Fixar no dock' 0xE718 { param($e) Add-Pin $e } $Entry }
    $open = @($Entry.Windows).Count
    if ($open) {
        Add-MenuItem $menu $(if ($open -gt 1) { 'Fechar todas as janelas' } else { 'Fechar janela' }) 0xE8BB { param($e) foreach ($w in @($e.Windows)) { [Shell]::Close($w.Handle) } } $Entry
    }
    Show-Menu $dock $menu
}

# ---------- Fixar e desafixar ----------
# a escolha fica em dock-fixos.json e vale tambem ao trocar de tema
function Save-Pins {
    $apps = @($script:pinned | ForEach-Object { $_.App | Select-Object Name, Target, Process })
    Set-Content -LiteralPath $DockPinsFile -Value ([PSCustomObject]@{ Apps = $apps } | ConvertTo-Json -Depth 3) -Encoding UTF8
    Write-DockData $dockDir $data.Palette
}

function Set-PinApp($Entry) {
    if ($Entry.App) { return }
    # com identificador, so ele decide quais janelas sao deste app (ex.: sites instalados pelo navegador ficam separados)
    $process = if ($Entry.Target -like 'shell:AppsFolder\*') { $null } else { Split-Path -Leaf $Entry.Target }
    $Entry.App = [PSCustomObject]@{ Name = $Entry.Name; Target = $Entry.Target; Process = $process }
}

function Add-Pin($Entry) {
    # entra por ultimo; se a Lixeira estiver no fim, fica antes dela
    $last = $script:pinned | Select-Object -Last 1
    $end = @($script:pinned).Count
    if ($last -and $last.Target -eq 'shell:RecycleBinFolder') { $end-- }
    Move-Entry $Entry $end
}

# se ainda houver janela aberta, o app volta sozinho para o grupo dos abertos
function Remove-Pin($Entry) {
    $script:entries.Remove($Entry.Key)
    $script:pinned = @($script:pinned | Where-Object { $_ -ne $Entry })
    Update-Order
    Save-Pins
}

function Import-Pins {
    foreach ($entry in @($script:pinned)) { $script:entries.Remove($entry.Key) }
    $script:pinned = @()
    $apps = (Get-Content -LiteralPath (Join-Path $dockDir 'dock.json') -Raw -Encoding UTF8 | ConvertFrom-Json).Apps
    foreach ($app in $apps) {
        $entry = New-Entry "pin:$($app.Target)" $app.Name $app.Target (Get-Icon (Join-Path $dockDir $app.Icon)) $app
        $script:entries[$entry.Key] = $entry
        $script:pinned += $entry
    }
    Update-Order
}

function Restore-Pins {
    if (Test-Path -LiteralPath $DockPinsFile) { Remove-Item -LiteralPath $DockPinsFile -Force }
    Write-DockData $dockDir $data.Palette
    Import-Pins
}

$script:entries = @{}
$script:pinned = @()
$script:loose = @()   # abertos que nao sao fixos
Import-Pins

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

$red = New-Brush '255,69,58'
function Add-Voice($Dock) {
    $voice = New-Object Windows.Controls.StackPanel
    $voice.Orientation = 'Horizontal'; $voice.Visibility = 'Collapsed'
    [void]$Dock.Items.Children.Add($voice)
    [void]$voice.Children.Add((New-Separator))
    $Dock.Voice = $voice
    $Dock.Mic = New-Glyph $voice 0xE720 'Silenciar no Discord' { $script:discord.Commands.Enqueue('mute') }
    $Dock.Deaf = New-Glyph $voice 0xE7F6 "Desativar $([char]0x00E1)udio no Discord" { $script:discord.Commands.Enqueue('deafen') }
    $leave = New-Glyph $voice 0xE717 'Sair da chamada' { $script:discord.Commands.Enqueue('leave') }
    $leave.Child.Foreground = $red
}

function Update-Voice($Dock) {
    $Dock.Voice.Visibility = if ($script:discord.InCall) { 'Visible' } else { 'Collapsed' }
    $Dock.Mic.Child.Foreground = if ($script:discord.Muted) { $red } else { $text }
    $Dock.Deaf.Child.Foreground = if ($script:discord.Deaf) { $red } else { $text }
    $Dock.Mic.ToolTip = if ($script:discord.Muted) { 'Voltar a falar no Discord' } else { 'Silenciar no Discord' }
}

# ---------- Icones ocultos ----------
# aciona a setinha do proprio Windows, que continua na barra invisivel: icones, cliques e menus sao os originais
function Get-TrayArrow {
    $area = [Shell]::TrayButtons()
    if ($area -eq [IntPtr]::Zero) { return }
    # nome em portugues ou ingles; sem icones ocultos, ela nao existe
    Find-BarButton $area ClassName 'SystemTray.NormalButton' | Where-Object { $_.Current.Name -match 'ocult|hidden|hide' } | Select-Object -First 1
}

function Switch-Tray {
    # guardada entre os cliques; procura de novo se o Explorer reiniciou
    try { if ($script:arrow) { $script:arrow.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke(); return } } catch { }
    $script:arrow = Get-TrayArrow
    if ($script:arrow) { $script:arrow.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke() }
}

$placeTimer = New-Object Windows.Threading.DispatcherTimer ([Windows.Threading.DispatcherPriority]::Send)
$placeTimer.Interval = [TimeSpan]::FromMilliseconds(10)
# $true quando a janelinha ja esta aberta e no lugar
function Move-Tray {
    $dock = $script:barDock
    if ($script:docks -notcontains $dock) { return $true }   # o monitor dela foi desligado
    [Shell]::TrayOpen() -and [Shell]::PlaceTray($dock.Handle, $dock.Tray.PointToScreen((New-Object Windows.Point ($dock.Tray.ActualWidth / 2), 0)).X, $dock.Screen)
}
$placeTimer.Add_Tick({
    $script:placeTries++
    # ao trocar de monitor ela muda de tamanho pouco depois: espera parar
    $script:placed = if (Move-Tray) { $script:placed + 1 } else { 0 }
    if ($script:placed -ge 4 -or $script:placeTries -ge 100) { $placeTimer.Stop(); [Shell]::TrayHidden($false); $script:closedTicks = 0; $closeTimer.Start() }
})

# so roda com a janelinha ou o Iniciar de outro monitor abertos: ao fechar, tira o foco da barra invisivel
$closeTimer = New-Object Windows.Threading.DispatcherTimer
$closeTimer.Interval = [TimeSpan]::FromMilliseconds(50)
$closeTimer.Add_Tick({
    if ([Shell]::TrayOpen()) { $null = Move-Tray; return }
    if ([Shell]::StartOpen($script:barDock.Screen)) { return }
    $script:closedTicks++
    if ($script:closedTicks -gt 0 -and ([Shell]::LeaveTaskbar($script:barFront, $script:barDock.Handle) -or $script:closedTicks -ge 10)) { $closeTimer.Stop() }
})

function Open-Tray($Dock) {
    if ($script:trayWasOpen) {
        # o clique no dock pode ja ter fechado a janelinha
        if ([Shell]::TrayOpen()) { Switch-Tray }
        return
    }
    $closeTimer.Stop()
    $script:barDock = $Dock
    $script:barFront = [Shell]::GetForegroundWindow()
    [Shell]::TrayHidden($true)
    $script:placeTries = 0; $script:placed = 0
    $placeTimer.Start()   # mostra de novo mesmo se algo falhar
    Switch-Tray
}

# ---------- Midia, sistema e relogio ----------
function Add-Controls($Dock) {
    $items = $Dock.Items
    [void]$items.Children.Add((New-Separator))
    $null = New-Glyph $items 0xE892 'Anterior' { [Shell]::Key(0xB1) }
    $null = New-Glyph $items 0xE768 'Tocar / pausar' { [Shell]::Key(0xB3) }
    $null = New-Glyph $items 0xE893 "Pr$([char]0x00F3)xima" { [Shell]::Key(0xB0) }
    [void]$items.Children.Add((New-Separator))

    $Dock.Tray = New-Glyph $items 0xE70E "Mostrar $([char]0x00ED)cones ocultos" { param($s) try { Open-Tray (Get-Dock $s) } catch { Write-Fault $_ } }
    $Dock.Tray.Add_MouseLeftButtonDown({ $script:trayWasOpen = [Shell]::TrayOpen() })
    $null = New-Glyph $items 0xE701 'Rede' { Start-Target 'ms-settings:network' }
    $volume = New-Glyph $items 0xE767 'Volume (role a rodinha)' { Start-Target 'ms-settings:sound' }
    $volume.Add_MouseWheel({ param($s, $e) $vk = if ($e.Delta -gt 0) { 0xAF } else { 0xAE }; [Shell]::Key($vk); [Shell]::Key($vk) })
    $Dock.Battery = New-Glyph $items 0xE83F 'Bateria' { Start-Target 'ms-settings:batterysaver' }
    [void]$items.Children.Add((New-Separator))

    $clock = New-Object Windows.Controls.StackPanel
    $clock.VerticalAlignment = 'Center'; $clock.Margin = '2,0,4,0'; $clock.MinWidth = 70
    $Dock.Time = New-Object Windows.Controls.TextBlock
    $Dock.Time.FontSize = 16; $Dock.Time.FontWeight = 'Bold'; $Dock.Time.Foreground = $text; $Dock.Time.HorizontalAlignment = 'Right'
    $Dock.Date = New-Object Windows.Controls.TextBlock
    $Dock.Date.FontSize = 11.5; $Dock.Date.Foreground = $accent; $Dock.Date.HorizontalAlignment = 'Right'
    [void]$clock.Children.Add($Dock.Time)
    [void]$clock.Children.Add($Dock.Date)
    [void]$items.Children.Add($clock)
}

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
    $script:loose += $entry
}

function Update-Windows($Windows) {
    $found = @{}
    $changed = $false
    foreach ($w in $Windows) {
        $entry = $script:pinned | Where-Object { Test-Match $w $_.App } | Select-Object -First 1
        $key = if ($entry) { $entry.Key } elseif ($w.AppId) { "app:$($w.AppId)" } else { "exe:$($w.Exe)" }
        if (-not $found.ContainsKey($key)) { $found[$key] = New-Object Collections.Generic.List[object] }
        $found[$key].Add($w)
    }
    foreach ($key in @($found.Keys)) {
        if (-not $script:entries.ContainsKey($key)) { Add-Other $key $found[$key][0]; $changed = $true }
    }
    $front = [Shell]::GetForegroundWindow()
    foreach ($entry in @($script:entries.Values)) {
        # ordem fixa pelo identificador, para alternar sempre na mesma sequencia
        $list = @(if ($found.ContainsKey($entry.Key)) { $found[$entry.Key] | Sort-Object { $_.Handle.ToInt64() } })
        if (-not $list.Count -and -not $entry.App) {
            $script:loose = @($script:loose | Where-Object { $_ -ne $entry })
            $script:entries.Remove($entry.Key)
            $changed = $true
            continue
        }
        # a janela em uso vai para a frente da lista
        $active = @($list | Where-Object { $_.Handle -eq $front })
        if ($active.Count) { $list = @($active) + @($list | Where-Object { $_.Handle -ne $front }) }
        $entry.Windows = $list
        foreach ($cell in $entry.Cells.Values) {
            $dot = $cell.Resources['dot']
            $dot.Visibility = if ($list.Count) { 'Visible' } else { 'Hidden' }
            $dot.Width = if ($active.Count) { 16 } else { 6 }
        }
    }
    if ($changed) { Update-Order }
}

function Update-Status($Dock) {
    $now = Get-Date
    $Dock.Time.Text = $now.ToString('HH:mm')
    $Dock.Date.Text = $now.ToString('dd/MM/yyyy')
    $level = [Windows.Forms.SystemInformation]::PowerStatus.BatteryLifePercent
    $Dock.Battery.ToolTip = if ($level -le 1) { "Bateria: $([int]($level * 100))%" } else { 'Sem bateria' }
}

# ---------- Ocultar automaticamente ----------
# desce quando o mouse sai e volta ao encostar na borda de baixo daquela tela; so o desenho se move
# a escolha fica neste arquivo e vale tambem ao trocar de tema
$hideFile = Join-Path $DataDir 'dock-ocultar.txt'

function Set-Tucked($Dock, [bool]$On) {
    if ($Dock.Tucked -eq $On) { return }
    $Dock.Tucked = $On
    $Dock.AwaySince = $null
    Start-Animation $Dock.Slide ([Windows.Media.TranslateTransform]::YProperty) $(if ($On) { $Dock.Window.ActualHeight } else { 0 }) 180
}

# com o mouse em cima, um menu aberto ou um app sendo arrastado, o dock nao desce
function Test-Busy($Dock) {
    [Shell]::MouseOver($Dock.Handle) -or ($Dock.Menu -and $Dock.Menu.IsOpen) -or
        ($script:drag -and $script:drag.Dock -eq $Dock) -or ($script:barDock -eq $Dock -and [Shell]::TrayOpen())
}

$hideTimer = New-Object Windows.Threading.DispatcherTimer
$hideTimer.Interval = [TimeSpan]::FromMilliseconds(80)
$hideTimer.Add_Tick({
    foreach ($dock in $script:docks) {
        $edge = [Shell]::MouseAtBottom($dock.Screen)
        if ($dock.Tucked) { if ($edge) { Set-Tucked $dock $false } }
        elseif ($edge -or (Test-Busy $dock)) { $dock.AwaySince = $null }
        elseif (-not $dock.AwaySince) { $dock.AwaySince = Get-Date }
        elseif (((Get-Date) - $dock.AwaySince).TotalMilliseconds -gt 600) { Set-Tucked $dock $true }
    }
})

function Set-AutoHide([bool]$On) {
    if ($On) { Set-Content -LiteralPath $hideFile '1'; $hideTimer.Start(); return }
    if (Test-Path -LiteralPath $hideFile) { Remove-Item -LiteralPath $hideFile -Force }
    $hideTimer.Stop()
    foreach ($dock in $script:docks) { Set-Tucked $dock $false }
}

# ---------- Um dock por monitor ----------
function New-Dock($Screen) {
    $window = [Windows.Markup.XamlReader]::Parse($windowXaml)
    $dock = @{ Screen = $Screen; Window = $window; Items = $window.FindName('Items'); Handle = [IntPtr]::Zero; Menu = $null
        Slide = New-Object Windows.Media.TranslateTransform; Tucked = $false; AwaySince = $null }
    $window.FindName('Back').Background = $panel
    $window.FindName('Back').BorderBrush = $border
    $window.Content.RenderTransform = $dock.Slide

    Add-Start $dock.Items
    $dock.Pins = New-Object Windows.Controls.StackPanel
    $dock.Separator = New-Separator
    $dock.Others = New-Object Windows.Controls.StackPanel
    $dock.Pins.Orientation = 'Horizontal'; $dock.Others.Orientation = 'Horizontal'
    foreach ($part in $dock.Pins, $dock.Separator, $dock.Others) { [void]$dock.Items.Children.Add($part) }
    Add-Voice $dock
    Add-Controls $dock

    $script:docks += $dock
    Update-Order
    Update-Status $dock
    $window.Add_SizeChanged({ param($s) $dock = Get-Dock $s; if ($dock) { [Shell]::Place($dock.Handle, $dock.Screen) } })
    # botao direito fora dos apps
    $window.Add_MouseRightButtonUp({ param($s)
        try {
            $dock = Get-Dock $s
            $menu = New-Menu $dock $s.FindName('Back')
            $on = $hideTimer.IsEnabled
            Add-MenuItem $menu 'Ocultar automaticamente' $(if ($on) { 0xE73E } else { $null }) { param($value) Set-AutoHide $value } (-not $on)
            Add-MenuItem $menu 'Restaurar os apps fixos originais' 0xE777 { Restore-Pins }
            Show-Menu $dock $menu
        } catch { Write-Fault $_ }
    })
    # fechado por fora (Alt+F4): encerra tudo e a barra volta
    $window.Add_Closed({ param($s) if (Get-Dock $s) { $s.Dispatcher.InvokeShutdown() } })
    # no monitor certo antes de aparecer; de novo depois, ja com o tamanho na escala dele
    $dock.Handle = (New-Object Windows.Interop.WindowInteropHelper $window).EnsureHandle()
    [Shell]::NoActivate($dock.Handle)
    [Shell]::Place($dock.Handle, $Screen)
    $window.Show()
    [Shell]::Place($dock.Handle, $Screen)
}

function Remove-Dock($Dock) {
    $script:docks = @($script:docks | Where-Object { $_ -ne $Dock })
    foreach ($entry in $script:entries.Values) { $entry.Cells.Remove($Dock.Screen.Name) }
    $Dock.Window.Close()
}

# acompanha monitores ligados, desligados, movidos ou com outra resolucao
function Sync-Docks {
    $screens = @{}
    foreach ($screen in [Shell]::Screens()) { $screens[$screen.Name] = $screen }
    if (-not $screens.Count) { return }   # telas apagadas
    foreach ($dock in @($script:docks)) {
        $screen = $screens[$dock.Screen.Name]
        if (-not $screen) { Remove-Dock $dock; continue }
        $screens.Remove($screen.Name)
        $dock.Screen = $screen
        [Shell]::Place($dock.Handle, $screen)
    }
    foreach ($screen in $screens.Values) { New-Dock $screen }
}

$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(300)
$timer.Add_Tick({
    try {
        if ($stop.WaitOne(0)) { $timer.Stop(); [Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown(); return }
        [Shell]::Taskbar($true)   # repete para cobrir reinicio do Explorer
        Sync-Docks
        $windows = [Shell]::List()
        if ($script:drag -and -not $script:drag.Cell.IsMouseCaptured) { Undo-Drag }
        if (-not $script:drag) { Update-Windows $windows }   # os icones nao podem mudar no meio do arrasto
        foreach ($dock in $script:docks) {
            $dock.Window.Visibility = if ([Shell]::Fullscreen($dock.Screen, $windows)) { 'Hidden' } else { 'Visible' }
            Update-Status $dock
            Update-Voice $dock
        }
    } catch { Write-Fault $_ }
})

# uma vez so: repetir trocaria memoria por CPU
$trim = New-Object Windows.Threading.DispatcherTimer
$trim.Interval = [TimeSpan]::FromSeconds(15)
$trim.Add_Tick({ $trim.Stop(); try { [Shell]::ReleaseStartupMemory() } catch { Write-Fault $_ } })

try {
    Update-Windows ([Shell]::List())
    Sync-Docks
    [Shell]::Taskbar($true)
    $timer.Start()
    $trim.Start()
    if (Test-Path -LiteralPath $hideFile) { $hideTimer.Start() }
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
    [Shell]::TrayHidden($false)
    $stop.Dispose()
}
