// 奶蛙文件删除器 & 桌面宠物 —— Windows 原生版本（C# 5 / WinForms 逐像素透明窗口 + 托盘 + 右键文件喂食）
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

    public const int GWL_EXSTYLE = -20;
    public const int WS_EX_LAYERED = 0x00080000;
    public const int WS_EX_TOOLWINDOW = 0x00000080;
    public const int ULW_ALPHA = 2;

    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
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

    [ComImport, Guid("947aab5f-0a5c-4c13-b4d6-4bf7836fc9f8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IFileOperation
    {
        uint Advise(IntPtr pfops, out uint pdwCookie);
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
        WinFileId current = GetFileIdentity(fullPath);
        if (!current.SameAs(expectedId))
        {
            identityChanged = true;
            return false;
        }
        IFileOperation op = null;
        IShellItem item = null;
        try
        {
            Guid clsid = new Guid("3ad05575-8857-4850-9277-11b85bdb8e09");
            Guid iidShellItem = new Guid("43826d1e-e718-42ee-bc55-a1e261c37bfe");
            Type t = Type.GetTypeFromCLSID(clsid);
            op = (IFileOperation)Activator.CreateInstance(t);
            op.SetOperationFlags(0x00080000u | 0x0040u | 0x0010u | 0x0004u | 0x0400u);
            SHCreateItemFromParsingName(fullPath, IntPtr.Zero, ref iidShellItem, out item);
            op.DeleteItem(item, IntPtr.Zero);
            op.PerformOperations();
            if (op.GetAnyOperationsAborted()) return false;
            return !GetFileIdentity(fullPath).Valid;
        }
        catch
        {
            return false;
        }
        finally
        {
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
}

enum St { Idle, Dialog, Confirm, Eat, Deleting, Chew, Laugh, Rest, Sad, Peek, Throw }

class Pet : Form
{
    const float BASE_FROG = 300f;
    public const string PipeName = "NaiwaFileDeleterPipe_v1";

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
    Bitmap[] imgLaughs = new Bitmap[6];
    Bitmap[] imgWalks = new Bitmap[8];
    SoundPlayer sdBaji, sdGulp, sdLaugh;
    Font fTitle, fBody, fSub, fBtn;
    StringFormat centerFmt;

    NotifyIcon notifyIcon;
    volatile bool pipeRunning = false;
    Thread pipeThread;

    System.Windows.Forms.Timer timer;
    System.Windows.Forms.Timer dblClickTimer;
    Stopwatch clock = Stopwatch.StartNew();
    long stateStartMs = 0;
    int tickN = 0;
    int pendingTick = -1;
    Action pendingAction = null;

    St st = St.Idle;
    string bubbleText = "";
    string confirmTitle = "";
    string confirmSubtitle = "";
    List<RectangleF> btnRects = new List<RectangleF>();

    bool dragging = false, moved = false;
    Point downScreen, downWin;

    float springPos = 0f, springVel = 0f;
    PointF eyeOffset = new PointF(0f, 0f);
    bool isBlinking = false;
    int blinkEndTick = 0;
    int nextBlinkTick = 140;
    List<long> recentClickMs = new List<long>();
    bool laughFromEating = false;
    Random rng = new Random();

    int strollStepsLeft = 0;
    int strollDir = 1;
    int nextStrollTick = 220;

    int chewN, rotIdx;
    double tvx, tvy;
    string targetPath = "";
    WinFileId confirmedId;
    Bitmap targetIcon = null;
    bool autoThrowAfterEat = false;
    bool autoStroll = true;
    string startupWarning = null;

    public Pet(string[] args)
    {
        Text = "奶蛙桌宠 & 文件删除器";
        FormBorderStyle = FormBorderStyle.None;
        ShowInTaskbar = false;
        TopMost = true;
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
        for (int i = 0; i < 6; i++)
            imgLaughs[i] = LoadImg("laugh" + (i + 1) + ".png");
        for (int i = 0; i < 8; i++)
            imgWalks[i] = LoadImg("walk" + (i + 1) + ".png");

        RebuildFonts();

        try
        {
            sdBaji = LoadSnd("baji.wav");
            sdGulp = LoadSnd("gulp.wav");
            sdLaugh = LoadSnd("laugh.wav");
        }
        catch { }

        if (args != null && args.Length > 1)
        {
            startupWarning = "一次只能吃一个文件哦～";
        }
        else if (args != null && args.Length == 1)
        {
            string full = TryResolveFullPath(args[0]);
            if (full != null && Nat.GetFileIdentity(full).Valid)
                targetPath = full;
            else
                startupWarning = "找不到这个文件：\n" + SafeShortName(args[0]);
        }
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
            DisposeTargetIcon();
            if (fTitle != null) { fTitle.Dispose(); fTitle = null; }
            if (fBody != null) { fBody.Dispose(); fBody = null; }
            if (fSub != null) { fSub.Dispose(); fSub = null; }
            if (fBtn != null) { fBtn.Dispose(); fBtn = null; }
            if (centerFmt != null) { centerFmt.Dispose(); centerFmt = null; }
            if (imgIdle != null) { imgIdle.Dispose(); imgIdle = null; }
            if (imgIdleNoPupil != null) { imgIdleNoPupil.Dispose(); imgIdleNoPupil = null; }
            if (imgEyePupil != null) { imgEyePupil.Dispose(); imgEyePupil = null; }
            if (imgBlink != null) { imgBlink.Dispose(); imgBlink = null; }
            if (imgChew != null) { imgChew.Dispose(); imgChew = null; }
            if (imgMouth != null) { imgMouth.Dispose(); imgMouth = null; }
            if (imgHold != null) { imgHold.Dispose(); imgHold = null; }
            if (imgSad != null) { imgSad.Dispose(); imgSad = null; }
            if (imgRest != null) { imgRest.Dispose(); imgRest = null; }
            if (imgPeek != null) { imgPeek.Dispose(); imgPeek = null; }
            for (int i = 0; i < imgLaughs.Length; i++)
            {
                if (imgLaughs[i] != null) { imgLaughs[i].Dispose(); imgLaughs[i] = null; }
            }
            for (int i = 0; i < imgWalks.Length; i++)
            {
                if (imgWalks[i] != null) { imgWalks[i].Dispose(); imgWalks[i] = null; }
            }
            if (sdBaji != null) { sdBaji.Dispose(); sdBaji = null; }
            if (sdGulp != null) { sdGulp.Dispose(); sdGulp = null; }
            if (sdLaugh != null) { sdLaugh.Dispose(); sdLaugh = null; }
        }
        base.Dispose(disposing);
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
            string p = SettingsFilePath();
            string dir = Path.GetDirectoryName(p);
            if (!Directory.Exists(dir)) Directory.CreateDirectory(dir);
            string[] lines = new string[] {
                "autoThrow=" + (autoThrowAfterEat ? "1" : "0"),
                "autoStroll=" + (autoStroll ? "1" : "0"),
                "sizeScale=" + sizeScale.ToString("0.00", CultureInfo.InvariantCulture)
            };
            File.WriteAllLines(p, lines);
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

    static void Play(SoundPlayer p) { if (p != null) { try { p.Play(); } catch { } } }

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
                        k.SetValue("", "喂给奶娃吃");
                        k.SetValue("Icon", "\"" + exe + "\",0");
                    }
                }
                using (RegistryKey cmd = Registry.CurrentUser.CreateSubKey(r + @"\command"))
                {
                    if (cmd != null)
                        cmd.SetValue("", "\"" + exe + "\" \"%1\"");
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

    void HandleExternalPipeMessage(string msg)
    {
        ShowFromTray();
        if (msg == "__SHOW__") return;
        string full = TryResolveFullPath(msg);
        if (full == null || !Nat.GetFileIdentity(full).Valid)
        {
            if (st == St.Idle) ShowTempBubble("找不到这个文件：\n" + SafeShortName(msg), 2400);
            return;
        }
        if (st == St.Rest || st == St.Peek || st == St.Sad)
        {
            SetState(St.Idle);
        }
        if (st == St.Idle)
        {
            bubbleText = "";
            ConfirmEat(full);
        }
    }

    void ShowFromTray()
    {
        if (!Visible)
        {
            Visible = true;
        }
        if (st == St.Peek)
        {
            UnpeekToIdle();
        }
        else if (st == St.Rest)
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
                    if (st == St.Rest || st == St.Peek || st == St.Sad) SetState(St.Idle);
                    if (st == St.Idle)
                    {
                        bubbleText = "";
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

        SetupTrayIcon();
        StartPipeServer();

        timer = new System.Windows.Forms.Timer();
        timer.Interval = 25;
        timer.Tick += OnTick;
        timer.Start();

        dblClickTimer = new System.Windows.Forms.Timer();
        dblClickTimer.Interval = Math.Min(350, Math.Max(220, SystemInformation.DoubleClickTime));
        dblClickTimer.Tick += delegate
        {
            dblClickTimer.Stop();
            if (st == St.Idle)
            {
                recentClickMs.Clear();
                AskFile();
            }
        };

        if (targetPath.Length > 0)
        {
            ConfirmEat(targetPath);
        }
        else if (startupWarning != null)
        {
            ShowTempBubble(startupWarning, 2600);
        }
        else
        {
            ShowTempBubble("点我 Q 弹 / 连点5下大笑\n双击、拖文件或右键文件喂我～", 4000);
        }
    }

    double Elapsed() { return (double)(clock.ElapsedMilliseconds - stateStartMs); }

    void SetState(St s)
    {
        if (dblClickTimer != null) dblClickTimer.Stop();
        st = s;
        stateStartMs = clock.ElapsedMilliseconds;
    }

    void Later(int ms, Action a)
    {
        pendingAction = a;
        pendingTick = tickN + (int)(ms / 25.0);
    }

    void ShowTempBubble(string text, int ms)
    {
        confirmTitle = "";
        confirmSubtitle = "";
        bubbleText = text;
        Render();
        Later(ms, ClearBubbleIfIdle);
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
    }

    // ---------------- 主循环 ----------------
    void OnTick(object sender, EventArgs e)
    {
        if (IsDisposed) return;
        tickN++;
        RunPending();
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

                if (!isBlinking && strollStepsLeft <= 0 && UpdateEyeTracking())
                    redraw = true;

                if (autoStroll && !dragging && bubbleText.Length == 0 && strollStepsLeft <= 0 && tickN >= nextStrollTick)
                {
                    strollStepsLeft = rng.Next(36, 72);
                    strollDir = (rng.Next(2) == 0) ? 1 : -1;
                    nextStrollTick = tickN + rng.Next(180, 340);
                }
                if (strollStepsLeft > 0 && !dragging)
                {
                    if (!IsCursorOverFrog())
                    {
                        StepStroll();
                        redraw = true;
                    }
                    else if (tickN % 2 == 0)
                    {
                        redraw = true;
                    }
                }
                else if (tickN % 2 == 0)
                {
                    redraw = true;
                }
                break;

            case St.Rest:
                if (tickN % 2 == 0) redraw = true;
                break;

            case St.Sad:
                if (Elapsed() > 1800)
                {
                    SetState(St.Idle);
                    bubbleText = "";
                    redraw = true;
                }
                break;

            case St.Peek:
                if (tickN % 4 == 0) redraw = true;
                break;

            case St.Dialog:
            case St.Confirm:
            case St.Deleting:
                break;

            case St.Eat:
                {
                    double el = Elapsed();
                    if (el > 380 && bubbleText.Length > 0) { bubbleText = ""; redraw = true; }
                    if (el <= 1050) redraw = true;
                    if (el >= 1050) { DoDelete(); return; }
                    break;
                }
            case St.Chew:
                {
                    double el = Elapsed();
                    chewN = (int)(el / 160.0);
                    redraw = true;
                    if (chewN >= 7) { GoLaugh(true); return; }
                    break;
                }
            case St.Laugh:
                redraw = true;
                if (Elapsed() > 2200)
                {
                    if (laughFromEating && autoThrowAfterEat)
                    {
                        GoThrow();
                    }
                    else
                    {
                        SetState(St.Idle);
                        DisposeTargetIcon();
                        if (laughFromEating)
                        {
                            ShowTempBubble("嗝～真香！\n还可以继续喂我哦～", 2400);
                        }
                        else
                        {
                            bubbleText = "";
                            Render();
                        }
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
        float pupilWinX = x + W / 2f - drawW / 2f + PUPIL_CENTER_NORM.X * drawW;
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
        }
    }

    void ClearBubbleIfIdle()
    {
        if (st == St.Idle) { bubbleText = ""; confirmTitle = ""; confirmSubtitle = ""; Render(); }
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
        strollStepsLeft = 0;
        confirmTitle = "";
        confirmSubtitle = "";
        bubbleText = "";
        Screen scr = Screen.FromPoint(new Point(x + W / 2, y + H / 2));
        Rectangle wa = scr.WorkingArea;
        x = wa.Right - W;
        if (y + H > wa.Bottom) y = wa.Bottom - H;
        if (y < wa.Top) y = wa.Top;
        SetState(St.Peek);
        Visible = true;
        Render();
    }

    void UnpeekToIdle()
    {
        Screen scr = Screen.FromPoint(new Point(x + W / 2, y + H / 2));
        Rectangle wa = scr.WorkingArea;
        x = wa.Right - W - (int)(30 * sc);
        SetState(St.Idle);
        springPos = -0.06f;
        springVel = 0.34f;
        Render();
    }

    // ---------------- 交互 ----------------
    protected override void OnMouseDown(MouseEventArgs e)
    {
        base.OnMouseDown(e);
        if (e.Button != MouseButtons.Left) return;
        if (st == St.Throw || st == St.Deleting) return;
        strollStepsLeft = 0;
        dragging = true; moved = false;
        downScreen = Cursor.Position;
        downWin = new Point(x, y);
    }

    protected override void OnMouseMove(MouseEventArgs e)
    {
        base.OnMouseMove(e);
        if (!dragging || st == St.Throw || st == St.Dialog || st == St.Deleting) return;
        Point cur = Cursor.Position;
        int dx = cur.X - downScreen.X, dy = cur.Y - downScreen.Y;
        if (!moved && (Math.Abs(dx) > 4 || Math.Abs(dy) > 4))
        {
            moved = true;
            if (dblClickTimer != null) dblClickTimer.Stop();
            if (st == St.Peek || st == St.Rest) SetState(St.Idle);
        }
        if (moved)
        {
            Point clamped = ClampOrigin(downWin.X + dx, downWin.Y + dy);
            x = clamped.X; y = clamped.Y;
            Render();
        }
    }

    protected override void OnMouseUp(MouseEventArgs e)
    {
        base.OnMouseUp(e);
        if (e.Button == MouseButtons.Right && st != St.Throw && st != St.Deleting)
        {
            ShowPetMenu(Cursor.Position);
            return;
        }
        if (e.Button != MouseButtons.Left) return;
        bool wasMoved = moved;
        dragging = false;
        if (wasMoved)
        {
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
        if (st == St.Rest || st == St.Sad)
        {
            SetState(St.Idle);
            bubbleText = "";
            springPos = 0.07f;
            springVel = -0.32f;
            Render();
            return;
        }
        if (st == St.Idle) HandleIdleClick();
    }

    void HandleIdleClick()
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
            recentClickMs.Clear();
            GoLaugh(false);
            return;
        }

        int n = recentClickMs.Count;
        long dblGap = Math.Min(380, Math.Max(220, SystemInformation.DoubleClickTime));
        if (n >= 2 && (recentClickMs[n - 1] - recentClickMs[n - 2]) <= dblGap)
        {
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
    }

    void ShowPetMenu(Point screenPos)
    {
        ContextMenuStrip menu = new ContextMenuStrip();
        menu.Closed += delegate { BeginInvoke((Action)delegate { menu.Dispose(); }); };

        ToolStripMenuItem visItem = new ToolStripMenuItem(Visible ? "隐藏到托盘" : "显示奶蛙");
        visItem.Click += delegate
        {
            if (Visible)
            {
                Visible = false;
            }
            else
            {
                ShowFromTray();
            }
        };
        menu.Items.Add(visItem);

        ToolStripMenuItem feedItem = new ToolStripMenuItem("喂它吃个文件…");
        feedItem.Enabled = (st == St.Idle || st == St.Rest || st == St.Peek || st == St.Sad);
        feedItem.Click += delegate
        {
            ShowFromTray();
            if (st == St.Idle) AskFile();
        };
        menu.Items.Add(feedItem);

        ToolStripMenuItem actRoot = new ToolStripMenuItem("动作表演");
        actRoot.Enabled = (st == St.Idle || st == St.Rest || st == St.Peek || st == St.Sad);
        ToolStripMenuItem actLaugh = new ToolStripMenuItem("捧腹大笑！");
        actLaugh.Click += delegate { ShowFromTray(); if (st == St.Idle) GoLaugh(false); };
        actRoot.DropDownItems.Add(actLaugh);

        ToolStripMenuItem actRest = new ToolStripMenuItem("躺平休息");
        actRest.Click += delegate
        {
            ShowFromTray();
            strollStepsLeft = 0;
            bubbleText = "";
            SetState(St.Rest);
            Render();
        };
        actRoot.DropDownItems.Add(actRest);

        ToolStripMenuItem actPeek = new ToolStripMenuItem("右贴边探头");
        actPeek.Click += delegate { EnterPeekMode(); };
        actRoot.DropDownItems.Add(actPeek);

        ToolStripMenuItem actIdle = new ToolStripMenuItem("恢复站立");
        actIdle.Click += delegate { ShowFromTray(); SetState(St.Idle); bubbleText = ""; Render(); };
        actRoot.DropDownItems.Add(actIdle);
        menu.Items.Add(actRoot);

        menu.Items.Add(new ToolStripSeparator());

        ToolStripMenuItem strollItem = new ToolStripMenuItem("自主散步");
        strollItem.Checked = autoStroll;
        strollItem.Click += delegate
        {
            autoStroll = !autoStroll;
            if (!autoStroll) strollStepsLeft = 0;
            SaveSettings();
            if (st == St.Idle && Visible) ShowTempBubble(autoStroll ? "好嘞～我闲着就溜达两步！" : "好嘞～我就乖乖站着！", 2000);
        };
        menu.Items.Add(strollItem);

        bool shellOn = IsExplorerContextMenuInstalled();
        ToolStripMenuItem shellItem = new ToolStripMenuItem("右键文件菜单「喂给奶娃吃」");
        shellItem.Checked = shellOn;
        shellItem.Click += delegate
        {
            bool next = !shellOn;
            SetExplorerContextMenu(next);
            if (st == St.Idle && Visible)
                ShowTempBubble(next ? "已开启！右键任意文件可选「喂给奶娃吃」～" : "已移除右键文件菜单「喂给奶娃吃」", 2400);
        };
        menu.Items.Add(shellItem);

        ToolStripMenuItem autoItem = new ToolStripMenuItem("吃完后旋转飞走退出");
        autoItem.Checked = autoThrowAfterEat;
        autoItem.Click += delegate
        {
            autoThrowAfterEat = !autoThrowAfterEat;
            SaveSettings();
            if (st == St.Idle && Visible)
            {
                string msg = autoThrowAfterEat ? "好嘞～下次吃完就飞走！" : "好嘞～吃完会留在桌面陪你！";
                ShowTempBubble(msg, 2000);
            }
        };
        menu.Items.Add(autoItem);

        ToolStripMenuItem sizeRoot = new ToolStripMenuItem("调整大小");
        AddSizeItem(sizeRoot, "小 (0.75x)", 0.75f);
        AddSizeItem(sizeRoot, "中 (1.0x)", 1.0f);
        AddSizeItem(sizeRoot, "大 (1.25x)", 1.25f);
        menu.Items.Add(sizeRoot);

        ToolStripMenuItem throwItem = new ToolStripMenuItem("现在就旋转飞走！");
        throwItem.Enabled = (st != St.Throw && st != St.Deleting);
        throwItem.Click += delegate
        {
            if (st != St.Throw && st != St.Deleting)
            {
                ShowFromTray();
                Play(sdLaugh);
                GoThrow();
            }
        };
        menu.Items.Add(throwItem);

        menu.Items.Add(new ToolStripSeparator());

        ToolStripMenuItem quitItem = new ToolStripMenuItem("退出");
        quitItem.Click += delegate
        {
            timer.Stop();
            Close();
        };
        menu.Items.Add(quitItem);

        menu.Show(screenPos);
    }

    void AddSizeItem(ToolStripMenuItem parent, string label, float val)
    {
        ToolStripMenuItem item = new ToolStripMenuItem(label);
        item.Checked = Math.Abs(sizeScale - val) < 0.05f;
        item.Click += delegate
        {
            if (Math.Abs(sizeScale - val) < 0.01f) return;
            int bottomCenterX = x + W / 2;
            int bottomY = y + frogBottom;
            sizeScale = val;
            RecalcDimensions();
            RebuildFonts();
            Point clamped = ClampOrigin(bottomCenterX - W / 2, bottomY - frogBottom);
            x = clamped.X;
            y = clamped.Y;
            Size = new Size(W, H);
            SaveSettings();
            if (st == St.Peek) EnterPeekMode();
            else Render();
        };
        parent.DropDownItems.Add(item);
    }

    void AskFile()
    {
        confirmTitle = "";
        confirmSubtitle = "";
        bubbleText = "你想让我吃掉什么呀？\n挑一个倒霉鬼给我～";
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

        string full = TryResolveFullPath(picked);
        if (full == null || !Nat.GetFileIdentity(full).Valid)
        {
            SetState(St.Sad);
            bubbleText = "那好吧…委屈巴巴…";
            Render();
            return;
        }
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

        SetState(St.Confirm);
        confirmTitle = "是它吗？";
        confirmSubtitle = SafeShortName(fullPath);
        bubbleText = "";
        Render();
    }

    void Refuse()
    {
        confirmedId = new WinFileId();
        DisposeTargetIcon();
        confirmTitle = "";
        confirmSubtitle = "";
        SetState(St.Sad);
        bubbleText = "哼…那我也不吃了…";
        Render();
    }

    void StartEat()
    {
        btnRects.Clear();
        confirmTitle = "";
        confirmSubtitle = "";
        bubbleText = "啊——张嘴！";
        SetState(St.Eat);
        Render();
        Later(420, () => Play(sdGulp));
    }

    void DoDelete()
    {
        if (st != St.Eat) return;
        SetState(St.Deleting);
        string pathCopy = targetPath;
        WinFileId idCopy = confirmedId;

        Thread worker = new Thread(delegate()
        {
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
                        SetState(St.Chew);
                        chewN = 0;
                        bubbleText = "吧唧…吧唧…吧唧…";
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

    void GoLaugh(bool fromEating)
    {
        laughFromEating = fromEating;
        DisposeTargetIcon();
        confirmTitle = "";
        confirmSubtitle = "";
        SetState(St.Laugh);
        bubbleText = fromEating ? "嗝～真香！\n哇哈哈哈哈哈！" : "哇哈哈哈哈哈！";
        Play(sdLaugh);
        Render();
    }

    void GoThrow()
    {
        DisposeTargetIcon();
        confirmTitle = "";
        confirmSubtitle = "";
        SetState(St.Throw);
        bubbleText = "";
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
                    if (strollStepsLeft > 0 && !IsCursorOverFrog())
                    {
                        img = imgWalks[(tickN / 4) % 8];
                        flipX = (strollDir > 0);
                    }
                    else
                    {
                        if (isBlinking)
                        {
                            img = imgBlink;
                        }
                        else
                        {
                            img = imgIdleNoPupil;
                            drawEyes = true;
                        }
                        float breath = (float)Math.Sin(tickN * 0.14);
                        scaleX = 1f + 0.010f * breath + springPos;
                        scaleY = 1f - 0.008f * breath - springPos * 0.85f;
                    }
                    break;

                case St.Dialog:
                    img = imgIdle;
                    break;

                case St.Rest:
                    {
                        img = imgRest;
                        float breath = (float)Math.Sin(tickN * 0.08);
                        scaleX = 1f + 0.012f * breath;
                        scaleY = 1f - 0.012f * breath;
                        break;
                    }

                case St.Sad:
                    img = imgSad;
                    break;

                case St.Peek:
                    g.DrawImage(imgPeek, W - FROG, frogBottom - FROG, FROG, FROG);
                    return;

                case St.Confirm:
                case St.Eat:
                case St.Deleting:
                    {
                        img = imgMouth;
                        float pulse = (st == St.Eat) ? (float)Math.Sin(Elapsed() * 0.015) * 0.025f : 0f;
                        scaleX = 1.02f + pulse;
                        scaleY = 0.99f - pulse;
                        break;
                    }
                case St.Chew:
                    {
                        img = (chewN % 2 == 0) ? imgChew : imgBlink;
                        float phase = (float)Math.Sin(Elapsed() * 0.022);
                        scaleX = 1f + 0.040f * phase;
                        scaleY = 1f - 0.036f * phase;
                        offsetY = -Math.Abs(phase) * 5f * sc;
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

        if (st == St.Throw)
        {
            float cx = W / 2f, cy = frogBottom - size / 2f;
            GraphicsState gs = g.Save();
            g.TranslateTransform(cx, cy);
            g.RotateTransform(deg);
            g.DrawImage(img, -size / 2f, -size / 2f, size, size);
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
            DrawBodyAndEyes(g, img, dst, drawEyes, scaleX, scaleY);
        }
        else
        {
            float cx = anchorX, cy = anchorY - drawH / 2f;
            GraphicsState gs = g.Save();
            g.TranslateTransform(cx, cy);
            if (Math.Abs(deg) >= 0.01f) g.RotateTransform(deg);
            if (flipX) g.ScaleTransform(-1f, 1f);
            RectangleF dst = new RectangleF(-drawW / 2f, -drawH / 2f, drawW, drawH);
            DrawBodyAndEyes(g, img, dst, drawEyes, scaleX, scaleY);
            g.Restore(gs);
        }
    }

    void DrawBodyAndEyes(Graphics g, Image img, RectangleF dst, bool drawEyes, float scaleX, float scaleY)
    {
        g.DrawImage(img, dst);
        if (!drawEyes) return;

        RectangleF eyeBox = new RectangleF(
            dst.X + EYE_BOX_NORM.X * dst.Width,
            dst.Y + EYE_BOX_NORM.Y * dst.Height,
            EYE_BOX_NORM.Width * dst.Width,
            EYE_BOX_NORM.Height * dst.Height
        );
        float pw = PUPIL_SIZE_NORM.Width * dst.Width;
        float ph = PUPIL_SIZE_NORM.Height * dst.Height;
        float pcx = dst.X + PUPIL_CENTER_NORM.X * dst.Width + eyeOffset.X * scaleX;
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
        float left = (W - bw) / 2f;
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
        float bx = (W - totalBtnW) / 2f;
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
        if (st != St.Eat) return;
        double el = Elapsed();
        if (el < 380 || el >= 1050) return;
        float t = (float)((el - 380) / 670.0);
        if (t > 1f) t = 1f;
        float x0 = W / 2f, y0 = frogTop - 34f * sc;
        float x1 = W / 2f + 0.0961f * FROG, y1 = frogTop + 0.2190f * FROG;
        float cx2 = x0 + (x1 - x0) * t;
        float cy2 = y0 + (y1 - y0) * (t * t);
        float s0 = 76f * sc;
        float s = s0 * (1f - 0.88f * t);
        if (s < 4f) s = 4f;
        float spinDeg = t * 230f;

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
                string payload = "__SHOW__";
                if (args != null && args.Length >= 1)
                {
                    string resolved = Pet.TryResolveFullPath(args[0]);
                    payload = resolved ?? args[0];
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
