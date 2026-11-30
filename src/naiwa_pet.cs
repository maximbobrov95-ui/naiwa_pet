// 奶蛙文件删除器 & 桌面宠物 —— Windows 原生版本（C# 5 / WinForms 逐像素透明窗口 + 托盘 + 召唤删文件演出）
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Globalization;
using System.IO;
using System.IO.Pipes;
using System.Media;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

struct WinFileId
{
    public uint VolumeSerial;
    public uint IndexHigh;
    public uint IndexLow;
    public bool Valid;

    public bool SameAs(WinFileId other)
    {
        return Valid && other.Valid
            && VolumeSerial == other.VolumeSerial
            && IndexHigh == other.IndexHigh
            && IndexLow == other.IndexLow;
    }
}

static class Nat
{
    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X; public int Y; public POINT(int x, int y) { X = x; Y = y; } }
    [StructLayout(LayoutKind.Sequential)]
    public struct SIZE { public int CX; public int CY; public SIZE(int cx, int cy) { CX = cx; CY = cy; } }
    [StructLayout(LayoutKind.Sequential, Pack = 1)]
    public struct BLENDFUNCTION { public byte BlendOp; public byte BlendFlags; public byte SourceConstantAlpha; public byte AlphaFormat; }
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }

    public const int GWL_EXSTYLE = -20;
    public const int WS_EX_LAYERED = 0x00080000;
    public const int WS_EX_TOOLWINDOW = 0x00000080;
    public const int ULW_ALPHA = 2;

    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr hWnd, StringBuilder lpClassName, int nMaxCount);
    [DllImport("user32.dll")] public static extern IntPtr GetDC(IntPtr h);
    [DllImport("user32.dll")] public static extern int ReleaseDC(IntPtr h, IntPtr dc);
    [DllImport("gdi32.dll")] public static extern IntPtr CreateCompatibleDC(IntPtr dc);
    [DllImport("gdi32.dll")] public static extern bool DeleteDC(IntPtr dc);
    [DllImport("gdi32.dll")] public static extern IntPtr SelectObject(IntPtr dc, IntPtr obj);
    [DllImport("gdi32.dll")] public static extern bool DeleteObject(IntPtr obj);
    [DllImport("user32.dll")] public static extern bool UpdateLayeredWindow(IntPtr hwnd, IntPtr hdcDst,
        ref POINT pptDst, ref SIZE psize, IntPtr hdcSrc, ref POINT pptSrc, int crKey, ref BLENDFUNCTION pblend, int dwFlags);

    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr ctx);
    [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr hIcon);

    [StructLayout(LayoutKind.Sequential)]
    struct BY_HANDLE_FILE_INFORMATION
    {
        public uint FileAttributes;
        public System.Runtime.InteropServices.ComTypes.FILETIME CreationTime;
        public System.Runtime.InteropServices.ComTypes.FILETIME LastAccessTime;
        public System.Runtime.InteropServices.ComTypes.FILETIME LastWriteTime;
        public uint VolumeSerialNumber;
        public uint FileSizeHigh;
        public uint FileSizeLow;
        public uint NumberOfLinks;
        public uint FileIndexHigh;
        public uint FileIndexLow;
    }

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern IntPtr CreateFileW(
        string lpFileName,
        uint dwDesiredAccess,
        uint dwShareMode,
        IntPtr lpSecurityAttributes,
        uint dwCreationDisposition,
        uint dwFlagsAndAttributes,
        IntPtr hTemplateFile);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool GetFileInformationByHandle(IntPtr hFile, out BY_HANDLE_FILE_INFORMATION lpFileInformation);

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool CloseHandle(IntPtr hObject);

    [ComImport, Guid("43826d1e-e718-42ee-bc55-a1e261c37bfe"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IShellItem
    {
        void BindToHandler(IntPtr pbc, ref Guid bhid, ref Guid riid, out IntPtr ppv);
        void GetParent(out IShellItem ppsi);
        void GetDisplayName(uint sigdnName, out IntPtr ppszName);
        void GetAttributes(uint sfgaoMask, out uint psfgaoAttribs);
        void Compare(IShellItem psi, uint hint, out int piOrder);
    }

    [ComImport, Guid("04b0f1a7-9490-44bc-96e1-4296a31252e2"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IFileOperationProgressSink
    {
        [PreserveSig] int StartOperations();
        [PreserveSig] int FinishOperations(int hrResult);
        [PreserveSig] int PreRenameItem(uint dwFlags, IShellItem psiItem, [MarshalAs(UnmanagedType.LPWStr)] string pszNewName);
        [PreserveSig] int PostRenameItem(uint dwFlags, IShellItem psiItem, [MarshalAs(UnmanagedType.LPWStr)] string pszNewName, int hrRename, IShellItem psiNewlyCreated);
        [PreserveSig] int PreMoveItem(uint dwFlags, IShellItem psiItem, IShellItem psiDestinationFolder, [MarshalAs(UnmanagedType.LPWStr)] string pszNewName);
        [PreserveSig] int PostMoveItem(uint dwFlags, IShellItem psiItem, IShellItem psiDestinationFolder, [MarshalAs(UnmanagedType.LPWStr)] string pszNewName, int hrMove, IShellItem psiNewlyCreated);
        [PreserveSig] int PreCopyItem(uint dwFlags, IShellItem psiItem, IShellItem psiDestinationFolder, [MarshalAs(UnmanagedType.LPWStr)] string pszNewName);
        [PreserveSig] int PostCopyItem(uint dwFlags, IShellItem psiItem, IShellItem psiDestinationFolder, [MarshalAs(UnmanagedType.LPWStr)] string pszNewName, int hrCopy, IShellItem psiNewlyCreated);
        [PreserveSig] int PreDeleteItem(uint dwFlags, IShellItem psiItem);
        [PreserveSig] int PostDeleteItem(uint dwFlags, IShellItem psiItem, int hrDelete, IntPtr psiNewlyCreated);
        [PreserveSig] int PreNewItem(uint dwFlags, IShellItem psiDestinationFolder, [MarshalAs(UnmanagedType.LPWStr)] string pszNewName);
        [PreserveSig] int PostNewItem(uint dwFlags, IShellItem psiDestinationFolder, [MarshalAs(UnmanagedType.LPWStr)] string pszNewName, [MarshalAs(UnmanagedType.LPWStr)] string pszTemplateName, uint dwFileAttributes, int hrNew, IShellItem psiNewItem);
        [PreserveSig] int UpdateProgress(uint iWorkTotal, uint iWorkSoFar);
        [PreserveSig] int ResetTimer();
        [PreserveSig] int PauseTimer();
        [PreserveSig] int ResumeTimer();
    }

    class RecycleSink : IFileOperationProgressSink
    {
        public bool RecycledOk = false;
        public int StartOperations() { return 0; }
        public int FinishOperations(int hrResult) { return 0; }
        public int PreRenameItem(uint dwFlags, IShellItem psiItem, string pszNewName) { return 0; }
        public int PostRenameItem(uint dwFlags, IShellItem psiItem, string pszNewName, int hrRename, IShellItem psiNewlyCreated) { return 0; }
        public int PreMoveItem(uint dwFlags, IShellItem psiItem, IShellItem psiDestinationFolder, string pszNewName) { return 0; }
        public int PostMoveItem(uint dwFlags, IShellItem psiItem, IShellItem psiDestinationFolder, string pszNewName, int hrMove, IShellItem psiNewlyCreated) { return 0; }
        public int PreCopyItem(uint dwFlags, IShellItem psiItem, IShellItem psiDestinationFolder, string pszNewName) { return 0; }
        public int PostCopyItem(uint dwFlags, IShellItem psiItem, IShellItem psiDestinationFolder, string pszNewName, int hrCopy, IShellItem psiNewlyCreated) { return 0; }
        public int PreDeleteItem(uint dwFlags, IShellItem psiItem) { return 0; }
        public int PostDeleteItem(uint dwFlags, IShellItem psiItem, int hrDelete, IntPtr psiNewlyCreated)
        {
            if (hrDelete >= 0 && psiNewlyCreated != IntPtr.Zero) RecycledOk = true;
            return 0;
        }
        public int PreNewItem(uint dwFlags, IShellItem psiDestinationFolder, string pszNewName) { return 0; }
        public int PostNewItem(uint dwFlags, IShellItem psiDestinationFolder, string pszNewName, string pszTemplateName, uint dwFileAttributes, int hrNew, IShellItem psiNewItem) { return 0; }
        public int UpdateProgress(uint iWorkTotal, uint iWorkSoFar) { return 0; }
        public int ResetTimer() { return 0; }
        public int PauseTimer() { return 0; }
        public int ResumeTimer() { return 0; }
    }

    [ComImport, Guid("947aab5f-0a5c-4c13-b4d6-4bf7836fc9f8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IFileOperation
    {
        uint Advise(IFileOperationProgressSink pfops, out uint pdwCookie);
        void Unadvise(uint dwCookie);
        void SetOperationFlags(uint dwOperationFlags);
        void SetProgressMessage([MarshalAs(UnmanagedType.LPWStr)] string pszMessage);
        void SetProgressDialog(IntPtr popd);
        void SetProperties(IntPtr pproparray);
        void SetOwnerWindow(IntPtr hwndOwner);
        void ApplyPropertiesToItem(IShellItem psiItem);
        void ApplyPropertiesToItems(IntPtr punkItems);
        void RenameItem(IShellItem psiItem, [MarshalAs(UnmanagedType.LPWStr)] string pszNewName, IntPtr pfopsItem);
        void RenameItems(IntPtr pUnkItems, [MarshalAs(UnmanagedType.LPWStr)] string pszNewName);
        void MoveItem(IShellItem psiItem, IShellItem psiDestinationFolder, [MarshalAs(UnmanagedType.LPWStr)] string pszNewName, IntPtr pfopsItem);
        void MoveItems(IntPtr punkItems, IShellItem psiDestinationFolder);
        void CopyItem(IShellItem psiItem, IShellItem psiDestinationFolder, [MarshalAs(UnmanagedType.LPWStr)] string pszCopyName, IntPtr pfopsItem);
        void CopyItems(IntPtr punkItems, IShellItem psiDestinationFolder);
        void DeleteItem(IShellItem psiItem, IntPtr pfopsItem);
        void DeleteItems(IntPtr punkItems);
        void NewItem(IShellItem psiDestinationFolder, uint dwFileAttributes, [MarshalAs(UnmanagedType.LPWStr)] string pszName, [MarshalAs(UnmanagedType.LPWStr)] string pszTemplateName, IntPtr pfopsItem);
        void PerformOperations();
        [return: MarshalAs(UnmanagedType.Bool)]
        bool GetAnyOperationsAborted();
    }

    [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)]
    static extern void SHCreateItemFromParsingName(string pszPath, IntPtr pbc, ref Guid riid, out IShellItem ppv);

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct SHFILEINFO
    {
        public IntPtr hIcon;
        public int iIcon;
        public uint dwAttributes;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)]
        public string szDisplayName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 80)]
        public string szTypeName;
    }

    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr SHGetFileInfo(string pszPath, uint dwFileAttributes, ref SHFILEINFO psfi, uint cbFileInfo, uint uFlags);

    [DllImport("shell32.dll")] public static extern void DragAcceptFiles(IntPtr hwnd, bool accept);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    public static extern uint DragQueryFile(IntPtr hDrop, uint i, StringBuilder f, uint cch);
    [DllImport("shell32.dll")] public static extern void DragFinish(IntPtr hDrop);
    public const uint MOD_ALT = 0x0001;
    public const uint MOD_CONTROL = 0x0002;
    public const uint MOD_SHIFT = 0x0004;
    public const uint MOD_NOREPEAT = 0x4000;
    [DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr hWnd, int id, uint fsModifiers, uint vk);
    [DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr hWnd, int id);
    [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr hWnd, ref POINT lpPoint);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    static extern int SHParseDisplayName(string pszName, IntPtr pbc, out IntPtr ppidl, uint sfgaoIn, out uint psfgaoOut);
    [DllImport("shell32.dll")] static extern IntPtr ILFindLastID(IntPtr pidl);
    [DllImport("ole32.dll")] static extern void CoTaskMemFree(IntPtr pv);

    [ComImport, Guid("85CB6900-4D95-11CF-960C-0080C7F4EE85"), InterfaceType(ComInterfaceType.InterfaceIsDual)]
    interface IShellWindows
    {
        int Count { get; }
        [return: MarshalAs(UnmanagedType.IDispatch)] object Item(object index);
        [return: MarshalAs(UnmanagedType.IUnknown)] object _NewEnum();
        void Register([MarshalAs(UnmanagedType.IDispatch)] object pid, int hwnd, int swClass, out int plCookie);
        void RegisterPending(int lThreadId, ref object pvarloc, ref object pvarlocRoot, int swClass, out int plCookie);
        void Revoke(int lCookie);
        void OnNavigate(int lCookie, ref object pvarloc);
        void OnActivated(int lCookie, bool fActive);
        [return: MarshalAs(UnmanagedType.IDispatch)] object FindWindowSW(ref object pvarloc, ref object pvarlocRoot, int swClass, out int pHWND, int swfwOptions);
    }

    [ComImport, Guid("6D5140C1-7436-11CE-8034-00AA006009FA"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IServiceProvider
    {
        [PreserveSig] int QueryService(ref Guid guidService, ref Guid riid, [MarshalAs(UnmanagedType.IUnknown)] out object ppvObject);
    }

    [ComImport, Guid("000214E2-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IShellBrowser
    {
        [PreserveSig] int GetWindow(out IntPtr phwnd);
        [PreserveSig] int ContextSensitiveHelp(bool fEnterMode);
        [PreserveSig] int InsertMenusSB(IntPtr hmenuShared, IntPtr lpMenuWidths);
        [PreserveSig] int SetMenuSB(IntPtr hmenuShared, IntPtr holemenuRes, IntPtr hwndActiveObject);
        [PreserveSig] int RemoveMenusSB(IntPtr hmenuShared);
        [PreserveSig] int SetStatusTextSB(IntPtr pszStatusText);
        [PreserveSig] int EnableModelessSB(bool fEnable);
        [PreserveSig] int TranslateAcceleratorSB(IntPtr lpmsg, ushort wID);
        [PreserveSig] int BrowseObject(IntPtr pidl, uint wFlags);
        [PreserveSig] int GetViewStateStream(uint grfMode, out IntPtr ppStrm);
        [PreserveSig] int GetControlWindow(uint id, out IntPtr lphwnd);
        [PreserveSig] int SendControlMsg(uint id, uint uMsg, IntPtr wParam, IntPtr lParam, out IntPtr pret);
        [PreserveSig] int QueryActiveShellView([MarshalAs(UnmanagedType.IUnknown)] out object ppshv);
    }

    [ComImport, Guid("CDE725B0-CCC9-4519-917E-325D72FAB4CE"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IFolderView
    {
        [PreserveSig] int GetCurrentViewMode(out uint pViewMode);
        [PreserveSig] int SetCurrentViewMode(uint ViewMode);
        [PreserveSig] int GetFolder(ref Guid riid, out IntPtr ppv);
        [PreserveSig] int Item(int iItemIndex, out IntPtr ppidl);
        [PreserveSig] int ItemCount(uint uFlags, out int pcItems);
        [PreserveSig] int Items(uint uFlags, ref Guid riid, out IntPtr ppv);
        [PreserveSig] int GetSelectionMarkedItem(out int piItem);
        [PreserveSig] int GetFocusedItem(out int piItem);
        [PreserveSig] int GetItemPosition(IntPtr pidl, out POINT ppt);
    }

    [ComImport, Guid("000214E3-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IShellView
    {
        [PreserveSig] int GetWindow(out IntPtr phwnd);
    }

    public static WinFileId GetFileIdentity(string fullPath)
    {
        WinFileId id = new WinFileId();
        if (string.IsNullOrEmpty(fullPath)) return id;
        IntPtr invalid = new IntPtr(-1);
        IntPtr h = CreateFileW(fullPath, 0, 7, IntPtr.Zero, 3, 0x02200000u, IntPtr.Zero);
        if (h == invalid || h == IntPtr.Zero) return id;
        try
        {
            BY_HANDLE_FILE_INFORMATION info;
            if (GetFileInformationByHandle(h, out info))
            {
                id.VolumeSerial = info.VolumeSerialNumber;
                id.IndexHigh = info.FileIndexHigh;
                id.IndexLow = info.FileIndexLow;
                id.Valid = true;
            }
        }
        finally
        {
            CloseHandle(h);
        }
        return id;
    }

    public static bool RecycleStrictly(string fullPath, WinFileId expectedId, out bool identityChanged)
    {
        identityChanged = false;
        if (string.IsNullOrEmpty(fullPath) || fullPath.StartsWith(@"\\")) return false;
        WinFileId current = GetFileIdentity(fullPath);
        if (!current.SameAs(expectedId))
        {
            identityChanged = true;
            return false;
        }
        IFileOperation op = null;
        IShellItem item = null;
        uint cookie = 0;
        bool advised = false;
        try
        {
            Guid clsid = new Guid("3ad05575-8857-4850-9277-11b85bdb8e09");
            Guid iidShellItem = new Guid("43826d1e-e718-42ee-bc55-a1e261c37bfe");
            Type t = Type.GetTypeFromCLSID(clsid);
            op = (IFileOperation)Activator.CreateInstance(t);
            RecycleSink sink = new RecycleSink();
            op.Advise(sink, out cookie);
            advised = true;
            op.SetOperationFlags(0x00080000u | 0x0040u | 0x0010u | 0x0004u | 0x0400u);
            SHCreateItemFromParsingName(fullPath, IntPtr.Zero, ref iidShellItem, out item);
            op.DeleteItem(item, IntPtr.Zero);
            op.PerformOperations();
            if (op.GetAnyOperationsAborted() || !sink.RecycledOk) return false;
            return !GetFileIdentity(fullPath).Valid;
        }
        catch
        {
            return false;
        }
        finally
        {
            if (advised && op != null) { try { op.Unadvise(cookie); } catch { } }
            if (item != null) Marshal.ReleaseComObject(item);
            if (op != null) Marshal.ReleaseComObject(op);
        }
    }

    public static Bitmap ExtractFileIcon(string path)
    {
        try
        {
            SHFILEINFO shfi = new SHFILEINFO();
            uint flags = 0x000000100;
            IntPtr res = SHGetFileInfo(path, 0, ref shfi, (uint)Marshal.SizeOf(shfi), flags);
            if (res != IntPtr.Zero && shfi.hIcon != IntPtr.Zero)
            {
                try
                {
                    using (Icon ico = Icon.FromHandle(shfi.hIcon))
                    {
                        return ico.ToBitmap();
                    }
                }
                finally
                {
                    DestroyIcon(shfi.hIcon);
                }
            }
        }
        catch { }
        return null;
    }

    public static bool TryGetDesktopIconPoint(string fullPath, out Point screenCenter)
    {
        screenCenter = Point.Empty;
        if (string.IsNullOrEmpty(fullPath)) return false;
        IntPtr fullPidl = IntPtr.Zero;
        try
        {
            string dir = Path.GetDirectoryName(fullPath);
            if (string.IsNullOrEmpty(dir)) return false;
            dir = dir.TrimEnd('\\', '/');
            string userDesktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory).TrimEnd('\\', '/');
            string commonDesktop = Environment.GetFolderPath(Environment.SpecialFolder.CommonDesktopDirectory).TrimEnd('\\', '/');
            if (!string.Equals(dir, userDesktop, StringComparison.OrdinalIgnoreCase) &&
                !string.Equals(dir, commonDesktop, StringComparison.OrdinalIgnoreCase))
            {
                return false;
            }
            Type swType = Type.GetTypeFromCLSID(new Guid("9BA05972-F6A8-11CF-A442-00A0C90A8F39"));
            if (swType == null) return false;
            IShellWindows sw = (IShellWindows)Activator.CreateInstance(swType);
            object loc = 0;
            object root = Type.Missing;
            int hwnd;
            object disp = sw.FindWindowSW(ref loc, ref root, 8, out hwnd, 1);
            IServiceProvider sp = disp as IServiceProvider;
            if (sp == null) return false;
            Guid sidTop = new Guid("4C96BE40-915C-11CF-99D3-00AA004AE837");
            Guid iidSB = new Guid("000214E2-0000-0000-C000-000000000046");
            object sbObj;
            if (sp.QueryService(ref sidTop, ref iidSB, out sbObj) != 0 || sbObj == null) return false;
            IShellBrowser sb = sbObj as IShellBrowser;
            object svObj;
            if (sb == null || sb.QueryActiveShellView(out svObj) != 0 || svObj == null) return false;
            IFolderView fv = svObj as IFolderView;
            IShellView sv = svObj as IShellView;
            if (fv == null || sv == null) return false;
            IntPtr svHwnd;
            if (sv.GetWindow(out svHwnd) != 0 || svHwnd == IntPtr.Zero) return false;
            uint sfgao;
            if (SHParseDisplayName(fullPath, IntPtr.Zero, out fullPidl, 0, out sfgao) != 0 || fullPidl == IntPtr.Zero) return false;
            IntPtr childPidl = ILFindLastID(fullPidl);
            POINT pt;
            if (fv.GetItemPosition(childPidl, out pt) != 0) return false;
            ClientToScreen(svHwnd, ref pt);
            screenCenter = new Point(pt.X + 36, pt.Y + 36);
            return true;
        }
        catch { return false; }
        finally { if (fullPidl != IntPtr.Zero) CoTaskMemFree(fullPidl); }
    }
}

enum St
{
    Idle, Dialog, Confirm, Eat, Deleting, Chew, Burp, Laugh, Rest, Sad, Peek, Throw,
    SummonWalk, SummonGreet, RunAway, Wave, Clap, Dance, Think, Peace, DropFall, Cry, Snack,
    Flip, Love, Dizzy, HandDance, SeqAngry, SeqPhone, FeedCheer, ThunderLaugh
}

class CustomRoleSet
{
    public string Name;
    public Dictionary<string, Bitmap> Frames = new Dictionary<string, Bitmap>(StringComparer.OrdinalIgnoreCase);
    public SoundPlayer LaughSnd;
    public SoundPlayer GreetSnd;

    public Bitmap Get(string key)
    {
        Bitmap b;
        if (Frames.TryGetValue(key, out b)) return b;
        if (Frames.TryGetValue("idle.png", out b)) return b;
        return null;
    }

    public void DisposeAll()
    {
        foreach (Bitmap b in Frames.Values)
            if (b != null) b.Dispose();
        Frames.Clear();
        if (LaughSnd != null) { LaughSnd.Dispose(); LaughSnd = null; }
        if (GreetSnd != null) { GreetSnd.Dispose(); GreetSnd = null; }
    }
}

class Pet : Form
{
    const float BASE_FROG = 300f;
    public const string PipeName = "NaiwaFileDeleterPipe_v1";
    const string RegSettingsKey = @"Software\NaiwaFileDeleter";
    const string RegRunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
    const string RegRunName = "NaiwaFileDeleter";

    static readonly RectangleF EYE_BOX_NORM = new RectangleF(0.43379f, 0.14639f, 0.03252f, 0.03486f);
    static readonly PointF PUPIL_CENTER_NORM = new PointF(0.44580f, 0.16484f);
    static readonly SizeF PUPIL_SIZE_NORM = new SizeF(0.01725f, 0.02344f);
    static readonly SizeF EYE_LIMIT_NORM = new SizeF(0.00520f, 0.00420f);

    static readonly Color CARD_BORDER = Color.FromArgb(224, 228, 220);
    static readonly Color CARD_SHADOW = Color.FromArgb(26, 0, 0, 0);
    static readonly Color TEXT_TITLE = Color.FromArgb(32, 37, 30);
    static readonly Color TEXT_SUB = Color.FromArgb(110, 116, 107);
    static readonly Color BTN_YES = Color.FromArgb(126, 176, 91);
    static readonly Color BTN_NO = Color.FromArgb(230, 231, 227);
    static readonly Color BTN_NO_TEXT = Color.FromArgb(72, 76, 70);
    static readonly Color BUBBLE_BORDER = Color.FromArgb(230, 168, 58);

    float dpiScale = 1f;
    float sizeScale = 1f;
    float sc = 1f;
    int FROG, W, H, frogBottom, frogTop;
    int x, y;

    Bitmap imgIdle, imgIdleNoPupil, imgEyePupil, imgBlink, imgChew, imgMouth;
    Bitmap imgHold, imgSad, imgRest, imgPeek;
    Bitmap imgLookFront, imgLookListen, imgPoint, imgPeace, imgIdleBelly;
    Bitmap[] imgLaughs = new Bitmap[6];
    Bitmap[] imgWalks = new Bitmap[8];
    Bitmap[] imgLooks = new Bitmap[3];
    Bitmap[] imgRuns = new Bitmap[6];
    Bitmap[] imgWaves = new Bitmap[4];
    Bitmap[] imgClaps = new Bitmap[4];
    Bitmap[] imgThinks = new Bitmap[4];
    Bitmap[] imgDances = new Bitmap[6];
    Bitmap[] imgHandDances = new Bitmap[16];
    Bitmap[] imgThunderFrames = new Bitmap[48];
    Bitmap imgSeqAngry, imgSeqPhone, imgFeedCheer;
    Bitmap imgNaishuIdle, imgNaishuHello;
    Bitmap[] imgNaishuActs = new Bitmap[6];
    Bitmap imgNaigouIdle;
    Bitmap[] imgNaigouActs = new Bitmap[6];
    Bitmap imgNaidanIdle;
    Bitmap[] imgNaidanActs = new Bitmap[6];
    Bitmap imgNaijiIdle;
    Bitmap[] imgNaijiActs = new Bitmap[6];
    SoundPlayer sdBaji, sdGulp, sdLaugh, sdCry, sdStep, sdSlurp, sdBurp, sdNaishuVoice, sdNaigouVoice, sdNaidanVoice, sdNaijiVoice, sdNaijiMusic, sdHandDanceBgm, sdThunderLaugh, sdThunderDead;
    ImageAttributes naifenAttrs;
    Dictionary<string, CustomRoleSet> customRoles = new Dictionary<string, CustomRoleSet>(StringComparer.OrdinalIgnoreCase);
    Font fTitle, fBody, fSub, fBtn;
    StringFormat centerFmt;

    NotifyIcon notifyIcon;
    volatile bool pipeRunning = false;
    Thread pipeThread;

    System.Windows.Forms.Timer timer;
    System.Windows.Forms.Timer dblClickTimer;
    System.Windows.Forms.Timer singleClickTimer;
    Stopwatch clock = Stopwatch.StartNew();
    long stateStartMs = 0;
    int tickN = 0;
    int pendingTick = -1;
    Action pendingAction = null;

    St st = St.Idle;
    string bubbleText = "";
    int bubbleClearTick = -1;
    string confirmTitle = "";
    string confirmSubtitle = "";
    List<RectangleF> btnRects = new List<RectangleF>();

    bool dragging = false, moved = false;
    Point downScreen, downWin;
    int lastDragScreenY = 0;
    long lastDragMs = 0;
    float dragVy = 0f;
    float fallVy = 0f;
    float fallTargetY = 0f;

    float springPos = 0f, springVel = 0f;
    PointF eyeOffset = new PointF(0f, 0f);
    bool isBlinking = false;
    int blinkEndTick = 0;
    int nextBlinkTick = 140;
    List<long> recentClickMs = new List<long>();
    float pendingClickRy = 0.5f;
    bool laughFromEating = false;
    bool laughShortOnly = false;
    bool naijiMusicActive = false;
    bool handDanceBgmActive = false;
    bool thunderLaughAudioActive = false;
    const int ThunderDurMs = 19789;
    const int HOTKEY_THUNDER_ID = 0x4E57;
    int rapidLaughStreak = 0;
    long lastRapidLaughMs = 0;
    Random rng = new Random();

    // 转头与盯人 / 随机情绪
    bool facingRight = false;
    int lookMode = 0; // 0=Side+Pupil, 1=Front, 2=Listen, 3=Glance
    int stareEndTick = 0;
    int nextStareTick = 260;
    int nextEmotionTick = 460;
    int glanceIdx = 0;

    // 散步 & 召唤演出
    int strollStepsLeft = 0;
    int strollDir = 1;
    int nextStrollTick = 220;
    int summonTargetX = 0;
    int summonTargetY = 0;
    int summonStepSfxTick = 0;
    int runAwayDir = -1;
    bool pointCardOnLeft = false;
    bool pointingAtDesktopIcon = false;

    // 趣味互动：搓头搓毛 / 晃晕 / 后空翻
    int headRubLastX = 0, headRubLastDir = 0, headRubCount = 0;
    long headRubWindowMs = 0;
    int dragShakeLastX = 0, dragShakeLastDir = 0, dragShakeCount = 0;
    long dragShakeWindowMs = 0;
    bool dizzySkipSpin = false, dizzyWobbleShown = false, flipLandTriggered = false;

    // 动作时长控制
    int chewN, rotIdx;
    double tvx, tvy;
    string targetPath = "";
    WinFileId confirmedId;
    Bitmap targetIcon = null;
    string startupWarning = null;

    // 偏好设置 / 角色 / 统计 / 提醒
    string activeRole = "naiwa"; // "naiwa", "naifen", "naishu", "naigou", "naidan", "naiji", or "custom:<dir>"
    string idlePose = "crossed"; // "crossed" (抱胸) or "belly" (扶肚)
    string thunderHotkey = "Ctrl+Alt+C";
    bool autoThrowAfterEat = false;
    bool autoStroll = true;
    bool runAwayAfterEat = false;
    bool bubblesEnabled = true;
    bool autoHideFullscreen = true;
    bool soundMuted = false;
    bool alwaysOnTop = true;
    bool chaseMouseMode = false;
    bool isChasingMouse = false;
    bool waterReminderEnabled = false;
    long pomodoroEndMs = -1;
    long nextWaterReminderMs = -1;
    string statsDate = "";
    int todayDeletedCount = 0;
    int totalDeletedCount = 0;
    long totalFreedBytes = 0;
    bool hiddenByFullscreen = false;
    bool userHidden = false;
    string queuedSummonPath = null;

    static readonly string[] IdleLines = new string[] {
        "在看啥呢？盯——（抱胸审视）",
        "桌面这么乱，不考虑喂我几个文件吗？",
        "摸头随机比耶，戳肚狂笑，甩飞会哭哦～",
        "我警告你，再摸鱼我就要斜眼盯你了！",
        "肚子好饿…有没有不要的 PPT 或废截图？",
        "开启「逗宠模式」我就能满屏幕追着你跑～"
    };

    static readonly string[] NaifenIdleLines = new string[] {
        "粉嫩嫩的奶粉报到！有没有垃圾文件喂我～",
        "虽然变粉了，吞起废文件来一样一口闷！",
        "粉色才是真绝色，摸头会有惊喜哦～",
        "桌面好乱呀，丢个小饼干或垃圾文件过来吧！"
    };

    static readonly string[] NaishuIdleLines = new string[] {
        "Hello～本奶鼠今天也很乖哦！",
        "吱吱！有没有奶酪味的小文件给我啃一口？",
        "丢个虚拟小零食给我吃嘛，Hello～",
        "两只大耳朵竖起来，偷听你摸鱼呢～"
    };

    static readonly string[] NaigouIdleLines = new string[] {
        "汪！本奶狗准备就绪，随时护驾干饭！",
        "汪汪！桌面上那坨没用的文件该清理啦～",
        "丢根骨头或小饼干给奶狗啃嘛～",
        "开心到原地笑眯眼！汪～"
    };

    static readonly string[] NaidanIdleLines = new string[] {
        "安迪～♪ 奶蛋正在努力充电中…",
        "安迪！喂我个文件说不定会晃一晃哦～",
        "圆滚滚的奶蛋今天也要帮你清空废文件～",
        "安迪～丢个小零食来看看我张嘴吧！"
    };

    static readonly string[] NaijiIdleLines = new string[] {
        "咯咯哒～本奶鸡闪亮登场！",
        "红鸡冠都要气立起来了，桌面还不快收拾～",
        "咯咯！有没有多余的截图或缓存文件喂我？",
        "今天也要元气满满地咯咯打鸣干饭！"
    };

    public Pet(string[] args)
    {
        Text = "奶蛙桌宠 & 文件删除器";
        FormBorderStyle = FormBorderStyle.None;
        ShowInTaskbar = false;
        StartPosition = FormStartPosition.Manual;

        centerFmt = new StringFormat();
        centerFmt.Alignment = StringAlignment.Center;
        centerFmt.LineAlignment = StringAlignment.Center;
        centerFmt.FormatFlags = StringFormatFlags.NoWrap;

        using (Graphics gs = Graphics.FromHwnd(IntPtr.Zero))
            dpiScale = (float)(gs.DpiX / 96.0);
        if (dpiScale < 1f) dpiScale = 1f;
        if (dpiScale > 1.6f) dpiScale = 1.6f;

        LoadSettings();
        TopMost = alwaysOnTop;
        RecalcDimensions();

        Screen s = Screen.PrimaryScreen;
        x = s.WorkingArea.Right - W - (int)(30 * sc);
        y = s.WorkingArea.Bottom - H - (int)(30 * sc);
        Location = new Point(x, y);
        Size = new Size(W, H);

        imgIdle = LoadImg("idle.png");
        imgIdleNoPupil = LoadImg("idle_no_pupil.png");
        imgEyePupil = LoadImg("eye_pupil.png");
        imgBlink = LoadImg("blink.png");
        imgChew = LoadImg("chew.png");
        imgMouth = LoadImg("mouth.png");
        imgHold = LoadImg("hold.png");
        imgSad = LoadImg("sad.png");
        imgRest = LoadImg("rest.png");
        imgPeek = LoadImg("peek.png");
        imgLookFront = LoadOptionalImg("look_front.png", imgIdle);
        imgLookListen = LoadOptionalImg("look_listen.png", imgLookFront);
        imgPoint = LoadOptionalImg("point.png", imgMouth);
        imgPeace = LoadOptionalImg("peace.png", imgLookFront);
        for (int i = 0; i < 6; i++)
            imgLaughs[i] = LoadImg("laugh" + (i + 1) + ".png");
        for (int i = 0; i < 8; i++)
            imgWalks[i] = LoadImg("walk" + (i + 1) + ".png");
        for (int i = 0; i < 3; i++)
            imgLooks[i] = LoadOptionalImg("look" + (i + 1) + ".png", imgLookFront);
        for (int i = 0; i < 6; i++)
            imgRuns[i] = LoadOptionalImg("run" + (i + 1) + ".png", imgWalks[i]);
        for (int i = 0; i < 4; i++)
            imgWaves[i] = LoadOptionalImg("wave" + (i + 1) + ".png", imgLookFront);
        for (int i = 0; i < 4; i++)
            imgClaps[i] = LoadOptionalImg("clap" + (i + 1) + ".png", imgLookFront);
        for (int i = 0; i < 4; i++)
            imgThinks[i] = LoadOptionalImg("think" + (i + 1) + ".png", imgLookFront);
        for (int i = 0; i < 6; i++)
            imgDances[i] = LoadOptionalImg("dance" + (i + 1) + ".png", imgLaughs[i % 6]);
        imgIdleBelly = LoadOptionalImg("idle_belly.png", imgLooks[0]);
        for (int i = 0; i < 16; i++)
            imgHandDances[i] = LoadOptionalImg("hand_dance" + (i + 1) + ".png", imgDances[i % 6]);
        using (Bitmap thunderSheet = LoadOptionalImg("thunder_laugh_sheet.png", null))
        {
            if (thunderSheet != null && thunderSheet.Width >= 2048 && thunderSheet.Height >= 1536)
            {
                for (int i = 0; i < 48; i++)
                {
                    int col = i % 8, row = i / 8;
                    Bitmap cell = new Bitmap(256, 256, PixelFormat.Format32bppArgb);
                    using (Graphics cg = Graphics.FromImage(cell))
                        cg.DrawImage(thunderSheet, new Rectangle(0, 0, 256, 256), col * 256, row * 256, 256, 256, GraphicsUnit.Pixel);
                    imgThunderFrames[i] = cell;
                }
            }
        }
        imgSeqAngry = LoadOptionalImg("seq_angry.png", imgSad);
        imgSeqPhone = LoadOptionalImg("seq_phone.png", imgLookListen);
        imgFeedCheer = LoadOptionalImg("feed_cheer.png", imgDances[0]);

        imgNaishuIdle = LoadOptionalImg("naishu_idle.png", imgIdle);
        imgNaishuHello = LoadOptionalImg("naishu_hello.png", imgNaishuIdle);
        for (int i = 0; i < 6; i++)
            imgNaishuActs[i] = LoadOptionalImg("naishu_act" + (i + 1) + ".png", imgNaishuIdle);

        imgNaigouIdle = LoadOptionalImg("naigou_idle.png", imgIdle);
        for (int i = 0; i < 6; i++)
            imgNaigouActs[i] = LoadOptionalImg("naigou_act" + (i + 1) + ".png", imgNaigouIdle);

        imgNaidanIdle = LoadOptionalImg("naidan_idle.png", imgIdle);
        for (int i = 0; i < 6; i++)
            imgNaidanActs[i] = LoadOptionalImg("naidan_act" + (i + 1) + ".png", imgNaidanIdle);

        imgNaijiIdle = LoadOptionalImg("naiji_idle.png", imgIdle);
        for (int i = 0; i < 6; i++)
            imgNaijiActs[i] = LoadOptionalImg("naiji_act" + (i + 1) + ".png", imgNaijiIdle);

        ColorMatrix cmPink = new ColorMatrix(new float[][] {
            new float[] { 0.85f, 0.04f, 0.34f, 0f, 0f },
            new float[] { 0.08f, 0.64f, 0.22f, 0f, 0f },
            new float[] { 0.07f, 0.32f, 0.44f, 0f, 0f },
            new float[] { 0f,    0f,    0f,    1f, 0f },
            new float[] { 0f,    0f,    0f,    0f, 1f }
        });
        naifenAttrs = new ImageAttributes();
        naifenAttrs.SetColorMatrix(cmPink);

        RebuildFonts();

        try
        {
            sdBaji = LoadSnd("baji.wav");
            sdGulp = LoadSnd("gulp.wav");
            sdLaugh = LoadSnd("laugh.wav");
            sdCry = LoadSnd("cry.wav");
            sdStep = LoadSnd("step.wav");
            sdSlurp = LoadSnd("slurp.wav");
            sdBurp = LoadSnd("burp.wav");
            sdNaishuVoice = LoadSnd("naishu_voice.wav");
            sdNaigouVoice = LoadSnd("naigou_voice.wav");
            sdNaidanVoice = LoadSnd("naidan_voice.wav");
            sdNaijiVoice = LoadSnd("naiji_voice.wav");
            sdNaijiMusic = LoadSnd("naiji_music.wav");
            sdHandDanceBgm = LoadSnd("hand_dance_bgm.wav");
            sdThunderLaugh = LoadSnd("thunder_laugh.wav");
            sdThunderDead = LoadSnd("thunder_dead.wav");
            try
            {
                string extMusic = Path.Combine(CustomCharactersDir(), "naiji_music.wav");
                if (File.Exists(extMusic))
                {
                    SoundPlayer extSp = new SoundPlayer(extMusic);
                    extSp.Load();
                    DisposeSnd(ref sdNaijiMusic);
                    sdNaijiMusic = extSp;
                }
            }
            catch { }
        }
        catch { }

        EnsureCharactersDirReadme();
        RefreshCustomRoles();
        if (waterReminderEnabled)
            nextWaterReminderMs = clock.ElapsedMilliseconds + 45L * 60L * 1000L;

        List<string> fileArgs = ExtractFileArgs(args);
        if (fileArgs.Count > 1)
        {
            startupWarning = "一次只能吃一个文件哦～";
        }
        else if (fileArgs.Count == 1)
        {
            string full = TryResolveFullPath(fileArgs[0]);
            if (full != null && Nat.GetFileIdentity(full).Valid)
                targetPath = full;
            else
                startupWarning = "找不到这个文件：\n" + SafeShortName(fileArgs[0]);
        }
    }

    public static List<string> ExtractFileArgs(string[] args)
    {
        List<string> list = new List<string>();
        if (args == null) return list;
        foreach (string a in args)
        {
            if (string.IsNullOrEmpty(a)) continue;
            if (a == "--feed" || a == "--summon" || a == "-f") continue;
            list.Add(a);
        }
        return list;
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            pipeRunning = false;
            try
            {
                using (NamedPipeClientStream wake = new NamedPipeClientStream(".", PipeName, PipeDirection.Out))
                    wake.Connect(50);
            }
            catch { }

            if (notifyIcon != null)
            {
                notifyIcon.Visible = false;
                notifyIcon.Dispose();
                notifyIcon = null;
            }
            if (timer != null) { timer.Stop(); timer.Dispose(); timer = null; }
            if (dblClickTimer != null) { dblClickTimer.Stop(); dblClickTimer.Dispose(); dblClickTimer = null; }
            if (singleClickTimer != null) { singleClickTimer.Stop(); singleClickTimer.Dispose(); singleClickTimer = null; }
            DisposeTargetIcon();
            if (fTitle != null) { fTitle.Dispose(); fTitle = null; }
            if (fBody != null) { fBody.Dispose(); fBody = null; }
            if (fSub != null) { fSub.Dispose(); fSub = null; }
            if (fBtn != null) { fBtn.Dispose(); fBtn = null; }
            if (centerFmt != null) { centerFmt.Dispose(); centerFmt = null; }

            DisposeBmp(ref imgIdle);
            DisposeBmp(ref imgIdleNoPupil);
            DisposeBmp(ref imgEyePupil);
            DisposeBmp(ref imgBlink);
            DisposeBmp(ref imgChew);
            DisposeBmp(ref imgMouth);
            DisposeBmp(ref imgHold);
            DisposeBmp(ref imgSad);
            DisposeBmp(ref imgRest);
            DisposeBmp(ref imgPeek);
            DisposeBmp(ref imgLookFront);
            DisposeBmp(ref imgLookListen);
            DisposeBmp(ref imgPoint);
            DisposeBmp(ref imgPeace);
            DisposeBmp(ref imgIdleBelly);
            DisposeBmpArray(imgLaughs);
            DisposeBmpArray(imgWalks);
            DisposeBmpArray(imgLooks);
            DisposeBmpArray(imgRuns);
            DisposeBmpArray(imgWaves);
            DisposeBmpArray(imgClaps);
            DisposeBmpArray(imgThinks);
            DisposeBmpArray(imgDances);
            DisposeBmpArray(imgHandDances);
            DisposeBmpArray(imgThunderFrames);
            DisposeBmp(ref imgSeqAngry);
            DisposeBmp(ref imgSeqPhone);
            DisposeBmp(ref imgFeedCheer);
            DisposeBmp(ref imgNaishuIdle);
            DisposeBmp(ref imgNaishuHello);
            DisposeBmpArray(imgNaishuActs);
            DisposeBmp(ref imgNaigouIdle);
            DisposeBmpArray(imgNaigouActs);
            DisposeBmp(ref imgNaidanIdle);
            DisposeBmpArray(imgNaidanActs);
            DisposeBmp(ref imgNaijiIdle);
            DisposeBmpArray(imgNaijiActs);
            if (naifenAttrs != null) { naifenAttrs.Dispose(); naifenAttrs = null; }
            foreach (CustomRoleSet rs in customRoles.Values) rs.DisposeAll();
            customRoles.Clear();

            DisposeSnd(ref sdBaji);
            DisposeSnd(ref sdGulp);
            DisposeSnd(ref sdLaugh);
            DisposeSnd(ref sdCry);
            DisposeSnd(ref sdStep);
            DisposeSnd(ref sdSlurp);
            DisposeSnd(ref sdBurp);
            DisposeSnd(ref sdNaishuVoice);
            DisposeSnd(ref sdNaigouVoice);
            DisposeSnd(ref sdNaidanVoice);
            DisposeSnd(ref sdNaijiVoice);
            DisposeSnd(ref sdNaijiMusic);
            DisposeSnd(ref sdHandDanceBgm);
            DisposeSnd(ref sdThunderLaugh);
            DisposeSnd(ref sdThunderDead);
            UnregisterThunderHotkey();
        }
        base.Dispose(disposing);
    }

    static void DisposeBmp(ref Bitmap b)
    {
        if (b != null) { b.Dispose(); b = null; }
    }

    static void DisposeBmpArray(Bitmap[] arr)
    {
        if (arr == null) return;
        for (int i = 0; i < arr.Length; i++)
        {
            if (arr[i] != null) { arr[i].Dispose(); arr[i] = null; }
        }
    }

    static void DisposeSnd(ref SoundPlayer s)
    {
        if (s != null) { s.Dispose(); s = null; }
    }

    public static string TryResolveFullPath(string raw)
    {
        if (string.IsNullOrEmpty(raw)) return null;
        try
        {
            if (raw.IndexOfAny(Path.GetInvalidPathChars()) >= 0) return null;
            return Path.GetFullPath(raw);
        }
        catch
        {
            return null;
        }
    }

    void RecalcDimensions()
    {
        sc = dpiScale * sizeScale;
        FROG = (int)Math.Round(BASE_FROG * sc);
        W = (int)(FROG * 1.62f);
        H = (int)(FROG * 1.76f);
        frogBottom = H - (int)(FROG * 0.14f);
        frogTop = frogBottom - FROG;
    }

    void RebuildFonts()
    {
        if (fTitle != null) fTitle.Dispose();
        if (fBody != null) fBody.Dispose();
        if (fSub != null) fSub.Dispose();
        if (fBtn != null) fBtn.Dispose();

        float fs = dpiScale * Math.Max(0.85f, sizeScale);
        fTitle = new Font("Microsoft YaHei UI", 21f * fs, FontStyle.Bold, GraphicsUnit.Pixel);
        fBody = new Font("Microsoft YaHei UI", 15f * fs, FontStyle.Regular, GraphicsUnit.Pixel);
        fSub = new Font("Microsoft YaHei UI", 13f * fs, FontStyle.Regular, GraphicsUnit.Pixel);
        fBtn = new Font("Microsoft YaHei UI", 14f * fs, FontStyle.Bold, GraphicsUnit.Pixel);
    }

    static string SettingsFilePath()
    {
        string dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "NaiwaFileDeleter");
        return Path.Combine(dir, "settings.txt");
    }

    void LoadSettings()
    {
        bool loadedFromReg = false;
        try
        {
            using (RegistryKey rk = Registry.CurrentUser.OpenSubKey(RegSettingsKey, false))
            {
                if (rk != null)
                {
                    loadedFromReg = true;
                    autoThrowAfterEat = Convert.ToInt32(rk.GetValue("autoThrow", 0)) == 1;
                    autoStroll = Convert.ToInt32(rk.GetValue("autoStroll", 1)) == 1;
                    runAwayAfterEat = Convert.ToInt32(rk.GetValue("runAwayAfterEat", 0)) == 1;
                    bubblesEnabled = Convert.ToInt32(rk.GetValue("bubblesEnabled", 1)) == 1;
                    autoHideFullscreen = Convert.ToInt32(rk.GetValue("autoHideFullscreen", 1)) == 1;
                    soundMuted = Convert.ToInt32(rk.GetValue("soundMuted", 0)) == 1;
                    alwaysOnTop = Convert.ToInt32(rk.GetValue("alwaysOnTop", 1)) == 1;
                    chaseMouseMode = Convert.ToInt32(rk.GetValue("chaseMouseMode", 0)) == 1;
                    waterReminderEnabled = Convert.ToInt32(rk.GetValue("waterReminder", 0)) == 1;
                    object rv = rk.GetValue("activeRole", "naiwa");
                    if (rv != null && rv.ToString().Length > 0)
                    {
                        activeRole = rv.ToString();
                        if (activeRole == "red_naiwa") activeRole = "naifen";
                    }
                    object ipv = rk.GetValue("idlePose", "crossed");
                    if (ipv != null && (ipv.ToString() == "belly" || ipv.ToString() == "crossed"))
                        idlePose = ipv.ToString();
                    object hkv = rk.GetValue("thunderHotkey", "Ctrl+Alt+C");
                    if (hkv != null && IsValidThunderHotkey(hkv.ToString()))
                        thunderHotkey = hkv.ToString();
                    string todayStr = DateTime.Now.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
                    object dv = rk.GetValue("statsDate", todayStr);
                    statsDate = (dv != null) ? dv.ToString() : todayStr;
                    todayDeletedCount = (statsDate == todayStr) ? Convert.ToInt32(rk.GetValue("todayDeletedCount", 0)) : 0;
                    statsDate = todayStr;
                    totalDeletedCount = Convert.ToInt32(rk.GetValue("totalDeletedCount", 0));
                    long fb = 0;
                    object fbv = rk.GetValue("totalFreedBytes", "0");
                    if (fbv != null) long.TryParse(fbv.ToString(), NumberStyles.Integer, CultureInfo.InvariantCulture, out fb);
                    totalFreedBytes = Math.Max(0L, fb);
                    object sv = rk.GetValue("sizeScale", "1.00");
                    float parsed;
                    if (sv != null && float.TryParse(sv.ToString(), NumberStyles.Float, CultureInfo.InvariantCulture, out parsed))
                    {
                        if (!float.IsNaN(parsed) && !float.IsInfinity(parsed) && parsed >= 0.5f && parsed <= 1.5f)
                            sizeScale = parsed;
                    }
                }
            }
        }
        catch { }

        if (loadedFromReg) return;

        try
        {
            string p = SettingsFilePath();
            if (!File.Exists(p)) return;
            foreach (string rawLine in File.ReadAllLines(p))
            {
                string line = rawLine.Trim();
                int eq = line.IndexOf('=');
                if (eq < 0)
                {
                    if (line == "1") autoThrowAfterEat = true;
                    continue;
                }
                string k = line.Substring(0, eq);
                string v = line.Substring(eq + 1);
                if (k == "autoThrow") autoThrowAfterEat = (v == "1");
                else if (k == "autoStroll") autoStroll = (v == "1");
                else if (k == "idlePose" && (v == "belly" || v == "crossed")) idlePose = v;
                else if (k == "thunderHotkey" && IsValidThunderHotkey(v)) thunderHotkey = v;
                else if (k == "sizeScale")
                {
                    float parsed;
                    if (float.TryParse(v, NumberStyles.Float, CultureInfo.InvariantCulture, out parsed))
                    {
                        if (!float.IsNaN(parsed) && !float.IsInfinity(parsed) && parsed >= 0.5f && parsed <= 1.5f)
                            sizeScale = parsed;
                    }
                }
            }
        }
        catch { }
    }

    void SaveSettings()
    {
        try
        {
            using (RegistryKey rk = Registry.CurrentUser.CreateSubKey(RegSettingsKey))
            {
                if (rk != null)
                {
                    rk.SetValue("autoThrow", autoThrowAfterEat ? 1 : 0, RegistryValueKind.DWord);
                    rk.SetValue("autoStroll", autoStroll ? 1 : 0, RegistryValueKind.DWord);
                    rk.SetValue("runAwayAfterEat", runAwayAfterEat ? 1 : 0, RegistryValueKind.DWord);
                    rk.SetValue("bubblesEnabled", bubblesEnabled ? 1 : 0, RegistryValueKind.DWord);
                    rk.SetValue("autoHideFullscreen", autoHideFullscreen ? 1 : 0, RegistryValueKind.DWord);
                    rk.SetValue("soundMuted", soundMuted ? 1 : 0, RegistryValueKind.DWord);
                    rk.SetValue("alwaysOnTop", alwaysOnTop ? 1 : 0, RegistryValueKind.DWord);
                    rk.SetValue("chaseMouseMode", chaseMouseMode ? 1 : 0, RegistryValueKind.DWord);
                    rk.SetValue("waterReminder", waterReminderEnabled ? 1 : 0, RegistryValueKind.DWord);
                    rk.SetValue("activeRole", activeRole, RegistryValueKind.String);
                    rk.SetValue("idlePose", idlePose, RegistryValueKind.String);
                    rk.SetValue("thunderHotkey", thunderHotkey, RegistryValueKind.String);
                    rk.SetValue("statsDate", statsDate, RegistryValueKind.String);
                    rk.SetValue("todayDeletedCount", todayDeletedCount, RegistryValueKind.DWord);
                    rk.SetValue("totalDeletedCount", totalDeletedCount, RegistryValueKind.DWord);
                    rk.SetValue("totalFreedBytes", totalFreedBytes.ToString(CultureInfo.InvariantCulture), RegistryValueKind.String);
                    rk.SetValue("sizeScale", sizeScale.ToString("0.00", CultureInfo.InvariantCulture), RegistryValueKind.String);
                }
            }
        }
        catch { }
    }

    static bool IsLaunchAtLoginEnabled()
    {
        try
        {
            using (RegistryKey rk = Registry.CurrentUser.OpenSubKey(RegRunKey, false))
            {
                return rk != null && rk.GetValue(RegRunName) != null;
            }
        }
        catch { return false; }
    }

    static void SetLaunchAtLogin(bool enabled)
    {
        try
        {
            using (RegistryKey rk = Registry.CurrentUser.CreateSubKey(RegRunKey))
            {
                if (rk == null) return;
                if (enabled)
                    rk.SetValue(RegRunName, "\"" + Application.ExecutablePath + "\"");
                else
                    rk.DeleteValue(RegRunName, false);
            }
        }
        catch { }
    }

    static Bitmap LoadImg(string name)
    {
        using (Stream s = Assembly.GetExecutingAssembly().GetManifestResourceStream(name))
        {
            if (s != null)
            {
                using (Image tmp = Image.FromStream(s))
                    return new Bitmap(tmp);
            }
        }
        string disk = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "assets", name);
        if (File.Exists(disk))
        {
            using (Image tmp = Image.FromFile(disk))
                return new Bitmap(tmp);
        }
        throw new Exception("missing resource " + name);
    }

    static Bitmap LoadOptionalImg(string name, Bitmap fallback)
    {
        try
        {
            using (Stream s = Assembly.GetExecutingAssembly().GetManifestResourceStream(name))
            {
                if (s != null)
                {
                    using (Image tmp = Image.FromStream(s))
                        return new Bitmap(tmp);
                }
            }
            string disk = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "assets", name);
            if (File.Exists(disk))
            {
                using (Image tmp = Image.FromFile(disk))
                    return new Bitmap(tmp);
            }
        }
        catch { }
        return fallback != null ? new Bitmap(fallback) : null;
    }

    static SoundPlayer LoadSnd(string name)
    {
        Stream s = Assembly.GetExecutingAssembly().GetManifestResourceStream(name);
        if (s == null)
        {
            string disk = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "assets", name);
            if (!File.Exists(disk)) return null;
            s = File.OpenRead(disk);
        }
        using (s)
        {
            MemoryStream ms = new MemoryStream();
            s.CopyTo(ms);
            ms.Position = 0;
            SoundPlayer p = new SoundPlayer(ms);
            p.Load();
            return p;
        }
    }

    void Play(SoundPlayer p)
    {
        if (soundMuted || p == null) return;
        try { p.Play(); } catch { }
    }

    void DisposeTargetIcon()
    {
        if (targetIcon != null)
        {
            targetIcon.Dispose();
            targetIcon = null;
        }
    }

    // ---------------- 右键文件菜单注册与单实例命名管道 ----------------
    static bool IsExplorerContextMenuInstalled()
    {
        try
        {
            using (RegistryKey k1 = Registry.CurrentUser.OpenSubKey(@"Software\Classes\*\shell\FeedToNaiwa\command", false))
            using (RegistryKey k2 = Registry.CurrentUser.OpenSubKey(@"Software\Classes\Directory\shell\FeedToNaiwa\command", false))
            {
                return k1 != null && k2 != null;
            }
        }
        catch { return false; }
    }

    static void SetExplorerContextMenu(bool install)
    {
        string[] roots = new string[] {
            @"Software\Classes\*\shell\FeedToNaiwa",
            @"Software\Classes\Directory\shell\FeedToNaiwa"
        };
        string exe = Application.ExecutablePath;
        if (install)
        {
            foreach (string r in roots)
            {
                using (RegistryKey k = Registry.CurrentUser.CreateSubKey(r))
                {
                    if (k != null)
                    {
                        k.SetValue("", "召唤奶蛙删掉文件");
                        k.SetValue("Icon", "\"" + exe + "\",0");
                    }
                }
                using (RegistryKey cmd = Registry.CurrentUser.CreateSubKey(r + @"\command"))
                {
                    if (cmd != null)
                        cmd.SetValue("", "\"" + exe + "\" --feed \"%1\"");
                }
            }
        }
        else
        {
            foreach (string r in roots)
            {
                try { Registry.CurrentUser.DeleteSubKeyTree(r, false); } catch { }
            }
        }
    }

    void StartPipeServer()
    {
        pipeRunning = true;
        pipeThread = new Thread(delegate()
        {
            while (pipeRunning)
            {
                try
                {
                    using (NamedPipeServerStream srv = new NamedPipeServerStream(PipeName, PipeDirection.In, 4))
                    {
                        srv.WaitForConnection();
                        if (!pipeRunning) break;
                        using (StreamReader rd = new StreamReader(srv, Encoding.UTF8))
                        {
                            string msg = rd.ReadLine();
                            if (!string.IsNullOrEmpty(msg) && !IsDisposed && IsHandleCreated)
                            {
                                BeginInvoke((Action)delegate { HandleExternalPipeMessage(msg); });
                            }
                        }
                    }
                }
                catch
                {
                    if (!pipeRunning) break;
                    Thread.Sleep(150);
                }
            }
        });
        pipeThread.IsBackground = true;
        pipeThread.Start();
    }

    bool IsBusyWithFileFlow()
    {
        return st == St.Dialog || st == St.Confirm || st == St.Eat || st == St.Deleting ||
            st == St.Chew || st == St.Burp || st == St.SummonWalk || st == St.SummonGreet ||
            st == St.RunAway || st == St.Throw;
    }

    void HandleExternalPipeMessage(string msg)
    {
        userHidden = false;
        hiddenByFullscreen = false;
        if (msg == "__SHOW__")
        {
            ShowFromTray();
            return;
        }
        string raw = msg;
        if (raw.StartsWith("__FEED__|"))
            raw = raw.Substring("__FEED__|".Length);

        string full = TryResolveFullPath(raw);
        if (full == null || !Nat.GetFileIdentity(full).Valid)
        {
            if (!IsBusyWithFileFlow())
            {
                ShowFromTray();
                if (st == St.Idle) ShowTempBubble("找不到这个文件：\n" + SafeShortName(raw), 2400);
            }
            return;
        }
        if (IsBusyWithFileFlow())
        {
            if (queuedSummonPath == null)
                queuedSummonPath = full;
            return;
        }
        StartSummonForFile(full);
    }

    void ShowFromTray()
    {
        userHidden = false;
        hiddenByFullscreen = false;
        if (!Visible)
        {
            Point clamped = ClampOrigin(x, y);
            x = clamped.X;
            y = clamped.Y;
            Location = new Point(x, y);
            Visible = true;
        }
        if (st == St.Peek)
        {
            UnpeekToIdle();
        }
        else if (st == St.Rest || st == St.Cry)
        {
            SetState(St.Idle);
            springPos = -0.06f;
            springVel = 0.32f;
        }
        Nat.SetForegroundWindow(Handle);
        Render();
    }

    void SetupTrayIcon()
    {
        notifyIcon = new NotifyIcon();
        try
        {
            Icon ico = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
            notifyIcon.Icon = ico ?? SystemIcons.Application;
        }
        catch
        {
            notifyIcon.Icon = SystemIcons.Application;
        }
        notifyIcon.Text = "奶蛙桌宠 & 文件删除器";
        notifyIcon.Visible = true;
        notifyIcon.MouseUp += delegate(object s, MouseEventArgs e)
        {
            if (e.Button == MouseButtons.Left)
            {
                ShowFromTray();
            }
            else if (e.Button == MouseButtons.Right)
            {
                Nat.SetForegroundWindow(Handle);
                ShowPetMenu(Cursor.Position);
            }
        };
    }

    protected override void WndProc(ref Message m)
    {
        if (m.Msg == 0x0312 && m.WParam.ToInt32() == HOTKEY_THUNDER_ID)
        {
            if (st == St.ThunderLaugh)
            {
                InterruptThunderLaugh();
            }
            else if (st != St.Throw && st != St.Deleting)
            {
                ShowFromTray();
                StartThunderLaugh();
            }
            return;
        }
        if (m.Msg == 0x0233)
        {
            IntPtr h = m.WParam;
            uint count = 0;
            string dropped = null;
            try
            {
                count = Nat.DragQueryFile(h, 0xFFFFFFFFu, null, 0);
                if (count == 1)
                {
                    uint len = Nat.DragQueryFile(h, 0u, null, 0);
                    if (len > 0)
                    {
                        StringBuilder sb = new StringBuilder((int)len + 1);
                        if (Nat.DragQueryFile(h, 0u, sb, len + 1) > 0)
                            dropped = sb.ToString();
                    }
                }
            }
            finally
            {
                Nat.DragFinish(h);
            }
            if (count > 1)
            {
                if (st == St.Idle) ShowTempBubble("一次只能吃一个文件哦～", 2200);
            }
            else if (dropped != null)
            {
                string full = TryResolveFullPath(dropped);
                if (full != null && Nat.GetFileIdentity(full).Valid)
                {
                    if (IsPoseState(st))
                        SetState(St.Idle);
                    if (st == St.Idle)
                    {
                        ClearBubbleImmediate();
                        pointingAtDesktopIcon = false;
                        ConfirmEat(full);
                    }
                }
            }
            return;
        }
        base.WndProc(ref m);
    }

    protected override void OnMouseCaptureChanged(EventArgs e)
    {
        base.OnMouseCaptureChanged(e);
        if (dragging)
        {
            dragging = false;
            moved = false;
        }
    }

    protected override void OnLoad(EventArgs e)
    {
        base.OnLoad(e);
        int ex = Nat.GetWindowLong(Handle, Nat.GWL_EXSTYLE);
        Nat.SetWindowLong(Handle, Nat.GWL_EXSTYLE, ex | Nat.WS_EX_LAYERED | Nat.WS_EX_TOOLWINDOW);
        Nat.DragAcceptFiles(Handle, true);
        ApplyThunderHotkey();

        SetupTrayIcon();
        StartPipeServer();

        timer = new System.Windows.Forms.Timer();
        timer.Interval = 25;
        timer.Tick += OnTick;
        timer.Start();

        int dblGap = Math.Min(350, Math.Max(220, SystemInformation.DoubleClickTime));
        dblClickTimer = new System.Windows.Forms.Timer();
        dblClickTimer.Interval = dblGap;
        dblClickTimer.Tick += delegate
        {
            dblClickTimer.Stop();
            if (st == St.Idle)
            {
                recentClickMs.Clear();
                AskFile();
            }
        };

        singleClickTimer = new System.Windows.Forms.Timer();
        singleClickTimer.Interval = dblGap + 35;
        singleClickTimer.Tick += delegate
        {
            singleClickTimer.Stop();
            if (st == St.Idle && recentClickMs.Count == 1)
            {
                TriggerZoneReaction(pendingClickRy);
            }
        };

        if (targetPath.Length > 0)
        {
            StartSummonForFile(targetPath);
        }
        else if (startupWarning != null)
        {
            ShowTempBubble(startupWarning, 2600);
        }
        else
        {
            ShowTempBubble(GetRoleStartupGreeting(), 4200, true);
        }
    }

    double Elapsed() { return (double)(clock.ElapsedMilliseconds - stateStartMs); }

    static bool IsPoseState(St s)
    {
        return s == St.Rest || s == St.Peek || s == St.Sad ||
            s == St.Wave || s == St.Clap || s == St.Dance || s == St.Think || s == St.Peace ||
            s == St.Cry || s == St.Snack || s == St.Flip || s == St.Love || s == St.Dizzy ||
            s == St.HandDance || s == St.SeqAngry || s == St.SeqPhone || s == St.FeedCheer || s == St.ThunderLaugh;
    }

    void SetState(St s)
    {
        if (dblClickTimer != null) dblClickTimer.Stop();
        if (singleClickTimer != null) singleClickTimer.Stop();
        if (s != St.Idle) recentClickMs.Clear();
        if (naijiMusicActive && s != St.Dance)
        {
            naijiMusicActive = false;
            try { if (sdNaijiMusic != null) sdNaijiMusic.Stop(); } catch { }
        }
        if (handDanceBgmActive && s != St.HandDance && s != St.SeqPhone)
        {
            handDanceBgmActive = false;
            try { if (sdHandDanceBgm != null) sdHandDanceBgm.Stop(); } catch { }
        }
        if (thunderLaughAudioActive && s != St.ThunderLaugh)
        {
            thunderLaughAudioActive = false;
            try { if (sdThunderLaugh != null) sdThunderLaugh.Stop(); } catch { }
        }
        st = s;
        stateStartMs = clock.ElapsedMilliseconds;
    }

    void Later(int ms, Action a)
    {
        pendingAction = a;
        pendingTick = tickN + (int)(ms / 25.0);
    }

    void ClearBubbleImmediate()
    {
        bubbleText = "";
        bubbleClearTick = -1;
    }

    void ShowTempBubble(string text, int ms)
    {
        ShowTempBubble(text, ms, false);
    }

    void ShowTempBubble(string text, int ms, bool force)
    {
        if (!force && !bubblesEnabled) return;
        confirmTitle = "";
        confirmSubtitle = "";
        bubbleText = text;
        bubbleClearTick = tickN + Math.Max(10, (int)(ms / 25.0));
        Render();
    }

    void RunPending()
    {
        if (pendingTick >= 0 && tickN >= pendingTick)
        {
            Action a = pendingAction;
            pendingTick = -1;
            pendingAction = null;
            if (a != null) a();
        }
        if (bubbleClearTick >= 0 && tickN >= bubbleClearTick)
        {
            bubbleClearTick = -1;
            if (st == St.Idle || IsPoseState(st))
            {
                bubbleText = "";
                Render();
            }
        }
    }

    // ---------------- 主循环 ----------------
    void OnTick(object sender, EventArgs e)
    {
        if (IsDisposed) return;
        tickN++;
        RunPending();

        if (tickN % 20 == 0)
        {
            CheckFullscreenAutoHide();
            CheckHealthReminders();
        }

        if (!Visible) return;

        bool redraw = false;

        if (Math.Abs(springPos) > 0.0008f || Math.Abs(springVel) > 0.0008f)
        {
            springVel = (springVel - 0.28f * springPos) * 0.78f;
            springPos += springVel;
            redraw = true;
        }
        else if (springPos != 0f || springVel != 0f)
        {
            springPos = 0f;
            springVel = 0f;
            redraw = true;
        }

        switch (st)
        {
            case St.Idle:
                if (isBlinking && tickN >= blinkEndTick)
                {
                    isBlinking = false;
                    redraw = true;
                }
                else if (!isBlinking && tickN >= nextBlinkTick)
                {
                    isBlinking = true;
                    blinkEndTick = tickN + 6;
                    nextBlinkTick = tickN + rng.Next(120, 210);
                    redraw = true;
                }

                UpdateHeadAndEyes(ref redraw);

                if (chaseMouseMode && !dragging)
                {
                    if (StepChaseMouse())
                    {
                        isChasingMouse = true;
                        redraw = true;
                    }
                    else
                    {
                        if (isChasingMouse)
                        {
                            isChasingMouse = false;
                            lookMode = 1;
                            stareEndTick = tickN + 50;
                        }
                        if (tickN % 2 == 0) redraw = true;
                    }
                    break;
                }
                isChasingMouse = false;

                if (autoStroll && !dragging && bubbleText.Length == 0 && lookMode != 3 && strollStepsLeft <= 0 && tickN >= nextStrollTick)
                {
                    strollStepsLeft = rng.Next(36, 72);
                    strollDir = (rng.Next(2) == 0) ? 1 : -1;
                    nextStrollTick = tickN + rng.Next(200, 380);
                }

                if (strollStepsLeft > 0 && !dragging)
                {
                    if (!IsCursorOverFrog())
                    {
                        StepStroll();
                        if (strollStepsLeft == 0)
                        {
                            // 停下后主动转过头看着用户（回眸盯人）
                            lookMode = 1;
                            stareEndTick = tickN + 75;
                            if (bubblesEnabled && rng.Next(3) == 0)
                                ShowTempBubble(rng.Next(2) == 0 ? "盯——（灵魂审视中）" : "抓到了！你在摸鱼对不对？", 1800);
                        }
                        redraw = true;
                    }
                    else if (tickN % 2 == 0)
                    {
                        redraw = true;
                    }
                }
                else
                {
                    if (!dragging && bubbleText.Length == 0 && tickN >= nextEmotionTick)
                    {
                        nextEmotionTick = tickN + rng.Next(540, 980);
                        int roll = rng.Next(100);
                        if (roll < 16)
                        {
                            StartThink(true);
                            return;
                        }
                        else if (roll < 21)
                        {
                            StartPeace(true);
                            return;
                        }
                        else if (roll < 56)
                        {
                            lookMode = 3;
                            glanceIdx = rng.Next(3);
                            stareEndTick = tickN + 72;
                            redraw = true;
                        }
                        else if (bubblesEnabled)
                        {
                            ShowTempBubble(GetRandomIdleLine(), 2600);
                        }
                    }
                    if (tickN % 2 == 0) redraw = true;
                }
                break;

            case St.Rest:
            case St.Wave:
            case St.Clap:
            case St.Dance:
            case St.Think:
            case St.Peace:
                if (st == St.Wave && Elapsed() > 1600) { ReturnToIdleWithStare(); return; }
                if (st == St.Clap && Elapsed() > 1700) { ReturnToIdleWithStare(); return; }
                if (st == St.Dance && Elapsed() > (naijiMusicActive ? 2200.0 : 4200.0)) { ReturnToIdleWithStare(); return; }
                if (st == St.Think && Elapsed() > 2600) { ReturnToIdleWithStare(); return; }
                if (st == St.Peace && Elapsed() > 2400) { ReturnToIdleWithStare(); return; }
                if (st == St.Rest || tickN % 2 == 0) redraw = true;
                break;

            case St.HandDance:
                if (Elapsed() > 8000) { ReturnToIdleWithStare(); return; }
                if (tickN % 2 == 0) redraw = true;
                break;

            case St.SeqAngry:
                if (Elapsed() > 2600) { ReturnToIdleWithStare(); return; }
                if (tickN % 2 == 0) redraw = true;
                break;

            case St.SeqPhone:
                {
                    double el = Elapsed();
                    if (el >= 1800 && el - 25 < 1800)
                        ShowTempBubble("舞群已炸开！全体起舞～♪", 4000, true);
                    if (el > 8000) { ReturnToIdleWithStare(); return; }
                    if (tickN % 2 == 0) redraw = true;
                    break;
                }

            case St.FeedCheer:
                if (Elapsed() > 3200) { ReturnToIdleWithStare(); return; }
                if (tickN % 2 == 0) redraw = true;
                break;

            case St.ThunderLaugh:
                if (Elapsed() > ThunderDurMs) { ReturnToIdleWithStare(); return; }
                redraw = true;
                break;

            case St.Snack:
                {
                    double el = Elapsed();
                    if (el >= 520 && el - 25 < 520)
                    {
                        Play(sdBaji);
                        springPos = 0.08f;
                        springVel = -0.34f;
                    }
                    if (el >= 1350)
                    {
                        ReturnToIdleWithStare();
                        string snackMsg = "啊呜！真香～不用删文件也能干饭！";
                        if (activeRole == "naishu") snackMsg = "Hello！芝士就是力量～真香！";
                        else if (activeRole == "naigou") snackMsg = "汪汪！小饼干一口炫完，太香啦！";
                        else if (activeRole == "naidan") snackMsg = "安迪～奶蛋吃饱饱更圆润啦！";
                        else if (activeRole == "naiji") snackMsg = "咯咯哒！小饼干真香，干劲满满！";
                        else if (activeRole == "naifen") snackMsg = "唔～粉色小饼干甜滋滋的，超满足！";
                        ShowTempBubble(snackMsg, 2200);
                        return;
                    }
                    redraw = true;
                    break;
                }

            case St.Flip:
                {
                    double el = Elapsed();
                    if (el >= 920 && !flipLandTriggered)
                    {
                        flipLandTriggered = true;
                        springPos = 0.10f;
                        springVel = -0.38f;
                        PlayRoleGreet();
                        ShowTempBubble("咻——完美落地！裁判给个 10 分不过分吧？", 2200);
                    }
                    if (el >= 1250) { ReturnToIdleWithStare(); return; }
                    redraw = true;
                    break;
                }

            case St.Love:
                if (Elapsed() >= 2400) { ReturnToIdleWithStare(); return; }
                redraw = true;
                break;

            case St.Dizzy:
                {
                    double el = Elapsed();
                    double spinDur = dizzySkipSpin ? 0.0 : 1050.0;
                    if (el >= spinDur && !dizzyWobbleShown)
                    {
                        dizzyWobbleShown = true;
                        ShowTempBubble("转晕了转晕了…星星都在眼前跳广场舞了 ★_★", 2200, true);
                    }
                    if (el >= spinDur + 1450.0) { ReturnToIdleWithStare(); return; }
                    redraw = true;
                    break;
                }

            case St.Cry:
                if (Elapsed() > 2300)
                {
                    SetState(St.Idle);
                    ClearBubbleImmediate();
                    redraw = true;
                }
                else if (tickN % 2 == 0) redraw = true;
                break;

            case St.DropFall:
                StepDropFall();
                return;

            case St.Sad:
                if (Elapsed() > 1800)
                {
                    SetState(St.Idle);
                    ClearBubbleImmediate();
                    redraw = true;
                }
                break;

            case St.Peek:
                if (tickN % 4 == 0) redraw = true;
                break;

            case St.SummonWalk:
                StepSummonWalk();
                return;

            case St.SummonGreet:
                if (Elapsed() >= 820)
                {
                    ConfirmEat(targetPath);
                    return;
                }
                if (tickN % 2 == 0) redraw = true;
                break;

            case St.RunAway:
                StepRunAway();
                return;

            case St.Dialog:
            case St.Confirm:
            case St.Deleting:
                break;

            case St.Eat:
                {
                    double el = Elapsed();
                    if (el >= 500 && el - 25 < 500)
                    {
                        ClearBubbleImmediate();
                        Play(sdSlurp);
                    }
                    if (el >= 1100 && el - 25 < 1100)
                    {
                        springPos = 0.09f;
                        springVel = -0.36f;
                    }
                    if (el < 1260) redraw = true;
                    if (el >= 1260) { DoDelete(); return; }
                    break;
                }
            case St.Chew:
                {
                    double el = Elapsed();
                    chewN = (int)(el / 150.0);
                    if (el >= 840 && el - 25 < 840)
                    {
                        Play(sdGulp);
                        bubbleText = "咕咚——咽下去啦！";
                        springPos = -0.10f;
                        springVel = 0.38f;
                    }
                    redraw = true;
                    if (el >= 1220) { GoBurp(); return; }
                    break;
                }
            case St.Burp:
                redraw = true;
                if (Elapsed() >= 820) { GoLaugh(true, false); return; }
                break;

            case St.Laugh:
                redraw = true;
                if (Elapsed() > (laughShortOnly ? 1350 : 2100))
                {
                    if (laughFromEating && runAwayAfterEat)
                    {
                        GoRunAway();
                    }
                    else if (laughFromEating && autoThrowAfterEat)
                    {
                        GoThrow();
                    }
                    else
                    {
                        DisposeTargetIcon();
                        ReturnToIdleWithStare();
                        if (laughFromEating)
                            ShowTempBubble("嗝～八分饱！\n还有什么冤大头文件尽管上！", 2500);
                    }
                    return;
                }
                break;

            case St.Throw:
                if (StepThrow()) return;
                redraw = true;
                break;
        }

        if (redraw && !IsDisposed) Render();
    }

    void ReturnToIdleWithStare()
    {
        if (queuedSummonPath != null)
        {
            string next = queuedSummonPath;
            queuedSummonPath = null;
            StartSummonForFile(next);
            return;
        }
        SetState(St.Idle);
        ClearBubbleImmediate();
        lookMode = 1;
        stareEndTick = tickN + 60;
        Render();
    }

    void CheckFullscreenAutoHide()
    {
        if (!autoHideFullscreen)
        {
            if (hiddenByFullscreen)
            {
                hiddenByFullscreen = false;
                if (!userHidden && !Visible) Visible = true;
            }
            return;
        }
        if (userHidden) return;
        if (st == St.Confirm || st == St.Eat || st == St.Deleting || st == St.Dialog ||
            st == St.SummonWalk || st == St.SummonGreet || st == St.RunAway || st == St.Throw)
            return;

        bool isFs = IsAnotherAppFullscreen();
        if (isFs && Visible)
        {
            hiddenByFullscreen = true;
            Visible = false;
        }
        else if (!isFs && hiddenByFullscreen)
        {
            hiddenByFullscreen = false;
            Visible = true;
            Render();
        }
    }

    bool IsAnotherAppFullscreen()
    {
        try
        {
            IntPtr fg = Nat.GetForegroundWindow();
            if (fg == IntPtr.Zero || fg == Handle) return false;
            StringBuilder cls = new StringBuilder(64);
            Nat.GetClassName(fg, cls, cls.Capacity);
            string c = cls.ToString();
            if (c == "Progman" || c == "WorkerW" || c == "Shell_TrayWnd" || c == "Shell_SecondaryTrayWnd" || c == "NotifyIconOverflowWindow")
                return false;
            Nat.RECT wr;
            if (!Nat.GetWindowRect(fg, out wr)) return false;
            Screen scr = Screen.FromHandle(fg);
            Screen petScr = Screen.FromPoint(new Point(x + W / 2, y + H / 2));
            if (scr.DeviceName != petScr.DeviceName) return false;
            Rectangle b = scr.Bounds;
            return wr.Left <= b.Left + 2 && wr.Top <= b.Top + 2 && wr.Right >= b.Right - 2 && wr.Bottom >= b.Bottom - 2;
        }
        catch { return false; }
    }

    void UpdateHeadAndEyes(ref bool redraw)
    {
        if (strollStepsLeft > 0 && !IsCursorOverFrog())
        {
            lookMode = 0;
            facingRight = (strollDir > 0);
            return;
        }

        Point cur = Cursor.Position;
        float bodyCx = x + W / 2f;
        float bodyCy = y + frogTop + FROG * 0.42f;
        float dx = cur.X - bodyCx;
        float dy = cur.Y - bodyCy;
        double dist = Math.Sqrt(dx * dx + dy * dy);

        // 左右转头滞回死区，防止边界抖动，切换时带轻微 Q 弹过渡
        if (dx > 75f * sc && !facingRight)
        {
            facingRight = true;
            if (!dragging) { springPos = -0.04f; springVel = 0.20f; }
            redraw = true;
        }
        else if (dx < -75f * sc && facingRight)
        {
            facingRight = false;
            if (!dragging) { springPos = -0.04f; springVel = 0.20f; }
            redraw = true;
        }

        int prevMode = lookMode;
        if (stareEndTick > tickN)
        {
            // 回眸盯人 / 张望期间保持当前模式
            if (lookMode != 1 && lookMode != 3) lookMode = 1;
        }
        else
        {
            if (tickN >= nextStareTick && bubbleText.Length == 0 && !dragging)
            {
                lookMode = 1;
                stareEndTick = tickN + rng.Next(60, 96);
                nextStareTick = tickN + rng.Next(320, 560);
            }
            else if (dist < FROG * 0.78f || (Math.Abs(dx) < FROG * 0.36f && dist < FROG * 1.25f))
            {
                // 鼠标在身前/靠近身体时：切到抱胸盯人（仅头顶正上方才切换仰头）
                lookMode = (dist < FROG * 0.58f && dy < -FROG * 0.24f) ? 2 : 1;
            }
            else if (lookMode == 1 || lookMode == 2)
            {
                if (dist > FROG * 1.12f && Math.Abs(dx) > FROG * 0.52f)
                    lookMode = 0;
            }
            else
            {
                lookMode = 0;
            }
        }

        if (prevMode != lookMode) redraw = true;

        // 摸头连续左右搓动自动触发「发射小心心」
        if (!dragging && bubbleText.Length == 0)
        {
            int rx = cur.X - (x + W / 2);
            float ry = (float)(cur.Y - (y + frogTop)) / FROG;
            long nowMs = clock.ElapsedMilliseconds;
            if (Math.Abs(rx) < FROG * 0.36f && ry >= 0f && ry < 0.36f)
            {
                if (headRubLastDir == 0 && headRubLastX == 0)
                    headRubLastX = cur.X;
                int diff = cur.X - headRubLastX;
                if (Math.Abs(diff) >= 12f * sc)
                {
                    int dir = (diff > 0) ? 1 : -1;
                    headRubLastX = cur.X;
                    if (nowMs - headRubWindowMs > 1500)
                    {
                        headRubCount = 0;
                        headRubWindowMs = nowMs;
                    }
                    if (dir != headRubLastDir && headRubLastDir != 0)
                        headRubCount++;
                    headRubLastDir = dir;
                    if (headRubCount >= 5)
                    {
                        headRubCount = 0;
                        headRubLastDir = 0;
                        StartLove();
                        return;
                    }
                }
            }
            else if (nowMs - headRubWindowMs > 1600)
            {
                headRubCount = 0;
                headRubLastDir = 0;
                headRubLastX = 0;
            }
        }
    }

    bool IsCursorOverFrog()
    {
        Point cur = Cursor.Position;
        Rectangle r = new Rectangle(x + (W - FROG) / 2, y + frogTop, FROG, FROG);
        return r.Contains(cur);
    }

    bool UpdateEyeTracking()
    {
        Point cur = Cursor.Position;
        float breath = (float)Math.Sin(tickN * 0.14);
        float scaleX = 1f + 0.010f * breath + springPos;
        float scaleY = 1f - 0.008f * breath - springPos * 0.85f;
        float drawW = FROG * scaleX;
        float drawH = FROG * scaleY;
        float pxNorm = facingRight ? (1f - PUPIL_CENTER_NORM.X) : PUPIL_CENTER_NORM.X;
        float pupilWinX = x + W / 2f - drawW / 2f + pxNorm * drawW;
        float pupilWinY = y + frogBottom - drawH + PUPIL_CENTER_NORM.Y * drawH;

        float dx = cur.X - pupilWinX;
        float dy = cur.Y - pupilWinY;
        double dist = Math.Sqrt(dx * dx + dy * dy);
        double factor = (dist > 1e-6) ? (Math.Tanh(dist / 220.0) / dist) : 0.0;
        float limX = EYE_LIMIT_NORM.Width * FROG;
        float limY = EYE_LIMIT_NORM.Height * FROG;
        float tx = (float)(limX * dx * factor);
        float ty = (float)(limY * dy * factor);

        float blend = 0.28f;
        float nx = eyeOffset.X + (tx - eyeOffset.X) * blend;
        float ny = eyeOffset.Y + (ty - eyeOffset.Y) * blend;
        bool changed = Math.Abs(nx - eyeOffset.X) > 0.02f || Math.Abs(ny - eyeOffset.Y) > 0.02f;
        eyeOffset = new PointF(nx, ny);
        return changed;
    }

    void StepStroll()
    {
        strollStepsLeft--;
        int stepX = (int)Math.Round(strollDir * 2.6f * sc);
        if (stepX == 0) stepX = strollDir;
        Point clamped = ClampOrigin(x + stepX, y);
        if (Math.Abs(clamped.X - x) < 1)
        {
            strollDir = -strollDir;
        }
        else
        {
            x = clamped.X;
            y = clamped.Y;
            Location = new Point(x, y);
        }
    }

    // ---------------- 视频同款召唤演出：走来 -> 转头坏笑 -> 指文件卡片 -> 吸溜吃掉 -> 打嗝 -> 大笑 -> 跑走 ----------------
    void StartSummonForFile(string fullPath)
    {
        WinFileId fid = Nat.GetFileIdentity(fullPath);
        if (!fid.Valid)
        {
            ShowFromTray();
            SetState(St.Idle);
            ShowTempBubble("找不到这个文件了…", 2200);
            return;
        }
        userHidden = false;
        hiddenByFullscreen = false;
        strollStepsLeft = 0;
        DisposeTargetIcon();
        targetPath = fullPath;
        confirmedId = fid;
        targetIcon = Nat.ExtractFileIcon(fullPath);
        ClearBubbleImmediate();
        confirmTitle = "";
        confirmSubtitle = "";

        Point iconPt;
        Point targetPt;
        if (Nat.TryGetDesktopIconPoint(fullPath, out iconPt))
        {
            targetPt = iconPt;
            pointingAtDesktopIcon = true;
        }
        else
        {
            targetPt = Cursor.Position;
            pointingAtDesktopIcon = false;
        }
        Screen scr = Screen.FromPoint(targetPt);
        Rectangle wa = scr.WorkingArea;

        int fingerOffX = (int)Math.Round(0.283f * FROG + 32f * sc);
        if (targetPt.X - wa.Left < W / 2 + (int)(125f * sc))
        {
            pointCardOnLeft = true;
            summonTargetX = targetPt.X - W / 2 + fingerOffX;
        }
        else
        {
            pointCardOnLeft = false;
            summonTargetX = targetPt.X - W / 2 - fingerOffX;
        }
        int desiredY = targetPt.Y - frogTop - (int)Math.Round(0.48f * FROG);
        Point clampedTarget = ClampOrigin(summonTargetX, desiredY);
        summonTargetX = clampedTarget.X;
        summonTargetY = clampedTarget.Y;

        if (!Visible)
        {
            // 从屏幕右侧边缘哒哒跑入
            x = wa.Right - (int)(24 * sc);
            y = summonTargetY;
            Location = new Point(x, y);
            Visible = true;
        }
        else if (st == St.Peek)
        {
            x = wa.Right - W;
        }

        facingRight = (summonTargetX >= x);
        summonStepSfxTick = tickN;
        SetState(St.SummonWalk);
        Nat.SetForegroundWindow(Handle);
        Render();
    }

    void StepSummonWalk()
    {
        int dx = summonTargetX - x;
        int dy = summonTargetY - y;
        double dist = Math.Sqrt(dx * dx + dy * dy);
        double speed = 13.5 * sc;

        if (tickN - summonStepSfxTick >= 6)
        {
            summonStepSfxTick = tickN;
            Play(sdStep);
        }

        if (dist <= speed)
        {
            x = summonTargetX;
            y = summonTargetY;
            Location = new Point(x, y);
            SetState(St.SummonGreet);
            PlayRoleLaugh();
            Render();
            return;
        }

        facingRight = (dx >= 0);
        x += (int)Math.Round(dx / dist * speed);
        y += (int)Math.Round(dy / dist * speed);
        Location = new Point(x, y);
        Render();
    }

    void GoRunAway()
    {
        DisposeTargetIcon();
        confirmTitle = "";
        confirmSubtitle = "";
        ClearBubbleImmediate();
        Screen scr = Screen.FromPoint(new Point(x + W / 2, y + H / 2));
        Rectangle wa = scr.WorkingArea;
        // 默认向左跑出屏幕（与视频一致）
        runAwayDir = -1;
        if (wa.Right - (x + W / 2) < (x + W / 2) - wa.Left - FROG)
            runAwayDir = -1;
        facingRight = (runAwayDir > 0);
        summonStepSfxTick = tickN;
        SetState(St.RunAway);
        Render();
    }

    void StepRunAway()
    {
        int speed = (int)Math.Max(8, Math.Round(17.0 * sc));
        x += runAwayDir * speed;
        Location = new Point(x, y);
        if (tickN - summonStepSfxTick >= 5)
        {
            summonStepSfxTick = tickN;
            Play(sdStep);
        }
        Screen scr = Screen.FromPoint(new Point(x + W / 2, y + H / 2));
        if (x < scr.Bounds.Left - W - 20 || x > scr.Bounds.Right + 20)
        {
            SetState(St.Idle);
            userHidden = true;
            Visible = false;
            return;
        }
        Render();
    }

    void StepDropFall()
    {
        fallVy += 2.9f * sc;
        y += (int)Math.Round(fallVy);
        if (y >= fallTargetY)
        {
            y = (int)Math.Round(fallTargetY);
            Location = new Point(x, y);
            springPos = -0.15f;
            springVel = 0.45f;
            SetState(St.Cry);
            Play(sdCry);
            ShowTempBubble(rng.Next(2) == 0 ? "呜呜呜摔疼了…打工蛙也是有尊严的！" : "轻点扔嘛！屁股都要摔成八瓣了！", 2200, true);
            Render();
            return;
        }
        Location = new Point(x, y);
        Render();
    }

    Point ClampOrigin(int nx, int ny)
    {
        int cx = nx + W / 2;
        int cy = ny + frogBottom - FROG / 2;
        Screen scr = Screen.FromPoint(new Point(cx, cy));
        Rectangle wa = scr.WorkingArea;
        int pad = (int)(40 * sc);
        if (cx < wa.Left + pad) nx = wa.Left + pad - W / 2;
        if (cx > wa.Right - pad) nx = wa.Right - pad - W / 2;
        if (ny < wa.Top) ny = wa.Top;
        if (cy > wa.Bottom - pad) ny = wa.Bottom - pad - (frogBottom - FROG / 2);
        return new Point(nx, ny);
    }

    void EnterPeekMode()
    {
        userHidden = false;
        hiddenByFullscreen = false;
        strollStepsLeft = 0;
        confirmTitle = "";
        confirmSubtitle = "";
        ClearBubbleImmediate();
        Screen scr = Screen.FromPoint(new Point(x + W / 2, y + H / 2));
        Rectangle wa = scr.WorkingArea;
        x = wa.Right - W;
        if (y + H > wa.Bottom) y = wa.Bottom - H;
        if (y < wa.Top) y = wa.Top;
        Location = new Point(x, y);
        SetState(St.Peek);
        Visible = true;
        Render();
    }

    void UnpeekToIdle()
    {
        Screen scr = Screen.FromPoint(new Point(x + W / 2, y + H / 2));
        Rectangle wa = scr.WorkingArea;
        x = wa.Right - W - (int)(30 * sc);
        Location = new Point(x, y);
        SetState(St.Idle);
        springPos = -0.06f;
        springVel = 0.34f;
        Render();
    }

    void ResetToBottomRight()
    {
        userHidden = false;
        hiddenByFullscreen = false;
        strollStepsLeft = 0;
        Screen s = Screen.PrimaryScreen;
        x = s.WorkingArea.Right - W - (int)(30 * sc);
        y = s.WorkingArea.Bottom - H - (int)(30 * sc);
        Location = new Point(x, y);
        SetState(St.Idle);
        Visible = true;
        lookMode = 1;
        stareEndTick = tickN + 60;
        springPos = -0.07f;
        springVel = 0.34f;
        ShowTempBubble("咻——闪现归位！随时准备干饭～", 2000);
    }

    // ---------------- 交互 ----------------
    protected override void OnMouseDown(MouseEventArgs e)
    {
        base.OnMouseDown(e);
        if (e.Button != MouseButtons.Left) return;
        if (st == St.Throw || st == St.Deleting || st == St.SummonWalk || st == St.RunAway || st == St.DropFall) return;
        if (recentClickMs.Count >= 1 && singleClickTimer != null) singleClickTimer.Stop();
        strollStepsLeft = 0;
        dragging = true; moved = false;
        downScreen = Cursor.Position;
        downWin = new Point(x, y);
        lastDragScreenY = downScreen.Y;
        lastDragMs = clock.ElapsedMilliseconds;
        dragVy = 0f;
        dragShakeCount = 0;
        dragShakeLastDir = 0;
        dragShakeLastX = downScreen.X;
        dragShakeWindowMs = lastDragMs;
    }

    protected override void OnMouseMove(MouseEventArgs e)
    {
        base.OnMouseMove(e);
        if (!dragging || st == St.Throw || st == St.Dialog || st == St.Deleting || st == St.SummonWalk || st == St.RunAway || st == St.DropFall) return;
        Point cur = Cursor.Position;
        long now = clock.ElapsedMilliseconds;
        long dt = Math.Max(8, now - lastDragMs);
        float instVy = (cur.Y - lastDragScreenY) / (dt / 25f);
        dragVy = dragVy * 0.55f + instVy * 0.45f;
        lastDragScreenY = cur.Y;
        lastDragMs = now;

        int sdx = cur.X - dragShakeLastX;
        if (Math.Abs(sdx) >= 18f * sc)
        {
            int dir = (sdx > 0) ? 1 : -1;
            dragShakeLastX = cur.X;
            if (now - dragShakeWindowMs > 1200)
            {
                dragShakeCount = 0;
                dragShakeWindowMs = now;
            }
            if (dir != dragShakeLastDir && dragShakeLastDir != 0)
                dragShakeCount++;
            dragShakeLastDir = dir;
        }

        int dx = cur.X - downScreen.X, dy = cur.Y - downScreen.Y;
        if (!moved && (Math.Abs(dx) > 4 || Math.Abs(dy) > 4))
        {
            moved = true;
            if (dblClickTimer != null) dblClickTimer.Stop();
            if (singleClickTimer != null) singleClickTimer.Stop();
            recentClickMs.Clear();
            if (st == St.ThunderLaugh)
                InterruptThunderLaugh();
            else if (IsPoseState(st))
                SetState(St.Idle);
        }
        if (moved)
        {
            Point clamped = ClampOrigin(downWin.X + dx, downWin.Y + dy);
            x = clamped.X; y = clamped.Y;
            Location = new Point(x, y);
            Render();
        }
    }

    protected override void OnMouseUp(MouseEventArgs e)
    {
        base.OnMouseUp(e);
        if (e.Button == MouseButtons.Right && st != St.Throw && st != St.Deleting && st != St.SummonWalk && st != St.RunAway)
        {
            ShowPetMenu(Cursor.Position);
            return;
        }
        if (e.Button != MouseButtons.Left) return;
        bool wasMoved = moved;
        dragging = false;
        if (wasMoved)
        {
            Screen scr = Screen.FromPoint(new Point(x + W / 2, y + H / 2));
            Rectangle wa = scr.WorkingArea;
            if (st == St.Idle && (x + W / 2 >= wa.Right - (int)(62 * sc) || Cursor.Position.X >= wa.Right - (int)(28 * sc)))
            {
                EnterPeekMode();
                return;
            }
            int groundY = wa.Bottom - H - (int)(26 * sc);
            bool flickedFast = (dragVy < -9.5f || dragVy > 11.5f);
            bool droppedHigh = (y < groundY - (int)(110 * sc) && (dragVy < -5.5f || dragVy > 7.5f));
            if ((flickedFast || droppedHigh) && st == St.Idle)
            {
                fallTargetY = groundY;
                fallVy = Math.Max(-8f * sc, Math.Min(6f * sc, dragVy * 0.6f));
                SetState(St.DropFall);
                Render();
                return;
            }
            if (st == St.Idle && dragShakeCount >= 4 && (clock.ElapsedMilliseconds - dragShakeWindowMs <= 1200))
            {
                dragShakeCount = 0;
                StartDizzy(true);
                return;
            }
            springPos = -0.07f;
            springVel = 0.36f;
            Render();
            return;
        }

        Point cur = Cursor.Position;
        Point p = new Point(cur.X - x, cur.Y - y);
        if (st == St.Confirm)
        {
            for (int i = 0; i < btnRects.Count; i++)
            {
                if (btnRects[i].Contains((float)p.X, (float)p.Y))
                {
                    if (i == 0) StartEat(); else Refuse();
                    return;
                }
            }
            return;
        }
        if (st == St.Peek)
        {
            UnpeekToIdle();
            return;
        }
        if (st == St.ThunderLaugh)
        {
            InterruptThunderLaugh();
            return;
        }
        if (IsPoseState(st))
        {
            SetState(St.Idle);
            ClearBubbleImmediate();
            springPos = 0.07f;
            springVel = -0.32f;
            Render();
            return;
        }
        if (st == St.Idle)
        {
            float ry = (float)(p.Y - frogTop) / FROG;
            HandleIdleClick(ry);
        }
    }

    void HandleIdleClick(float ry)
    {
        long now = clock.ElapsedMilliseconds;
        List<long> kept = new List<long>();
        foreach (long t in recentClickMs)
        {
            if (now - t <= 2500) kept.Add(t);
        }
        kept.Add(now);
        recentClickMs = kept;

        springPos = 0.08f;
        springVel = -0.34f;
        Render();

        if (recentClickMs.Count >= 5)
        {
            dblClickTimer.Stop();
            singleClickTimer.Stop();
            recentClickMs.Clear();
            if (activeRole == "naiji")
            {
                StartNaijiMusic();
            }
            else if (rapidLaughStreak >= 1 && (now - lastRapidLaughMs) <= 20000)
            {
                rapidLaughStreak = 0;
                StartThunderLaugh();
            }
            else
            {
                rapidLaughStreak = 1;
                lastRapidLaughMs = now;
                GoLaugh(false, false);
            }
            return;
        }

        int n = recentClickMs.Count;
        long dblGap = Math.Min(350, Math.Max(220, SystemInformation.DoubleClickTime));
        if (n == 1)
        {
            pendingClickRy = ry;
            singleClickTimer.Stop();
            singleClickTimer.Start();
        }
        else if (n >= 2 && (recentClickMs[n - 1] - recentClickMs[n - 2]) <= dblGap)
        {
            singleClickTimer.Stop();
            if (n == 2)
            {
                dblClickTimer.Stop();
                dblClickTimer.Start();
            }
            else
            {
                dblClickTimer.Stop();
            }
        }
        else
        {
            recentClickMs.Clear();
            recentClickMs.Add(now);
            pendingClickRy = ry;
            singleClickTimer.Stop();
            singleClickTimer.Start();
        }
    }

    void TriggerZoneReaction(float ry)
    {
        recentClickMs.Clear();
        if (ry < 0.34f)
        {
            if (rng.Next(6) == 0)
            {
                StartPeace(true);
                ShowTempBubble("耶～略略略！打不着我吧～", 1800);
            }
            else
            {
                StartWave(true);
                string[] headMsgs = new string[] { "嘿嘿～摸头长高高还是会变秃？", "再摸要收你摸头费了嗷～", "舒服～赏你个比心挥手！" };
                ShowTempBubble(headMsgs[rng.Next(headMsgs.Length)], 1600);
            }
        }
        else if (ry < 0.72f)
        {
            string[] bellyMsgs = new string[] { "哈哈别戳！八块腹肌都要笑散架了！", "好痒别闹～再戳给你来一记铁山靠！", "Q 弹小肚皮，手感还可以吧～" };
            GoLaugh(false, true);
            ShowTempBubble(bellyMsgs[rng.Next(bellyMsgs.Length)], 1500);
        }
        else
        {
            StartClap(true);
            string[] footMsgs = new string[] { "给你鼓鼓掌！今天也是摸鱼大师～", "啪唧啪唧～五星好评！", "脚脚都要被你点出节奏啦～" };
            ShowTempBubble(footMsgs[rng.Next(footMsgs.Length)], 1600);
        }
    }

    void StartWave(bool quiet)
    {
        strollStepsLeft = 0;
        SetState(St.Wave);
        if (!quiet) ShowTempBubble("嗨嗨～你好呀！", 1600);
        Render();
    }

    void StartClap(bool quiet)
    {
        strollStepsLeft = 0;
        SetState(St.Clap);
        if (!quiet) ShowTempBubble("啪唧啪唧～好耶！", 1700);
        Render();
    }

    void StartDance()
    {
        strollStepsLeft = 0;
        naijiMusicActive = false;
        try { if (sdNaijiMusic != null) sdNaijiMusic.Stop(); } catch { }
        SetState(St.Dance);
        ShowTempBubble(activeRole == "naishu" ? "吱吱♪ 小鼠蹦迪上线！" : "看我跳支魔性广场舞～♪", 3600);
        Render();
    }

    void StartNaijiMusic()
    {
        strollStepsLeft = 0;
        SetState(St.Dance);
        naijiMusicActive = true;
        ShowTempBubble("练习时长两年半！鸡你太美～♪ 咯咯哒！", 2200);
        Play(sdNaijiMusic != null ? sdNaijiMusic : sdNaijiVoice);
        Render();
    }

    void StartHandDance()
    {
        strollStepsLeft = 0;
        SetState(St.HandDance);
        handDanceBgmActive = true;
        ShowTempBubble("转手舞开启！BGM 响起来～♪", 4000, true);
        Play(sdHandDanceBgm);
        Render();
    }

    static bool IsValidThunderHotkey(string k)
    {
        return k == "Ctrl+Alt+C" || k == "Ctrl+Shift+C" || k == "Alt+C" || k == "F9" || k == "None";
    }

    void UnregisterThunderHotkey()
    {
        try { if (IsHandleCreated) Nat.UnregisterHotKey(Handle, HOTKEY_THUNDER_ID); } catch { }
    }

    bool ApplyThunderHotkey()
    {
        if (!IsHandleCreated) return true;
        UnregisterThunderHotkey();
        if (thunderHotkey == "None") return true;
        uint mod = Nat.MOD_CONTROL | Nat.MOD_ALT;
        uint vk = 0x43;
        if (thunderHotkey == "Ctrl+Shift+C") { mod = Nat.MOD_CONTROL | Nat.MOD_SHIFT; vk = 0x43; }
        else if (thunderHotkey == "Alt+C") { mod = Nat.MOD_ALT; vk = 0x43; }
        else if (thunderHotkey == "F9") { mod = 0; vk = 0x78; }
        return Nat.RegisterHotKey(Handle, HOTKEY_THUNDER_ID, mod | Nat.MOD_NOREPEAT, vk);
    }

    void StartThunderLaugh()
    {
        strollStepsLeft = 0;
        SetState(St.ThunderLaugh);
        thunderLaughAudioActive = true;
        ShowTempBubble("⚡ 奶蛙雷霆大笑！！哇哈哈哈哈哈！！⚡", 4200, true);
        Play(sdThunderLaugh != null ? sdThunderLaugh : sdLaugh);
        Render();
    }

    void InterruptThunderLaugh()
    {
        SetState(St.Idle);
        springPos = 0.09f;
        springVel = -0.36f;
        Play(sdThunderDead);
        ShowTempBubble("饿啊——！！", 1500, true);
        Render();
    }

    void StartSeqAngry()
    {
        strollStepsLeft = 0;
        SetState(St.SeqAngry);
        ShowTempBubble("忍不了了！本蛙要发火啦！！", 2600, true);
        Render();
    }

    void StartSeqPhone()
    {
        strollStepsLeft = 0;
        SetState(St.SeqPhone);
        handDanceBgmActive = true;
        ShowTempBubble("喂？摇人！马上炸开舞群！！", 1800, true);
        Play(sdHandDanceBgm);
        Render();
    }

    void StartFeedCheer()
    {
        strollStepsLeft = 0;
        SetState(St.FeedCheer);
        PlayRoleGreet();
        ShowTempBubble("干饭成功！庆祝跳一支～♪", 3000, true);
        Render();
    }

    void StartThrowSnack()
    {
        strollStepsLeft = 0;
        SetState(St.Snack);
        ClearBubbleImmediate();
        Render();
    }

    void StartThink(bool quiet)
    {
        strollStepsLeft = 0;
        SetState(St.Think);
        if (!quiet)
        {
            string[] msgs = new string[] { "嗯…先删哪个文件夹能假装很努力？", "让我用仅有的一颗脑仁思考一下…" };
            ShowTempBubble(msgs[rng.Next(msgs.Length)], 2400);
        }
        Render();
    }

    void StartPeace(bool quiet)
    {
        strollStepsLeft = 0;
        SetState(St.Peace);
        springPos = 0.06f;
        springVel = -0.28f;
        if (!quiet)
        {
            string[] msgs = new string[] { "耶～略略略！打不着我吧～", "剪刀手上线！本蛙今天可不可爱？" };
            ShowTempBubble(msgs[rng.Next(msgs.Length)], 2200);
        }
        Render();
    }

    void StartFlip()
    {
        strollStepsLeft = 0;
        flipLandTriggered = false;
        SetState(St.Flip);
        ClearBubbleImmediate();
        Render();
    }

    void StartLove()
    {
        strollStepsLeft = 0;
        SetState(St.Love);
        PlayRoleGreet();
        ShowTempBubble("Biubiu～♥ 发射今日份暴击爱心！", 2300, true);
        Render();
    }

    void StartDizzy(bool skipSpin)
    {
        strollStepsLeft = 0;
        dizzySkipSpin = skipSpin;
        dizzyWobbleShown = false;
        SetState(St.Dizzy);
        if (!skipSpin) ClearBubbleImmediate();
        Render();
    }

    void ShowPetMenu(Point screenPos)
    {
        ContextMenuStrip menu = new ContextMenuStrip();
        menu.Closed += delegate { BeginInvoke((Action)delegate { menu.Dispose(); }); };

        bool canInteract = (st == St.Idle || IsPoseState(st));

        ToolStripMenuItem feedItem = new ToolStripMenuItem("喂个文件…");
        feedItem.Enabled = canInteract;
        feedItem.Click += delegate
        {
            ShowFromTray();
            if (st != St.Idle) SetState(St.Idle);
            AskFile();
        };
        menu.Items.Add(feedItem);

        ToolStripMenuItem snackItem = new ToolStripMenuItem("投喂小零食");
        snackItem.Enabled = canInteract;
        snackItem.Click += delegate
        {
            ShowFromTray();
            StartThrowSnack();
        };
        menu.Items.Add(snackItem);

        ToolStripMenuItem roleRoot = new ToolStripMenuItem("切换角色");
        RefreshCustomRoles();
        AddRoleMenuItem(roleRoot, "奶蛙（经典）", "naiwa");
        AddRoleMenuItem(roleRoot, "奶粉（粉色）", "naifen");
        AddRoleMenuItem(roleRoot, "奶鼠", "naishu");
        AddRoleMenuItem(roleRoot, "奶狗", "naigou");
        AddRoleMenuItem(roleRoot, "奶蛋", "naidan");
        AddRoleMenuItem(roleRoot, "奶鸡", "naiji");
        foreach (string cname in customRoles.Keys)
            AddRoleMenuItem(roleRoot, "自定义：" + cname, "custom:" + cname);
        roleRoot.DropDownItems.Add(new ToolStripSeparator());
        ToolStripMenuItem openRoleDir = new ToolStripMenuItem("自定义角色目录…");
        openRoleDir.Click += delegate { OpenCustomCharactersFolder(); };
        roleRoot.DropDownItems.Add(openRoleDir);
        menu.Items.Add(roleRoot);

        ToolStripMenuItem statsItem = new ToolStripMenuItem(FormatStatsLabel());
        statsItem.Enabled = false;

        ToolStripMenuItem actRoot = new ToolStripMenuItem("动作表演");
        actRoot.Enabled = canInteract;

        ToolStripMenuItem actDance = new ToolStripMenuItem("跳舞表演");
        actDance.Click += delegate { ShowFromTray(); StartDance(); };
        actRoot.DropDownItems.Add(actDance);

        ToolStripMenuItem actHandDance = new ToolStripMenuItem("转手舞（带BGM）");
        actHandDance.Click += delegate { ShowFromTray(); StartHandDance(); };
        actRoot.DropDownItems.Add(actHandDance);

        ToolStripMenuItem actSeqAngry = new ToolStripMenuItem("😡");
        actSeqAngry.Click += delegate { ShowFromTray(); StartSeqAngry(); };
        actRoot.DropDownItems.Add(actSeqAngry);

        ToolStripMenuItem actSeqPhone = new ToolStripMenuItem("打电话·炸开舞群");
        actSeqPhone.Click += delegate { ShowFromTray(); StartSeqPhone(); };
        actRoot.DropDownItems.Add(actSeqPhone);

        ToolStripMenuItem actFeedCheer = new ToolStripMenuItem("喂食庆祝舞蹈");
        actFeedCheer.Click += delegate { ShowFromTray(); StartFeedCheer(); };
        actRoot.DropDownItems.Add(actFeedCheer);

        ToolStripMenuItem actThunderLaugh = new ToolStripMenuItem("雷霆大笑 ⚡");
        actThunderLaugh.Click += delegate { ShowFromTray(); StartThunderLaugh(); };
        actRoot.DropDownItems.Add(actThunderLaugh);

        ToolStripMenuItem actWave = new ToolStripMenuItem("挥手打招呼");
        actWave.Click += delegate { ShowFromTray(); StartWave(false); };
        actRoot.DropDownItems.Add(actWave);

        ToolStripMenuItem actClap = new ToolStripMenuItem("鼓掌喝彩");
        actClap.Click += delegate { ShowFromTray(); StartClap(false); };
        actRoot.DropDownItems.Add(actClap);

        ToolStripMenuItem actThink = new ToolStripMenuItem("托腮思考");
        actThink.Click += delegate { ShowFromTray(); StartThink(false); };
        actRoot.DropDownItems.Add(actThink);

        ToolStripMenuItem actPeace = new ToolStripMenuItem("比耶吐舌卖萌");
        actPeace.Click += delegate { ShowFromTray(); StartPeace(false); };
        actRoot.DropDownItems.Add(actPeace);

        ToolStripMenuItem actFlip = new ToolStripMenuItem("原地后空翻");
        actFlip.Click += delegate { ShowFromTray(); StartFlip(); };
        actRoot.DropDownItems.Add(actFlip);

        ToolStripMenuItem actLove = new ToolStripMenuItem("发射小心心");
        actLove.Click += delegate { ShowFromTray(); StartLove(); };
        actRoot.DropDownItems.Add(actLove);

        ToolStripMenuItem actDizzy = new ToolStripMenuItem("转圈圈头晕");
        actDizzy.Click += delegate { ShowFromTray(); StartDizzy(false); };
        actRoot.DropDownItems.Add(actDizzy);

        ToolStripMenuItem actLaugh = new ToolStripMenuItem("捧腹大笑！");
        actLaugh.Click += delegate { ShowFromTray(); GoLaugh(false, false); };
        actRoot.DropDownItems.Add(actLaugh);

        ToolStripMenuItem actCry = new ToolStripMenuItem("委屈哭泣");
        actCry.Click += delegate
        {
            ShowFromTray();
            SetState(St.Cry);
            Play(sdCry);
            ShowTempBubble("呜呜呜…求安慰…", 2200, true);
            Render();
        };
        actRoot.DropDownItems.Add(actCry);

        actRoot.DropDownItems.Add(new ToolStripSeparator());

        ToolStripMenuItem actRest = new ToolStripMenuItem("躺平休息（Zzz）");
        actRest.Click += delegate
        {
            ShowFromTray();
            strollStepsLeft = 0;
            SetState(St.Rest);
            ShowTempBubble("困了困了…本蛙先躺平充会儿电，有活再喊我～", 2200, true);
            Render();
        };
        actRoot.DropDownItems.Add(actRest);

        ToolStripMenuItem actPeek = new ToolStripMenuItem("右贴边探头");
        actPeek.Click += delegate { EnterPeekMode(); };
        actRoot.DropDownItems.Add(actPeek);

        ToolStripMenuItem actIdle = new ToolStripMenuItem("恢复站立");
        actIdle.Click += delegate { ShowFromTray(); ReturnToIdleWithStare(); };
        actRoot.DropDownItems.Add(actIdle);
        menu.Items.Add(actRoot);

        ToolStripMenuItem healthRoot = new ToolStripMenuItem("健康提醒");
        string pomoLabel = (pomodoroEndMs > 0)
            ? ("取消番茄钟（剩" + Math.Max(1, (int)Math.Ceiling((pomodoroEndMs - clock.ElapsedMilliseconds) / 60000.0)) + "分）")
            : "25分钟番茄钟";
        ToolStripMenuItem pomoItem = new ToolStripMenuItem(pomoLabel);
        pomoItem.Checked = (pomodoroEndMs > 0);
        pomoItem.Click += delegate
        {
            if (pomodoroEndMs > 0)
            {
                pomodoroEndMs = -1;
                if (st == St.Idle && Visible) ShowTempBubble("已取消番茄钟～", 1800);
            }
            else
            {
                pomodoroEndMs = clock.ElapsedMilliseconds + 25L * 60L * 1000L;
                ShowFromTray();
                ShowTempBubble("🍅 25 分钟番茄钟启动！专注干活，到点本蛙喊你～", 2600, true);
            }
        };
        healthRoot.DropDownItems.Add(pomoItem);

        ToolStripMenuItem waterItem = new ToolStripMenuItem("45分钟喝水提醒");
        waterItem.Checked = waterReminderEnabled;
        waterItem.Click += delegate
        {
            waterReminderEnabled = !waterReminderEnabled;
            nextWaterReminderMs = waterReminderEnabled ? (clock.ElapsedMilliseconds + 45L * 60L * 1000L) : -1;
            SaveSettings();
            if (st == St.Idle && Visible)
                ShowTempBubble(waterReminderEnabled ? "💧 已开启！每 45 分钟本蛙督促你喝口水～" : "已关闭喝水提醒", 2200);
        };
        healthRoot.DropDownItems.Add(waterItem);
        menu.Items.Add(healthRoot);

        menu.Items.Add(statsItem);
        menu.Items.Add(new ToolStripSeparator());

        ToolStripMenuItem settingsRoot = new ToolStripMenuItem("设置");

        ToolStripMenuItem strollItem = new ToolStripMenuItem("自主散步");
        strollItem.Checked = autoStroll;
        strollItem.Click += delegate
        {
            autoStroll = !autoStroll;
            if (!autoStroll) strollStepsLeft = 0;
            SaveSettings();
            if (st == St.Idle && Visible) ShowTempBubble(autoStroll ? "好嘞～我闲着就溜达两步！" : "好嘞～我就乖乖站着！", 2000);
        };
        settingsRoot.DropDownItems.Add(strollItem);

        ToolStripMenuItem chaseItem = new ToolStripMenuItem("逗宠追鼠标");
        chaseItem.Checked = chaseMouseMode;
        chaseItem.Click += delegate
        {
            chaseMouseMode = !chaseMouseMode;
            SaveSettings();
            if (st == St.Idle && Visible)
                ShowTempBubble(chaseMouseMode ? "抓到了！我要满屏幕追你的鼠标啦～" : "追累了～切回佛系散步模式！", 2200);
        };
        settingsRoot.DropDownItems.Add(chaseItem);

        ToolStripMenuItem bubbleItem = new ToolStripMenuItem("气泡台词");
        bubbleItem.Checked = bubblesEnabled;
        bubbleItem.Click += delegate
        {
            bubblesEnabled = !bubblesEnabled;
            if (!bubblesEnabled) ClearBubbleImmediate();
            SaveSettings();
            Render();
            if (bubblesEnabled && st == St.Idle && Visible)
                ShowTempBubble("气泡台词已开启～", 1800, true);
        };
        settingsRoot.DropDownItems.Add(bubbleItem);

        settingsRoot.DropDownItems.Add(new ToolStripSeparator());

        bool shellOn = IsExplorerContextMenuInstalled();
        ToolStripMenuItem shellItem = new ToolStripMenuItem("右键召唤删文件");
        shellItem.Checked = shellOn;
        shellItem.Click += delegate
        {
            bool next = !shellOn;
            SetExplorerContextMenu(next);
            if (st == St.Idle && Visible)
                ShowTempBubble(next ? "已开启！右键任意文件可选「召唤奶蛙删掉文件」～" : "已移除右键文件菜单", 2400);
        };
        settingsRoot.DropDownItems.Add(shellItem);

        ToolStripMenuItem runAwayItem = new ToolStripMenuItem("吃完跑走隐藏");
        runAwayItem.Checked = runAwayAfterEat;
        runAwayItem.Click += delegate
        {
            runAwayAfterEat = !runAwayAfterEat;
            if (runAwayAfterEat) autoThrowAfterEat = false;
            SaveSettings();
            if (st == St.Idle && Visible)
                ShowTempBubble(runAwayAfterEat ? "好嘞～下次吃完哒哒跑出屏幕！" : "好嘞～吃完会留在桌面陪你！", 2200);
        };
        settingsRoot.DropDownItems.Add(runAwayItem);

        ToolStripMenuItem autoItem = new ToolStripMenuItem("吃完飞走退出");
        autoItem.Checked = autoThrowAfterEat;
        autoItem.Click += delegate
        {
            autoThrowAfterEat = !autoThrowAfterEat;
            if (autoThrowAfterEat) runAwayAfterEat = false;
            SaveSettings();
            if (st == St.Idle && Visible)
                ShowTempBubble(autoThrowAfterEat ? "好嘞～下次吃完就旋转飞走！" : "好嘞～已取消飞走退出！", 2000);
        };
        settingsRoot.DropDownItems.Add(autoItem);

        settingsRoot.DropDownItems.Add(new ToolStripSeparator());

        ToolStripMenuItem fsItem = new ToolStripMenuItem("全屏自动隐藏");
        fsItem.Checked = autoHideFullscreen;
        fsItem.Click += delegate
        {
            autoHideFullscreen = !autoHideFullscreen;
            SaveSettings();
        };
        settingsRoot.DropDownItems.Add(fsItem);

        ToolStripMenuItem muteItem = new ToolStripMenuItem("音效静音");
        muteItem.Checked = soundMuted;
        muteItem.Click += delegate
        {
            soundMuted = !soundMuted;
            SaveSettings();
            if (st == St.Idle && Visible)
                ShowTempBubble(soundMuted ? "已静音，我悄悄陪你～" : "音效已恢复！", 1800);
        };
        settingsRoot.DropDownItems.Add(muteItem);

        ToolStripMenuItem topItem = new ToolStripMenuItem("始终置顶");
        topItem.Checked = alwaysOnTop;
        topItem.Click += delegate
        {
            alwaysOnTop = !alwaysOnTop;
            TopMost = alwaysOnTop;
            SaveSettings();
        };
        settingsRoot.DropDownItems.Add(topItem);

        bool loginOn = IsLaunchAtLoginEnabled();
        ToolStripMenuItem loginItem = new ToolStripMenuItem("开机自启");
        loginItem.Checked = loginOn;
        loginItem.Click += delegate
        {
            SetLaunchAtLogin(!loginOn);
            if (st == St.Idle && Visible)
                ShowTempBubble(!loginOn ? "已开启开机自启！" : "已取消开机自启", 1800);
        };
        settingsRoot.DropDownItems.Add(loginItem);

        settingsRoot.DropDownItems.Add(new ToolStripSeparator());

        ToolStripMenuItem poseRoot = new ToolStripMenuItem("待机站姿");
        ToolStripMenuItem poseCrossed = new ToolStripMenuItem("抱胸站立");
        poseCrossed.Checked = (idlePose != "belly");
        poseCrossed.Click += delegate
        {
            idlePose = "crossed";
            SaveSettings();
            ShowTempBubble("已切换为抱胸站立～", 1500);
            Render();
        };
        poseRoot.DropDownItems.Add(poseCrossed);
        ToolStripMenuItem poseBelly = new ToolStripMenuItem("扶肚站立");
        poseBelly.Checked = (idlePose == "belly");
        poseBelly.Click += delegate
        {
            idlePose = "belly";
            SaveSettings();
            ShowTempBubble("已切换为扶肚站立～", 1500);
            Render();
        };
        poseRoot.DropDownItems.Add(poseBelly);
        settingsRoot.DropDownItems.Add(poseRoot);

        ToolStripMenuItem hkRoot = new ToolStripMenuItem("雷霆大笑快捷键");
        AddThunderHotkeyItem(hkRoot, "Ctrl+Alt+C（默认）", "Ctrl+Alt+C");
        AddThunderHotkeyItem(hkRoot, "Ctrl+Shift+C", "Ctrl+Shift+C");
        AddThunderHotkeyItem(hkRoot, "Alt+C", "Alt+C");
        AddThunderHotkeyItem(hkRoot, "F9", "F9");
        hkRoot.DropDownItems.Add(new ToolStripSeparator());
        AddThunderHotkeyItem(hkRoot, "关闭快捷键", "None");
        settingsRoot.DropDownItems.Add(hkRoot);

        ToolStripMenuItem sizeRoot = new ToolStripMenuItem("调整大小");
        AddSizeItem(sizeRoot, "很小(50%)", 0.50f);
        AddSizeItem(sizeRoot, "小号(65%)", 0.65f);
        AddSizeItem(sizeRoot, "中号(80%)", 0.80f);
        AddSizeItem(sizeRoot, "标准(95%)", 0.95f);
        AddSizeItem(sizeRoot, "大号(110%)", 1.10f);
        AddSizeItem(sizeRoot, "加大(125%)", 1.25f);
        AddSizeItem(sizeRoot, "特大(140%)", 1.40f);
        AddSizeItem(sizeRoot, "最大(150%)", 1.50f);
        sizeRoot.DropDownItems.Add(new ToolStripSeparator());
        ToolStripMenuItem sizeUpItem = new ToolStripMenuItem("放大 5%");
        sizeUpItem.Enabled = (sizeScale < 1.495f);
        sizeUpItem.Click += delegate
        {
            float next = Math.Min(1.50f, (float)Math.Round((sizeScale + 0.05f) * 100f) / 100f);
            ApplySizeScale(next);
        };
        sizeRoot.DropDownItems.Add(sizeUpItem);
        ToolStripMenuItem sizeDownItem = new ToolStripMenuItem("缩小 5%");
        sizeDownItem.Enabled = (sizeScale > 0.505f);
        sizeDownItem.Click += delegate
        {
            float next = Math.Max(0.50f, (float)Math.Round((sizeScale - 0.05f) * 100f) / 100f);
            ApplySizeScale(next);
        };
        sizeRoot.DropDownItems.Add(sizeDownItem);
        settingsRoot.DropDownItems.Add(sizeRoot);

        ToolStripMenuItem resetItem = new ToolStripMenuItem("归位右下角");
        resetItem.Enabled = (st != St.Throw && st != St.Deleting);
        resetItem.Click += delegate { ResetToBottomRight(); };
        settingsRoot.DropDownItems.Add(resetItem);

        ToolStripMenuItem throwItem = new ToolStripMenuItem("旋转飞走！");
        throwItem.Enabled = (st != St.Throw && st != St.Deleting);
        throwItem.Click += delegate
        {
            if (st != St.Throw && st != St.Deleting)
            {
                ShowFromTray();
                PlayRoleLaugh();
                GoThrow();
            }
        };
        settingsRoot.DropDownItems.Add(throwItem);

        menu.Items.Add(settingsRoot);

        ToolStripMenuItem visItem = new ToolStripMenuItem(Visible ? "隐藏到托盘" : "显示奶蛙");
        visItem.Click += delegate
        {
            if (Visible)
            {
                userHidden = true;
                Visible = false;
            }
            else
            {
                ShowFromTray();
            }
        };
        menu.Items.Add(visItem);

        ToolStripMenuItem quitItem = new ToolStripMenuItem("退出");
        quitItem.Click += delegate
        {
            timer.Stop();
            Close();
        };
        menu.Items.Add(quitItem);

        menu.Show(screenPos);
    }

    void ApplySizeScale(float val)
    {
        float clamped = Math.Max(0.50f, Math.Min(1.50f, val));
        if (Math.Abs(sizeScale - clamped) < 0.005f) return;
        int bottomCenterX = x + W / 2;
        int bottomY = y + frogBottom;
        sizeScale = clamped;
        RecalcDimensions();
        RebuildFonts();
        Point p = ClampOrigin(bottomCenterX - W / 2, bottomY - frogBottom);
        x = p.X;
        y = p.Y;
        Location = new Point(x, y);
        Size = new Size(W, H);
        SaveSettings();
        if (st == St.Peek) EnterPeekMode();
        else Render();
    }

    void AddSizeItem(ToolStripMenuItem parent, string label, float val)
    {
        ToolStripMenuItem item = new ToolStripMenuItem(label);
        item.Checked = Math.Abs(sizeScale - val) < 0.025f;
        item.Click += delegate { ApplySizeScale(val); };
        parent.DropDownItems.Add(item);
    }

    void AddThunderHotkeyItem(ToolStripMenuItem parent, string label, string hk)
    {
        ToolStripMenuItem item = new ToolStripMenuItem(label);
        item.Checked = (thunderHotkey == hk);
        item.Click += delegate
        {
            thunderHotkey = hk;
            SaveSettings();
            bool ok = ApplyThunderHotkey();
            if (hk == "None")
                ShowTempBubble("已关闭雷霆大笑快捷键～", 1600);
            else if (ok)
                ShowTempBubble("雷霆大笑快捷键已设为：" + hk + " ⚡", 1800);
            else
                ShowTempBubble(hk + " 可能已被占用，可换个组合试试～", 2200);
        };
        parent.DropDownItems.Add(item);
    }

    void AskFile()
    {
        confirmTitle = "";
        confirmSubtitle = "";
        bubbleClearTick = -1;
        bubbleText = "说吧，今天要把哪个\n倒霉文件送进我嘴里？";
        SetState(St.Dialog);
        Render();
        Later(520, OpenDialog);
    }

    void OpenDialog()
    {
        if (st != St.Dialog) return;
        string picked = null;
        try
        {
            using (OpenFileDialog dlg = new OpenFileDialog())
            {
                dlg.Title = "选一个让奶蛙吃掉的文件";
                dlg.InitialDirectory = Environment.GetFolderPath(Environment.SpecialFolder.Desktop);
                dlg.Filter = "所有文件 (*.*)|*.*";
                dlg.DereferenceLinks = false;
                if (dlg.ShowDialog(this) == DialogResult.OK) picked = dlg.FileName;
            }
        }
        catch { picked = null; }
        if (st != St.Dialog) return;

        string full = TryResolveFullPath(picked);
        if (full == null || !Nat.GetFileIdentity(full).Valid)
        {
            SetState(St.Sad);
            bubbleText = "逗我玩呢？白张嘴了…委屈巴巴…";
            Render();
            return;
        }
        Point desktopIconPt;
        if (Nat.TryGetDesktopIconPoint(full, out desktopIconPt))
        {
            StartSummonForFile(full);
            return;
        }
        pointCardOnLeft = false;
        pointingAtDesktopIcon = false;
        ConfirmEat(full);
    }

    static string SafeShortName(string raw)
    {
        if (string.IsNullOrEmpty(raw)) return "";
        string cleaned = raw.Replace("\r", " ").Replace("\n", " ").TrimEnd('\\', '/');
        int idx = cleaned.LastIndexOfAny(new char[] { '\\', '/' });
        string n = (idx >= 0 && idx + 1 < cleaned.Length) ? cleaned.Substring(idx + 1) : cleaned;
        if (n.Length > 24) n = n.Substring(0, 22) + "…";
        return n;
    }

    void ConfirmEat(string fullPath)
    {
        WinFileId fid = Nat.GetFileIdentity(fullPath);
        if (!fid.Valid)
        {
            SetState(St.Idle);
            ShowTempBubble("找不到这个文件了…", 2200);
            return;
        }
        targetPath = fullPath;
        confirmedId = fid;
        DisposeTargetIcon();
        targetIcon = Nat.ExtractFileIcon(fullPath);
        Point clamped = ClampOrigin(x, y);
        x = clamped.X;
        y = clamped.Y;
        Location = new Point(x, y);

        SetState(St.Confirm);
        confirmTitle = "是它吗？";
        confirmSubtitle = SafeShortName(fullPath);
        ClearBubbleImmediate();
        Render();
    }

    void Refuse()
    {
        confirmedId = new WinFileId();
        DisposeTargetIcon();
        confirmTitle = "";
        confirmSubtitle = "";
        SetState(St.Sad);
        bubbleText = "切～不吃就不吃，本蛙才不稀罕…才怪！";
        Render();
    }

    void StartEat()
    {
        btnRects.Clear();
        confirmTitle = "";
        confirmSubtitle = "";
        bubbleText = "啊呜～我拿起来咯！";
        SetState(St.Eat);
        Render();
    }

    void DoDelete()
    {
        if (st != St.Eat) return;
        SetState(St.Deleting);
        string pathCopy = targetPath;
        WinFileId idCopy = confirmedId;

        Thread worker = new Thread(delegate()
        {
            long estBytes = EstimateTargetBytes(pathCopy);
            bool changed;
            bool ok = Nat.RecycleStrictly(pathCopy, idCopy, out changed);
            if (!IsDisposed && IsHandleCreated)
            {
                try
                {
                    BeginInvoke((Action)delegate()
                    {
                        if (IsDisposed || st != St.Deleting) return;
                        confirmedId = new WinFileId();
                        if (changed)
                        {
                            DisposeTargetIcon();
                            SetState(St.Idle);
                            ShowTempBubble("文件好像变了…\n请重新确认哦。", 2400);
                            return;
                        }
                        if (!ok)
                        {
                            DisposeTargetIcon();
                            SetState(St.Sad);
                            bubbleText = "咬不动它…可能没权限。";
                            Render();
                            return;
                        }
                        RecordFeedStats(estBytes);
                        SetState(St.Chew);
                        chewN = 0;
                        bubbleText = "吧唧…吧唧…有点塞牙但真香…";
                        Play(sdBaji);
                        Render();
                    });
                }
                catch { }
            }
        });
        worker.SetApartmentState(ApartmentState.STA);
        worker.IsBackground = true;
        worker.Start();
    }

    void GoBurp()
    {
        DisposeTargetIcon();
        SetState(St.Burp);
        bubbleText = "嗝——差点噎着！";
        springPos = -0.09f;
        springVel = 0.36f;
        Play(sdBurp);
        Render();
    }

    void GoLaugh(bool fromEating, bool shortOnly)
    {
        laughFromEating = fromEating;
        laughShortOnly = shortOnly;
        DisposeTargetIcon();
        confirmTitle = "";
        confirmSubtitle = "";
        SetState(St.Laugh);
        if (!shortOnly)
            bubbleText = fromEating ? "嗝～爽歪歪！已安全送进回收站！\n哇哈哈哈哈哈！" : "哇哈哈哈哈哈！笑死本蛙了！";
        PlayRoleLaugh();
        Render();
    }

    void GoThrow()
    {
        DisposeTargetIcon();
        confirmTitle = "";
        confirmSubtitle = "";
        ClearBubbleImmediate();
        SetState(St.Throw);
        tvx = 22 * sc;
        tvy = -24 * sc;
        rotIdx = 0;
    }

    bool StepThrow()
    {
        rotIdx++;
        x += (int)tvx;
        y += (int)tvy;
        tvy += 3.2 * sc;
        Screen s = Screen.FromPoint(new Point(x + W / 2, y + H / 2));
        if (x > s.Bounds.Right + W * 0.5f || y > s.Bounds.Bottom + H * 0.5f || x < s.Bounds.Left - W * 1.5f)
        {
            timer.Stop();
            Close();
            return true;
        }
        return false;
    }

    // ---------------- 绘制 ----------------
    void Render()
    {
        if (IsDisposed || !IsHandleCreated || !Visible) return;
        using (Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.TextRenderingHint = TextRenderingHint.AntiAlias;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.Clear(Color.Transparent);
            DrawConfirmOrBubble(g);
            DrawFrog(g);
            DrawCard(g);
            UpdateLayer(bmp);
        }
    }

    Image LaughImageForElapsed(double el)
    {
        int idx;
        if (el < 280) idx = 0;
        else if (el < 640) idx = 1;
        else if (el < 1050) idx = 2;
        else if (el < 1450) idx = 3;
        else if (el < 1820) idx = 4;
        else idx = 5;
        return imgLaughs[idx];
    }

    void DrawFrog(Graphics g)
    {
        Image img = imgIdle;
        bool drawEyes = false;
        bool flipX = false;
        float size = FROG;
        float scaleX = 1f, scaleY = 1f, offsetY = 0f, deg = 0f;

        if (dragging && moved)
        {
            img = imgHold;
            deg = (float)Math.Sin(tickN * 0.28) * 4f;
        }
        else
        {
            switch (st)
            {
                case St.Idle:
                    if (isChasingMouse)
                    {
                        img = imgRuns[(tickN / 2) % 6];
                        flipX = facingRight;
                    }
                    else if (strollStepsLeft > 0 && !IsCursorOverFrog())
                    {
                        img = imgWalks[(tickN / 4) % 8];
                        flipX = (strollDir > 0);
                    }
                    else
                    {
                        if (idlePose == "belly" && (lookMode == 0 || lookMode == 1))
                        {
                            img = imgIdleBelly;
                            flipX = facingRight;
                        }
                        else if (lookMode == 1)
                        {
                            img = imgLookFront;
                            flipX = facingRight;
                        }
                        else if (lookMode == 2)
                        {
                            img = imgLookListen;
                            flipX = facingRight;
                        }
                        else if (lookMode == 3)
                        {
                            img = imgLooks[glanceIdx % 3];
                            flipX = facingRight;
                        }
                        else
                        {
                            img = imgLooks[0];
                            flipX = facingRight;
                        }
                        float breath = (float)Math.Sin(tickN * 0.14);
                        scaleX = 1f + 0.010f * breath + springPos;
                        scaleY = 1f - 0.008f * breath - springPos * 0.85f;
                    }
                    break;

                case St.SummonWalk:
                    img = imgRuns[(tickN / 3) % 6];
                    flipX = facingRight;
                    break;

                case St.RunAway:
                    img = imgRuns[(tickN / 3) % 6];
                    flipX = (runAwayDir > 0);
                    break;

                case St.SummonGreet:
                    img = (Elapsed() < 260) ? imgLookFront : imgLaughs[((int)(Elapsed() / 130)) % 3];
                    break;

                case St.Wave:
                    img = imgWaves[(tickN / 5) % 4];
                    break;

                case St.Clap:
                    img = imgClaps[(tickN / 5) % 4];
                    break;

                case St.Dance:
                    {
                        img = imgDances[(tickN / 4) % 6];
                        float phase = (float)Math.Sin(Elapsed() * 0.018);
                        offsetY = -Math.Abs(phase) * (naijiMusicActive ? 9f : 5f) * sc;
                        if (naijiMusicActive)
                        {
                            deg = (float)Math.Sin(Elapsed() * 0.012) * 8f;
                            scaleX = 1f + 0.04f * phase + springPos;
                            scaleY = 1f - 0.035f * phase - springPos * 0.85f;
                        }
                        break;
                    }

                case St.Snack:
                    {
                        double el = Elapsed();
                        if (el < 520)
                        {
                            img = imgMouth;
                            scaleX = 1.02f;
                            scaleY = 0.99f;
                        }
                        else
                        {
                            img = (((int)((el - 520) / 140.0)) % 2 == 0) ? imgChew : imgBlink;
                            float phase = (float)Math.Sin(el * 0.024);
                            scaleX = 1f + 0.035f * phase + springPos;
                            scaleY = 1f - 0.032f * phase - springPos * 0.85f;
                        }
                        break;
                    }

                case St.Think:
                    img = imgThinks[(tickN / 9) % 4];
                    break;

                case St.Peace:
                    {
                        img = imgPeace;
                        float bounce = (float)Math.Sin(Elapsed() * 0.015);
                        scaleX = 1f + 0.018f * bounce + springPos;
                        scaleY = 1f - 0.016f * bounce - springPos * 0.85f;
                        break;
                    }

                case St.Flip:
                    {
                        double el = Elapsed();
                        if (el < 220)
                        {
                            float t = (float)(el / 220.0);
                            img = imgLooks[0];
                            flipX = facingRight;
                            scaleX = 1f + 0.14f * t;
                            scaleY = 1f - 0.16f * t;
                        }
                        else if (el < 920)
                        {
                            float u = (float)((el - 220.0) / 700.0);
                            img = imgHold;
                            flipX = facingRight;
                            offsetY = -(float)Math.Sin(u * Math.PI) * 90f * sc;
                            deg = (facingRight ? -1f : 1f) * u * 360f;
                        }
                        else
                        {
                            img = imgPeace;
                            scaleX = 1f + springPos;
                            scaleY = 1f - springPos * 0.85f;
                        }
                        break;
                    }

                case St.Love:
                    {
                        double el = Elapsed();
                        img = imgWaves[(tickN / 5) % 4];
                        float ph = (float)Math.Sin(el * 0.012);
                        deg = ph * 5f;
                        scaleX = 1f + 0.025f * Math.Abs(ph);
                        scaleY = 1f - 0.020f * Math.Abs(ph);
                        break;
                    }

                case St.Dizzy:
                    {
                        double el = Elapsed();
                        double spinDur = dizzySkipSpin ? 0.0 : 1050.0;
                        if (el < spinDur)
                        {
                            img = imgLookFront;
                            float c = (float)Math.Cos(el * 0.022);
                            scaleX = 0.22f + 0.78f * Math.Abs(c);
                            flipX = (c < 0f);
                        }
                        else
                        {
                            double wEl = el - spinDur;
                            img = imgSad;
                            float wob = (float)Math.Sin(wEl * 0.018);
                            deg = wob * 9f;
                            offsetY = -Math.Abs(wob) * 3f * sc;
                        }
                        break;
                    }

                case St.DropFall:
                    img = imgHold;
                    deg = (float)Math.Sin(tickN * 0.45) * 8f;
                    break;

                case St.Cry:
                    {
                        img = imgSad;
                        float sob = (float)Math.Sin(Elapsed() * 0.032);
                        scaleX = 1f + 0.025f * sob;
                        scaleY = 1f - 0.025f * sob;
                        break;
                    }

                case St.Dialog:
                    img = imgLookFront;
                    break;

                case St.Rest:
                    {
                        img = imgRest;
                        float breath = (float)Math.Sin(tickN * 0.08);
                        scaleX = 1f + 0.012f * breath;
                        scaleY = 1f - 0.012f * breath;
                        break;
                    }

                case St.HandDance:
                    {
                        img = imgHandDances[(tickN / 3) % 16];
                        float phase = (float)Math.Sin(Elapsed() * 0.016);
                        offsetY = -Math.Abs(phase) * 7f * sc;
                        scaleX = 1f + 0.03f * phase + springPos;
                        scaleY = 1f - 0.028f * phase - springPos * 0.85f;
                        break;
                    }

                case St.SeqAngry:
                    {
                        double el = Elapsed();
                        img = imgSeqAngry;
                        deg = (float)Math.Sin(el * 0.055) * 4.5f;
                        float pulse = (float)Math.Sin(el * 0.024);
                        scaleX = 1.03f + 0.025f * pulse + springPos;
                        scaleY = 0.98f - 0.022f * pulse - springPos * 0.85f;
                        break;
                    }

                case St.SeqPhone:
                    {
                        double el = Elapsed();
                        if (el < 1800)
                        {
                            img = imgSeqPhone;
                            deg = (float)Math.Sin(el * 0.045) * 3.5f;
                            scaleX = 1f + 0.018f * (float)Math.Sin(el * 0.02) + springPos;
                            scaleY = 1f - 0.015f * (float)Math.Sin(el * 0.02) - springPos * 0.85f;
                        }
                        else
                        {
                            img = imgHandDances[(tickN / 3) % 16];
                            float phase = (float)Math.Sin(el * 0.018);
                            offsetY = -Math.Abs(phase) * 9f * sc;
                            deg = (float)Math.Sin(el * 0.013) * 6f;
                            scaleX = 1f + 0.038f * phase + springPos;
                            scaleY = 1f - 0.032f * phase - springPos * 0.85f;
                        }
                        break;
                    }

                case St.FeedCheer:
                    {
                        double el = Elapsed();
                        img = imgFeedCheer;
                        float phase = (float)Math.Sin(el * 0.018);
                        deg = (float)Math.Sin(el * 0.015) * 9f;
                        offsetY = -Math.Abs(phase) * 9f * sc;
                        scaleX = 1f + 0.03f * phase + springPos;
                        scaleY = 1f - 0.028f * phase - springPos * 0.85f;
                        break;
                    }

                case St.ThunderLaugh:
                    {
                        double el = Elapsed();
                        int idx = Math.Min(47, Math.Max(0, (int)(el * 48.0 / ThunderDurMs)));
                        img = (imgThunderFrames[idx] != null) ? (Image)imgThunderFrames[idx] : imgLaughs[idx % 6];
                        float pulse = (float)Math.Sin(el * 0.022);
                        deg = (float)Math.Sin(el * 0.045) * 3.5f;
                        scaleX = 1f + 0.035f * pulse + springPos;
                        scaleY = 1f - 0.03f * pulse - springPos * 0.85f;
                        break;
                    }

                case St.Sad:
                    img = imgSad;
                    break;

                case St.Peek:
                    g.DrawImage(imgPeek, W - FROG, frogBottom - FROG, FROG, FROG);
                    return;

                case St.Confirm:
                    img = imgPoint;
                    flipX = pointCardOnLeft;
                    scaleX = 1.01f;
                    scaleY = 0.99f;
                    break;

                case St.Eat:
                    {
                        double el = Elapsed();
                        if (el < 180)
                        {
                            img = imgPoint;
                            flipX = pointCardOnLeft;
                            scaleX = 1.02f;
                            scaleY = 0.98f;
                        }
                        else if (el < 500)
                        {
                            float lt = (float)((el - 180.0) / 320.0);
                            img = imgClaps[1];
                            offsetY = -(float)Math.Sin(lt * Math.PI) * 8f * sc;
                            scaleX = 1f + 0.025f * (float)Math.Sin(lt * Math.PI);
                            scaleY = 1f - 0.020f * (float)Math.Sin(lt * Math.PI);
                        }
                        else if (el < 1100)
                        {
                            float mt = (float)((el - 500.0) / 600.0);
                            img = imgMouth;
                            float pulse = (float)Math.Sin(el * 0.018) * 0.028f;
                            scaleX = 1.04f + pulse;
                            scaleY = 0.97f - pulse;
                            deg = -4.0f * (float)Math.Sin(mt * Math.PI);
                        }
                        else
                        {
                            img = imgChew;
                            scaleX = 1f + springPos;
                            scaleY = 1f - springPos * 0.85f;
                        }
                        break;
                    }
                case St.Deleting:
                    img = imgMouth;
                    scaleX = 1.02f;
                    scaleY = 0.99f;
                    break;
                case St.Chew:
                    {
                        double el = Elapsed();
                        if (el < 840)
                        {
                            img = (chewN % 2 == 0) ? imgChew : imgBlink;
                            float phase = (float)Math.Sin(el * 0.025);
                            scaleX = 1f + 0.045f * phase;
                            scaleY = 1f - 0.040f * phase;
                            offsetY = -Math.Abs(phase) * 6f * sc;
                        }
                        else
                        {
                            float stT = Math.Min(1f, (float)((el - 840.0) / 380.0));
                            float sw = (float)Math.Sin(stT * Math.PI);
                            img = (el < 1020) ? imgBlink : imgIdle;
                            scaleX = 1f - 0.055f * sw + springPos;
                            scaleY = 1f + 0.070f * sw - springPos * 0.85f;
                        }
                        break;
                    }
                case St.Burp:
                    {
                        img = imgChew;
                        float phase = (float)Math.Sin(Elapsed() * 0.025);
                        scaleX = 1.04f + 0.03f * phase + springPos;
                        scaleY = 0.96f - 0.03f * phase - springPos;
                        break;
                    }
                case St.Laugh:
                    {
                        double el = Elapsed();
                        img = LaughImageForElapsed(el);
                        float phase = (float)Math.Sin(el * 0.025);
                        scaleX = 1f + 0.025f * Math.Abs(phase);
                        scaleY = 1f - 0.022f * Math.Abs(phase);
                        deg = (el < 1820) ? (phase * 3.5f) : 0f;
                        offsetY = (el < 1820) ? (-Math.Abs(phase) * 6f * sc) : 0f;
                        break;
                    }
                case St.Throw:
                    img = imgLaughs[2];
                    deg = (rotIdx * 13) % 360;
                    break;
            }
        }

        img = MapImageForActiveRole(img, ref drawEyes, flipX);

        if (st == St.Throw)
        {
            float cx = W / 2f, cy = frogBottom - size / 2f;
            GraphicsState gs = g.Save();
            g.TranslateTransform(cx, cy);
            g.RotateTransform(deg);
            DrawRoleImage(g, img, new RectangleF(-size / 2f, -size / 2f, size, size));
            g.Restore(gs);
            return;
        }

        float drawW = size * scaleX;
        float drawH = size * scaleY;
        float anchorX = W / 2f;
        float anchorY = frogBottom + offsetY;

        if (Math.Abs(deg) < 0.01f && !flipX)
        {
            RectangleF dst = new RectangleF(anchorX - drawW / 2f, anchorY - drawH, drawW, drawH);
            DrawBodyAndEyes(g, img, dst, drawEyes, scaleX, scaleY, false);
        }
        else
        {
            float cx = anchorX, cy = anchorY - drawH / 2f;
            GraphicsState gs = g.Save();
            g.TranslateTransform(cx, cy);
            if (Math.Abs(deg) >= 0.01f) g.RotateTransform(deg);
            if (flipX) g.ScaleTransform(-1f, 1f);
            RectangleF dst = new RectangleF(-drawW / 2f, -drawH / 2f, drawW, drawH);
            DrawBodyAndEyes(g, img, dst, drawEyes, scaleX, scaleY, flipX);
            g.Restore(gs);
        }

        if (st == St.Rest)
            DrawSleepZzz(g, anchorX + drawW * 0.20f, anchorY - drawH * 0.62f);
        else if (st == St.Snack)
            DrawSnackArc(g);
        else if (st == St.Dance && naijiMusicActive)
            DrawNaijiMusicAccents(g, anchorX, anchorY - drawH);
        else if (st == St.HandDance || (st == St.SeqPhone && Elapsed() >= 1800))
        {
            DrawFloatingNotes(g, anchorX, anchorY - drawH);
            if (st == St.SeqPhone)
                DrawPartySparkles(g, anchorX, anchorY - drawH);
        }
        else if (st == St.ThunderLaugh)
            DrawThunderEffects(g, anchorX, anchorY - drawH);
        else if (st == St.Flip || st == St.Love || st == St.Dizzy)
            DrawMiniEffects(g, anchorX, anchorY - drawH, drawW);
    }

    void DrawFloatingNotes(Graphics g, float cx, float topY)
    {
        double el = Elapsed();
        float s = sc;
        string[] notes = new string[] { "♪", "♫", "♪", "♫" };
        for (int i = 0; i < 4; i++)
        {
            float p = ((float)(el / 1400.0) + i / 4f) % 1.0f;
            float alphaR = (p < 0.16f) ? (p / 0.16f) : (1f - p);
            int a = Math.Max(0, Math.Min(255, (int)(alphaR * 245f)));
            if (a < 15) continue;
            float side = (i % 2 == 0 ? -1f : 1f) * (36f + (i % 2) * 18f) * s;
            float nx = cx + side + (float)Math.Sin(p * 6.283f + i) * 7f * s;
            float ny = topY + 34f * s - p * 64f * s;
            using (Font nf = new Font(fTitle.FontFamily, Math.Max(11f, (15f + (i % 2) * 3f) * s), FontStyle.Bold))
            using (SolidBrush nbg = new SolidBrush(Color.FromArgb(a, 52, 34, 18)))
            using (SolidBrush nfg = new SolidBrush(Color.FromArgb(a, 255, 210, 62)))
            {
                g.DrawString(notes[i], nf, nbg, nx + 1.2f * s, ny + 1.2f * s, centerFmt);
                g.DrawString(notes[i], nf, nfg, nx, ny, centerFmt);
            }
        }
    }

    void DrawPartySparkles(Graphics g, float cx, float topY)
    {
        double el = Elapsed() - 1800.0;
        float s = sc;
        float[][] offsets = new float[][] {
            new float[] { -54f, 44f }, new float[] { 54f, 40f },
            new float[] { -44f, 96f }, new float[] { 48f, 92f }
        };
        for (int i = 0; i < 4; i++)
        {
            float p = ((float)(el / 900.0) + i / 4f) % 1.0f;
            int a = Math.Max(0, Math.Min(255, (int)(Math.Sin(p * Math.PI) * 235f)));
            if (a < 15) continue;
            float rOut = (9f + 3.5f * (float)Math.Sin(tickN * 0.45 + i)) * s;
            float sx = cx + offsets[i][0] * s;
            float sy = topY + offsets[i][1] * s - p * 18f * s;
            using (GraphicsPath sp = MakeStarPath(sx, sy, rOut, rOut * 0.30f, 4))
            using (SolidBrush sb = new SolidBrush(Color.FromArgb(a, 255, 224, 72)))
            using (Pen spen = new Pen(Color.FromArgb(a, 255, 255, 255), 1.4f * dpiScale))
            {
                g.FillPath(sb, sp);
                g.DrawPath(spen, sp);
            }
        }
    }

    void DrawThunderEffects(Graphics g, float cx, float topY)
    {
        float s = sc;
        int phase = (tickN / 3) % 4;
        for (int sideIdx = 0; sideIdx < 2; sideIdx++)
        {
            if ((phase + sideIdx) % 2 == 1 && (tickN % 6) < 2) continue;
            float dir = (sideIdx == 0) ? -1f : 1f;
            float bx = cx + dir * (48f + (phase % 2) * 8f) * s;
            float by = topY + (20f + sideIdx * 12f) * s;
            PointF[] bolt = new PointF[] {
                new PointF(bx, by),
                new PointF(bx + dir * 12f * s, by + 18f * s),
                new PointF(bx - dir * 3f * s, by + 20f * s),
                new PointF(bx + dir * 10f * s, by + 44f * s),
                new PointF(bx - dir * 2f * s, by + 26f * s),
                new PointF(bx - dir * 12f * s, by + 24f * s)
            };
            using (GraphicsPath gp = new GraphicsPath())
            using (SolidBrush fb = new SolidBrush(Color.FromArgb(245, 255, 232, 72)))
            using (Pen op = new Pen(Color.FromArgb(245, 56, 178, 255), 2.0f * dpiScale))
            {
                gp.AddPolygon(bolt);
                g.FillPath(fb, gp);
                g.DrawPath(op, gp);
            }
        }
    }

    void DrawNaijiMusicAccents(Graphics g, float cx, float topY)
    {
        double el = Elapsed();
        float s = sc;
        DrawFloatingNotes(g, cx, topY);

        // 右侧弹跳小篮球
        float bouncePhase = (float)Math.Abs(Math.Sin(el * 0.011));
        float br = 12.5f * s;
        float bx = cx + 52f * s;
        float by = topY + FROG - br - 6f * s - bouncePhase * 34f * s;
        using (SolidBrush bb = new SolidBrush(Color.FromArgb(245, 232, 114, 34)))
        using (Pen bp = new Pen(Color.FromArgb(245, 58, 32, 16), 1.6f * dpiScale))
        {
            g.FillEllipse(bb, bx - br, by - br, br * 2f, br * 2f);
            g.DrawEllipse(bp, bx - br, by - br, br * 2f, br * 2f);
            g.DrawLine(bp, bx - br * 0.92f, by, bx + br * 0.92f, by);
            g.DrawLine(bp, bx, by - br * 0.92f, bx, by + br * 0.92f);
            g.DrawArc(bp, bx - br * 1.15f, by - br * 0.7f, br * 0.95f, br * 1.4f, -65f, 130f);
            g.DrawArc(bp, bx + br * 0.2f, by - br * 0.7f, br * 0.95f, br * 1.4f, 115f, 130f);
        }
    }

    void DrawMiniEffects(Graphics g, float cx, float topY, float drawW)
    {
        double el = Elapsed();
        float s = sc;
        if (st == St.Flip && el >= 220 && el < 920)
        {
            float u = (float)((el - 220.0) / 700.0);
            float baseY = topY + 28f * s;
            float[][] stars = new float[][] {
                new float[] { -48f, 20f }, new float[] { 46f, 24f },
                new float[] { -30f, -18f }, new float[] { 34f, -14f }
            };
            for (int i = 0; i < 4; i++)
            {
                float alphaR = (float)Math.Sin(u * Math.PI);
                int a = Math.Max(0, Math.Min(255, (int)(alphaR * 235f)));
                if (a < 15) continue;
                float rOut = (11f + 3f * (float)Math.Sin(tickN * 0.4 + i)) * s;
                float sx = cx + stars[i][0] * s;
                float sy = baseY + stars[i][1] * s + u * 24f * s;
                using (GraphicsPath sp = MakeStarPath(sx, sy, rOut, rOut * 0.28f, 4))
                using (SolidBrush sb = new SolidBrush(Color.FromArgb(a, 255, 224, 72)))
                using (Pen spen = new Pen(Color.FromArgb(a, 255, 255, 255), 1.5f * dpiScale))
                {
                    g.FillPath(sb, sp);
                    g.DrawPath(spen, sp);
                }
            }
        }
        else if (st == St.Love)
        {
            for (int i = 0; i < 6; i++)
            {
                float p = ((float)(el / 1200.0) + i / 6f) % 1.0f;
                float alphaR = (p < 0.18f) ? (p / 0.18f) : (1f - p);
                int a = Math.Max(0, Math.Min(255, (int)(alphaR * 240f)));
                if (a < 15) continue;
                float side = (i % 2 == 0 ? -1f : 1f) * (20f + (i % 3) * 14f) * s;
                float hx = cx + side + (float)Math.Sin(p * 6.283f + i) * 9f * s;
                float hy = topY + 26f * s - p * 68f * s;
                float hsz = (12f + 4f * (i % 2)) * s;
                using (GraphicsPath hp = MakeHeartPath(hx, hy, hsz))
                using (SolidBrush hb = new SolidBrush(Color.FromArgb(a, 245, 86, 128)))
                using (Pen hpen = new Pen(Color.FromArgb(a, 255, 255, 255), 1.8f * dpiScale))
                {
                    g.FillPath(hb, hp);
                    g.DrawPath(hpen, hp);
                }
            }
        }
        else if (st == St.Dizzy)
        {
            double spinDur = dizzySkipSpin ? 0.0 : 1050.0;
            if (el < spinDur) return;
            for (int i = 0; i < 3; i++)
            {
                double ang = el * 0.008 + i * (Math.PI * 2.0 / 3.0);
                float sx = cx + (float)Math.Cos(ang) * 44f * s;
                float sy = topY + 12f * s + (float)Math.Sin(ang) * 11f * s;
                float rOut = 9.5f * s;
                using (GraphicsPath sp = MakeStarPath(sx, sy, rOut, rOut * 0.45f, 5))
                using (SolidBrush sb = new SolidBrush(Color.FromArgb(245, 255, 212, 56)))
                using (Pen spen = new Pen(Color.FromArgb(245, 255, 255, 255), 1.6f * dpiScale))
                {
                    g.FillPath(sb, sp);
                    g.DrawPath(spen, sp);
                }
            }
        }
    }

    static GraphicsPath MakeStarPath(float cx, float cy, float rOut, float rIn, int points)
    {
        GraphicsPath gp = new GraphicsPath();
        PointF[] pts = new PointF[points * 2];
        for (int i = 0; i < points * 2; i++)
        {
            double ang = i * Math.PI / points - Math.PI / 2.0;
            float r = (i % 2 == 0) ? rOut : rIn;
            pts[i] = new PointF(cx + (float)Math.Cos(ang) * r, cy + (float)Math.Sin(ang) * r);
        }
        gp.AddPolygon(pts);
        return gp;
    }

    static GraphicsPath MakeHeartPath(float cx, float cy, float size)
    {
        GraphicsPath gp = new GraphicsPath();
        float w = size, h = size * 0.92f;
        gp.AddBezier(cx, cy - h * 0.18f, cx - w * 0.45f, cy - h * 0.65f, cx - w * 0.72f, cy + h * 0.05f, cx, cy + h * 0.48f);
        gp.AddBezier(cx, cy + h * 0.48f, cx + w * 0.72f, cy + h * 0.05f, cx + w * 0.45f, cy - h * 0.65f, cx, cy - h * 0.18f);
        gp.CloseFigure();
        return gp;
    }

    void DrawSnackArc(Graphics g)
    {
        double el = Elapsed();
        if (el >= 520) return;
        float t = (float)(el / 520.0);
        float x0 = W * 0.14f, y0 = frogTop - 20f * sc;
        float x1 = W / 2f + 0.06f * FROG, y1 = frogTop + 0.22f * FROG;
        float sx = x0 + (x1 - x0) * t;
        float sy = y0 + (y1 - y0) * t - (float)Math.Sin(t * Math.PI) * 52f * sc;
        float sz = (34f - 12f * t) * sc;
        GraphicsState gs = g.Save();
        g.TranslateTransform(sx, sy);
        g.RotateTransform(t * 280f);
        if (activeRole == "naishu")
        {
            // 金黄小奶酪三角
            PointF[] tri = new PointF[] { new PointF(-sz * 0.5f, sz * 0.35f), new PointF(sz * 0.5f, sz * 0.25f), new PointF(-sz * 0.1f, -sz * 0.45f) };
            using (SolidBrush cb = new SolidBrush(Color.FromArgb(255, 212, 68))) g.FillPolygon(cb, tri);
            using (Pen cp = new Pen(Color.FromArgb(196, 132, 24), 2f * dpiScale)) g.DrawPolygon(cp, tri);
            using (SolidBrush hb = new SolidBrush(Color.FromArgb(230, 165, 35)))
            {
                g.FillEllipse(hb, -sz * 0.18f, -sz * 0.08f, sz * 0.16f, sz * 0.16f);
                g.FillEllipse(hb, sz * 0.08f, sz * 0.06f, sz * 0.12f, sz * 0.12f);
            }
        }
        else
        {
            // 香脆小饼干圆块
            RectangleF br = new RectangleF(-sz * 0.45f, -sz * 0.45f, sz * 0.9f, sz * 0.9f);
            using (SolidBrush bb = new SolidBrush(Color.FromArgb(236, 178, 92))) g.FillEllipse(bb, br);
            using (Pen bp = new Pen(Color.FromArgb(156, 98, 36), 2f * dpiScale)) g.DrawEllipse(bp, br);
            using (SolidBrush cb = new SolidBrush(Color.FromArgb(110, 62, 24)))
            {
                g.FillEllipse(cb, -sz * 0.2f, -sz * 0.15f, sz * 0.13f, sz * 0.13f);
                g.FillEllipse(cb, sz * 0.08f, sz * 0.05f, sz * 0.13f, sz * 0.13f);
                g.FillEllipse(cb, -sz * 0.04f, sz * 0.16f, sz * 0.11f, sz * 0.11f);
            }
        }
        g.Restore(gs);
    }

    void DrawRoleImage(Graphics g, Image img, RectangleF dst)
    {
        if (activeRole == "naifen" && naifenAttrs != null)
        {
            PointF[] pts = new PointF[] { new PointF(dst.Left, dst.Top), new PointF(dst.Right, dst.Top), new PointF(dst.Left, dst.Bottom) };
            g.DrawImage(img, pts, new RectangleF(0, 0, img.Width, img.Height), GraphicsUnit.Pixel, naifenAttrs);
        }
        else
        {
            g.DrawImage(img, dst);
        }
    }

    Image SelectSimpleRoleFrame(Image idleImg, Image[] actImgs, Image waveOverride)
    {
        switch (st)
        {
            case St.Idle:
                if (isChasingMouse || (strollStepsLeft > 0 && !IsCursorOverFrog())) return actImgs[(tickN / 5) % actImgs.Length];
                return idleImg;
            case St.SummonWalk:
            case St.RunAway:
            case St.Dance:
            case St.HandDance:
            case St.FeedCheer:
            case St.Clap:
            case St.Laugh:
            case St.Throw:
            case St.Eat:
            case St.Deleting:
            case St.Chew:
            case St.Burp:
            case St.Snack:
            case St.Flip:
            case St.SeqAngry:
            case St.SeqPhone:
            case St.ThunderLaugh:
                return actImgs[(tickN / 5) % actImgs.Length];
            case St.SummonGreet:
                return (waveOverride != null && Elapsed() < 260) ? waveOverride : actImgs[((int)(Elapsed() / 130)) % actImgs.Length];
            case St.Wave:
            case St.Peace:
            case St.Love:
                return (waveOverride != null) ? waveOverride : actImgs[(tickN / 5) % actImgs.Length];
            case St.Think:
            case St.Dialog:
            case St.Confirm:
                return (waveOverride != null) ? waveOverride : idleImg;
            case St.Dizzy:
                return (dizzySkipSpin || Elapsed() >= 1050.0) ? idleImg : actImgs[(tickN / 4) % actImgs.Length];
            default:
                return idleImg;
        }
    }

    Image MapImageForActiveRole(Image rawImg, ref bool drawEyes, bool flipX)
    {
        if (activeRole == "naiwa" || activeRole == "naifen") return rawImg;

        if (activeRole == "naishu")
        {
            drawEyes = false;
            return SelectSimpleRoleFrame(imgNaishuIdle, imgNaishuActs, imgNaishuHello);
        }
        if (activeRole == "naigou")
        {
            drawEyes = false;
            return SelectSimpleRoleFrame(imgNaigouIdle, imgNaigouActs, null);
        }
        if (activeRole == "naidan")
        {
            drawEyes = false;
            return SelectSimpleRoleFrame(imgNaidanIdle, imgNaidanActs, null);
        }
        if (activeRole == "naiji")
        {
            drawEyes = false;
            return SelectSimpleRoleFrame(imgNaijiIdle, imgNaijiActs, null);
        }

        if (activeRole.StartsWith("custom:"))
        {
            string cname = activeRole.Substring("custom:".Length);
            CustomRoleSet crs;
            if (customRoles.TryGetValue(cname, out crs))
            {
                drawEyes = false;
                if (dragging && moved) return crs.Get("hold.png");
                switch (st)
                {
                    case St.Idle:
                        if (isChasingMouse || (strollStepsLeft > 0 && !IsCursorOverFrog())) return crs.Get("walk" + (((tickN / 4) % 8) + 1) + ".png");
                        if (isBlinking) return crs.Get("blink.png");
                        if (lookMode >= 1) return crs.Get("look_front.png");
                        return crs.Get("idle.png");
                    case St.SummonWalk:
                    case St.RunAway: return crs.Get("run" + (((tickN / 3) % 6) + 1) + ".png");
                    case St.Wave: return crs.Get("wave" + (((tickN / 5) % 4) + 1) + ".png");
                    case St.Clap: return crs.Get("clap" + (((tickN / 5) % 4) + 1) + ".png");
                    case St.Dance:
                    case St.HandDance:
                    case St.FeedCheer: return crs.Get("dance" + (((tickN / 4) % 6) + 1) + ".png");
                    case St.Laugh:
                    case St.Throw:
                    case St.ThunderLaugh: return crs.Get("laugh" + (((tickN / 4) % 6) + 1) + ".png");
                    case St.Rest: return crs.Get("rest.png");
                    case St.Sad:
                    case St.Cry:
                    case St.Dizzy:
                    case St.SeqAngry: return crs.Get("sad.png");
                    case St.SeqPhone: return (Elapsed() < 1800) ? crs.Get("look_front.png") : crs.Get("dance" + (((tickN / 4) % 6) + 1) + ".png");
                    case St.Confirm: return crs.Get("point.png");
                    case St.Peace: return crs.Get("peace.png");
                    case St.Flip: return crs.Get("hold.png");
                    case St.Love: return crs.Get("wave" + (((tickN / 5) % 4) + 1) + ".png");
                    default: return crs.Get("idle.png");
                }
            }
        }
        return rawImg;
    }

    void PlayRoleLaugh()
    {
        if (activeRole == "naishu" && sdNaishuVoice != null) { Play(sdNaishuVoice); return; }
        if (activeRole == "naigou" && sdNaigouVoice != null) { Play(sdNaigouVoice); return; }
        if (activeRole == "naidan" && sdNaidanVoice != null) { Play(sdNaidanVoice); return; }
        if (activeRole == "naiji" && sdNaijiVoice != null) { Play(sdNaijiVoice); return; }
        if (activeRole.StartsWith("custom:"))
        {
            CustomRoleSet crs;
            if (customRoles.TryGetValue(activeRole.Substring("custom:".Length), out crs) && crs.LaughSnd != null)
            {
                Play(crs.LaughSnd);
                return;
            }
        }
        Play(sdLaugh);
    }

    void PlayRoleGreet()
    {
        if (activeRole == "naishu" && sdNaishuVoice != null) { Play(sdNaishuVoice); return; }
        if (activeRole == "naigou" && sdNaigouVoice != null) { Play(sdNaigouVoice); return; }
        if (activeRole == "naidan" && sdNaidanVoice != null) { Play(sdNaidanVoice); return; }
        if (activeRole == "naiji" && sdNaijiVoice != null) { Play(sdNaijiVoice); return; }
        if (activeRole.StartsWith("custom:"))
        {
            CustomRoleSet crs;
            if (customRoles.TryGetValue(activeRole.Substring("custom:".Length), out crs) && crs.GreetSnd != null)
            {
                Play(crs.GreetSnd);
                return;
            }
        }
        Play(sdBaji);
    }

    string GetRoleStartupGreeting()
    {
        if (activeRole == "naifen")
            return "粉嫩嫩的奶粉报到！看哪个文件不顺眼，\n喂给我照样一口闷掉！";
        if (activeRole == "naishu")
            return "Hello～奶鼠上线啦！\n点我 Q 弹 / 喂我芝士或废文件吧～";
        if (activeRole == "naigou")
            return "汪汪！奶狗报到！\n桌上有废文件的话随时交给我啃掉～";
        if (activeRole == "naidan")
            return "安迪～奶蛋咕噜噜滚出来啦！\n喂我废文件或小零食陪你摸鱼～";
        if (activeRole == "naiji")
            return "咯咯哒！奶鸡元气报到！\n有不要的文件快丢给我清理掉吧～";
        return "本蛙上线！专业吞并废文件～\n点我 Q 弹 / 摸头比耶，右键可切换奶娃家族角色！";
    }

    string GetRandomIdleLine()
    {
        if (activeRole == "naifen") return NaifenIdleLines[rng.Next(NaifenIdleLines.Length)];
        if (activeRole == "naishu") return NaishuIdleLines[rng.Next(NaishuIdleLines.Length)];
        if (activeRole == "naigou") return NaigouIdleLines[rng.Next(NaigouIdleLines.Length)];
        if (activeRole == "naidan") return NaidanIdleLines[rng.Next(NaidanIdleLines.Length)];
        if (activeRole == "naiji") return NaijiIdleLines[rng.Next(NaijiIdleLines.Length)];
        return IdleLines[rng.Next(IdleLines.Length)];
    }

    void AddRoleMenuItem(ToolStripMenuItem parent, string label, string roleKey)
    {
        ToolStripMenuItem item = new ToolStripMenuItem(label);
        item.Checked = (activeRole == roleKey);
        item.Click += delegate
        {
            activeRole = roleKey;
            SaveSettings();
            PlayRoleGreet();
            ShowFromTray();
            SetState(St.Wave);
            ShowTempBubble("切换完成！" + GetRoleStartupGreeting().Split('\n')[0], 2400, true);
            Render();
        };
        parent.DropDownItems.Add(item);
    }

    static string CustomCharactersDir()
    {
        return Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "characters");
    }

    void EnsureCharactersDirReadme()
    {
        try
        {
            string dir = CustomCharactersDir();
            if (!Directory.Exists(dir)) Directory.CreateDirectory(dir);
            string readme = Path.Combine(dir, "README.txt");
            if (!File.Exists(readme))
            {
                File.WriteAllText(readme,
                    "在此文件夹下新建子文件夹（例如：奶豆 或 奶粉），放入透明 PNG 即可在菜单「切换家族角色」中使用！\r\n" +
                    "必需文件：idle.png\r\n" +
                    "可选文件：blink.png, look_front.png, walk1.png..walk8.png, run1.png..run6.png, wave1.png..wave4.png, laugh1.png..laugh6.png, sad.png, rest.png, point.png, peace.png\r\n",
                    Encoding.UTF8);
            }
        }
        catch { }
    }

    void RefreshCustomRoles()
    {
        try
        {
            string dir = CustomCharactersDir();
            if (!Directory.Exists(dir)) return;
            foreach (string sub in Directory.GetDirectories(dir))
            {
                string name = Path.GetFileName(sub);
                if (string.IsNullOrEmpty(name) || customRoles.ContainsKey(name)) continue;
                string idlePath = Path.Combine(sub, "idle.png");
                if (!File.Exists(idlePath)) continue;
                CustomRoleSet crs = new CustomRoleSet();
                crs.Name = name;
                foreach (string f in Directory.GetFiles(sub, "*.png"))
                {
                    try
                    {
                        using (Image tmp = Image.FromFile(f))
                            crs.Frames[Path.GetFileName(f)] = new Bitmap(tmp);
                    }
                    catch { }
                }
                if (crs.Frames.ContainsKey("idle.png"))
                    customRoles[name] = crs;
                else
                    crs.DisposeAll();
            }
        }
        catch { }
    }

    void OpenCustomCharactersFolder()
    {
        EnsureCharactersDirReadme();
        try { Process.Start("explorer.exe", CustomCharactersDir()); } catch { }
    }

    bool StepChaseMouse()
    {
        Point cur = Cursor.Position;
        float bodyCx = x + W / 2f;
        float bodyCy = y + frogTop + FROG * 0.48f;
        float dx = cur.X - bodyCx;
        float dy = cur.Y - bodyCy;
        double dist = Math.Sqrt(dx * dx + dy * dy);
        if (dist < FROG * 0.60) return false;
        double speed = Math.Min(24.0 * sc, Math.Max(15.5 * sc, dist * 0.14));
        if (speed > dist) speed = dist;
        facingRight = (dx >= 0);
        int nx = x + (int)Math.Round(dx / dist * speed);
        int ny = y + (int)Math.Round(dy / dist * speed);
        Point clamped = ClampOrigin(nx, ny);
        x = clamped.X;
        y = clamped.Y;
        Location = new Point(x, y);
        return true;
    }

    void CheckHealthReminders()
    {
        long now = clock.ElapsedMilliseconds;
        if (pomodoroEndMs > 0 && now >= pomodoroEndMs)
        {
            pomodoroEndMs = -1;
            ShowFromTray();
            SetState(St.Wave);
            PlayRoleGreet();
            ShowTempBubble("⏰ 25 分钟番茄钟到啦！快起来伸个懒腰，别卷坏了～", 4500, true);
            Render();
            return;
        }
        if (waterReminderEnabled && nextWaterReminderMs > 0 && now >= nextWaterReminderMs)
        {
            nextWaterReminderMs = now + 45L * 60L * 1000L;
            ShowFromTray();
            SetState(St.Wave);
            PlayRoleGreet();
            ShowTempBubble("💧 久坐提醒：已经工作 45 分钟啦！喝口水歇一会儿～", 4500, true);
            Render();
        }
    }

    static long EstimateTargetBytes(string fullPath)
    {
        try
        {
            if (File.Exists(fullPath)) return new FileInfo(fullPath).Length;
            if (Directory.Exists(fullPath))
            {
                long sum = 0;
                int count = 0;
                foreach (string f in Directory.GetFiles(fullPath, "*", SearchOption.AllDirectories))
                {
                    sum += new FileInfo(f).Length;
                    if (++count >= 300) break;
                }
                return sum;
            }
        }
        catch { }
        return 0;
    }

    void RecordFeedStats(long bytes)
    {
        string today = DateTime.Now.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
        if (statsDate != today)
        {
            statsDate = today;
            todayDeletedCount = 0;
        }
        todayDeletedCount++;
        totalDeletedCount++;
        if (bytes > 0) totalFreedBytes += bytes;
        SaveSettings();
    }

    string FormatStatsLabel()
    {
        string sizeStr;
        if (totalFreedBytes >= 1024L * 1024L * 1024L)
            sizeStr = (totalFreedBytes / (1024.0 * 1024.0 * 1024.0)).ToString("0.00", CultureInfo.InvariantCulture) + " GB";
        else if (totalFreedBytes >= 1024L * 1024L)
            sizeStr = (totalFreedBytes / (1024.0 * 1024.0)).ToString("0.1", CultureInfo.InvariantCulture) + " MB";
        else if (totalFreedBytes >= 1024L)
            sizeStr = (totalFreedBytes / 1024.0).ToString("0.0", CultureInfo.InvariantCulture) + " KB";
        else
            sizeStr = totalFreedBytes + " B";
        return "战绩：今" + todayDeletedCount + " 累计" + totalDeletedCount + " (" + sizeStr + ")";
    }

    void DrawSleepZzz(Graphics g, float sx, float sy)
    {
        float fs = dpiScale * Math.Max(0.85f, sizeScale);
        string[] chars = new string[] { "Z", "z", "Z" };
        for (int i = 0; i < 3; i++)
        {
            float p = ((tickN * 0.022f) + i * 0.333f) % 1.0f;
            float px = sx + i * 9f * fs + (float)Math.Sin(p * 6.283f + i) * 7f * fs;
            float py = sy - p * 56f * fs;
            float alphaRatio = (p < 0.2f) ? (p / 0.2f) : ((p > 0.72f) ? (1f - p) / 0.28f : 1f);
            int alpha = Math.Max(0, Math.Min(255, (int)(alphaRatio * 240f)));
            if (alpha < 12) continue;
            float emSize = (14f + 10f * p) * fs;
            using (GraphicsPath gp = new GraphicsPath())
            using (FontFamily ff = new FontFamily("Microsoft YaHei UI"))
            {
                gp.AddString(chars[i], ff, (int)FontStyle.Bold, emSize, new PointF(px, py), StringFormat.GenericDefault);
                using (Pen outline = new Pen(Color.FromArgb(alpha, 255, 255, 255), 3.2f * fs))
                {
                    outline.LineJoin = LineJoin.Round;
                    g.DrawPath(outline, gp);
                }
                using (SolidBrush fill = new SolidBrush(Color.FromArgb(alpha, 240, 152, 34)))
                    g.FillPath(fill, gp);
            }
        }
    }

    void DrawBodyAndEyes(Graphics g, Image img, RectangleF dst, bool drawEyes, float scaleX, float scaleY, bool flipX)
    {
        DrawRoleImage(g, img, dst);
        if (!drawEyes) return;

        RectangleF eyeBox = new RectangleF(
            dst.X + EYE_BOX_NORM.X * dst.Width,
            dst.Y + EYE_BOX_NORM.Y * dst.Height,
            EYE_BOX_NORM.Width * dst.Width,
            EYE_BOX_NORM.Height * dst.Height
        );
        float pw = PUPIL_SIZE_NORM.Width * dst.Width;
        float ph = PUPIL_SIZE_NORM.Height * dst.Height;
        float ex = flipX ? -eyeOffset.X : eyeOffset.X;
        float pcx = dst.X + PUPIL_CENTER_NORM.X * dst.Width + ex * scaleX;
        float pcy = dst.Y + PUPIL_CENTER_NORM.Y * dst.Height + eyeOffset.Y * scaleY;
        RectangleF pupilRect = new RectangleF(pcx - pw / 2f, pcy - ph / 2f, pw, ph);

        GraphicsState gs = g.Save();
        using (GraphicsPath clipPath = new GraphicsPath())
        {
            clipPath.AddEllipse(eyeBox);
            g.SetClip(clipPath, CombineMode.Intersect);
            g.DrawImage(imgEyePupil, pupilRect);
        }
        g.Restore(gs);
    }

    void DrawConfirmOrBubble(Graphics g)
    {
        btnRects.Clear();
        if (st == St.Confirm && confirmTitle.Length > 0)
        {
            DrawVideoConfirmCard(g);
            return;
        }
        if (bubbleText == null || bubbleText.Length == 0) return;

        float fs = dpiScale * Math.Max(0.85f, sizeScale);
        float maxw = W * 0.78f - 30f * fs;
        List<string> lines = Wrap(g, bubbleText, fBody, maxw);
        float lh = fBody.GetHeight(g) * 1.05f;
        float tw = 0f;
        foreach (string l in lines)
        {
            float w2 = g.MeasureString(l, fBody).Width;
            if (w2 > tw) tw = w2;
        }
        float padx = 17f * fs, pady = 13f * fs;
        float bw = tw + padx * 2f;
        float bh = lh * lines.Count + pady * 2f;

        float bottom = frogTop - 4f * fs;
        float top = Math.Max(4f, bottom - bh);
        float left = (W - bw) / 2f;
        RectangleF r = new RectangleF(left, top, bw, bh);

        PointF[] tail = new PointF[] {
            new PointF(W / 2f - 11f * fs, bottom - 8f * fs),
            new PointF(W / 2f + 11f * fs, bottom - 8f * fs),
            new PointF(W / 2f, bottom + 14f * fs)
        };
        using (GraphicsPath tr = new GraphicsPath())
        {
            tr.AddPolygon(tail);
            using (SolidBrush b = new SolidBrush(Color.White)) g.FillPath(b, tr);
        }

        using (GraphicsPath p = RoundRect(r, 16f * fs))
        {
            using (SolidBrush b = new SolidBrush(Color.White)) g.FillPath(b, p);
            using (Pen pen = new Pen(BUBBLE_BORDER, 2f * dpiScale)) g.DrawPath(pen, p);
        }

        float textTop = top + pady;
        using (SolidBrush tb = new SolidBrush(TEXT_TITLE))
        {
            for (int i = 0; i < lines.Count; i++)
            {
                float y2 = textTop + i * lh;
                g.DrawString(lines[i], fBody, tb,
                    new RectangleF(left + padx, y2, bw - padx * 2f, lh), centerFmt);
            }
        }
    }

    void DrawVideoConfirmCard(Graphics g)
    {
        float fs = dpiScale * Math.Max(0.85f, sizeScale);
        SizeF titleSize = g.MeasureString(confirmTitle, fTitle);
        SizeF subSize = g.MeasureString(confirmSubtitle, fSub);

        float btnW = 104f * fs;
        float btnH = 36f * fs;
        float gap = 12f * fs;
        float padx = 20f * fs;
        float pady = 16f * fs;

        float contentW = Math.Max(btnW * 2f + gap, Math.Max(titleSize.Width, subSize.Width));
        float bw = contentW + padx * 2f;
        float bh = pady + titleSize.Height + 6f * fs + subSize.Height + 14f * fs + btnH + pady;

        float bottom = frogTop - 6f * fs;
        float top = Math.Max(6f, bottom - bh);
        float shift = pointCardOnLeft ? -28f * fs : 28f * fs;
        float left = Math.Max(6f, Math.Min(W - bw - 6f, (W - bw) / 2f + shift));
        RectangleF cardRect = new RectangleF(left, top, bw, bh);
        RectangleF shadowRect = new RectangleF(left, top + 3f * fs, bw, bh);

        using (GraphicsPath sp = RoundRect(shadowRect, 18f * fs))
        using (SolidBrush sb = new SolidBrush(CARD_SHADOW))
            g.FillPath(sb, sp);

        using (GraphicsPath cp = RoundRect(cardRect, 18f * fs))
        {
            using (SolidBrush b = new SolidBrush(Color.White)) g.FillPath(b, cp);
            using (Pen pen = new Pen(CARD_BORDER, 1.5f * dpiScale)) g.DrawPath(pen, cp);
        }

        float curY = top + pady;
        using (SolidBrush tb = new SolidBrush(TEXT_TITLE))
            g.DrawString(confirmTitle, fTitle, tb, new RectangleF(left + padx, curY, contentW, titleSize.Height), centerFmt);
        curY += titleSize.Height + 6f * fs;

        using (SolidBrush sb2 = new SolidBrush(TEXT_SUB))
            g.DrawString(confirmSubtitle, fSub, sb2, new RectangleF(left + padx, curY, contentW, subSize.Height), centerFmt);
        curY += subSize.Height + 14f * fs;

        float totalBtnW = btnW * 2f + gap;
        float bx = left + (bw - totalBtnW) / 2f;
        string[] labels = new string[] { "是的就选它", "不对，搞错了" };
        Color[] bgs = new Color[] { BTN_YES, BTN_NO };
        Color[] fgs = new Color[] { Color.White, BTN_NO_TEXT };

        for (int i = 0; i < 2; i++)
        {
            RectangleF br = new RectangleF(bx, curY, btnW, btnH);
            btnRects.Add(br);
            using (GraphicsPath bp = RoundRect(br, 10f * fs))
            using (SolidBrush bb = new SolidBrush(bgs[i]))
                g.FillPath(bb, bp);
            using (SolidBrush fb = new SolidBrush(fgs[i]))
                g.DrawString(labels[i], fBtn, fb, br, centerFmt);
            bx += btnW + gap;
        }
    }

    void DrawCard(Graphics g)
    {
        if (st == St.Confirm && !pointingAtDesktopIcon)
        {
            float bob = (float)Math.Sin(tickN * 0.16) * 3f * sc;
            float cxC = W / 2f + (pointCardOnLeft ? -0.34f : 0.34f) * FROG;
            float cyC = frogTop + 0.48f * FROG + bob;
            float szC = 54f * sc;
            RectangleF rc = new RectangleF(cxC - szC / 2f, cyC - szC / 2f, szC, szC);
            if (targetIcon != null)
            {
                g.DrawImage(targetIcon, rc);
            }
            else
            {
                using (GraphicsPath pc = RoundRect(rc, 9f * sc))
                {
                    using (SolidBrush bc = new SolidBrush(Color.White)) g.FillPath(bc, pc);
                    using (Pen penc = new Pen(BUBBLE_BORDER, 2f * dpiScale)) g.DrawPath(penc, pc);
                }
            }
            return;
        }
        if (st == St.Chew)
        {
            double elC = Elapsed();
            if (elC >= 840) return;
            float mx = W / 2f + 0.07f * FROG;
            float my = frogTop + 0.24f * FROG;
            float pt = (float)((elC / 240.0) % 1.0);
            float alphaR = 1f - pt;
            int a = Math.Max(0, Math.Min(255, (int)(alphaR * 230f)));
            using (SolidBrush cb = new SolidBrush(Color.FromArgb(a, 244, 198, 92)))
            {
                float[][] offs = new float[][] {
                    new float[] { -14f, -6f }, new float[] { 15f, -5f },
                    new float[] { -10f, 8f },  new float[] { 12f, 9f }
                };
                for (int i = 0; i < 4; i++)
                {
                    float cx3 = mx + offs[i][0] * (0.4f + 0.8f * pt) * sc;
                    float cy3 = my + offs[i][1] * (0.4f + 0.8f * pt) * sc + pt * pt * 8f * sc;
                    float cr = (4.2f - 1.8f * pt) * sc;
                    g.FillEllipse(cb, cx3 - cr / 2f, cy3 - cr / 2f, cr, cr);
                }
            }
            return;
        }
        if (st != St.Eat) return;
        double el = Elapsed();
        if (el >= 1100) return;

        float xSide = W / 2f + (pointCardOnLeft ? -0.24f : 0.24f) * FROG;
        float ySide = frogTop + 0.50f * FROG;
        float xHold = W / 2f + 0.08f * FROG;
        float yHold = frogTop + 0.36f * FROG;
        float xMouth = W / 2f + 0.0961f * FROG;
        float yMouth = frogTop + 0.2190f * FROG;

        float cx2, cy2, s, spinDeg;
        if (el < 220)
        {
            float p = (float)(el / 220.0);
            cx2 = xSide;
            cy2 = ySide;
            s = (38f + 38f * p) * sc;
            spinDeg = (1f - p) * -12f;
        }
        else if (el < 500)
        {
            float p = (float)((el - 220.0) / 280.0);
            float ease = p * p * (3f - 2f * p);
            cx2 = xSide + (xHold - xSide) * ease;
            cy2 = ySide + (yHold - ySide) * ease - (float)Math.Sin(p * Math.PI) * 16f * sc;
            s = (76f - 6f * ease) * sc;
            spinDeg = (float)Math.Sin(p * Math.PI * 2.0) * 8f;
        }
        else
        {
            float u = Math.Min(1f, (float)((el - 500.0) / 600.0));
            cx2 = xHold + (xMouth - xHold) * u;
            cy2 = yHold + (yMouth - yHold) * (u * u) - (float)Math.Sin(u * Math.PI) * 28f * sc;
            s = Math.Max(4f, 70f * sc * (1f - 0.88f * u));
            spinDeg = u * 220f;
        }

        GraphicsState gs = g.Save();
        g.TranslateTransform(cx2, cy2);
        g.RotateTransform(spinDeg);

        RectangleF r = new RectangleF(-s / 2f, -s / 2f, s, s);
        if (targetIcon != null)
        {
            g.DrawImage(targetIcon, r);
        }
        else
        {
            using (GraphicsPath p = RoundRect(r, 9f * sc))
            {
                using (SolidBrush b = new SolidBrush(Color.White)) g.FillPath(b, p);
                using (Pen pen = new Pen(BUBBLE_BORDER, 2f * dpiScale)) g.DrawPath(pen, p);
            }
        }
        g.Restore(gs);
    }

    List<string> Wrap(Graphics g, string text, Font f, float maxw)
    {
        List<string> outl = new List<string>();
        foreach (string para in text.Split('\n'))
        {
            string line = "";
            foreach (char ch in para.ToCharArray())
            {
                string t = line + ch;
                if (g.MeasureString(t, f).Width > maxw && line.Length > 0)
                {
                    outl.Add(line);
                    line = ch.ToString();
                }
                else line = t;
            }
            outl.Add(line);
        }
        return outl;
    }

    static GraphicsPath RoundRect(RectangleF r, float rad)
    {
        GraphicsPath p = new GraphicsPath();
        float d = rad * 2f;
        if (d > r.Width) d = r.Width;
        if (d > r.Height) d = r.Height;
        p.AddArc(r.X, r.Y, d, d, 180f, 90f);
        p.AddArc(r.Right - d, r.Y, d, d, 270f, 90f);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0f, 90f);
        p.AddArc(r.X, r.Bottom - d, d, d, 90f, 90f);
        p.CloseFigure();
        return p;
    }

    void UpdateLayer(Bitmap bmp)
    {
        IntPtr hdcScreen = IntPtr.Zero;
        IntPtr hdcMem = IntPtr.Zero;
        IntPtr hBmp = IntPtr.Zero;
        IntPtr old = IntPtr.Zero;
        try
        {
            hdcScreen = Nat.GetDC(IntPtr.Zero);
            hdcMem = Nat.CreateCompatibleDC(hdcScreen);
            hBmp = bmp.GetHbitmap(Color.FromArgb(0));
            old = Nat.SelectObject(hdcMem, hBmp);

            Nat.POINT ptDst = new Nat.POINT(x, y);
            Nat.SIZE size = new Nat.SIZE(bmp.Width, bmp.Height);
            Nat.POINT ptSrc = new Nat.POINT(0, 0);
            Nat.BLENDFUNCTION bf = new Nat.BLENDFUNCTION();
            bf.BlendOp = 0;
            bf.BlendFlags = 0;
            bf.SourceConstantAlpha = 255;
            bf.AlphaFormat = 1;

            Nat.UpdateLayeredWindow(Handle, hdcScreen, ref ptDst, ref size, hdcMem, ref ptSrc, 0, ref bf, Nat.ULW_ALPHA);
        }
        finally
        {
            if (old != IntPtr.Zero && hdcMem != IntPtr.Zero) Nat.SelectObject(hdcMem, old);
            if (hBmp != IntPtr.Zero) Nat.DeleteObject(hBmp);
            if (hdcMem != IntPtr.Zero) Nat.DeleteDC(hdcMem);
            if (hdcScreen != IntPtr.Zero) Nat.ReleaseDC(IntPtr.Zero, hdcScreen);
        }
    }
}

static class Program
{
    [STAThread]
    static void Main(string[] args)
    {
        bool createdNew;
        using (Mutex mutex = new Mutex(true, @"Local\NaiwaFileDeleter_SingleInstance_v1", out createdNew))
        {
            if (!createdNew)
            {
                List<string> files = Pet.ExtractFileArgs(args);
                string payload = "__SHOW__";
                if (files.Count >= 1)
                {
                    string resolved = Pet.TryResolveFullPath(files[0]);
                    payload = "__FEED__|" + (resolved ?? files[0]);
                }
                try
                {
                    using (NamedPipeClientStream cli = new NamedPipeClientStream(".", Pet.PipeName, PipeDirection.Out))
                    {
                        cli.Connect(1500);
                        using (StreamWriter wr = new StreamWriter(cli, Encoding.UTF8))
                        {
                            wr.WriteLine(payload);
                            wr.Flush();
                        }
                    }
                }
                catch { }
                return;
            }

            try
            {
                if (!Nat.SetProcessDpiAwarenessContext(new IntPtr(-4))) Nat.SetProcessDPIAware();
            }
            catch (Exception)
            {
                try { Nat.SetProcessDPIAware(); } catch { }
            }
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new Pet(args));
        }
    }
}
