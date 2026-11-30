// 奶蛙文件删除器 & 桌面宠物 —— macOS 原生版本（Swift + AppKit 逐像素透明窗口 + 菜单栏状态图标 + 召唤删文件演出）
import Cocoa
import CoreGraphics
import Darwin
import Foundation

enum PetState {
    case idle
    case dialog
    case confirm
    case eat
    case deleting
    case chew
    case burp
    case laugh
    case rest
    case sad
    case peek
    case throwOut
    case summonWalk
    case summonGreet
    case runAway
    case wave
    case clap
    case dance
    case think
    case peace
    case dropFall
    case cry
    case snack
    case flip
    case love
    case dizzy
    case handDance
    case seqAngry
    case seqPhone
    case feedCheer
    case thunderLaugh
}

private final class CustomRoleSet {
    let name: String
    var frames: [String: NSImage] = [:]
    var laughSnd: NSSound?
    var greetSnd: NSSound?

    init(name: String) {
        self.name = name
    }

    func frame(_ key: String) -> NSImage? {
        return frames[key] ?? frames["idle.png"]
    }
}

struct FileIdentity: Equatable {
    let dev: dev_t
    let ino: ino_t
}

final class PetWindow: NSWindow {
    init(contentRect: NSRect, alwaysOnTop: Bool) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = alwaysOnTop ? .floating : .normal
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isMovable = false
        isMovableByWindowBackground = false
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class PetView: NSView {
    static let baseFrog: CGFloat = 300.0
    static let sizeScaleKey = "petSizeScale"

    static let eyeBoxNorm = NSRect(x: 0.43379, y: 0.14639, width: 0.03252, height: 0.03486)
    static let pupilCenterNorm = NSPoint(x: 0.44580, y: 0.16484)
    static let pupilSizeNorm = NSSize(width: 0.01725, height: 0.02344)
    static let eyeLimitNorm = NSSize(width: 0.00520, height: 0.00420)

    static let colorCardBorder = NSColor(srgbRed: 224.0 / 255.0, green: 228.0 / 255.0, blue: 220.0 / 255.0, alpha: 1.0)
    static let colorCardShadow = NSColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.10)
    static let colorTitle = NSColor(srgbRed: 32.0 / 255.0, green: 37.0 / 255.0, blue: 30.0 / 255.0, alpha: 1.0)
    static let colorSubText = NSColor(srgbRed: 110.0 / 255.0, green: 116.0 / 255.0, blue: 107.0 / 255.0, alpha: 1.0)
    static let colorBtnYes = NSColor(srgbRed: 126.0 / 255.0, green: 176.0 / 255.0, blue: 91.0 / 255.0, alpha: 1.0)
    static let colorBtnNo = NSColor(srgbRed: 230.0 / 255.0, green: 231.0 / 255.0, blue: 227.0 / 255.0, alpha: 1.0)
    static let colorBtnNoText = NSColor(srgbRed: 72.0 / 255.0, green: 76.0 / 255.0, blue: 70.0 / 255.0, alpha: 1.0)
    static let colorBubbleBorder = NSColor(srgbRed: 230.0 / 255.0, green: 168.0 / 255.0, blue: 58.0 / 255.0, alpha: 1.0)

    private static let idleLines = [
        "在看啥呢？盯——（抱胸审视）",
        "桌面这么乱，不考虑喂我几个文件吗？",
        "摸头随机比耶，戳肚狂笑，甩飞会哭哦～",
        "我警告你，再摸鱼我就要斜眼盯你了！",
        "肚子好饿…有没有不要的 PPT 或废截图？",
        "开启「逗宠模式」我就能满屏幕追着你跑～"
    ]

    private static let naifenIdleLines = [
        "粉嫩嫩的奶粉报到！有没有垃圾文件喂我～",
        "虽然变粉了，吞起废文件来一样一口闷！",
        "粉色才是真绝色，摸头会有惊喜哦～",
        "桌面好乱呀，丢个小饼干或垃圾文件过来吧！"
    ]

    private static let naishuIdleLines = [
        "Hello～本奶鼠今天也很乖哦！",
        "吱吱！有没有奶酪味的小文件给我啃一口？",
        "丢个虚拟小零食给我吃嘛，Hello～",
        "两只大耳朵竖起来，偷听你摸鱼呢～"
    ]

    private static let naigouIdleLines = [
        "汪！本奶狗准备就绪，随时护驾干饭！",
        "汪汪！桌面上那坨没用的文件该清理啦～",
        "丢根骨头或小饼干给奶狗啃嘛～",
        "开心到原地笑眯眼！汪～"
    ]

    private static let naidanIdleLines = [
        "安迪～♪ 奶蛋正在努力充电中…",
        "安迪！喂我个文件说不定会晃一晃哦～",
        "圆滚滚的奶蛋今天也要帮你清空废文件～",
        "安迪～丢个小零食来看看我张嘴吧！"
    ]

    private static let naijiIdleLines = [
        "咯咯哒～本奶鸡闪亮登场！",
        "红鸡冠都要气立起来了，桌面还不快收拾～",
        "咯咯！有没有多余的截图或缓存文件喂我？",
        "今天也要元气满满地咯咯打鸣干饭！"
    ]

    private var imgIdle: NSImage!
    private var imgIdleNoPupil: NSImage!
    private var imgEyePupil: NSImage!
    private var imgBlink: NSImage!
    private var imgChew: NSImage!
    private var imgMouth: NSImage!
    private var imgHold: NSImage!
    private var imgSad: NSImage!
    private var imgRest: NSImage!
    private var imgPeek: NSImage!
    private var imgLookFront: NSImage!
    private var imgLookListen: NSImage!
    private var imgPoint: NSImage!
    private var imgPeace: NSImage!
    private var imgIdleBelly: NSImage!
    private var imgLaughs: [NSImage] = []
    private var imgWalks: [NSImage] = []
    private var imgLooks: [NSImage] = []
    private var imgRuns: [NSImage] = []
    private var imgWaves: [NSImage] = []
    private var imgClaps: [NSImage] = []
    private var imgThinks: [NSImage] = []
    private var imgDances: [NSImage] = []
    private var imgHandDances: [NSImage] = []
    private var imgThunderFrames: [NSImage] = []
    private var imgSeqAngry: NSImage!
    private var imgSeqPhone: NSImage!
    private var imgFeedCheer: NSImage!
    private var imgNaishuIdle: NSImage!
    private var imgNaishuHello: NSImage!
    private var imgNaishuActs: [NSImage] = []
    private var imgNaigouIdle: NSImage!
    private var imgNaigouActs: [NSImage] = []
    private var imgNaidanIdle: NSImage!
    private var imgNaidanActs: [NSImage] = []
    private var imgNaijiIdle: NSImage!
    private var imgNaijiActs: [NSImage] = []
    private var idleBitmapRep: NSBitmapImageRep?
    private var pinkImageCache: [ObjectIdentifier: NSImage] = [:]
    private var customRoles: [String: CustomRoleSet] = [:]

    private var sdBaji: NSSound?
    private var sdGulp: NSSound?
    private var sdLaugh: NSSound?
    private var sdCry: NSSound?
    private var sdStep: NSSound?
    private var sdSlurp: NSSound?
    private var sdBurp: NSSound?
    private var sdNaishuVoice: NSSound?
    private var sdNaigouVoice: NSSound?
    private var sdNaidanVoice: NSSound?
    private var sdNaijiVoice: NSSound?
    private var sdNaijiMusic: NSSound?
    private var sdHandDanceBgm: NSSound?
    private var sdThunderLaugh: NSSound?
    private var sdThunderDead: NSSound?

    private var fTitle: NSFont!
    private var fBody: NSFont!
    private var fSub: NSFont!
    private var fBtn: NSFont!

    private var timer: Timer?
    private var tickN: Int = 0
    private var pendingTick: Int = -1
    private var pendingAction: (() -> Void)?
    private var doubleClickWorkItem: DispatchWorkItem?
    private var singleClickWorkItem: DispatchWorkItem?

    private var st: PetState = .idle
    private var t0: TimeInterval = ProcessInfo.processInfo.systemUptime
    private var bubbleText: String = ""
    private var bubbleClearTick: Int = -1
    private var confirmTitle: String = ""
    private var confirmSubtitle: String = ""
    private var btnRects: [NSRect] = []

    private var dragging: Bool = false
    private var moved: Bool = false
    private var downScreen: NSPoint = .zero
    private var downWin: NSPoint = .zero
    private var lastDragScreenY: CGFloat = 0.0
    private var lastDragUptime: TimeInterval = 0.0
    private var dragVyScreen: CGFloat = 0.0
    private var fallVy: CGFloat = 0.0
    private var fallTargetOriginY: CGFloat = 0.0

    private var springPos: CGFloat = 0.0
    private var springVel: CGFloat = 0.0
    private var eyeOffset: NSPoint = .zero
    private var isBlinking: Bool = false
    private var blinkEndTick: Int = 0
    private var nextBlinkTick: Int = 140
    private var recentClickTimes: [TimeInterval] = []
    private var laughFromEating: Bool = false
    private var laughShortOnly: Bool = false
    private var naijiMusicActive: Bool = false
    private var handDanceBgmActive: Bool = false
    private var thunderLaughAudioActive: Bool = false
    private let thunderDurMs: Double = 19789.0
    private var rapidLaughStreak: Int = 0
    private var lastRapidLaughUptime: TimeInterval = 0.0
    private var thunderGlobalMonitor: Any?
    private var thunderLocalMonitor: Any?

    // 转头与盯人 / 随机情绪
    private var facingRight: Bool = false
    private var lookMode: Int = 0 // 0=Side+Pupil, 1=Front, 2=Listen, 3=Glance
    private var stareEndTick: Int = 0
    private var nextStareTick: Int = 260
    private var nextEmotionTick: Int = 460
    private var glanceIdx: Int = 0

    // 散步 & 召唤演出
    private var strollStepsLeft: Int = 0
    private var strollDir: CGFloat = 1.0
    private var nextStrollTick: Int = 220
    private var summonTargetOrigin: NSPoint = .zero
    private var summonStepSfxTick: Int = 0
    private var runAwayDir: CGFloat = -1.0
    private var pointCardOnLeft: Bool = false
    private var summonedNearCursor: Bool = false

    // 趣味互动：搓头搓毛 / 晃晕 / 后空翻
    private var headRubLastX: CGFloat = 0.0
    private var headRubLastDir: Int = 0
    private var headRubCount: Int = 0
    private var headRubWindowStart: TimeInterval = 0.0
    private var dragShakeLastX: CGFloat = 0.0
    private var dragShakeLastDir: Int = 0
    private var dragShakeCount: Int = 0
    private var dragShakeStart: TimeInterval = 0.0
    private var dizzySkipSpin: Bool = false
    private var dizzyWobbleShown: Bool = false
    private var flipLandTriggered: Bool = false

    private var chewN: Int = 0
    private var rotIdx: Int = 0
    private var tvx: CGFloat = 0
    private var tvy: CGFloat = 0
    private var targetPath: String = ""
    private var targetIcon: NSImage?
    private var confirmedIdentity: FileIdentity?
    private var startupWarning: String?
    private var hiddenByFullscreen: Bool = false
    private var userHidden: Bool = false
    private var queuedSummonPath: String?
    private var bitmapRepCache: [ObjectIdentifier: NSBitmapImageRep] = [:]

    private let autoThrowKey = "autoThrowAfterEat"
    private let autoStrollKey = "autoStroll"
    private let runAwayKey = "runAwayAfterEat"
    private let bubblesKey = "bubblesEnabled"
    private var autoHideFsKey = "autoHideFullscreen"
    private let soundMutedKey = "soundMuted"
    private static let alwaysOnTopKey = "alwaysOnTop"
    private let activeRoleKey = "activeRole"
    private let idlePoseKey = "petIdlePose"
    private let thunderHotkeyKey = "thunderHotkey"
    private let chaseMouseKey = "chaseMouseMode"
    private let waterReminderKey = "waterReminderEnabled"
    private let statsDateKey = "statsDate"
    private let todayDeletedKey = "todayDeletedCount"
    private let totalDeletedKey = "totalDeletedCount"
    private let totalFreedBytesKey = "totalFreedBytes"

    private var isChasingMouse: Bool = false
    private var pomodoroEndUptime: TimeInterval = -1.0
    private var nextWaterReminderUptime: TimeInterval = -1.0
    private var statsDate: String = ""
    private var todayDeletedCount: Int = 0
    private var totalDeletedCount: Int = 0
    private var totalFreedBytes: Int64 = 0

    private var activeRole: String {
        get {
            let v = UserDefaults.standard.string(forKey: activeRoleKey) ?? "naiwa"
            return (v == "red_naiwa") ? "naifen" : v
        }
        set { UserDefaults.standard.set(newValue, forKey: activeRoleKey) }
    }

    private var chaseMouseMode: Bool {
        get { UserDefaults.standard.bool(forKey: chaseMouseKey) }
        set { UserDefaults.standard.set(newValue, forKey: chaseMouseKey) }
    }

    private var waterReminderEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: waterReminderKey) == nil { return true }
            return UserDefaults.standard.bool(forKey: waterReminderKey)
        }
        set { UserDefaults.standard.set(newValue, forKey: waterReminderKey) }
    }

    private var autoThrowAfterEat: Bool {
        get { UserDefaults.standard.bool(forKey: autoThrowKey) }
        set { UserDefaults.standard.set(newValue, forKey: autoThrowKey) }
    }

    private var autoStroll: Bool {
        get {
            if UserDefaults.standard.object(forKey: autoStrollKey) == nil { return true }
            return UserDefaults.standard.bool(forKey: autoStrollKey)
        }
        set { UserDefaults.standard.set(newValue, forKey: autoStrollKey) }
    }

    private var runAwayAfterEat: Bool {
        get { UserDefaults.standard.bool(forKey: runAwayKey) }
        set { UserDefaults.standard.set(newValue, forKey: runAwayKey) }
    }

    private var bubblesEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: bubblesKey) == nil { return true }
            return UserDefaults.standard.bool(forKey: bubblesKey)
        }
        set { UserDefaults.standard.set(newValue, forKey: bubblesKey) }
    }

    private var autoHideFullscreen: Bool {
        get {
            if UserDefaults.standard.object(forKey: autoHideFsKey) == nil { return true }
            return UserDefaults.standard.bool(forKey: autoHideFsKey)
        }
        set { UserDefaults.standard.set(newValue, forKey: autoHideFsKey) }
    }

    private var soundMuted: Bool {
        get { UserDefaults.standard.bool(forKey: soundMutedKey) }
        set { UserDefaults.standard.set(newValue, forKey: soundMutedKey) }
    }

    static func readAlwaysOnTop() -> Bool {
        if UserDefaults.standard.object(forKey: Self.alwaysOnTopKey) == nil { return true }
        return UserDefaults.standard.bool(forKey: Self.alwaysOnTopKey)
    }

    private var alwaysOnTop: Bool {
        get { Self.readAlwaysOnTop() }
        set { UserDefaults.standard.set(newValue, forKey: Self.alwaysOnTopKey) }
    }

    private var idlePose: String {
        get {
            let v = UserDefaults.standard.string(forKey: idlePoseKey) ?? "crossed"
            return (v == "belly") ? "belly" : "crossed"
        }
        set { UserDefaults.standard.set((newValue == "belly") ? "belly" : "crossed", forKey: idlePoseKey) }
    }

    private var thunderHotkey: String {
        get {
            let v = UserDefaults.standard.string(forKey: thunderHotkeyKey) ?? "Ctrl+Option+C"
            return Self.isValidThunderHotkey(v) ? v : "Ctrl+Option+C"
        }
        set {
            let clean = Self.isValidThunderHotkey(newValue) ? newValue : "Ctrl+Option+C"
            UserDefaults.standard.set(clean, forKey: thunderHotkeyKey)
        }
    }

    static func readBoundedScale() -> CGFloat {
        if let num = UserDefaults.standard.object(forKey: sizeScaleKey) as? NSNumber {
            let v = num.doubleValue
            if v.isFinite && v >= 0.5 && v <= 1.5 {
                return CGFloat(v)
            }
        }
        return 1.0
    }

    private var sizeScale: CGFloat {
        get { Self.readBoundedScale() }
        set {
            let clamped = min(1.5, max(0.5, newValue.isFinite ? newValue : 1.0))
            UserDefaults.standard.set(Double(clamped), forKey: Self.sizeScaleKey)
        }
    }

    var frogSize: CGFloat { PetView.baseFrog * sizeScale }
    var winWidth: CGFloat { frogSize * 1.62 }
    var winHeight: CGFloat { frogSize * 1.76 }
    var frogBottom: CGFloat { winHeight - frogSize * 0.14 }
    var frogTop: CGFloat { frogBottom - frogSize }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }

    init(frame frameRect: NSRect, initialPath: String?, startupWarning: String? = nil) {
        self.startupWarning = startupWarning
        super.init(frame: frameRect)
        rebuildFonts()

        imgIdle = loadImage("idle", ext: "png")
        imgIdleNoPupil = loadImage("idle_no_pupil", ext: "png")
        imgEyePupil = loadImage("eye_pupil", ext: "png")
        imgBlink = loadImage("blink", ext: "png")
        imgChew = loadImage("chew", ext: "png")
        imgMouth = loadImage("mouth", ext: "png")
        imgHold = loadImage("hold", ext: "png")
        imgSad = loadImage("sad", ext: "png")
        imgRest = loadImage("rest", ext: "png")
        imgPeek = loadImage("peek", ext: "png")
        imgLookFront = loadOptionalImage("look_front", ext: "png", fallback: imgIdle)
        imgLookListen = loadOptionalImage("look_listen", ext: "png", fallback: imgLookFront)
        imgPoint = loadOptionalImage("point", ext: "png", fallback: imgMouth)
        imgPeace = loadOptionalImage("peace", ext: "png", fallback: imgLookFront)
        imgLaughs = (1...6).map { loadImage("laugh\($0)", ext: "png") }
        imgWalks = (1...8).map { loadImage("walk\($0)", ext: "png") }
        imgLooks = (1...3).map { loadOptionalImage("look\($0)", ext: "png", fallback: imgLookFront) }
        imgRuns = (1...6).map { i in loadOptionalImage("run\(i)", ext: "png", fallback: imgWalks[i - 1]) }
        imgWaves = (1...4).map { loadOptionalImage("wave\($0)", ext: "png", fallback: imgLookFront) }
        imgClaps = (1...4).map { loadOptionalImage("clap\($0)", ext: "png", fallback: imgLookFront) }
        imgThinks = (1...4).map { loadOptionalImage("think\($0)", ext: "png", fallback: imgLookFront) }
        imgDances = (1...6).map { i in loadOptionalImage("dance\(i)", ext: "png", fallback: imgLaughs[(i - 1) % 6]) }
        imgIdleBelly = loadOptionalImage("idle_belly", ext: "png", fallback: imgLooks[0])
        imgHandDances = (1...16).map { i in loadOptionalImage("hand_dance\(i)", ext: "png", fallback: imgDances[(i - 1) % 6]) }
        if let sheetUrl = resourceURL("thunder_laugh_sheet", ext: "png"), let sheetImg = NSImage(contentsOf: sheetUrl) {
            let sz = sheetImg.size
            if sz.width >= 2048 && sz.height >= 1536 {
                for i in 0..<48 {
                    let col = i % 8, row = i / 8
                    let cell = NSImage(size: NSSize(width: 256, height: 256))
                    cell.lockFocus()
                    let srcRect = NSRect(x: CGFloat(col * 256), y: sz.height - CGFloat((row + 1) * 256), width: 256, height: 256)
                    sheetImg.draw(in: NSRect(x: 0, y: 0, width: 256, height: 256), from: srcRect, operation: .copy, fraction: 1.0)
                    cell.unlockFocus()
                    imgThunderFrames.append(cell)
                }
            }
        }
        imgSeqAngry = loadOptionalImage("seq_angry", ext: "png", fallback: imgSad)
        imgSeqPhone = loadOptionalImage("seq_phone", ext: "png", fallback: imgLookListen)
        imgFeedCheer = loadOptionalImage("feed_cheer", ext: "png", fallback: imgDances[0])

        imgNaishuIdle = loadOptionalImage("naishu_idle", ext: "png", fallback: imgIdle)
        imgNaishuHello = loadOptionalImage("naishu_hello", ext: "png", fallback: imgNaishuIdle)
        imgNaishuActs = (1...6).map { loadOptionalImage("naishu_act\($0)", ext: "png", fallback: imgNaishuIdle) }

        imgNaigouIdle = loadOptionalImage("naigou_idle", ext: "png", fallback: imgIdle)
        imgNaigouActs = (1...6).map { loadOptionalImage("naigou_act\($0)", ext: "png", fallback: imgNaigouIdle) }

        imgNaidanIdle = loadOptionalImage("naidan_idle", ext: "png", fallback: imgIdle)
        imgNaidanActs = (1...6).map { loadOptionalImage("naidan_act\($0)", ext: "png", fallback: imgNaidanIdle) }

        imgNaijiIdle = loadOptionalImage("naiji_idle", ext: "png", fallback: imgIdle)
        imgNaijiActs = (1...6).map { loadOptionalImage("naiji_act\($0)", ext: "png", fallback: imgNaijiIdle) }

        if let tiff = imgIdle.tiffRepresentation {
            idleBitmapRep = NSBitmapImageRep(data: tiff)
        }

        sdBaji = loadSound("baji", ext: "wav")
        sdGulp = loadSound("gulp", ext: "wav")
        sdLaugh = loadSound("laugh", ext: "wav")
        sdCry = loadSound("cry", ext: "wav")
        sdStep = loadSound("step", ext: "wav")
        sdSlurp = loadSound("slurp", ext: "wav")
        sdBurp = loadSound("burp", ext: "wav")
        sdNaishuVoice = loadSound("naishu_voice", ext: "wav")
        sdNaigouVoice = loadSound("naigou_voice", ext: "wav")
        sdNaidanVoice = loadSound("naidan_voice", ext: "wav")
        sdNaijiVoice = loadSound("naiji_voice", ext: "wav")
        let extNaijiMusic = Self.customCharactersDir().appendingPathComponent("naiji_music.wav")
        if FileManager.default.fileExists(atPath: extNaijiMusic.path),
           let extSnd = NSSound(contentsOf: extNaijiMusic, byReference: true) {
            sdNaijiMusic = extSnd
        } else {
            sdNaijiMusic = loadSound("naiji_music", ext: "wav")
        }
        sdHandDanceBgm = loadSound("hand_dance_bgm", ext: "wav")
        sdThunderLaugh = loadSound("thunder_laugh", ext: "wav")
        sdThunderDead = loadSound("thunder_dead", ext: "wav")

        loadPersistedStats()
        ensureCharactersDirReadme()
        refreshCustomRoles()
        if waterReminderEnabled {
            nextWaterReminderUptime = ProcessInfo.processInfo.systemUptime + 45.0 * 60.0
        }

        if let p = initialPath, Self.existsPath(p) {
            targetPath = p
        } else if let p = initialPath, !p.isEmpty, self.startupWarning == nil {
            self.startupWarning = "找不到这个文件：\n\(Self.shortName(p))"
        }

        registerForDraggedTypes([.fileURL])
        setupThunderHotkeyMonitors()
    }

    deinit {
        removeThunderHotkeyMonitors()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func rebuildFonts() {
        let s = max(0.85, sizeScale)
        fTitle = NSFont(name: "PingFangSC-Semibold", size: 21.0 * s) ?? NSFont.boldSystemFont(ofSize: 21.0 * s)
        fBody = NSFont(name: "PingFangSC-Regular", size: 15.0 * s) ?? NSFont.systemFont(ofSize: 15.0 * s)
        fSub = NSFont(name: "PingFangSC-Regular", size: 13.0 * s) ?? NSFont.systemFont(ofSize: 13.0 * s)
        fBtn = NSFont(name: "PingFangSC-Semibold", size: 14.0 * s) ?? NSFont.boldSystemFont(ofSize: 14.0 * s)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        return true
    }

    // MARK: - 资源与文件身份校验

    private static func fileIdentity(_ path: String) -> FileIdentity? {
        var st = stat()
        if lstat(path, &st) == 0 {
            return FileIdentity(dev: st.st_dev, ino: st.st_ino)
        }
        return nil
    }

    private static func existsPath(_ path: String) -> Bool {
        return fileIdentity(path) != nil
    }

    func resourceURL(_ name: String, ext: String) -> URL? {
        if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "assets") {
            return url
        }
        if let url = Bundle.main.url(forResource: name, withExtension: ext) {
            return url
        }
        let fileName = "\(name).\(ext)"
        if let execURL = Bundle.main.executableURL {
            let candidate = execURL.deletingLastPathComponent().appendingPathComponent("assets/\(fileName)")
            if FileManager.default.fileExists(atPath: candidate.path) {
                return candidate
            }
        }
        let cwdCandidate = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("assets/\(fileName)")
        if FileManager.default.fileExists(atPath: cwdCandidate.path) {
            return cwdCandidate
        }
        return nil
    }

    private func loadImage(_ name: String, ext: String) -> NSImage {
        guard let url = resourceURL(name, ext: ext), let img = NSImage(contentsOf: url) else {
            fatalError("Missing image resource: \(name).\(ext)")
        }
        return img
    }

    private func loadOptionalImage(_ name: String, ext: String, fallback: NSImage) -> NSImage {
        if let url = resourceURL(name, ext: ext), let img = NSImage(contentsOf: url) {
            return img
        }
        return fallback
    }

    private func loadSound(_ name: String, ext: String) -> NSSound? {
        guard let url = resourceURL(name, ext: ext) else { return nil }
        return NSSound(contentsOf: url, byReference: true)
    }

    private func playSound(_ sound: NSSound?) {
        if soundMuted { return }
        guard let s = sound else { return }
        s.stop()
        s.play()
    }

    // MARK: - 访达右键服务「召唤奶蛙删掉文件」安装 & 开机自启

    private static var finderWorkflowURL: URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home.appendingPathComponent("Library/Services/召唤奶蛙删掉文件.workflow")
    }

    private static var legacyFinderWorkflowURL: URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home.appendingPathComponent("Library/Services/喂给奶娃吃.workflow")
    }

    static func isFinderServiceInstalled() -> Bool {
        return FileManager.default.fileExists(atPath: finderWorkflowURL.path)
            || FileManager.default.fileExists(atPath: legacyFinderWorkflowURL.path)
    }

    static func setFinderService(installed: Bool) -> Bool {
        let wfURL = finderWorkflowURL
        let legacyURL = legacyFinderWorkflowURL
        let fm = FileManager.default
        if !installed {
            do {
                if fm.fileExists(atPath: wfURL.path) { try fm.removeItem(at: wfURL) }
                if fm.fileExists(atPath: legacyURL.path) { try fm.removeItem(at: legacyURL) }
                flushServicesCache()
                return true
            } catch {
                return false
            }
        }

        if fm.fileExists(atPath: legacyURL.path) {
            try? fm.removeItem(at: legacyURL)
        }

        let contentsDir = wfURL.appendingPathComponent("Contents")
        do {
            try fm.createDirectory(at: contentsDir, withIntermediateDirectories: true)
            let infoPlist: [String: Any] = [
                "NSServices": [[
                    "NSMenuItem": ["default": "召唤奶蛙删掉文件"],
                    "NSMessage": "runWorkflowAsService",
                    "NSRequiredContext": ["NSApplicationIdentifier": "com.apple.finder"],
                    "NSSendFileTypes": ["public.item"]
                ]]
            ]
            let infoData = try PropertyListSerialization.data(fromPropertyList: infoPlist, format: .xml, options: 0)
            try infoData.write(to: contentsDir.appendingPathComponent("Info.plist"))

            let bundlePath = Bundle.main.bundlePath
            let escapedBundle = bundlePath.replacingOccurrences(of: "\"", with: "\\\"")
            let shellCmd = """
APP_PATH="/Applications/奶蛙文件删除器.app"
if [ ! -d "$APP_PATH" ]; then
  APP_PATH="\(escapedBundle)"
fi
open -a "$APP_PATH" "$@"
"""
            let wflow: [String: Any] = [
                "AMApplicationBuild": "523",
                "AMApplicationVersion": "2.10",
                "AMDocumentVersion": "2",
                "actions": [[
                    "action": [
                        "AMAccepts": ["Container": "List", "Optional": false, "Types": ["com.apple.cocoa.path"]],
                        "AMActionVersion": "2.0.3",
                        "AMApplication": ["Automator"],
                        "AMParameterProperties": [
                            "COMMAND_STRING": [:],
                            "CheckedForUserDefaultShell": [:],
                            "inputMethod": [:],
                            "shell": [:],
                            "source": [:]
                        ],
                        "AMProvides": ["Container": "List", "Types": ["com.apple.cocoa.path"]],
                        "ActionBundlePath": "/System/Library/Automator/Run Shell Script.action",
                        "ActionName": "Run Shell Script",
                        "ActionParameters": [
                            "COMMAND_STRING": shellCmd,
                            "CheckedForUserDefaultShell": true,
                            "inputMethod": 1,
                            "shell": "/bin/zsh",
                            "source": ""
                        ],
                        "BundleIdentifier": "com.apple.RunShellScript",
                        "CFBundleVersion": "2.0.3",
                        "CanShowSelectedItemsWhenRun": false,
                        "CanShowWhenRun": false,
                        "Category": ["AMCategoryUtilities"],
                        "Class Name": "RunShellScriptAction",
                        "InputUUID": UUID().uuidString,
                        "Keywords": ["Shell", "Script", "Command", "Run"],
                        "OutputUUID": UUID().uuidString,
                        "UUID": UUID().uuidString,
                        "UnlocalizedApplications": ["Automator"],
                        "arguments": [
                            "0": ["default value": 0, "name": "inputMethod", "required": "0", "type": "0", "uuid": "0"],
                            "1": ["default value": "", "name": "source", "required": "0", "type": "0", "uuid": "1"],
                            "2": ["default value": false, "name": "CheckedForUserDefaultShell", "required": "0", "type": "0", "uuid": "2"],
                            "3": ["default value": "", "name": "COMMAND_STRING", "required": "0", "type": "0", "uuid": "3"],
                            "4": ["default value": "/bin/sh", "name": "shell", "required": "0", "type": "0", "uuid": "4"]
                        ]
                    ]
                ]],
                "connectors": [:],
                "workflowMetaData": [
                    "applicationBundleID": "com.apple.finder",
                    "applicationBundleIDsByPath": ["/System/Library/CoreServices/Finder.app": "com.apple.finder"],
                    "applicationPath": "/System/Library/CoreServices/Finder.app",
                    "applicationPaths": ["/System/Library/CoreServices/Finder.app"],
                    "inputTypeIdentifier": "com.apple.Automator.fileSystemObject",
                    "outputTypeIdentifier": "com.apple.Automator.nothing",
                    "presentationMode": 15,
                    "processesInput": false,
                    "serviceApplicationBundleID": "com.apple.finder",
                    "serviceApplicationPath": "/System/Library/CoreServices/Finder.app",
                    "serviceInputTypeIdentifier": "com.apple.Automator.fileSystemObject",
                    "serviceOutputTypeIdentifier": "com.apple.Automator.nothing",
                    "serviceProcessesInput": false,
                    "systemImageName": "NSActionTemplate",
                    "useAutomaticInputType": false,
                    "workflowTypeIdentifier": "com.apple.Automator.servicesMenu"
                ]
            ]
            let wfData = try PropertyListSerialization.data(fromPropertyList: wflow, format: .xml, options: 0)
            try wfData.write(to: contentsDir.appendingPathComponent("document.wflow"))
            flushServicesCache()
            return true
        } catch {
            return false
        }
    }

    private static func flushServicesCache() {
        let pbs = "/System/Library/CoreServices/pbs"
        if FileManager.default.isExecutableFile(atPath: pbs) {
            let task = Process()
            task.executableURL = URL(fileURLWithPath: pbs)
            task.arguments = ["-flush"]
            try? task.run()
        }
    }

    private static var launchAgentURL: URL {
        return FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/com.naiwa.filedeleter.plist")
    }

    static func isLaunchAtLoginEnabled() -> Bool {
        return FileManager.default.fileExists(atPath: launchAgentURL.path)
    }

    static func setLaunchAtLogin(_ enabled: Bool) -> Bool {
        let fm = FileManager.default
        let url = launchAgentURL
        if !enabled {
            do {
                if fm.fileExists(atPath: url.path) { try fm.removeItem(at: url) }
                return true
            } catch {
                return false
            }
        }
        let appExec = "/Applications/奶蛙文件删除器.app/Contents/MacOS/NaiwaFileDeleter"
        let execPath = fm.isExecutableFile(atPath: appExec) ? appExec : (Bundle.main.executablePath ?? appExec)
        let plist: [String: Any] = [
            "Label": "com.naiwa.filedeleter",
            "ProgramArguments": [execPath],
            "RunAtLoad": true
        ]
        do {
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try data.write(to: url)
            return true
        } catch {
            return false
        }
    }

    // MARK: - 生命周期与主循环

    func start() {
        let t = Timer.scheduledTimer(timeInterval: 0.025, target: self, selector: #selector(onTick(_:)), userInfo: nil, repeats: true)
        RunLoop.main.add(t, forMode: .common)
        timer = t

        if !targetPath.isEmpty {
            startSummonForFile(targetPath)
        } else if let warn = startupWarning {
            showTemporaryBubble(warn, durationMs: 2600, force: true)
        } else {
            showTemporaryBubble(getRoleStartupGreeting(), durationMs: 4200, force: true)
        }
    }

    func showFromStatusBar() {
        guard let win = window else { return }
        userHidden = false
        hiddenByFullscreen = false
        if !win.isVisible {
            win.setFrameOrigin(clampedWindowOrigin(win.frame.origin))
            win.orderFrontRegardless()
        }
        if st == .peek {
            unpeekToIdle()
        } else if st == .rest || st == .cry {
            setState(.idle)
            springPos = -0.06
            springVel = 0.32
        }
        needsDisplay = true
    }

    private func isBusyWithFileFlow() -> Bool {
        return st == .dialog || st == .confirm || st == .eat || st == .deleting ||
            st == .chew || st == .burp || st == .summonWalk || st == .summonGreet ||
            st == .runAway || st == .throwOut
    }

    func handleExternalURLs(_ urls: [URL]) {
        let localURLs = urls.filter { $0.isFileURL }
        guard !localURLs.isEmpty else { return }
        userHidden = false
        hiddenByFullscreen = false
        if localURLs.count > 1 {
            if !isBusyWithFileFlow() {
                showFromStatusBar()
                if st == .idle {
                    showTemporaryBubble("一次只能吃一个文件哦～", durationMs: 2200)
                }
            }
            return
        }
        let path = localURLs[0].path
        guard Self.existsPath(path) else {
            if !isBusyWithFileFlow() {
                showFromStatusBar()
                if st == .idle {
                    showTemporaryBubble("找不到这个文件：\n\(Self.shortName(path))", durationMs: 2400)
                }
            }
            return
        }
        if isBusyWithFileFlow() {
            if queuedSummonPath == nil {
                queuedSummonPath = path
            }
            return
        }
        startSummonForFile(path)
    }

    private func elapsedMs() -> Double {
        return (ProcessInfo.processInfo.systemUptime - t0) * 1000.0
    }

    private static func isPoseState(_ s: PetState) -> Bool {
        return s == .rest || s == .peek || s == .sad ||
            s == .wave || s == .clap || s == .dance || s == .think || s == .peace ||
            s == .cry || s == .snack || s == .flip || s == .love || s == .dizzy ||
            s == .handDance || s == .seqAngry || s == .seqPhone || s == .feedCheer || s == .thunderLaugh
    }

    private func setState(_ newState: PetState) {
        doubleClickWorkItem?.cancel()
        doubleClickWorkItem = nil
        singleClickWorkItem?.cancel()
        singleClickWorkItem = nil
        if newState != .idle {
            recentClickTimes.removeAll()
        }
        if naijiMusicActive && newState != .dance {
            naijiMusicActive = false
            sdNaijiMusic?.stop()
        }
        if handDanceBgmActive && newState != .handDance && newState != .seqPhone {
            handDanceBgmActive = false
            sdHandDanceBgm?.stop()
        }
        if thunderLaughAudioActive && newState != .thunderLaugh {
            thunderLaughAudioActive = false
            sdThunderLaugh?.stop()
        }
        st = newState
        t0 = ProcessInfo.processInfo.systemUptime
    }

    private func later(_ ms: Int, _ action: @escaping () -> Void) {
        pendingAction = action
        pendingTick = tickN + Int(Double(ms) / 25.0)
    }

    private func clearBubbleImmediate() {
        bubbleText = ""
        bubbleClearTick = -1
    }

    private func showTemporaryBubble(_ text: String, durationMs: Int, force: Bool = false) {
        if !force && !bubblesEnabled { return }
        confirmTitle = ""
        confirmSubtitle = ""
        bubbleText = text
        bubbleClearTick = tickN + max(10, Int(Double(durationMs) / 25.0))
        needsDisplay = true
    }

    private func runPending() {
        if pendingTick >= 0 && tickN >= pendingTick {
            let action = pendingAction
            pendingTick = -1
            pendingAction = nil
            action?()
        }
        if bubbleClearTick >= 0 && tickN >= bubbleClearTick {
            bubbleClearTick = -1
            if st == .idle || Self.isPoseState(st) {
                bubbleText = ""
                needsDisplay = true
            }
        }
    }

    @objc private func onTick(_ sender: Timer) {
        tickN += 1
        runPending()

        if tickN % 20 == 0 {
            checkFullscreenAutoHide()
            checkHealthReminders()
        }

        if !(window?.isVisible ?? false) {
            return
        }

        var redraw = false

        if abs(springPos) > 0.0008 || abs(springVel) > 0.0008 {
            let k: CGFloat = 0.28
            let damp: CGFloat = 0.78
            springVel = (springVel - k * springPos) * damp
            springPos += springVel
            redraw = true
        } else if springPos != 0 || springVel != 0 {
            springPos = 0
            springVel = 0
            redraw = true
        }

        switch st {
        case .idle:
            if isBlinking && tickN >= blinkEndTick {
                isBlinking = false
                redraw = true
            } else if !isBlinking && tickN >= nextBlinkTick {
                isBlinking = true
                blinkEndTick = tickN + 6
                nextBlinkTick = tickN + Int.random(in: 120...210)
                redraw = true
            }

            updateHeadAndEyes(redraw: &redraw)

            if chaseMouseMode && !dragging {
                if stepChaseMouse() {
                    isChasingMouse = true
                    redraw = true
                } else {
                    if isChasingMouse {
                        isChasingMouse = false
                        lookMode = 1
                        stareEndTick = tickN + 50
                    }
                    if tickN % 2 == 0 { redraw = true }
                }
                break
            }
            isChasingMouse = false

            if autoStroll && !dragging && bubbleText.isEmpty && lookMode != 3 && strollStepsLeft <= 0 && tickN >= nextStrollTick {
                strollStepsLeft = Int.random(in: 36...72)
                strollDir = Bool.random() ? 1.0 : -1.0
                nextStrollTick = tickN + Int.random(in: 200...380)
            }
            if strollStepsLeft > 0 && !dragging {
                if !isCursorOverFrog() {
                    stepStroll()
                    if strollStepsLeft == 0 {
                        lookMode = 1
                        stareEndTick = tickN + 75
                        if bubblesEnabled && Int.random(in: 0..<3) == 0 {
                            showTemporaryBubble(Bool.random() ? "盯——（灵魂审视中）" : "抓到了！你在摸鱼对不对？", durationMs: 1800)
                        }
                    }
                    redraw = true
                } else if tickN % 2 == 0 {
                    redraw = true
                }
            } else {
                if !dragging && bubbleText.isEmpty && tickN >= nextEmotionTick {
                    nextEmotionTick = tickN + Int.random(in: 540...980)
                    let roll = Int.random(in: 0..<100)
                    if roll < 16 {
                        startThink(quiet: true)
                        return
                    } else if roll < 21 {
                        startPeace(quiet: true)
                        return
                    } else if roll < 56 {
                        lookMode = 3
                        glanceIdx = Int.random(in: 0..<3)
                        stareEndTick = tickN + 72
                        redraw = true
                    } else if bubblesEnabled {
                        showTemporaryBubble(getRandomIdleLine(), durationMs: 2600)
                    }
                }
                if tickN % 2 == 0 { redraw = true }
            }

        case .rest, .wave, .clap, .dance, .think, .peace:
            if st == .wave && elapsedMs() > 1600 { returnToIdleWithStare(); return }
            if st == .clap && elapsedMs() > 1700 { returnToIdleWithStare(); return }
            if st == .dance && elapsedMs() > (naijiMusicActive ? 2200.0 : 4200.0) { returnToIdleWithStare(); return }
            if st == .think && elapsedMs() > 2600 { returnToIdleWithStare(); return }
            if st == .peace && elapsedMs() > 2400 { returnToIdleWithStare(); return }
            if st == .rest || tickN % 2 == 0 { redraw = true }

        case .handDance:
            if elapsedMs() > 8000 { returnToIdleWithStare(); return }
            if tickN % 2 == 0 { redraw = true }

        case .seqAngry:
            if elapsedMs() > 2600 { returnToIdleWithStare(); return }
            if tickN % 2 == 0 { redraw = true }

        case .seqPhone:
            let el = elapsedMs()
            if el >= 1800 && el - 25.0 < 1800 {
                showTemporaryBubble("舞群已炸开！全体起舞～♪", durationMs: 4000, force: true)
            }
            if el > 8000 { returnToIdleWithStare(); return }
            if tickN % 2 == 0 { redraw = true }

        case .feedCheer:
            if elapsedMs() > 3200 { returnToIdleWithStare(); return }
            if tickN % 2 == 0 { redraw = true }

        case .thunderLaugh:
            if elapsedMs() > thunderDurMs { returnToIdleWithStare(); return }
            redraw = true

        case .snack:
            let el = elapsedMs()
            if el >= 520 && el - 25.0 < 520 {
                playRoleGreet()
                springPos = 0.08
                springVel = -0.34
            }
            if el >= 1350 {
                returnToIdleWithStare()
                let msg: String
                switch activeRole {
                case "naishu": msg = "Hello！芝士就是力量～真香！"
                case "naigou": msg = "汪汪！小饼干一口炫完，太香啦！"
                case "naidan": msg = "安迪～奶蛋吃饱饱更圆润啦！"
                case "naiji": msg = "咯咯哒！小饼干真香，干劲满满！"
                case "naifen": msg = "唔～粉色小饼干甜滋滋的，超满足！"
                default: msg = "啊呜！真香～不用删文件也能干饭！"
                }
                showTemporaryBubble(msg, durationMs: 2200)
                return
            }
            redraw = true

        case .flip:
            let el = elapsedMs()
            if el >= 920 && !flipLandTriggered {
                flipLandTriggered = true
                springPos = 0.10
                springVel = -0.38
                playRoleGreet()
                showTemporaryBubble("咻——完美落地！裁判给个 10 分不过分吧？", durationMs: 2200)
            }
            if el >= 1250 { returnToIdleWithStare(); return }
            redraw = true

        case .love:
            if elapsedMs() >= 2400 { returnToIdleWithStare(); return }
            redraw = true

        case .dizzy:
            let el = elapsedMs()
            let spinDur = dizzySkipSpin ? 0.0 : 1050.0
            if el >= spinDur && !dizzyWobbleShown {
                dizzyWobbleShown = true
                showTemporaryBubble("转晕了转晕了…星星都在眼前跳广场舞了 ★_★", durationMs: 2200, force: true)
            }
            if el >= spinDur + 1450.0 { returnToIdleWithStare(); return }
            redraw = true

        case .cry:
            if elapsedMs() > 2300 {
                setState(.idle)
                clearBubbleImmediate()
                redraw = true
            } else if tickN % 2 == 0 {
                redraw = true
            }

        case .dropFall:
            stepDropFall()
            return

        case .sad:
            if elapsedMs() > 1800 {
                setState(.idle)
                clearBubbleImmediate()
                redraw = true
            }

        case .peek:
            if tickN % 4 == 0 { redraw = true }

        case .summonWalk:
            stepSummonWalk()
            return

        case .summonGreet:
            if elapsedMs() >= 820 {
                confirmEat(targetPath)
                return
            }
            if tickN % 2 == 0 { redraw = true }

        case .runAway:
            stepRunAway()
            return

        case .dialog, .confirm, .deleting:
            break

        case .eat:
            let el = elapsedMs()
            if el >= 500 && el - 25.0 < 500 {
                clearBubbleImmediate()
                playSound(sdSlurp)
            }
            if el >= 1100 && el - 25.0 < 1100 {
                springPos = 0.09
                springVel = -0.36
            }
            if el < 1260 { redraw = true }
            if el >= 1260 {
                doDelete()
                return
            }

        case .chew:
            let el = elapsedMs()
            chewN = Int(el / 150.0)
            if el >= 840 && el - 25.0 < 840 {
                playSound(sdGulp)
                bubbleText = "咕咚——咽下去啦！"
                springPos = -0.10
                springVel = 0.38
            }
            redraw = true
            if el >= 1220 {
                goBurp()
                return
            }

        case .burp:
            redraw = true
            if elapsedMs() >= 820 {
                goLaugh(fromEating: true, shortOnly: false)
                return
            }

        case .laugh:
            redraw = true
            if elapsedMs() > (laughShortOnly ? 1350 : 2100) {
                if laughFromEating && runAwayAfterEat {
                    goRunAway()
                } else if laughFromEating && autoThrowAfterEat {
                    goThrow()
                } else {
                    targetIcon = nil
                    returnToIdleWithStare()
                    if laughFromEating {
                        showTemporaryBubble("嗝～八分饱！\n还有什么冤大头文件尽管上！", durationMs: 2500)
                    }
                }
                return
            }

        case .throwOut:
            stepThrow()
            redraw = true
        }

        if redraw {
            needsDisplay = true
        }
    }

    private func returnToIdleWithStare() {
        if let nextPath = queuedSummonPath {
            queuedSummonPath = nil
            startSummonForFile(nextPath)
            return
        }
        setState(.idle)
        clearBubbleImmediate()
        lookMode = 1
        stareEndTick = tickN + 60
        needsDisplay = true
    }

    private func checkFullscreenAutoHide() {
        guard let win = window else { return }
        if !autoHideFullscreen {
            if hiddenByFullscreen {
                hiddenByFullscreen = false
                if !userHidden && !win.isVisible {
                    win.orderFrontRegardless()
                    needsDisplay = true
                }
            }
            return
        }
        if userHidden { return }
        if st == .confirm || st == .eat || st == .deleting || st == .dialog ||
            st == .summonWalk || st == .summonGreet || st == .runAway || st == .throwOut {
            return
        }

        let isFs = isAnotherAppFullscreen()
        if isFs && win.isVisible {
            hiddenByFullscreen = true
            win.orderOut(nil)
        } else if !isFs && hiddenByFullscreen {
            hiddenByFullscreen = false
            win.orderFrontRegardless()
            needsDisplay = true
        }
    }

    private func isAnotherAppFullscreen() -> Bool {
        let selfPid = ProcessInfo.processInfo.processIdentifier
        guard let petScreen = window?.screen ?? NSScreen.main,
              let infoList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        let mainHeight = NSScreen.screens.first?.frame.height ?? petScreen.frame.height
        let petCgRect = CGRect(
            x: petScreen.frame.minX,
            y: mainHeight - petScreen.frame.maxY,
            width: petScreen.frame.width,
            height: petScreen.frame.height
        )
        for info in infoList {
            guard let pid = info[kCGWindowOwnerPID as String] as? Int32, pid != selfPid else { continue }
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0 else { continue }
            let owner = (info[kCGWindowOwnerName as String] as? String) ?? ""
            if owner == "Dock" || owner == "Window Server" || owner == "ControlCenter" || owner == "NotificationCenter" {
                continue
            }
            guard let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else { continue }
            let inter = bounds.intersection(petCgRect)
            if !inter.isNull && inter.width >= petCgRect.width - 4.0 && inter.height >= petCgRect.height - 4.0 {
                return true
            }
        }
        return false
    }

    private func isCursorOverFrog() -> Bool {
        guard let win = window else { return false }
        let mouseScreen = NSEvent.mouseLocation
        let winPt = win.convertPoint(fromScreen: mouseScreen)
        let p = convert(winPt, from: nil)
        let r = NSRect(x: (winWidth - frogSize) / 2.0, y: frogTop, width: frogSize, height: frogSize)
        return r.contains(p)
    }

    private func currentIdleGeometry() -> (dst: NSRect, scaleX: CGFloat, scaleY: CGFloat) {
        let size = frogSize
        let breath = sin(CGFloat(tickN) * 0.14)
        let scaleX = 1.0 + 0.010 * breath + springPos
        let scaleY = 1.0 - 0.008 * breath - springPos * 0.85
        let drawW = size * scaleX
        let drawH = size * scaleY
        let anchorX = winWidth / 2.0
        let anchorY = frogBottom
        let dst = NSRect(x: anchorX - drawW / 2.0, y: anchorY - drawH, width: drawW, height: drawH)
        return (dst, scaleX, scaleY)
    }

    private func updateHeadAndEyes(redraw: inout Bool) {
        if strollStepsLeft > 0 && !isCursorOverFrog() {
            lookMode = 0
            facingRight = (strollDir > 0)
            return
        }
        guard let win = window else { return }
        let mouseScreen = NSEvent.mouseLocation
        let winFrame = win.frame
        let bodyCx = winFrame.origin.x + winWidth / 2.0
        let bodyCy = winFrame.origin.y + (winHeight - frogTop - frogSize * 0.42)
        let dx = mouseScreen.x - bodyCx
        let dyScreen = mouseScreen.y - bodyCy
        let dist = hypot(dx, dyScreen)

        if dx > 75.0 * sizeScale && !facingRight {
            facingRight = true
            if !dragging { springPos = -0.04; springVel = 0.20 }
            redraw = true
        } else if dx < -75.0 * sizeScale && facingRight {
            facingRight = false
            if !dragging { springPos = -0.04; springVel = 0.20 }
            redraw = true
        }

        let prevMode = lookMode
        if stareEndTick > tickN {
            if lookMode != 1 && lookMode != 3 { lookMode = 1 }
        } else {
            if tickN >= nextStareTick && bubbleText.isEmpty && !dragging {
                lookMode = 1
                stareEndTick = tickN + Int.random(in: 60...96)
                nextStareTick = tickN + Int.random(in: 320...560)
            } else if dist < frogSize * 0.78 || (abs(dx) < frogSize * 0.36 && dist < frogSize * 1.25) {
                lookMode = (dist < frogSize * 0.58 && dyScreen > frogSize * 0.24) ? 2 : 1
            } else if lookMode == 1 || lookMode == 2 {
                if dist > frogSize * 1.12 && abs(dx) > frogSize * 0.52 {
                    lookMode = 0
                }
            } else {
                lookMode = 0
            }
        }

        if prevMode != lookMode { redraw = true }

        // 摸头连续左右搓动自动触发「发射小心心」
        if !dragging && bubbleText.isEmpty {
            let winPt = win.convertPoint(fromScreen: mouseScreen)
            let p = convert(winPt, from: nil)
            let rx = p.x - winWidth / 2.0
            let ry = (p.y - frogTop) / frogSize
            let nowUp = ProcessInfo.processInfo.systemUptime
            if abs(rx) < frogSize * 0.36 && ry >= 0.0 && ry < 0.36 {
                if headRubLastDir == 0 && headRubLastX == 0.0 {
                    headRubLastX = mouseScreen.x
                }
                let diff = mouseScreen.x - headRubLastX
                if abs(diff) >= 12.0 * sizeScale {
                    let dir = (diff > 0) ? 1 : -1
                    headRubLastX = mouseScreen.x
                    if nowUp - headRubWindowStart > 1.5 {
                        headRubCount = 0
                        headRubWindowStart = nowUp
                    }
                    if dir != headRubLastDir && headRubLastDir != 0 {
                        headRubCount += 1
                    }
                    headRubLastDir = dir
                    if headRubCount >= 5 {
                        headRubCount = 0
                        headRubLastDir = 0
                        startLove()
                        return
                    }
                }
            } else if nowUp - headRubWindowStart > 1.6 {
                headRubCount = 0
                headRubLastDir = 0
                headRubLastX = 0.0
            }
        }
    }

    private func updateEyeTracking() -> Bool {
        guard let win = window else { return false }
        let geom = currentIdleGeometry()
        let dst = geom.dst
        let mouseScreen = NSEvent.mouseLocation
        let winOrigin = win.frame.origin

        let pxNorm = facingRight ? (1.0 - Self.pupilCenterNorm.x) : Self.pupilCenterNorm.x
        let pupilWinX = dst.origin.x + pxNorm * dst.width
        let pupilWinYTop = dst.origin.y + Self.pupilCenterNorm.y * dst.height
        let pupilScreenX = winOrigin.x + pupilWinX
        let pupilScreenY = winOrigin.y + (winHeight - pupilWinYTop)

        let dx = mouseScreen.x - pupilScreenX
        let dy = -(mouseScreen.y - pupilScreenY)
        let dist = hypot(dx, dy)
        let factor = dist > 1e-6 ? (tanh(dist / 220.0) / dist) : 0.0
        let limX = Self.eyeLimitNorm.width * frogSize
        let limY = Self.eyeLimitNorm.height * frogSize
        let target = NSPoint(x: limX * dx * factor, y: limY * dy * factor)

        let blend: CGFloat = 0.28
        let nx = eyeOffset.x + (target.x - eyeOffset.x) * blend
        let ny = eyeOffset.y + (target.y - eyeOffset.y) * blend
        let changed = abs(nx - eyeOffset.x) > 0.02 || abs(ny - eyeOffset.y) > 0.02
        eyeOffset = NSPoint(x: nx, y: ny)
        return changed
    }

    private func stepStroll() {
        strollStepsLeft -= 1
        guard let win = window else { return }
        let origin = win.frame.origin
        let stepX = strollDir * 2.6 * sizeScale
        let candidate = NSPoint(x: origin.x + stepX, y: origin.y)
        let clamped = clampedWindowOrigin(candidate)
        if abs(clamped.x - origin.x) < 0.5 {
            strollDir = -strollDir
        } else {
            win.setFrameOrigin(clamped)
        }
    }

    // MARK: - 视频同款召唤演出

    private func startSummonForFile(_ path: String) {
        guard let win = window else { return }
        guard let identity = Self.fileIdentity(path) else {
            showFromStatusBar()
            setState(.idle)
            showTemporaryBubble("找不到这个文件了…", durationMs: 2200)
            return
        }
        userHidden = false
        hiddenByFullscreen = false
        strollStepsLeft = 0
        targetPath = path
        confirmedIdentity = identity
        let icon = NSWorkspace.shared.icon(forFile: path)
        icon.size = NSSize(width: 128, height: 128)
        targetIcon = icon
        clearBubbleImmediate()
        confirmTitle = ""
        confirmSubtitle = ""

        let cur = NSEvent.mouseLocation
        let scr = NSScreen.screens.first(where: { $0.frame.contains(cur) }) ?? win.screen ?? NSScreen.main
        let vf = scr?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        let fingerOffX = 0.283 * frogSize + 32.0 * sizeScale
        let desiredX: CGFloat
        if cur.x - vf.minX < winWidth / 2.0 + 125.0 * sizeScale {
            pointCardOnLeft = true
            desiredX = cur.x - winWidth / 2.0 + fingerOffX
        } else {
            pointCardOnLeft = false
            desiredX = cur.x - winWidth / 2.0 - fingerOffX
        }
        let desiredY = cur.y - (winHeight - frogTop - frogSize * 0.48)
        let clampedTarget = clampedWindowOrigin(NSPoint(x: desiredX, y: desiredY))
        summonTargetOrigin = clampedTarget
        summonedNearCursor = true

        if !win.isVisible {
            win.setFrameOrigin(NSPoint(x: vf.maxX - 24.0 * sizeScale, y: clampedTarget.y))
            win.orderFrontRegardless()
        } else if st == .peek {
            win.setFrameOrigin(NSPoint(x: vf.maxX - winWidth, y: win.frame.origin.y))
        }

        facingRight = (summonTargetOrigin.x >= win.frame.origin.x)
        summonStepSfxTick = tickN
        setState(.summonWalk)
        needsDisplay = true
    }

    private func stepSummonWalk() {
        guard let win = window else { return }
        let origin = win.frame.origin
        let dx = summonTargetOrigin.x - origin.x
        let dy = summonTargetOrigin.y - origin.y
        let dist = hypot(dx, dy)
        let speed = 13.5 * sizeScale

        if tickN - summonStepSfxTick >= 6 {
            summonStepSfxTick = tickN
            playSound(sdStep)
        }

        if dist <= speed {
            win.setFrameOrigin(summonTargetOrigin)
            setState(.summonGreet)
            playRoleLaugh()
            needsDisplay = true
            return
        }

        facingRight = (dx >= 0)
        let next = NSPoint(x: origin.x + dx / dist * speed, y: origin.y + dy / dist * speed)
        win.setFrameOrigin(next)
        needsDisplay = true
    }

    private func goRunAway() {
        targetIcon = nil
        confirmTitle = ""
        confirmSubtitle = ""
        clearBubbleImmediate()
        runAwayDir = -1.0
        facingRight = (runAwayDir > 0)
        summonStepSfxTick = tickN
        setState(.runAway)
        needsDisplay = true
    }

    private func stepRunAway() {
        guard let win = window else { return }
        let speed = max(8.0, 17.0 * sizeScale)
        var origin = win.frame.origin
        origin.x += runAwayDir * speed
        win.setFrameOrigin(origin)

        if tickN - summonStepSfxTick >= 5 {
            summonStepSfxTick = tickN
            playSound(sdStep)
        }

        let sf = (win.screen ?? NSScreen.main)?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        if origin.x < sf.minX - winWidth - 20.0 || origin.x > sf.maxX + 20.0 {
            setState(.idle)
            userHidden = true
            win.orderOut(nil)
            return
        }
        needsDisplay = true
    }

    private func stepDropFall() {
        guard let win = window else { return }
        fallVy -= 2.9 * sizeScale
        var origin = win.frame.origin
        origin.y += fallVy
        if origin.y <= fallTargetOriginY {
            origin.y = fallTargetOriginY
            win.setFrameOrigin(origin)
            springPos = -0.15
            springVel = 0.45
            setState(.cry)
            playSound(sdCry)
            showTemporaryBubble(Bool.random() ? "呜呜呜摔疼了…打工蛙也是有尊严的！" : "轻点扔嘛！屁股都要摔成八瓣了！", durationMs: 2200, force: true)
            needsDisplay = true
            return
        }
        win.setFrameOrigin(origin)
        needsDisplay = true
    }

    private func clearBubbleIfIdle() {
        if st == .idle {
            bubbleText = ""
            confirmTitle = ""
            confirmSubtitle = ""
            needsDisplay = true
        }
    }

    private func enterPeekMode() {
        guard let win = window else { return }
        userHidden = false
        hiddenByFullscreen = false
        strollStepsLeft = 0
        confirmTitle = ""
        confirmSubtitle = ""
        clearBubbleImmediate()
        let vf = (win.screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        var ny = win.frame.origin.y
        if ny + winHeight > vf.maxY { ny = vf.maxY - winHeight }
        if ny < vf.minY { ny = vf.minY }
        win.setFrameOrigin(NSPoint(x: vf.maxX - winWidth, y: ny))
        win.orderFrontRegardless()
        setState(.peek)
        needsDisplay = true
    }

    private func unpeekToIdle() {
        guard let win = window else { return }
        let vf = (win.screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let newX = vf.maxX - winWidth - 30.0 * sizeScale
        win.setFrameOrigin(NSPoint(x: newX, y: win.frame.origin.y))
        setState(.idle)
        springPos = -0.06
        springVel = 0.34
        needsDisplay = true
    }

    private func resetToBottomRight() {
        guard let win = window else { return }
        userHidden = false
        hiddenByFullscreen = false
        strollStepsLeft = 0
        let vf = (NSScreen.main ?? win.screen)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let nx = vf.maxX - winWidth - 30.0 * sizeScale
        let ny = vf.minY + 30.0 * sizeScale
        win.setFrameOrigin(NSPoint(x: nx, y: ny))
        win.orderFrontRegardless()
        setState(.idle)
        lookMode = 1
        stareEndTick = tickN + 60
        springPos = -0.07
        springVel = 0.34
        showTemporaryBubble("咻——闪现归位！随时准备干饭～", durationMs: 2000)
    }

    // MARK: - 拖放文件支持

    private func bitmapRep(for image: NSImage) -> NSBitmapImageRep? {
        let key = ObjectIdentifier(image)
        if let cached = bitmapRepCache[key] { return cached }
        if image === imgIdle, let rep = idleBitmapRep {
            bitmapRepCache[key] = rep
            return rep
        }
        if let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) {
            bitmapRepCache[key] = rep
            return rep
        }
        return nil
    }

    private func activeIdleSprite() -> (image: NSImage, flipX: Bool) {
        if isChasingMouse {
            return (imgRuns[(tickN / 2) % imgRuns.count], facingRight)
        }
        if strollStepsLeft > 0 && !isCursorOverFrog() {
            return (imgWalks[(tickN / 4) % 8], strollDir > 0)
        }
        if idlePose == "belly" && (lookMode == 0 || lookMode == 1) { return (imgIdleBelly, facingRight) }
        if lookMode == 1 { return (imgLookFront, facingRight) }
        if lookMode == 2 { return (imgLookListen, facingRight) }
        if lookMode == 3 { return (imgLooks[glanceIdx % imgLooks.count], facingRight) }
        return (imgLooks[0], facingRight)
    }

    private func isOpaqueOnFrog(_ pointInWindow: NSPoint) -> Bool {
        let p = convert(pointInWindow, from: nil)
        let frogRect = (st == .peek)
            ? NSRect(x: winWidth - frogSize, y: frogTop, width: frogSize, height: frogSize)
            : currentIdleGeometry().dst
        guard frogRect.contains(p) else { return false }

        var targetImg: NSImage
        var isFlippedX = false
        switch st {
        case .idle:
            let active = activeIdleSprite()
            targetImg = (active.image === imgIdleNoPupil) ? imgIdle : active.image
            isFlippedX = active.flipX
        case .rest: targetImg = imgRest
        case .peek: targetImg = imgPeek
        case .sad, .cry: targetImg = imgSad
        case .wave: targetImg = imgWaves[(tickN / 5) % imgWaves.count]
        case .clap: targetImg = imgClaps[(tickN / 5) % imgClaps.count]
        case .dance: targetImg = imgDances[(tickN / 4) % imgDances.count]
        case .handDance: targetImg = imgHandDances[(tickN / 3) % imgHandDances.count]
        case .seqAngry: targetImg = imgSeqAngry
        case .seqPhone: targetImg = (elapsedMs() < 1800) ? imgSeqPhone : imgHandDances[(tickN / 3) % imgHandDances.count]
        case .feedCheer: targetImg = imgFeedCheer
        case .thunderLaugh:
            let idx = min(47, max(0, Int(elapsedMs() * 48.0 / thunderDurMs)))
            targetImg = (idx < imgThunderFrames.count) ? imgThunderFrames[idx] : imgLaughs[idx % imgLaughs.count]
        case .think: targetImg = imgThinks[(tickN / 9) % imgThinks.count]
        case .peace: targetImg = imgPeace
        case .snack: targetImg = (elapsedMs() < 520) ? imgMouth : imgChew
        case .flip: targetImg = (elapsedMs() < 220) ? imgLooks[0] : (elapsedMs() < 920 ? imgHold : imgPeace)
        case .love: targetImg = imgWaves[(tickN / 5) % imgWaves.count]
        case .dizzy: targetImg = (dizzySkipSpin || elapsedMs() >= 1050.0) ? imgSad : imgLookFront
        default: return true
        }
        var dummyEyes = false
        targetImg = mapImageForActiveRole(targetImg, drawEyes: &dummyEyes)

        guard let rep = bitmapRep(for: targetImg), rep.pixelsWide > 0, rep.pixelsHigh > 0 else {
            return true
        }
        var u = (p.x - frogRect.minX) / frogRect.width
        if isFlippedX { u = 1.0 - u }
        let v = (p.y - frogRect.minY) / frogRect.height
        let px = min(rep.pixelsWide - 1, max(0, Int(u * CGFloat(rep.pixelsWide))))
        let py = min(rep.pixelsHigh - 1, max(0, Int(v * CGFloat(rep.pixelsHigh))))
        if let color = rep.colorAt(x: px, y: py) {
            return color.alphaComponent > 0.08
        }
        return true
    }

    private func canAcceptDropNow() -> Bool {
        return st == .idle || Self.isPoseState(st)
    }

    private func dragOperation(for sender: NSDraggingInfo) -> NSDragOperation {
        guard canAcceptDropNow(), isOpaqueOnFrog(sender.draggingLocation) else { return [] }
        let urls = extractRawFileURLs(sender)
        guard urls.count == 1, Self.existsPath(urls[0].path) else { return [] }
        let mask = sender.draggingSourceOperationMask
        if mask.contains(.copy) { return .copy }
        if mask.contains(.generic) { return .generic }
        return []
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        return dragOperation(for: sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        return dragOperation(for: sender)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard canAcceptDropNow(), isOpaqueOnFrog(sender.draggingLocation) else { return false }
        let urls = extractRawFileURLs(sender)
        if urls.count > 1 {
            if st == .idle {
                showTemporaryBubble("一次只能吃一个文件哦～", durationMs: 2200)
            }
            return false
        }
        guard urls.count == 1, Self.existsPath(urls[0].path) else { return false }
        if st != .idle { setState(.idle) }
        clearBubbleImmediate()
        pointCardOnLeft = false
        summonedNearCursor = false
        confirmEat(urls[0].path)
        return true
    }

    private func extractRawFileURLs(_ sender: NSDraggingInfo) -> [URL] {
        let pb = sender.draggingPasteboard
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        guard let urls = pb.readObjects(forClasses: [NSURL.self], options: options) as? [URL] else {
            return []
        }
        return urls.filter { $0.isFileURL }
    }

    // MARK: - 鼠标交互与共享菜单

    override func mouseDown(with event: NSEvent) {
        if st == .throwOut || st == .deleting || st == .summonWalk || st == .runAway || st == .dropFall { return }
        if !recentClickTimes.isEmpty {
            singleClickWorkItem?.cancel()
            singleClickWorkItem = nil
        }
        strollStepsLeft = 0
        dragging = true
        moved = false
        downScreen = NSEvent.mouseLocation
        downWin = window?.frame.origin ?? .zero
        lastDragScreenY = downScreen.y
        lastDragUptime = ProcessInfo.processInfo.systemUptime
        dragVyScreen = 0.0
        dragShakeCount = 0
        dragShakeLastDir = 0
        dragShakeLastX = downScreen.x
        dragShakeStart = lastDragUptime
    }

    override func mouseDragged(with event: NSEvent) {
        if !dragging || st == .throwOut || st == .dialog || st == .deleting || st == .summonWalk || st == .runAway || st == .dropFall { return }
        let cur = NSEvent.mouseLocation
        let now = ProcessInfo.processInfo.systemUptime
        let dt = max(0.008, now - lastDragUptime)
        let instVy = (cur.y - lastDragScreenY) / CGFloat(dt / 0.025)
        dragVyScreen = dragVyScreen * 0.55 + instVy * 0.45
        lastDragScreenY = cur.y
        lastDragUptime = now

        let sdx = cur.x - dragShakeLastX
        if abs(sdx) >= 18.0 * sizeScale {
            let dir = (sdx > 0) ? 1 : -1
            dragShakeLastX = cur.x
            if now - dragShakeStart > 1.2 {
                dragShakeCount = 0
                dragShakeStart = now
            }
            if dir != dragShakeLastDir && dragShakeLastDir != 0 {
                dragShakeCount += 1
            }
            dragShakeLastDir = dir
        }

        let dx = cur.x - downScreen.x
        let dy = cur.y - downScreen.y
        if !moved && (abs(dx) > 4 || abs(dy) > 4) {
            moved = true
            doubleClickWorkItem?.cancel()
            doubleClickWorkItem = nil
            singleClickWorkItem?.cancel()
            singleClickWorkItem = nil
            recentClickTimes.removeAll()
            if st == .thunderLaugh {
                interruptThunderLaugh()
            } else if Self.isPoseState(st) {
                setState(.idle)
            }
        }
        if moved {
            let candidate = NSPoint(x: downWin.x + dx, y: downWin.y + dy)
            window?.setFrameOrigin(clampedWindowOrigin(candidate))
            needsDisplay = true
        }
    }

    private func clampedWindowOrigin(_ origin: NSPoint) -> NSPoint {
        let frogCenterOffsetX = winWidth / 2.0
        let frogCenterOffsetY = winHeight - (frogBottom - frogSize / 2.0)
        let center = NSPoint(x: origin.x + frogCenterOffsetX, y: origin.y + frogCenterOffsetY)

        let screens = NSScreen.screens
        guard !screens.isEmpty else { return origin }

        var targetScreen = screens.first(where: { $0.frame.contains(center) }) ?? window?.screen ?? NSScreen.main ?? screens[0]
        if let best = screens.min(by: { distanceSquared(center, to: $0.visibleFrame) < distanceSquared(center, to: $1.visibleFrame) }) {
            if !targetScreen.frame.contains(center) {
                targetScreen = best
            }
        }
        let vf = targetScreen.visibleFrame
        let clampedCenterX = min(max(center.x, vf.minX + 40.0), vf.maxX - 40.0)
        let clampedCenterY = min(max(center.y, vf.minY + 40.0), vf.maxY - 40.0)
        var outX = clampedCenterX - frogCenterOffsetX
        var outY = clampedCenterY - frogCenterOffsetY
        if outY + winHeight > vf.maxY {
            outY = vf.maxY - winHeight
        }
        if outX < vf.minX - winWidth * 0.25 { outX = vf.minX - winWidth * 0.25 }
        return NSPoint(x: outX, y: outY)
    }

    private func distanceSquared(_ p: NSPoint, to rect: NSRect) -> CGFloat {
        let cx = min(max(p.x, rect.minX), rect.maxX)
        let cy = min(max(p.y, rect.minY), rect.maxY)
        let dx = p.x - cx
        let dy = p.y - cy
        return dx * dx + dy * dy
    }

    override func mouseUp(with event: NSEvent) {
        let wasMoved = moved
        dragging = false
        if wasMoved {
            if let win = window, st == .idle {
                let vf = (win.screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
                if win.frame.origin.x + winWidth / 2.0 >= vf.maxX - 62.0 * sizeScale || NSEvent.mouseLocation.x >= vf.maxX - 28.0 {
                    enterPeekMode()
                    return
                }
                let groundOriginY = vf.minY + 26.0 * sizeScale
                let flickedFast = (dragVyScreen > 9.5 || dragVyScreen < -11.5)
                let droppedHigh = (win.frame.origin.y > groundOriginY + 110.0 * sizeScale && (dragVyScreen > 5.5 || dragVyScreen < -7.5))
                if flickedFast || droppedHigh {
                    fallTargetOriginY = groundOriginY
                    fallVy = max(-6.0 * sizeScale, min(8.0 * sizeScale, dragVyScreen * 0.6))
                    setState(.dropFall)
                    needsDisplay = true
                    return
                }
                if dragShakeCount >= 4 && (ProcessInfo.processInfo.systemUptime - dragShakeStart <= 1.2) {
                    dragShakeCount = 0
                    startDizzy(skipSpin: true)
                    return
                }
            }
            springPos = -0.07
            springVel = 0.36
            needsDisplay = true
            return
        }

        let p = convert(event.locationInWindow, from: nil)
        if st == .confirm {
            for (i, rect) in btnRects.enumerated() {
                if rect.contains(p) {
                    if i == 0 { startEat() } else { refuse() }
                    return
                }
            }
            return
        }
        if st == .peek {
            unpeekToIdle()
            return
        }
        if st == .thunderLaugh {
            interruptThunderLaugh()
            return
        }
        if Self.isPoseState(st) {
            setState(.idle)
            clearBubbleImmediate()
            springPos = 0.07
            springVel = -0.32
            needsDisplay = true
            return
        }
        if st == .idle {
            let ry = (p.y - frogTop) / frogSize
            handleIdleClick(ry: ry)
        }
    }

    private func handleIdleClick(ry: CGFloat) {
        let now = ProcessInfo.processInfo.systemUptime
        recentClickTimes = recentClickTimes.filter { now - $0 <= 2.5 }
        recentClickTimes.append(now)

        springPos = 0.08
        springVel = -0.34
        needsDisplay = true

        if recentClickTimes.count >= 5 {
            doubleClickWorkItem?.cancel()
            doubleClickWorkItem = nil
            singleClickWorkItem?.cancel()
            singleClickWorkItem = nil
            recentClickTimes.removeAll()
            if activeRole == "naiji" {
                startNaijiMusic()
            } else if rapidLaughStreak >= 1 && (now - lastRapidLaughUptime) <= 20.0 {
                rapidLaughStreak = 0
                startThunderLaugh()
            } else {
                rapidLaughStreak = 1
                lastRapidLaughUptime = now
                goLaugh(fromEating: false, shortOnly: false)
            }
            return
        }

        let n = recentClickTimes.count
        let dblGap = min(0.35, max(0.22, NSEvent.doubleClickInterval))
        if n == 1 {
            singleClickWorkItem?.cancel()
            let item = DispatchWorkItem { [weak self] in
                guard let self = self, self.st == .idle, self.recentClickTimes.count == 1 else { return }
                self.triggerZoneReaction(ry: ry)
            }
            singleClickWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + dblGap + 0.035, execute: item)
        } else if n >= 2 && (recentClickTimes[n - 1] - recentClickTimes[n - 2]) <= dblGap {
            singleClickWorkItem?.cancel()
            singleClickWorkItem = nil
            if n == 2 {
                doubleClickWorkItem?.cancel()
                let item = DispatchWorkItem { [weak self] in
                    guard let self = self, self.st == .idle else { return }
                    self.recentClickTimes.removeAll()
                    self.askFile()
                }
                doubleClickWorkItem = item
                DispatchQueue.main.asyncAfter(deadline: .now() + dblGap, execute: item)
            } else {
                doubleClickWorkItem?.cancel()
                doubleClickWorkItem = nil
            }
        } else {
            recentClickTimes = [now]
            singleClickWorkItem?.cancel()
            let item = DispatchWorkItem { [weak self] in
                guard let self = self, self.st == .idle, self.recentClickTimes.count == 1 else { return }
                self.triggerZoneReaction(ry: ry)
            }
            singleClickWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + dblGap + 0.035, execute: item)
        }
    }

    private func triggerZoneReaction(ry: CGFloat) {
        recentClickTimes.removeAll()
        if ry < 0.34 {
            if Int.random(in: 0..<6) == 0 {
                startPeace(quiet: true)
                showTemporaryBubble("耶～略略略！打不着我吧～", durationMs: 1800)
            } else {
                startWave(quiet: true)
                let headMsgs = ["嘿嘿～摸头长高高还是会变秃？", "再摸要收你摸头费了嗷～", "舒服～赏你个比心挥手！"]
                showTemporaryBubble(headMsgs[Int.random(in: 0..<headMsgs.count)], durationMs: 1600)
            }
        } else if ry < 0.72 {
            let bellyMsgs = ["哈哈别戳！八块腹肌都要笑散架了！", "好痒别闹～再戳给你来一记铁山靠！", "Q 弹小肚皮，手感还可以吧～"]
            goLaugh(fromEating: false, shortOnly: true)
            showTemporaryBubble(bellyMsgs[Int.random(in: 0..<bellyMsgs.count)], durationMs: 1500)
        } else {
            startClap(quiet: true)
            let footMsgs = ["给你鼓鼓掌！今天也是摸鱼大师～", "啪唧啪唧～五星好评！", "脚脚都要被你点出节奏啦～"]
            showTemporaryBubble(footMsgs[Int.random(in: 0..<footMsgs.count)], durationMs: 1600)
        }
    }

    private func startWave(quiet: Bool) {
        strollStepsLeft = 0
        setState(.wave)
        if !quiet { showTemporaryBubble("嗨嗨～你好呀！", durationMs: 1600) }
        needsDisplay = true
    }

    private func startClap(quiet: Bool) {
        strollStepsLeft = 0
        setState(.clap)
        if !quiet { showTemporaryBubble("啪唧啪唧～好耶！", durationMs: 1700) }
        needsDisplay = true
    }

    private func startDance() {
        strollStepsLeft = 0
        naijiMusicActive = false
        sdNaijiMusic?.stop()
        setState(.dance)
        showTemporaryBubble("看我跳支魔性广场舞～♪", durationMs: 3600)
        needsDisplay = true
    }

    private func startNaijiMusic() {
        strollStepsLeft = 0
        setState(.dance)
        naijiMusicActive = true
        showTemporaryBubble("练习时长两年半！鸡你太美～♪ 咯咯哒！", durationMs: 2200)
        playSound(sdNaijiMusic ?? sdNaijiVoice)
        needsDisplay = true
    }

    private func startHandDance() {
        strollStepsLeft = 0
        setState(.handDance)
        handDanceBgmActive = true
        showTemporaryBubble("转手舞开启！BGM 响起来～♪", durationMs: 4000, force: true)
        playSound(sdHandDanceBgm)
        needsDisplay = true
    }

    private static func isValidThunderHotkey(_ k: String) -> Bool {
        return k == "Ctrl+Option+C" || k == "Ctrl+Shift+C" || k == "Option+C" || k == "F9" || k == "None"
    }

    private func removeThunderHotkeyMonitors() {
        if let m = thunderGlobalMonitor {
            NSEvent.removeMonitor(m)
            thunderGlobalMonitor = nil
        }
        if let m = thunderLocalMonitor {
            NSEvent.removeMonitor(m)
            thunderLocalMonitor = nil
        }
    }

    private func matchesThunderHotkey(_ event: NSEvent) -> Bool {
        let hk = thunderHotkey
        if hk == "None" { return false }
        let mods = event.modifierFlags.intersection([.control, .option, .shift, .command])
        switch hk {
        case "Ctrl+Option+C":
            return event.keyCode == 8 && mods == [.control, .option]
        case "Ctrl+Shift+C":
            return event.keyCode == 8 && mods == [.control, .shift]
        case "Option+C":
            return event.keyCode == 8 && mods == [.option]
        case "F9":
            return event.keyCode == 101 && mods.isEmpty
        default:
            return false
        }
    }

    private func setupThunderHotkeyMonitors() {
        removeThunderHotkeyMonitors()
        if thunderHotkey == "None" { return }
        thunderGlobalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] ev in
            guard let self = self else { return }
            if self.matchesThunderHotkey(ev) {
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    if self.st == .thunderLaugh {
                        self.interruptThunderLaugh()
                    } else if self.st != .throwOut && self.st != .deleting {
                        self.showFromStatusBar()
                        self.startThunderLaugh()
                    }
                }
            }
        }
        thunderLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] ev in
            guard let self = self else { return ev }
            if self.matchesThunderHotkey(ev) {
                if self.st == .thunderLaugh {
                    self.interruptThunderLaugh()
                    return nil
                } else if self.st != .throwOut && self.st != .deleting {
                    self.showFromStatusBar()
                    self.startThunderLaugh()
                    return nil
                }
            }
            return ev
        }
    }

    private func startThunderLaugh() {
        strollStepsLeft = 0
        setState(.thunderLaugh)
        thunderLaughAudioActive = true
        showTemporaryBubble("⚡ 奶蛙雷霆大笑！！哇哈哈哈哈哈！！⚡", durationMs: 4200, force: true)
        playSound(sdThunderLaugh ?? sdLaugh)
        needsDisplay = true
    }

    private func interruptThunderLaugh() {
        setState(.idle)
        springPos = 0.09
        springVel = -0.36
        playSound(sdThunderDead)
        showTemporaryBubble("饿啊——！！", durationMs: 1500, force: true)
        needsDisplay = true
    }

    private func startSeqAngry() {
        strollStepsLeft = 0
        setState(.seqAngry)
        showTemporaryBubble("忍不了了！本蛙要发火啦！！", durationMs: 2600, force: true)
        needsDisplay = true
    }

    private func startSeqPhone() {
        strollStepsLeft = 0
        setState(.seqPhone)
        handDanceBgmActive = true
        showTemporaryBubble("喂？摇人！马上炸开舞群！！", durationMs: 1800, force: true)
        playSound(sdHandDanceBgm)
        needsDisplay = true
    }

    private func startFeedCheer() {
        strollStepsLeft = 0
        setState(.feedCheer)
        playRoleGreet()
        showTemporaryBubble("干饭成功！庆祝跳一支～♪", durationMs: 3000, force: true)
        needsDisplay = true
    }

    private func startThrowSnack() {
        strollStepsLeft = 0
        setState(.snack)
        clearBubbleImmediate()
        needsDisplay = true
    }

    private func startThink(quiet: Bool) {
        strollStepsLeft = 0
        setState(.think)
        if !quiet {
            let msgs = ["嗯…先删哪个文件夹能假装很努力？", "让我用仅有的一颗脑仁思考一下…"]
            showTemporaryBubble(msgs[Int.random(in: 0..<msgs.count)], durationMs: 2400)
        }
        needsDisplay = true
    }

    private func startPeace(quiet: Bool) {
        strollStepsLeft = 0
        setState(.peace)
        springPos = 0.06
        springVel = -0.28
        if !quiet {
            let msgs = ["耶～略略略！打不着我吧～", "剪刀手上线！本蛙今天可不可爱？"]
            showTemporaryBubble(msgs[Int.random(in: 0..<msgs.count)], durationMs: 2200)
        }
        needsDisplay = true
    }

    private func startFlip() {
        strollStepsLeft = 0
        flipLandTriggered = false
        setState(.flip)
        clearBubbleImmediate()
        needsDisplay = true
    }

    private func startLove() {
        strollStepsLeft = 0
        setState(.love)
        playRoleGreet()
        showTemporaryBubble("Biubiu～♥ 发射今日份暴击爱心！", durationMs: 2300, force: true)
        needsDisplay = true
    }

    private func startDizzy(skipSpin: Bool) {
        strollStepsLeft = 0
        dizzySkipSpin = skipSpin
        dizzyWobbleShown = false
        setState(.dizzy)
        if !skipSpin { clearBubbleImmediate() }
        needsDisplay = true
    }

    func populateMenu(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.autoenablesItems = false

        let isVisible = window?.isVisible ?? true
        let canInteract = (st == .idle || Self.isPoseState(st))
        let feedItem = NSMenuItem(title: "喂个文件…", action: #selector(menuAskFile), keyEquivalent: "")
        feedItem.target = self
        feedItem.isEnabled = canInteract
        menu.addItem(feedItem)

        let snackItem = NSMenuItem(title: "投喂小零食", action: #selector(menuThrowSnack), keyEquivalent: "")
        snackItem.target = self
        snackItem.isEnabled = canInteract
        menu.addItem(snackItem)

        let roleSub = NSMenu(title: "切换角色")
        roleSub.autoenablesItems = false
        refreshCustomRoles()
        addRoleMenuItem(roleSub, label: "奶蛙（经典）", roleKey: "naiwa")
        addRoleMenuItem(roleSub, label: "奶粉（粉色）", roleKey: "naifen")
        addRoleMenuItem(roleSub, label: "奶鼠", roleKey: "naishu")
        addRoleMenuItem(roleSub, label: "奶狗", roleKey: "naigou")
        addRoleMenuItem(roleSub, label: "奶蛋", roleKey: "naidan")
        addRoleMenuItem(roleSub, label: "奶鸡", roleKey: "naiji")
        for cname in customRoles.keys.sorted() {
            addRoleMenuItem(roleSub, label: "自定义：\(cname)", roleKey: "custom:\(cname)")
        }
        roleSub.addItem(.separator())
        let openRoleItem = NSMenuItem(title: "自定义角色目录…", action: #selector(menuOpenCustomCharactersFolder), keyEquivalent: "")
        openRoleItem.target = self
        roleSub.addItem(openRoleItem)
        let roleRoot = NSMenuItem(title: "切换角色", action: nil, keyEquivalent: "")
        roleRoot.submenu = roleSub
        menu.addItem(roleRoot)

        let statsItem = NSMenuItem(title: formatStatsLabel(), action: nil, keyEquivalent: "")
        statsItem.isEnabled = false

        let actSub = NSMenu(title: "动作表演")
        actSub.autoenablesItems = false
        for (title, sel) in [
            ("招牌魔性舞蹈", #selector(menuDanceNow)),
            ("转手舞（带BGM）", #selector(menuHandDanceNow)),
            ("😡", #selector(menuSeqAngryNow)),
            ("打电话·炸开舞群", #selector(menuSeqPhoneNow)),
            ("喂食庆祝舞蹈", #selector(menuFeedCheerNow)),
            ("雷霆大笑 ⚡", #selector(menuThunderLaughNow)),
            ("挥手打招呼", #selector(menuWaveNow)),
            ("鼓掌喝彩", #selector(menuClapNow)),
            ("托腮思考", #selector(menuThinkNow)),
            ("比耶吐舌卖萌", #selector(menuPeaceNow)),
            ("原地后空翻", #selector(menuFlipNow)),
            ("发射小心心", #selector(menuLoveNow)),
            ("转圈圈头晕", #selector(menuDizzyNow)),
            ("捧腹大笑！", #selector(menuLaughNow)),
            ("委屈哭泣", #selector(menuCryNow))
        ] {
            let ai = NSMenuItem(title: title, action: sel, keyEquivalent: "")
            ai.target = self
            ai.isEnabled = canInteract
            actSub.addItem(ai)
        }
        actSub.addItem(.separator())
        for (title, sel) in [
            ("躺平休息（Zzz）", #selector(menuRestPose)),
            ("右贴边探头", #selector(menuPeekPose)),
            ("恢复站立", #selector(menuIdlePose))
        ] {
            let ai = NSMenuItem(title: title, action: sel, keyEquivalent: "")
            ai.target = self
            ai.isEnabled = canInteract
            actSub.addItem(ai)
        }
        let actRoot = NSMenuItem(title: "动作表演", action: nil, keyEquivalent: "")
        actRoot.submenu = actSub
        actRoot.isEnabled = canInteract
        menu.addItem(actRoot)

        let healthSub = NSMenu(title: "健康提醒")
        healthSub.autoenablesItems = false
        let pomoLabel: String
        if pomodoroEndUptime > 0 {
            let mins = max(1, Int(ceil((pomodoroEndUptime - ProcessInfo.processInfo.systemUptime) / 60.0)))
            pomoLabel = "取消番茄钟（剩\(mins)分）"
        } else {
            pomoLabel = "25分钟番茄钟"
        }
        let pomoItem = NSMenuItem(title: pomoLabel, action: #selector(menuTogglePomodoro), keyEquivalent: "")
        pomoItem.target = self
        pomoItem.state = (pomodoroEndUptime > 0) ? .on : .off
        healthSub.addItem(pomoItem)

        let waterItem = NSMenuItem(title: "45分钟喝水提醒", action: #selector(menuToggleWaterReminder), keyEquivalent: "")
        waterItem.target = self
        waterItem.state = waterReminderEnabled ? .on : .off
        healthSub.addItem(waterItem)

        let healthRoot = NSMenuItem(title: "健康提醒", action: nil, keyEquivalent: "")
        healthRoot.submenu = healthSub
        menu.addItem(healthRoot)

        menu.addItem(statsItem)
        menu.addItem(.separator())

        let settingsSub = NSMenu(title: "设置")
        settingsSub.autoenablesItems = false

        let strollItem = NSMenuItem(title: "自主散步", action: #selector(menuToggleStroll), keyEquivalent: "")
        strollItem.target = self
        strollItem.state = autoStroll ? .on : .off
        settingsSub.addItem(strollItem)

        let chaseItem = NSMenuItem(title: "逗宠追鼠标", action: #selector(menuToggleChaseMouse), keyEquivalent: "")
        chaseItem.target = self
        chaseItem.state = chaseMouseMode ? .on : .off
        settingsSub.addItem(chaseItem)

        let bubbleItem = NSMenuItem(title: "气泡台词", action: #selector(menuToggleBubbles), keyEquivalent: "")
        bubbleItem.target = self
        bubbleItem.state = bubblesEnabled ? .on : .off
        settingsSub.addItem(bubbleItem)

        settingsSub.addItem(.separator())

        let finderItem = NSMenuItem(title: "访达右键召唤删文件", action: #selector(menuToggleFinderService), keyEquivalent: "")
        finderItem.target = self
        finderItem.state = Self.isFinderServiceInstalled() ? .on : .off
        settingsSub.addItem(finderItem)

        let runAwayItem = NSMenuItem(title: "吃完跑走隐藏", action: #selector(menuToggleRunAway), keyEquivalent: "")
        runAwayItem.target = self
        runAwayItem.state = runAwayAfterEat ? .on : .off
        settingsSub.addItem(runAwayItem)

        let autoItem = NSMenuItem(title: "吃完飞走退出", action: #selector(menuToggleAutoThrow), keyEquivalent: "")
        autoItem.target = self
        autoItem.state = autoThrowAfterEat ? .on : .off
        settingsSub.addItem(autoItem)

        settingsSub.addItem(.separator())

        let fsItem = NSMenuItem(title: "全屏自动隐藏", action: #selector(menuToggleFullscreenHide), keyEquivalent: "")
        fsItem.target = self
        fsItem.state = autoHideFullscreen ? .on : .off
        settingsSub.addItem(fsItem)

        let muteItem = NSMenuItem(title: "音效静音", action: #selector(menuToggleMute), keyEquivalent: "")
        muteItem.target = self
        muteItem.state = soundMuted ? .on : .off
        settingsSub.addItem(muteItem)

        let topItem = NSMenuItem(title: "始终置顶", action: #selector(menuToggleAlwaysOnTop), keyEquivalent: "")
        topItem.target = self
        topItem.state = alwaysOnTop ? .on : .off
        settingsSub.addItem(topItem)

        let loginItem = NSMenuItem(title: "开机自启", action: #selector(menuToggleLaunchAtLogin), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = Self.isLaunchAtLoginEnabled() ? .on : .off
        settingsSub.addItem(loginItem)

        settingsSub.addItem(.separator())

        let poseSubmenu = NSMenu(title: "待机站姿")
        poseSubmenu.autoenablesItems = false
        for (title, key) in [("抱胸站立", "crossed"), ("扶肚站立", "belly")] {
            let pi = NSMenuItem(title: title, action: #selector(menuSetIdlePose(_:)), keyEquivalent: "")
            pi.target = self
            pi.representedObject = key
            pi.state = (idlePose == key) ? .on : .off
            poseSubmenu.addItem(pi)
        }
        let poseRoot = NSMenuItem(title: "待机站姿", action: nil, keyEquivalent: "")
        poseRoot.submenu = poseSubmenu
        settingsSub.addItem(poseRoot)

        let hkSub = NSMenu(title: "雷霆大笑快捷键")
        hkSub.autoenablesItems = false
        for (label, val) in [
            ("Ctrl+Option+C（默认）", "Ctrl+Option+C"),
            ("Ctrl+Shift+C", "Ctrl+Shift+C"),
            ("Option+C", "Option+C"),
            ("F9", "F9")
        ] {
            let hi = NSMenuItem(title: label, action: #selector(menuSetThunderHotkey(_:)), keyEquivalent: "")
            hi.target = self
            hi.representedObject = val
            hi.state = (thunderHotkey == val) ? .on : .off
            hkSub.addItem(hi)
        }
        hkSub.addItem(.separator())
        let hkOff = NSMenuItem(title: "关闭快捷键", action: #selector(menuSetThunderHotkey(_:)), keyEquivalent: "")
        hkOff.target = self
        hkOff.representedObject = "None"
        hkOff.state = (thunderHotkey == "None") ? .on : .off
        hkSub.addItem(hkOff)
        let hkRoot = NSMenuItem(title: "雷霆大笑快捷键", action: nil, keyEquivalent: "")
        hkRoot.submenu = hkSub
        settingsSub.addItem(hkRoot)

        let sizeSubmenu = NSMenu(title: "大小")
        sizeSubmenu.autoenablesItems = false
        let sizePresets: [(String, CGFloat)] = [
            ("很小(50%)", 0.50), ("小号(65%)", 0.65), ("中号(80%)", 0.80), ("标准(95%)", 0.95),
            ("大号(110%)", 1.10), ("加大(125%)", 1.25), ("特大(140%)", 1.40), ("最大(150%)", 1.50)
        ]
        for (label, val) in sizePresets {
            let si = NSMenuItem(title: label, action: #selector(menuChangeSize(_:)), keyEquivalent: "")
            si.target = self
            si.representedObject = NSNumber(value: Double(val))
            si.state = abs(sizeScale - val) < 0.025 ? .on : .off
            sizeSubmenu.addItem(si)
        }
        sizeSubmenu.addItem(.separator())
        let sizeUpItem = NSMenuItem(title: "放大 5%", action: #selector(menuSizeStepUp), keyEquivalent: "")
        sizeUpItem.target = self
        sizeUpItem.isEnabled = (sizeScale < 1.495)
        sizeSubmenu.addItem(sizeUpItem)
        let sizeDownItem = NSMenuItem(title: "缩小 5%", action: #selector(menuSizeStepDown), keyEquivalent: "")
        sizeDownItem.target = self
        sizeDownItem.isEnabled = (sizeScale > 0.505)
        sizeSubmenu.addItem(sizeDownItem)
        let sizeRoot = NSMenuItem(title: "调整大小", action: nil, keyEquivalent: "")
        sizeRoot.submenu = sizeSubmenu
        settingsSub.addItem(sizeRoot)

        let resetItem = NSMenuItem(title: "归位右下角", action: #selector(menuResetPosition), keyEquivalent: "")
        resetItem.target = self
        resetItem.isEnabled = (st != .throwOut && st != .deleting)
        settingsSub.addItem(resetItem)

        let throwItem = NSMenuItem(title: "旋转飞走！", action: #selector(menuThrowNow), keyEquivalent: "")
        throwItem.target = self
        throwItem.isEnabled = (st != .throwOut && st != .deleting)
        settingsSub.addItem(throwItem)

        let settingsRoot = NSMenuItem(title: "设置", action: nil, keyEquivalent: "")
        settingsRoot.submenu = settingsSub
        menu.addItem(settingsRoot)

        let visItem = NSMenuItem(title: isVisible ? "隐藏到菜单栏" : "显示奶蛙", action: #selector(menuToggleVisible), keyEquivalent: "")
        visItem.target = self
        menu.addItem(visItem)

        let quitItem = NSMenuItem(title: "退出", action: #selector(menuQuit), keyEquivalent: "")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    override func rightMouseUp(with event: NSEvent) {
        guard st != .throwOut && st != .deleting && st != .summonWalk && st != .runAway else { return }
        let menu = NSMenu(title: "奶蛙菜单")
        populateMenu(menu)
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    @objc private func menuToggleVisible() {
        guard let win = window else { return }
        if win.isVisible {
            userHidden = true
            win.orderOut(nil)
        } else {
            showFromStatusBar()
        }
    }

    @objc private func menuAskFile() {
        showFromStatusBar()
        if st != .idle { setState(.idle) }
        askFile()
    }

    @objc private func menuDanceNow() { showFromStatusBar(); startDance() }
    @objc private func menuThrowSnack() { showFromStatusBar(); startThrowSnack() }
    @objc private func menuOpenCustomCharactersFolder() { openCustomCharactersFolder() }
    @objc private func menuSelectRole(_ sender: NSMenuItem) {
        guard let roleKey = sender.representedObject as? String else { return }
        activeRole = roleKey
        playRoleGreet()
        showFromStatusBar()
        setState(.wave)
        let firstLine = getRoleStartupGreeting().components(separatedBy: "\n").first ?? "角色切换完成！"
        showTemporaryBubble("切换完成！\(firstLine)", durationMs: 2400, force: true)
        needsDisplay = true
    }

    @objc private func menuToggleChaseMouse() {
        chaseMouseMode.toggle()
        if !chaseMouseMode { isChasingMouse = false }
        if st == .idle && (window?.isVisible ?? false) {
            showTemporaryBubble(chaseMouseMode ? "抓到了！我要满屏幕追你的鼠标啦～" : "追累了～切回佛系散步模式！", durationMs: 2200)
        }
    }

    @objc private func menuTogglePomodoro() {
        let now = ProcessInfo.processInfo.systemUptime
        if pomodoroEndUptime > 0 {
            pomodoroEndUptime = -1.0
            if st == .idle && (window?.isVisible ?? false) {
                showTemporaryBubble("已取消番茄钟～", durationMs: 1800)
            }
        } else {
            pomodoroEndUptime = now + 25.0 * 60.0
            showFromStatusBar()
            showTemporaryBubble("🍅 25 分钟番茄钟启动！专注干活，到点本蛙喊你～", durationMs: 2600, force: true)
        }
    }

    @objc private func menuToggleWaterReminder() {
        waterReminderEnabled.toggle()
        nextWaterReminderUptime = waterReminderEnabled ? (ProcessInfo.processInfo.systemUptime + 45.0 * 60.0) : -1.0
        if st == .idle && (window?.isVisible ?? false) {
            showTemporaryBubble(waterReminderEnabled ? "💧 已开启！每 45 分钟本蛙督促你喝口水～" : "已关闭喝水提醒", durationMs: 2200)
        }
    }

    @objc private func menuWaveNow() { showFromStatusBar(); startWave(quiet: false) }
    @objc private func menuClapNow() { showFromStatusBar(); startClap(quiet: false) }
    @objc private func menuThinkNow() { showFromStatusBar(); startThink(quiet: false) }
    @objc private func menuPeaceNow() { showFromStatusBar(); startPeace(quiet: false) }
    @objc private func menuFlipNow() { showFromStatusBar(); startFlip() }
    @objc private func menuLoveNow() { showFromStatusBar(); startLove() }
    @objc private func menuDizzyNow() { showFromStatusBar(); startDizzy(skipSpin: false) }

    @objc private func menuLaughNow() {
        showFromStatusBar()
        goLaugh(fromEating: false, shortOnly: false)
    }

    @objc private func menuCryNow() {
        showFromStatusBar()
        setState(.cry)
        playSound(sdCry)
        showTemporaryBubble("呜呜呜…求安慰…", durationMs: 2200, force: true)
        needsDisplay = true
    }

    @objc private func menuHandDanceNow() { showFromStatusBar(); startHandDance() }
    @objc private func menuSeqAngryNow() { showFromStatusBar(); startSeqAngry() }
    @objc private func menuSeqPhoneNow() { showFromStatusBar(); startSeqPhone() }
    @objc private func menuFeedCheerNow() { showFromStatusBar(); startFeedCheer() }
    @objc private func menuThunderLaughNow() { showFromStatusBar(); startThunderLaugh() }

    @objc private func menuRestPose() {
        showFromStatusBar()
        strollStepsLeft = 0
        setState(.rest)
        showTemporaryBubble("困了困了…本蛙先躺平充会儿电，有活再喊我～", durationMs: 2200, force: true)
        needsDisplay = true
    }

    @objc private func menuPeekPose() { enterPeekMode() }

    @objc private func menuIdlePose() {
        showFromStatusBar()
        returnToIdleWithStare()
    }

    @objc private func menuToggleStroll() {
        autoStroll.toggle()
        if !autoStroll { strollStepsLeft = 0 }
        if st == .idle && (window?.isVisible ?? false) {
            showTemporaryBubble(autoStroll ? "好嘞～我闲着就溜达两步！" : "好嘞～我就乖乖站着！", durationMs: 2000)
        }
    }

    @objc private func menuToggleBubbles() {
        bubblesEnabled.toggle()
        if !bubblesEnabled {
            clearBubbleImmediate()
            needsDisplay = true
        } else if st == .idle && (window?.isVisible ?? false) {
            showTemporaryBubble("气泡台词已开启～", durationMs: 1800, force: true)
        }
    }

    @objc private func menuToggleFinderService() {
        let next = !Self.isFinderServiceInstalled()
        let ok = Self.setFinderService(installed: next)
        if st == .idle && (window?.isVisible ?? false) {
            if !ok {
                showTemporaryBubble("配置访达右键失败…", durationMs: 2200)
            } else if next {
                showTemporaryBubble("已安装！在访达右键文件\n选「快速操作 → 召唤奶蛙删掉文件」～", durationMs: 2800)
            } else {
                showTemporaryBubble("已移除访达右键「召唤奶蛙删掉文件」", durationMs: 2000)
            }
        }
    }

    @objc private func menuToggleRunAway() {
        runAwayAfterEat.toggle()
        if runAwayAfterEat { autoThrowAfterEat = false }
        if st == .idle && (window?.isVisible ?? false) {
            showTemporaryBubble(runAwayAfterEat ? "好嘞～下次吃完哒哒跑出屏幕！" : "好嘞～吃完会留在桌面陪你！", durationMs: 2200)
        }
    }

    @objc private func menuToggleAutoThrow() {
        autoThrowAfterEat.toggle()
        if autoThrowAfterEat { runAwayAfterEat = false }
        if st == .idle && (window?.isVisible ?? false) {
            let msg = autoThrowAfterEat ? "好嘞～下次吃完就旋转飞走！" : "好嘞～已取消飞走退出！"
            showTemporaryBubble(msg, durationMs: 2000)
        }
    }

    @objc private func menuToggleFullscreenHide() {
        autoHideFullscreen.toggle()
    }

    @objc private func menuToggleMute() {
        soundMuted.toggle()
        if st == .idle && (window?.isVisible ?? false) {
            showTemporaryBubble(soundMuted ? "已静音，我悄悄陪你～" : "音效已恢复！", durationMs: 1800)
        }
    }

    @objc private func menuToggleAlwaysOnTop() {
        alwaysOnTop.toggle()
        window?.level = alwaysOnTop ? .floating : .normal
    }

    @objc private func menuToggleLaunchAtLogin() {
        let next = !Self.isLaunchAtLoginEnabled()
        _ = Self.setLaunchAtLogin(next)
        if st == .idle && (window?.isVisible ?? false) {
            showTemporaryBubble(next ? "已开启开机自启！" : "已取消开机自启", durationMs: 1800)
        }
    }

    @objc private func menuResetPosition() {
        resetToBottomRight()
    }

    @objc private func menuSetIdlePose(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        idlePose = (key == "belly") ? "belly" : "crossed"
        showTemporaryBubble(idlePose == "belly" ? "已切换为扶肚站立～" : "已切换为抱胸站立～", durationMs: 1500)
        needsDisplay = true
    }

    @objc private func menuSetThunderHotkey(_ sender: NSMenuItem) {
        guard let hk = sender.representedObject as? String else { return }
        thunderHotkey = hk
        setupThunderHotkeyMonitors()
        if hk == "None" {
            showTemporaryBubble("已关闭雷霆大笑快捷键～", durationMs: 1600)
        } else {
            showTemporaryBubble("雷霆大笑快捷键已设为：\(hk) ⚡（全局生效需辅助功能权限）", durationMs: 2200)
        }
    }

    private func applySizeScale(_ rawScale: CGFloat) {
        let clamped = min(1.50, max(0.50, rawScale.isFinite ? rawScale : 1.0))
        guard abs(clamped - sizeScale) > 0.005, let win = window else { return }
        let oldOrigin = win.frame.origin
        let oldBottomCenter = NSPoint(x: oldOrigin.x + winWidth / 2.0, y: oldOrigin.y + (winHeight - frogBottom))
        sizeScale = clamped
        rebuildFonts()
        let newW = winWidth
        let newH = winHeight
        let newOrigin = clampedWindowOrigin(NSPoint(x: oldBottomCenter.x - newW / 2.0, y: oldBottomCenter.y - (newH - frogBottom)))
        win.setFrame(NSRect(origin: newOrigin, size: NSSize(width: newW, height: newH)), display: true)
        frame = NSRect(x: 0, y: 0, width: newW, height: newH)
        if st == .peek { enterPeekMode() }
        else { needsDisplay = true }
    }

    @objc private func menuChangeSize(_ sender: NSMenuItem) {
        guard let num = sender.representedObject as? NSNumber else { return }
        applySizeScale(CGFloat(num.doubleValue))
    }

    @objc private func menuSizeStepUp() {
        let next = min(1.50, ((sizeScale + 0.05) * 100.0).rounded() / 100.0)
        applySizeScale(next)
    }

    @objc private func menuSizeStepDown() {
        let next = max(0.50, ((sizeScale - 0.05) * 100.0).rounded() / 100.0)
        applySizeScale(next)
    }

    @objc private func menuThrowNow() {
        guard st != .throwOut && st != .deleting else { return }
        showFromStatusBar()
        playRoleLaugh()
        goThrow()
    }

    @objc private func menuQuit() {
        timer?.invalidate()
        timer = nil
        NSApp.terminate(nil)
    }

    // MARK: - 状态流转与回收站删除

    private func askFile() {
        confirmTitle = ""
        confirmSubtitle = ""
        bubbleClearTick = -1
        bubbleText = "说吧，今天要把哪个\n倒霉文件送进我嘴里？"
        setState(.dialog)
        needsDisplay = true
        later(520) { [weak self] in
            self?.openDialog()
        }
    }

    private func openDialog() {
        guard st == .dialog else { return }
        NSApp.activate(ignoringOtherApps: true)

        let panel = NSOpenPanel()
        panel.title = "选一个让奶蛙吃掉的文件"
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = false
        panel.directoryURL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first

        let resp = panel.runModal()
        guard st == .dialog else { return }
        if resp == .OK, let url = panel.url, Self.existsPath(url.path) {
            pointCardOnLeft = false
            summonedNearCursor = false
            confirmEat(url.path)
            return
        }

        setState(.sad)
        bubbleText = "逗我玩呢？白张嘴了…委屈巴巴…"
        needsDisplay = true
    }

    private static func sanitizeText(_ text: String) -> String {
        let filtered = text.unicodeScalars.map { scalar -> Character in
            if CharacterSet.controlCharacters.contains(scalar) {
                return " "
            }
            return Character(scalar)
        }
        return String(filtered)
    }

    private static func shortName(_ path: String) -> String {
        let trimmed = path.hasSuffix("/") && path.count > 1 ? String(path.dropLast()) : path
        let ns = trimmed as NSString
        var name = sanitizeText(ns.lastPathComponent)
        if name.isEmpty { name = sanitizeText(path) }
        if name.count > 24 {
            return String(name.prefix(22)) + "…"
        }
        return name
    }

    private func confirmEat(_ path: String) {
        guard let identity = Self.fileIdentity(path) else {
            setState(.idle)
            showTemporaryBubble("找不到这个文件了…", durationMs: 2200)
            return
        }
        if let win = window {
            win.setFrameOrigin(clampedWindowOrigin(win.frame.origin))
        }
        targetPath = path
        confirmedIdentity = identity
        let icon = NSWorkspace.shared.icon(forFile: path)
        icon.size = NSSize(width: 128, height: 128)
        targetIcon = icon

        setState(.confirm)
        confirmTitle = "是它吗？"
        confirmSubtitle = Self.shortName(path)
        clearBubbleImmediate()
        needsDisplay = true
    }

    private func refuse() {
        confirmedIdentity = nil
        targetIcon = nil
        confirmTitle = ""
        confirmSubtitle = ""
        setState(.sad)
        bubbleText = "切～不吃就不吃，本蛙才不稀罕…才怪！"
        needsDisplay = true
    }

    private func startEat() {
        btnRects.removeAll()
        confirmTitle = ""
        confirmSubtitle = ""
        bubbleText = "啊呜～我拿起来咯！"
        setState(.eat)
        needsDisplay = true
    }

    private func doDelete() {
        guard st == .eat else { return }
        setState(.deleting)
        let pathCopy = targetPath
        let expectedCopy = confirmedIdentity

        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.st == .deleting else { return }
            guard let expected = expectedCopy,
                  let current = Self.fileIdentity(pathCopy),
                  expected == current else {
                self.confirmedIdentity = nil
                self.targetIcon = nil
                self.setState(.idle)
                self.showTemporaryBubble("文件好像变了…\n请重新确认哦。", durationMs: 2400)
                return
            }

            let url = URL(fileURLWithPath: pathCopy)
            let estBytes = Self.estimateTargetBytes(pathCopy)
            NSWorkspace.shared.recycle([url]) { [weak self] _, error in
                DispatchQueue.main.async {
                    guard let self = self, self.st == .deleting else { return }
                    self.confirmedIdentity = nil
                    if let error = error {
                        self.targetIcon = nil
                        self.setState(.sad)
                        let nsErr = error as NSError
                        if nsErr.code == NSFileNoSuchFileError || nsErr.code == NSFileReadNoSuchFileError {
                            self.bubbleText = "找不到这个文件了…"
                        } else {
                            self.bubbleText = "咬不动它…可能没权限。"
                        }
                        self.needsDisplay = true
                        return
                    }
                    self.recordFeedStats(estBytes)
                    self.setState(.chew)
                    self.chewN = 0
                    self.bubbleText = "吧唧…吧唧…有点塞牙但真香…"
                    self.playSound(self.sdBaji)
                    self.needsDisplay = true
                }
            }
        }
    }

    private func goBurp() {
        targetIcon = nil
        setState(.burp)
        bubbleText = "嗝——差点噎着！"
        springPos = -0.09
        springVel = 0.36
        playSound(sdBurp)
        needsDisplay = true
    }

    private func goLaugh(fromEating: Bool, shortOnly: Bool) {
        laughFromEating = fromEating
        laughShortOnly = shortOnly
        setState(.laugh)
        targetIcon = nil
        confirmTitle = ""
        confirmSubtitle = ""
        if !shortOnly {
            bubbleText = fromEating ? "嗝～爽歪歪！已安全送进回收站！\n哇哈哈哈哈哈！" : "哇哈哈哈哈哈！笑死本蛙了！"
        }
        playRoleLaugh()
        needsDisplay = true
    }

    private func goThrow() {
        setState(.throwOut)
        targetIcon = nil
        confirmTitle = ""
        confirmSubtitle = ""
        clearBubbleImmediate()
        tvx = 22.0 * sizeScale
        tvy = 24.0 * sizeScale
        rotIdx = 0
    }

    private func stepThrow() {
        rotIdx += 1
        guard let win = window else { return }
        var origin = win.frame.origin
        origin.x += tvx
        origin.y += tvy
        tvy -= 3.2 * sizeScale
        win.setFrameOrigin(origin)

        let screenFrame = (win.screen ?? NSScreen.main)?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        if origin.x > screenFrame.maxX + winWidth * 0.5 ||
            origin.y < screenFrame.minY - winHeight * 1.5 ||
            origin.x < screenFrame.minX - winWidth * 1.5 {
            timer?.invalidate()
            timer = nil
            NSApp.terminate(nil)
        }
    }

    // MARK: - 渲染

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill()
        dirtyRect.fill(using: .copy)

        drawConfirmOrBubble()
        drawFrog()
        if st == .snack {
            drawSnackArc()
        } else {
            drawCard()
        }
    }

    private func laughImageForElapsed(_ el: Double) -> NSImage {
        let idx: Int
        if el < 280 { idx = 0 }
        else if el < 640 { idx = 1 }
        else if el < 1050 { idx = 2 }
        else if el < 1450 { idx = 3 }
        else if el < 1820 { idx = 4 }
        else { idx = 5 }
        return imgLaughs[min(idx, imgLaughs.count - 1)]
    }

    private func drawFrog() {
        let size = frogSize
        var img = imgIdle!
        var drawEyes = false
        var flipX = false
        var scaleX: CGFloat = 1.0
        var scaleY: CGFloat = 1.0
        var offsetY: CGFloat = 0.0
        var deg: CGFloat = 0.0

        NSGraphicsContext.current?.imageInterpolation = .high
        let hints: [NSImageRep.HintKey: Any] = [
            .interpolation: NSNumber(value: NSImageInterpolation.high.rawValue)
        ]

        if dragging && moved {
            img = imgHold
            deg = sin(CGFloat(tickN) * 0.28) * 4.0
        } else {
            switch st {
            case .idle:
                if isChasingMouse {
                    img = imgRuns[(tickN / 2) % imgRuns.count]
                    flipX = facingRight
                } else if strollStepsLeft > 0 && !isCursorOverFrog() {
                    img = imgWalks[(tickN / 4) % 8]
                    flipX = (strollDir > 0)
                } else {
                    if lookMode == 1 {
                        img = imgLookFront
                        flipX = facingRight
                    } else if lookMode == 2 {
                        img = imgLookListen
                        flipX = facingRight
                    } else if lookMode == 3 {
                        img = imgLooks[glanceIdx % imgLooks.count]
                        flipX = facingRight
                    } else {
                        img = imgLooks[0]
                        flipX = facingRight
                    }
                    let breath = sin(CGFloat(tickN) * 0.14)
                    scaleX = 1.0 + 0.010 * breath + springPos
                    scaleY = 1.0 - 0.008 * breath - springPos * 0.85
                }
            case .summonWalk:
                img = imgRuns[(tickN / 3) % imgRuns.count]
                flipX = facingRight
            case .runAway:
                img = imgRuns[(tickN / 3) % imgRuns.count]
                flipX = (runAwayDir > 0)
            case .summonGreet:
                let el = elapsedMs()
                img = (el < 260) ? imgLookFront : imgLaughs[Int(el / 130.0) % 3]
            case .wave:
                img = imgWaves[(tickN / 5) % imgWaves.count]
            case .clap:
                img = imgClaps[(tickN / 5) % imgClaps.count]
            case .dance:
                img = imgDances[(tickN / 4) % imgDances.count]
                let phase = sin(CGFloat(elapsedMs()) * 0.018)
                offsetY = -abs(phase) * (naijiMusicActive ? 9.0 : 5.0) * sizeScale
                if naijiMusicActive {
                    deg = sin(CGFloat(elapsedMs()) * 0.012) * 8.0
                    scaleX = 1.0 + 0.04 * phase + springPos
                    scaleY = 1.0 - 0.035 * phase - springPos * 0.85
                }
            case .snack:
                let el = elapsedMs()
                if el < 520 {
                    img = imgMouth
                    scaleX = 1.02
                    scaleY = 0.99
                } else {
                    img = ((Int((el - 520.0) / 140.0) % 2) == 0) ? imgChew : imgBlink
                    let phase = sin(CGFloat(el) * 0.024)
                    scaleX = 1.0 + 0.035 * phase + springPos
                    scaleY = 1.0 - 0.032 * phase - springPos * 0.85
                }
            case .think:
                img = imgThinks[(tickN / 9) % imgThinks.count]
            case .peace:
                img = imgPeace
                let bounce = sin(CGFloat(elapsedMs()) * 0.015)
                scaleX = 1.0 + 0.018 * bounce + springPos
                scaleY = 1.0 - 0.016 * bounce - springPos * 0.85
            case .flip:
                let el = elapsedMs()
                if el < 220 {
                    let t = CGFloat(el / 220.0)
                    img = imgLooks[0]
                    flipX = facingRight
                    scaleX = 1.0 + 0.14 * t
                    scaleY = 1.0 - 0.16 * t
                } else if el < 920 {
                    let u = CGFloat((el - 220.0) / 700.0)
                    img = imgHold
                    flipX = facingRight
                    offsetY = -sin(u * .pi) * 90.0 * sizeScale
                    deg = (facingRight ? -1.0 : 1.0) * u * 360.0
                } else {
                    img = imgPeace
                    scaleX = 1.0 + springPos
                    scaleY = 1.0 - springPos * 0.85
                }
            case .love:
                let el = elapsedMs()
                img = imgWaves[(tickN / 5) % imgWaves.count]
                let ph = sin(CGFloat(el) * 0.012)
                deg = ph * 5.0
                scaleX = 1.0 + 0.025 * abs(ph)
                scaleY = 1.0 - 0.020 * abs(ph)
            case .dizzy:
                let el = elapsedMs()
                let spinDur = dizzySkipSpin ? 0.0 : 1050.0
                if el < spinDur {
                    img = imgLookFront
                    let c = cos(CGFloat(el) * 0.022)
                    scaleX = 0.22 + 0.78 * abs(c)
                    flipX = (c < 0.0)
                } else {
                    let wEl = el - spinDur
                    img = imgSad
                    let wob = sin(CGFloat(wEl) * 0.018)
                    deg = wob * 9.0
                    offsetY = -abs(wob) * 3.0 * sizeScale
                }
            case .dropFall:
                img = imgHold
                deg = sin(CGFloat(tickN) * 0.45) * 8.0
            case .cry:
                img = imgSad
                let sob = sin(CGFloat(elapsedMs()) * 0.032)
                scaleX = 1.0 + 0.025 * sob
                scaleY = 1.0 - 0.025 * sob
            case .dialog:
                img = imgLookFront
            case .rest:
                img = imgRest
                let breath = sin(CGFloat(tickN) * 0.08)
                scaleX = 1.0 + 0.012 * breath
                scaleY = 1.0 - 0.012 * breath
            case .handDance:
                img = imgHandDances[(tickN / 3) % imgHandDances.count]
                let phase = sin(CGFloat(elapsedMs()) * 0.016)
                offsetY = -abs(phase) * 7.0 * sizeScale
                scaleX = 1.0 + 0.03 * phase + springPos
                scaleY = 1.0 - 0.028 * phase - springPos * 0.85
            case .seqAngry:
                let el = elapsedMs()
                img = imgSeqAngry
                deg = sin(CGFloat(el) * 0.055) * 4.5
                let pulse = sin(CGFloat(el) * 0.024)
                scaleX = 1.03 + 0.025 * pulse + springPos
                scaleY = 0.98 - 0.022 * pulse - springPos * 0.85
            case .seqPhone:
                let el = elapsedMs()
                if el < 1800 {
                    img = imgSeqPhone
                    deg = sin(CGFloat(el) * 0.045) * 3.5
                    scaleX = 1.0 + 0.018 * sin(CGFloat(el) * 0.02) + springPos
                    scaleY = 1.0 - 0.015 * sin(CGFloat(el) * 0.02) - springPos * 0.85
                } else {
                    img = imgHandDances[(tickN / 3) % imgHandDances.count]
                    let phase = sin(CGFloat(el) * 0.018)
                    offsetY = -abs(phase) * 9.0 * sizeScale
                    deg = sin(CGFloat(el) * 0.013) * 6.0
                    scaleX = 1.0 + 0.038 * phase + springPos
                    scaleY = 1.0 - 0.032 * phase - springPos * 0.85
                }
            case .feedCheer:
                let el = elapsedMs()
                img = imgFeedCheer
                let phase = sin(CGFloat(el) * 0.018)
                deg = sin(CGFloat(el) * 0.015) * 9.0
                offsetY = -abs(phase) * 9.0 * sizeScale
                scaleX = 1.0 + 0.03 * phase + springPos
                scaleY = 1.0 - 0.028 * phase - springPos * 0.85
            case .thunderLaugh:
                let el = elapsedMs()
                let idx = min(47, max(0, Int(el * 48.0 / thunderDurMs)))
                img = (idx < imgThunderFrames.count) ? imgThunderFrames[idx] : imgLaughs[idx % imgLaughs.count]
                let pulse = sin(CGFloat(el) * 0.022)
                deg = sin(CGFloat(el) * 0.045) * 3.5
                scaleX = 1.0 + 0.035 * pulse + springPos
                scaleY = 1.0 - 0.03 * pulse - springPos * 0.85
            case .sad:
                img = imgSad
            case .peek:
                var dummyEyes = false
                let peekImg = naifenImage(for: mapImageForActiveRole(imgPeek, drawEyes: &dummyEyes))
                let dst = NSRect(x: winWidth - size, y: frogBottom - size, width: size, height: size)
                peekImg.draw(in: dst, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: hints)
                return
            case .confirm:
                img = imgPoint
                flipX = pointCardOnLeft
                scaleX = 1.01
                scaleY = 0.99
            case .eat:
                let el = elapsedMs()
                if el < 180 {
                    img = imgPoint
                    flipX = pointCardOnLeft
                    scaleX = 1.02
                    scaleY = 0.98
                } else if el < 500 {
                    let lt = CGFloat((el - 180.0) / 320.0)
                    img = imgClaps[min(1, imgClaps.count - 1)]
                    offsetY = -sin(lt * .pi) * 8.0 * sizeScale
                    scaleX = 1.0 + 0.025 * sin(lt * .pi)
                    scaleY = 1.0 - 0.020 * sin(lt * .pi)
                } else if el < 1100 {
                    let mt = CGFloat((el - 500.0) / 600.0)
                    img = imgMouth
                    let pulse = sin(CGFloat(el) * 0.018) * 0.028
                    scaleX = 1.04 + pulse
                    scaleY = 0.97 - pulse
                    deg = -4.0 * sin(mt * .pi)
                } else {
                    img = imgChew
                    scaleX = 1.0 + springPos
                    scaleY = 1.0 - springPos * 0.85
                }
            case .deleting:
                img = imgMouth
                scaleX = 1.02
                scaleY = 0.99
            case .chew:
                let el = elapsedMs()
                if el < 840 {
                    img = (chewN % 2 == 0) ? imgChew : imgBlink
                    let phase = sin(CGFloat(el) * 0.025)
                    scaleX = 1.0 + 0.045 * phase
                    scaleY = 1.0 - 0.040 * phase
                    offsetY = -abs(phase) * 6.0 * sizeScale
                } else {
                    let stT = min(1.0, CGFloat((el - 840.0) / 380.0))
                    let sw = sin(stT * .pi)
                    img = (el < 1020) ? imgBlink : imgIdle
                    scaleX = 1.0 - 0.055 * sw + springPos
                    scaleY = 1.0 + 0.070 * sw - springPos * 0.85
                }
            case .burp:
                img = imgChew
                let phase = sin(CGFloat(elapsedMs()) * 0.025)
                scaleX = 1.04 + 0.03 * phase + springPos
                scaleY = 0.96 - 0.03 * phase - springPos
            case .laugh:
                let el = elapsedMs()
                img = laughImageForElapsed(el)
                let phase = sin(CGFloat(el) * 0.025)
                scaleX = 1.0 + 0.025 * abs(phase)
                scaleY = 1.0 - 0.022 * abs(phase)
                deg = el < 1820 ? phase * 3.5 : 0.0
                offsetY = el < 1820 ? -abs(phase) * 6.0 * sizeScale : 0.0
            case .throwOut:
                img = imgLaughs[min(2, imgLaughs.count - 1)]
                deg = CGFloat((rotIdx * 13) % 360)
            }
        }

        img = mapImageForActiveRole(img, drawEyes: &drawEyes)
        img = naifenImage(for: img)

        if st == .throwOut {
            let cx = winWidth / 2.0
            let cy = frogBottom - size / 2.0
            NSGraphicsContext.saveGraphicsState()
            let xform = NSAffineTransform()
            xform.translateX(by: cx, yBy: cy)
            xform.rotate(byDegrees: deg)
            xform.concat()
            let dst = NSRect(x: -size / 2.0, y: -size / 2.0, width: size, height: size)
            img.draw(in: dst, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: hints)
            NSGraphicsContext.restoreGraphicsState()
            return
        }

        let drawW = size * scaleX
        let drawH = size * scaleY
        let anchorX = winWidth / 2.0
        let anchorY = frogBottom + offsetY

        let drawBodyAndEyes: (NSRect, Bool) -> Void = { dst, isFlipped in
            img.draw(in: dst, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: hints)
            if drawEyes {
                let eyeBox = NSRect(
                    x: dst.origin.x + Self.eyeBoxNorm.origin.x * dst.width,
                    y: dst.origin.y + Self.eyeBoxNorm.origin.y * dst.height,
                    width: Self.eyeBoxNorm.width * dst.width,
                    height: Self.eyeBoxNorm.height * dst.height
                )
                let pw = Self.pupilSizeNorm.width * dst.width
                let ph = Self.pupilSizeNorm.height * dst.height
                let ex = isFlipped ? -self.eyeOffset.x : self.eyeOffset.x
                let pcx = dst.origin.x + Self.pupilCenterNorm.x * dst.width + ex * scaleX
                let pcy = dst.origin.y + Self.pupilCenterNorm.y * dst.height + self.eyeOffset.y * scaleY
                let pupilRect = NSRect(x: pcx - pw / 2.0, y: pcy - ph / 2.0, width: pw, height: ph)

                NSGraphicsContext.saveGraphicsState()
                NSBezierPath(ovalIn: eyeBox).addClip()
                self.imgEyePupil.draw(in: pupilRect, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: hints)
                NSGraphicsContext.restoreGraphicsState()
            }
        }

        if abs(deg) < 0.01 && !flipX {
            let dst = NSRect(
                x: anchorX - drawW / 2.0,
                y: anchorY - drawH,
                width: drawW,
                height: drawH
            )
            drawBodyAndEyes(dst, false)
        } else {
            let cx = anchorX
            let cy = anchorY - drawH / 2.0
            NSGraphicsContext.saveGraphicsState()
            let xform = NSAffineTransform()
            xform.translateX(by: cx, yBy: cy)
            if abs(deg) >= 0.01 { xform.rotate(byDegrees: deg) }
            if flipX { xform.scaleX(by: -1.0, yBy: 1.0) }
            xform.concat()
            let dst = NSRect(x: -drawW / 2.0, y: -drawH / 2.0, width: drawW, height: drawH)
            drawBodyAndEyes(dst, flipX)
            NSGraphicsContext.restoreGraphicsState()
        }

        if st == .rest {
            drawSleepZzz(sx: anchorX + drawW * 0.20, sy: anchorY - drawH * 0.62)
        } else if st == .dance && naijiMusicActive {
            drawNaijiMusicAccents(cx: anchorX, topY: anchorY - drawH)
        } else if st == .handDance || (st == .seqPhone && elapsedMs() >= 1800) {
            drawFloatingNotes(cx: anchorX, topY: anchorY - drawH)
            if st == .seqPhone {
                drawPartySparkles(cx: anchorX, topY: anchorY - drawH)
            }
        } else if st == .thunderLaugh {
            drawThunderEffects(cx: anchorX, topY: anchorY - drawH)
        } else if st == .flip || st == .love || st == .dizzy {
            drawMiniEffects(cx: anchorX, topY: anchorY - drawH)
        }
    }

    private func drawFloatingNotes(cx: CGFloat, topY: CGFloat) {
        let el = elapsedMs()
        let s = sizeScale
        let notes = ["♪", "♫", "♪", "♫"]
        for i in 0..<4 {
            let rawP = CGFloat(el / 1400.0) + CGFloat(i) / 4.0
            let p = rawP - floor(rawP)
            let alphaR = max(0.0, min(1.0, (p < 0.16) ? (p / 0.16) : (1.0 - p)))
            if alphaR < 0.06 { continue }
            let side: CGFloat = (i % 2 == 0 ? -1.0 : 1.0) * (36.0 + CGFloat(i % 2) * 18.0) * s
            let nx = cx + side + sin(p * 6.283 + CGFloat(i)) * 7.0 * s
            let ny = topY + 34.0 * s - p * 64.0 * s
            let fontSize = max(11.0, (15.0 + CGFloat(i % 2) * 3.0) * s)
            let nf = NSFont.boldSystemFont(ofSize: fontSize)
            let outlineAttrs: [NSAttributedString.Key: Any] = [
                .font: nf,
                .foregroundColor: NSColor(srgbRed: 52.0 / 255.0, green: 34.0 / 255.0, blue: 18.0 / 255.0, alpha: alphaR * 0.96)
            ]
            let fillAttrs: [NSAttributedString.Key: Any] = [
                .font: nf,
                .foregroundColor: NSColor(srgbRed: 1.0, green: 210.0 / 255.0, blue: 62.0 / 255.0, alpha: alphaR * 0.96)
            ]
            let str = notes[i] as NSString
            let sz = str.size(withAttributes: fillAttrs)
            str.draw(at: NSPoint(x: nx - sz.width / 2.0 + 1.2 * s, y: ny - sz.height / 2.0 + 1.2 * s), withAttributes: outlineAttrs)
            str.draw(at: NSPoint(x: nx - sz.width / 2.0, y: ny - sz.height / 2.0), withAttributes: fillAttrs)
        }
    }

    private func drawPartySparkles(cx: CGFloat, topY: CGFloat) {
        let el = elapsedMs() - 1800.0
        let s = sizeScale
        let offsets: [(CGFloat, CGFloat)] = [(-54.0, 44.0), (54.0, 40.0), (-44.0, 96.0), (48.0, 92.0)]
        for i in 0..<4 {
            let rawP = CGFloat(el / 900.0) + CGFloat(i) / 4.0
            let p = rawP - floor(rawP)
            let alphaR = max(0.0, min(1.0, sin(p * .pi)))
            if alphaR < 0.06 { continue }
            let rOut = (9.0 + 3.5 * sin(CGFloat(tickN) * 0.45 + CGFloat(i))) * s
            let sx = cx + offsets[i].0 * s
            let sy = topY + offsets[i].1 * s - p * 18.0 * s
            let sp = makeStarPath(cx: sx, cy: sy, rOut: rOut, rIn: rOut * 0.30, points: 4)
            NSColor(srgbRed: 1.0, green: 224.0 / 255.0, blue: 72.0 / 255.0, alpha: alphaR * 0.92).setFill()
            sp.fill()
            NSColor.white.withAlphaComponent(alphaR * 0.92).setStroke()
            sp.lineWidth = 1.4 * max(0.85, s)
            sp.stroke()
        }
    }

    private func drawThunderEffects(cx: CGFloat, topY: CGFloat) {
        let s = sizeScale
        let phase = (tickN / 3) % 4
        for sideIdx in 0..<2 {
            if (phase + sideIdx) % 2 == 1 && (tickN % 6) < 2 { continue }
            let dir: CGFloat = (sideIdx == 0) ? -1.0 : 1.0
            let bx = cx + dir * (48.0 + CGFloat(phase % 2) * 8.0) * s
            let by = topY + (20.0 + CGFloat(sideIdx) * 12.0) * s
            let gp = NSBezierPath()
            gp.move(to: NSPoint(x: bx, y: by))
            gp.line(to: NSPoint(x: bx + dir * 12.0 * s, y: by + 18.0 * s))
            gp.line(to: NSPoint(x: bx - dir * 3.0 * s, y: by + 20.0 * s))
            gp.line(to: NSPoint(x: bx + dir * 10.0 * s, y: by + 44.0 * s))
            gp.line(to: NSPoint(x: bx - dir * 2.0 * s, y: by + 26.0 * s))
            gp.line(to: NSPoint(x: bx - dir * 12.0 * s, y: by + 24.0 * s))
            gp.close()
            NSColor(srgbRed: 1.0, green: 232.0 / 255.0, blue: 72.0 / 255.0, alpha: 0.96).setFill()
            gp.fill()
            NSColor(srgbRed: 56.0 / 255.0, green: 178.0 / 255.0, blue: 1.0, alpha: 0.96).setStroke()
            gp.lineWidth = 2.0 * max(0.85, s)
            gp.stroke()
        }
    }

    private func drawNaijiMusicAccents(cx: CGFloat, topY: CGFloat) {
        let el = elapsedMs()
        let s = sizeScale
        drawFloatingNotes(cx: cx, topY: topY)

        let bouncePhase = abs(sin(CGFloat(el) * 0.011))
        let br: CGFloat = 12.5 * s
        let bx = cx + 52.0 * s
        let by = topY + frogSize - br - 6.0 * s - bouncePhase * 34.0 * s
        let ballRect = NSRect(x: bx - br, y: by - br, width: br * 2.0, height: br * 2.0)
        let ball = NSBezierPath(ovalIn: ballRect)
        NSColor(srgbRed: 232.0 / 255.0, green: 114.0 / 255.0, blue: 34.0 / 255.0, alpha: 0.96).setFill()
        ball.fill()
        let seamColor = NSColor(srgbRed: 58.0 / 255.0, green: 32.0 / 255.0, blue: 16.0 / 255.0, alpha: 0.96)
        seamColor.setStroke()
        ball.lineWidth = 1.6 * max(0.85, s)
        ball.stroke()

        let seams = NSBezierPath()
        seams.lineWidth = 1.5 * max(0.85, s)
        seams.move(to: NSPoint(x: bx - br * 0.92, y: by))
        seams.line(to: NSPoint(x: bx + br * 0.92, y: by))
        seams.move(to: NSPoint(x: bx, y: by - br * 0.92))
        seams.line(to: NSPoint(x: bx, y: by + br * 0.92))
        seams.move(to: NSPoint(x: bx - br * 0.55, y: by - br * 0.72))
        seams.curve(to: NSPoint(x: bx - br * 0.55, y: by + br * 0.72),
                    controlPoint1: NSPoint(x: bx - br * 0.12, y: by - br * 0.28),
                    controlPoint2: NSPoint(x: bx - br * 0.12, y: by + br * 0.28))
        seams.move(to: NSPoint(x: bx + br * 0.55, y: by - br * 0.72))
        seams.curve(to: NSPoint(x: bx + br * 0.55, y: by + br * 0.72),
                    controlPoint1: NSPoint(x: bx + br * 0.12, y: by - br * 0.28),
                    controlPoint2: NSPoint(x: bx + br * 0.12, y: by + br * 0.28))
        seams.stroke()
    }

    private func drawMiniEffects(cx: CGFloat, topY: CGFloat) {
        let el = elapsedMs()
        let s = sizeScale
        if st == .flip && el >= 220 && el < 920 {
            let u = CGFloat((el - 220.0) / 700.0)
            let baseY = topY + 28.0 * s
            let stars: [(CGFloat, CGFloat)] = [(-48.0, 20.0), (46.0, 24.0), (-30.0, -18.0), (34.0, -14.0)]
            let alphaR = max(0.0, min(1.0, sin(u * .pi)))
            if alphaR < 0.06 { return }
            for (i, stPos) in stars.enumerated() {
                let rOut = (11.0 + 3.0 * sin(CGFloat(tickN) * 0.4 + CGFloat(i))) * s
                let sx = cx + stPos.0 * s
                let sy = baseY + stPos.1 * s + u * 24.0 * s
                let sp = makeStarPath(cx: sx, cy: sy, rOut: rOut, rIn: rOut * 0.28, points: 4)
                NSColor(srgbRed: 1.0, green: 224.0 / 255.0, blue: 72.0 / 255.0, alpha: alphaR * 0.92).setFill()
                sp.fill()
                NSColor.white.withAlphaComponent(alphaR * 0.92).setStroke()
                sp.lineWidth = 1.5 * max(0.85, s)
                sp.stroke()
            }
        } else if st == .love {
            for i in 0..<6 {
                let rawP = CGFloat(el / 1200.0) + CGFloat(i) / 6.0
                let p = rawP - floor(rawP)
                let alphaR = max(0.0, min(1.0, (p < 0.18) ? (p / 0.18) : (1.0 - p)))
                if alphaR < 0.06 { continue }
                let side: CGFloat = (i % 2 == 0 ? -1.0 : 1.0) * (20.0 + CGFloat(i % 3) * 14.0) * s
                let hx = cx + side + sin(p * 6.283 + CGFloat(i)) * 9.0 * s
                let hy = topY + 26.0 * s - p * 68.0 * s
                let hsz = (12.0 + 4.0 * CGFloat(i % 2)) * s
                let hp = makeHeartPath(cx: hx, cy: hy, size: hsz)
                NSColor(srgbRed: 245.0 / 255.0, green: 86.0 / 255.0, blue: 128.0 / 255.0, alpha: alphaR * 0.94).setFill()
                hp.fill()
                NSColor.white.withAlphaComponent(alphaR * 0.94).setStroke()
                hp.lineWidth = 1.8 * max(0.85, s)
                hp.stroke()
            }
        } else if st == .dizzy {
            let spinDur = dizzySkipSpin ? 0.0 : 1050.0
            if el < spinDur { return }
            for i in 0..<3 {
                let ang = CGFloat(el) * 0.008 + CGFloat(i) * (.pi * 2.0 / 3.0)
                let sx = cx + cos(ang) * 44.0 * s
                let sy = topY + 12.0 * s + sin(ang) * 11.0 * s
                let rOut = 9.5 * s
                let sp = makeStarPath(cx: sx, cy: sy, rOut: rOut, rIn: rOut * 0.45, points: 5)
                NSColor(srgbRed: 1.0, green: 212.0 / 255.0, blue: 56.0 / 255.0, alpha: 0.96).setFill()
                sp.fill()
                NSColor.white.withAlphaComponent(0.96).setStroke()
                sp.lineWidth = 1.6 * max(0.85, s)
                sp.stroke()
            }
        }
    }

    private func makeStarPath(cx: CGFloat, cy: CGFloat, rOut: CGFloat, rIn: CGFloat, points: Int) -> NSBezierPath {
        let p = NSBezierPath()
        for i in 0..<(points * 2) {
            let ang = CGFloat(i) * .pi / CGFloat(points) - .pi / 2.0
            let r = (i % 2 == 0) ? rOut : rIn
            let pt = NSPoint(x: cx + cos(ang) * r, y: cy + sin(ang) * r)
            if i == 0 { p.move(to: pt) } else { p.line(to: pt) }
        }
        p.close()
        return p
    }

    private func makeHeartPath(cx: CGFloat, cy: CGFloat, size: CGFloat) -> NSBezierPath {
        let p = NSBezierPath()
        let w = size
        let h = size * 0.92
        p.move(to: NSPoint(x: cx, y: cy - h * 0.18))
        p.curve(
            to: NSPoint(x: cx, y: cy + h * 0.48),
            controlPoint1: NSPoint(x: cx - w * 0.45, y: cy - h * 0.65),
            controlPoint2: NSPoint(x: cx - w * 0.72, y: cy + h * 0.05)
        )
        p.curve(
            to: NSPoint(x: cx, y: cy - h * 0.18),
            controlPoint1: NSPoint(x: cx + w * 0.72, y: cy + h * 0.05),
            controlPoint2: NSPoint(x: cx + w * 0.45, y: cy - h * 0.65)
        )
        p.close()
        return p
    }

    private func drawSnackArc() {
        let el = elapsedMs()
        if el >= 520 { return }
        let t = CGFloat(el / 520.0)
        let s = sizeScale
        let x0 = winWidth * 0.14
        let y0 = frogTop - 20.0 * s
        let x1 = winWidth / 2.0 + 0.06 * frogSize
        let y1 = frogTop + 0.22 * frogSize
        let sx = x0 + (x1 - x0) * t
        let sy = y0 + (y1 - y0) * t - sin(t * .pi) * 52.0 * s
        let sz = (34.0 - 12.0 * t) * s

        NSGraphicsContext.saveGraphicsState()
        let xform = NSAffineTransform()
        xform.translateX(by: sx, yBy: sy)
        xform.rotate(byDegrees: t * 280.0)
        xform.concat()

        if activeRole == "naishu" {
            let tri = NSBezierPath()
            tri.move(to: NSPoint(x: -sz * 0.5, y: sz * 0.35))
            tri.line(to: NSPoint(x: sz * 0.5, y: sz * 0.25))
            tri.line(to: NSPoint(x: -sz * 0.1, y: -sz * 0.45))
            tri.close()
            NSColor(srgbRed: 1.0, green: 212.0 / 255.0, blue: 68.0 / 255.0, alpha: 1.0).setFill()
            tri.fill()
            NSColor(srgbRed: 196.0 / 255.0, green: 132.0 / 255.0, blue: 24.0 / 255.0, alpha: 1.0).setStroke()
            tri.lineWidth = 2.0 * max(0.85, s)
            tri.stroke()
            NSColor(srgbRed: 230.0 / 255.0, green: 165.0 / 255.0, blue: 35.0 / 255.0, alpha: 1.0).setFill()
            NSBezierPath(ovalIn: NSRect(x: -sz * 0.18, y: -sz * 0.08, width: sz * 0.16, height: sz * 0.16)).fill()
            NSBezierPath(ovalIn: NSRect(x: sz * 0.08, y: sz * 0.06, width: sz * 0.12, height: sz * 0.12)).fill()
        } else {
            let br = NSRect(x: -sz * 0.45, y: -sz * 0.45, width: sz * 0.9, height: sz * 0.9)
            let bp = NSBezierPath(ovalIn: br)
            NSColor(srgbRed: 236.0 / 255.0, green: 178.0 / 255.0, blue: 92.0 / 255.0, alpha: 1.0).setFill()
            bp.fill()
            NSColor(srgbRed: 156.0 / 255.0, green: 98.0 / 255.0, blue: 36.0 / 255.0, alpha: 1.0).setStroke()
            bp.lineWidth = 2.0 * max(0.85, s)
            bp.stroke()
            NSColor(srgbRed: 110.0 / 255.0, green: 62.0 / 255.0, blue: 24.0 / 255.0, alpha: 1.0).setFill()
            NSBezierPath(ovalIn: NSRect(x: -sz * 0.20, y: -sz * 0.15, width: sz * 0.13, height: sz * 0.13)).fill()
            NSBezierPath(ovalIn: NSRect(x: sz * 0.08, y: sz * 0.05, width: sz * 0.13, height: sz * 0.13)).fill()
            NSBezierPath(ovalIn: NSRect(x: -sz * 0.04, y: sz * 0.16, width: sz * 0.11, height: sz * 0.11)).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    private func naifenImage(for rawImg: NSImage) -> NSImage {
        guard activeRole == "naifen" else { return rawImg }
        let key = ObjectIdentifier(rawImg)
        if let cached = pinkImageCache[key] { return cached }
        guard let cg = rawImg.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return rawImg }
        let w = cg.width
        let h = cg.height
        guard w > 0, h > 0 else { return rawImg }
        let bytesPerRow = w * 4
        var buf = [UInt8](repeating: 0, count: h * bytesPerRow)
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: &buf,
                  width: w,
                  height: h,
                  bitsPerComponent: 8,
                  bytesPerRow: bytesPerRow,
                  space: colorSpace,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            return rawImg
        }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        for i in stride(from: 0, to: buf.count, by: 4) {
            let a = buf[i + 3]
            if a == 0 { continue }
            let fa = Double(a)
            let r = Double(buf[i]) / fa
            let g = Double(buf[i + 1]) / fa
            let b = Double(buf[i + 2]) / fa
            let nr = min(1.0, max(0.0, 0.85 * r + 0.08 * g + 0.07 * b))
            let ng = min(1.0, max(0.0, 0.04 * r + 0.64 * g + 0.32 * b))
            let nb = min(1.0, max(0.0, 0.34 * r + 0.22 * g + 0.44 * b))
            buf[i] = UInt8((nr * fa).rounded())
            buf[i + 1] = UInt8((ng * fa).rounded())
            buf[i + 2] = UInt8((nb * fa).rounded())
        }
        guard let outCg = ctx.makeImage() else { return rawImg }
        let tinted = NSImage(cgImage: outCg, size: rawImg.size)
        pinkImageCache[key] = tinted
        return tinted
    }

    private func selectSimpleRoleFrame(idleImg: NSImage, actImgs: [NSImage], waveOverride: NSImage?) -> NSImage {
        switch st {
        case .idle:
            if isChasingMouse || (strollStepsLeft > 0 && !isCursorOverFrog()) {
                return actImgs[(tickN / 5) % actImgs.count]
            }
            return idleImg
        case .summonWalk, .runAway, .dance, .handDance, .feedCheer, .clap, .laugh, .throwOut, .eat, .deleting, .chew, .burp, .snack, .flip, .seqAngry, .seqPhone, .thunderLaugh:
            return actImgs[(tickN / 5) % actImgs.count]
        case .summonGreet:
            if let wave = waveOverride, elapsedMs() < 260 { return wave }
            return actImgs[(Int(elapsedMs() / 130.0)) % actImgs.count]
        case .wave, .peace, .love:
            return waveOverride ?? actImgs[(tickN / 5) % actImgs.count]
        case .think, .dialog, .confirm:
            return waveOverride ?? idleImg
        case .dizzy:
            return (dizzySkipSpin || elapsedMs() >= 1050.0) ? idleImg : actImgs[(tickN / 4) % actImgs.count]
        default:
            return idleImg
        }
    }

    private func mapImageForActiveRole(_ rawImg: NSImage, drawEyes: inout Bool) -> NSImage {
        if activeRole == "naiwa" || activeRole == "naifen" { return rawImg }

        if activeRole == "naishu" {
            drawEyes = false
            return selectSimpleRoleFrame(idleImg: imgNaishuIdle, actImgs: imgNaishuActs, waveOverride: imgNaishuHello)
        }
        if activeRole == "naigou" {
            drawEyes = false
            return selectSimpleRoleFrame(idleImg: imgNaigouIdle, actImgs: imgNaigouActs, waveOverride: nil)
        }
        if activeRole == "naidan" {
            drawEyes = false
            return selectSimpleRoleFrame(idleImg: imgNaidanIdle, actImgs: imgNaidanActs, waveOverride: nil)
        }
        if activeRole == "naiji" {
            drawEyes = false
            return selectSimpleRoleFrame(idleImg: imgNaijiIdle, actImgs: imgNaijiActs, waveOverride: nil)
        }

        if activeRole.hasPrefix("custom:") {
            let cname = String(activeRole.dropFirst("custom:".count))
            if let crs = customRoles[cname] {
                drawEyes = false
                if dragging && moved, let f = crs.frame("hold.png") { return f }
                switch st {
                case .idle:
                    if isChasingMouse || (strollStepsLeft > 0 && !isCursorOverFrog()) {
                        return crs.frame("walk\(((tickN / 4) % 8) + 1).png") ?? rawImg
                    }
                    if isBlinking { return crs.frame("blink.png") ?? rawImg }
                    if lookMode >= 1 { return crs.frame("look_front.png") ?? rawImg }
                    return crs.frame("idle.png") ?? rawImg
                case .summonWalk, .runAway: return crs.frame("run\(((tickN / 3) % 6) + 1).png") ?? rawImg
                case .wave: return crs.frame("wave\(((tickN / 5) % 4) + 1).png") ?? rawImg
                case .clap: return crs.frame("clap\(((tickN / 5) % 4) + 1).png") ?? rawImg
                case .dance, .handDance, .feedCheer: return crs.frame("dance\(((tickN / 4) % 6) + 1).png") ?? rawImg
                case .laugh, .throwOut, .thunderLaugh: return crs.frame("laugh\(((tickN / 4) % 6) + 1).png") ?? rawImg
                case .rest: return crs.frame("rest.png") ?? rawImg
                case .sad, .cry, .dizzy, .seqAngry: return crs.frame("sad.png") ?? rawImg
                case .seqPhone: return (elapsedMs() < 1800) ? (crs.frame("look_front.png") ?? rawImg) : (crs.frame("dance\(((tickN / 4) % 6) + 1).png") ?? rawImg)
                case .confirm: return crs.frame("point.png") ?? rawImg
                case .peace: return crs.frame("peace.png") ?? rawImg
                case .flip: return crs.frame("hold.png") ?? rawImg
                case .love: return crs.frame("wave\(((tickN / 5) % 4) + 1).png") ?? rawImg
                default: return crs.frame("idle.png") ?? rawImg
                }
            }
        }
        return rawImg
    }

    private func playRoleLaugh() {
        if activeRole == "naishu", let s = sdNaishuVoice { playSound(s); return }
        if activeRole == "naigou", let s = sdNaigouVoice { playSound(s); return }
        if activeRole == "naidan", let s = sdNaidanVoice { playSound(s); return }
        if activeRole == "naiji", let s = sdNaijiVoice { playSound(s); return }
        if activeRole.hasPrefix("custom:") {
            let cname = String(activeRole.dropFirst("custom:".count))
            if let s = customRoles[cname]?.laughSnd { playSound(s); return }
        }
        playSound(sdLaugh)
    }

    private func playRoleGreet() {
        if activeRole == "naishu", let s = sdNaishuVoice { playSound(s); return }
        if activeRole == "naigou", let s = sdNaigouVoice { playSound(s); return }
        if activeRole == "naidan", let s = sdNaidanVoice { playSound(s); return }
        if activeRole == "naiji", let s = sdNaijiVoice { playSound(s); return }
        if activeRole.hasPrefix("custom:") {
            let cname = String(activeRole.dropFirst("custom:".count))
            if let s = customRoles[cname]?.greetSnd { playSound(s); return }
        }
        playSound(sdBaji)
    }

    private func getRoleStartupGreeting() -> String {
        switch activeRole {
        case "naifen":
            return "粉嫩嫩的奶粉报到！看哪个文件不顺眼，\n喂给我照样一口闷掉！"
        case "naishu":
            return "Hello～奶鼠上线啦！\n点我 Q 弹 / 喂我芝士或废文件吧～"
        case "naigou":
            return "汪汪！奶狗报到！\n桌上有废文件的话随时交给我啃掉～"
        case "naidan":
            return "安迪～奶蛋咕噜噜滚出来啦！\n喂我废文件或小零食陪你摸鱼～"
        case "naiji":
            return "咯咯哒！奶鸡元气报到！\n有不要的文件快丢给我清理掉吧～"
        default:
            return "本蛙上线！专业吞并废文件～\n点我 Q 弹 / 摸头比耶，右键可切换奶娃家族角色！"
        }
    }

    private func getRandomIdleLine() -> String {
        switch activeRole {
        case "naifen": return Self.naifenIdleLines[Int.random(in: 0..<Self.naifenIdleLines.count)]
        case "naishu": return Self.naishuIdleLines[Int.random(in: 0..<Self.naishuIdleLines.count)]
        case "naigou": return Self.naigouIdleLines[Int.random(in: 0..<Self.naigouIdleLines.count)]
        case "naidan": return Self.naidanIdleLines[Int.random(in: 0..<Self.naidanIdleLines.count)]
        case "naiji": return Self.naijiIdleLines[Int.random(in: 0..<Self.naijiIdleLines.count)]
        default: return Self.idleLines[Int.random(in: 0..<Self.idleLines.count)]
        }
    }

    private func addRoleMenuItem(_ menu: NSMenu, label: String, roleKey: String) {
        let item = NSMenuItem(title: label, action: #selector(menuSelectRole(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = roleKey
        item.state = (activeRole == roleKey) ? .on : .off
        menu.addItem(item)
    }

    private static func customCharactersDir() -> URL {
        let appSup = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return appSup.appendingPathComponent("NaiwaFileDeleter/characters")
    }

    private func ensureCharactersDirReadme() {
        let dir = Self.customCharactersDir()
        let fm = FileManager.default
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let readme = dir.appendingPathComponent("README.txt")
        if !fm.fileExists(atPath: readme.path) {
            let txt = "在此文件夹下新建子文件夹（例如：奶豆 或 奶粉），放入透明 PNG 即可在菜单「切换家族角色」中使用！\n"
                + "必需文件：idle.png\n"
                + "可选文件：blink.png, look_front.png, walk1.png..walk8.png, run1.png..run6.png, wave1.png..wave4.png, laugh1.png..laugh6.png, sad.png, rest.png, point.png, peace.png\n"
            try? txt.write(to: readme, atomically: true, encoding: .utf8)
        }
    }

    private func refreshCustomRoles() {
        let dir = Self.customCharactersDir()
        let fm = FileManager.default
        guard let subs = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else { return }
        for sub in subs {
            let isDir = (try? sub.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            guard isDir else { continue }
            let name = sub.lastPathComponent
            if name.isEmpty || customRoles[name] != nil { continue }
            let idleURL = sub.appendingPathComponent("idle.png")
            guard fm.fileExists(atPath: idleURL.path) else { continue }
            let crs = CustomRoleSet(name: name)
            if let files = try? fm.contentsOfDirectory(at: sub, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                for f in files where f.pathExtension.lowercased() == "png" {
                    if let img = NSImage(contentsOf: f) {
                        crs.frames[f.lastPathComponent] = img
                    }
                }
            }
            if crs.frames["idle.png"] != nil {
                customRoles[name] = crs
            }
        }
    }

    private func openCustomCharactersFolder() {
        ensureCharactersDirReadme()
        NSWorkspace.shared.open(Self.customCharactersDir())
    }

    private func stepChaseMouse() -> Bool {
        guard let win = window else { return false }
        let mouseScreen = NSEvent.mouseLocation
        let winFrame = win.frame
        let bodyCx = winFrame.origin.x + winWidth / 2.0
        let bodyCy = winFrame.origin.y + (winHeight - frogTop - frogSize * 0.48)
        let dx = mouseScreen.x - bodyCx
        let dy = mouseScreen.y - bodyCy
        let dist = hypot(dx, dy)
        if dist < frogSize * 0.60 { return false }
        let speed = min(min(24.0 * sizeScale, max(15.5 * sizeScale, dist * 0.14)), dist)
        facingRight = (dx >= 0)
        let nx = winFrame.origin.x + dx / dist * speed
        let ny = winFrame.origin.y + dy / dist * speed
        win.setFrameOrigin(clampedWindowOrigin(NSPoint(x: nx, y: ny)))
        return true
    }

    private func checkHealthReminders() {
        let now = ProcessInfo.processInfo.systemUptime
        if pomodoroEndUptime > 0 && now >= pomodoroEndUptime {
            pomodoroEndUptime = -1.0
            showFromStatusBar()
            setState(.wave)
            playRoleGreet()
            showTemporaryBubble("⏰ 25 分钟番茄钟到啦！快起来伸个懒腰，别卷坏了～", durationMs: 4500, force: true)
            needsDisplay = true
            return
        }
        if waterReminderEnabled && nextWaterReminderUptime > 0 && now >= nextWaterReminderUptime {
            nextWaterReminderUptime = now + 45.0 * 60.0
            showFromStatusBar()
            setState(.wave)
            playRoleGreet()
            showTemporaryBubble("💧 久坐提醒：已经工作 45 分钟啦！喝口水歇一会儿～", durationMs: 4500, force: true)
            needsDisplay = true
        }
    }

    private static func todayString() -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd"
        return df.string(from: Date())
    }

    private func loadPersistedStats() {
        let d = UserDefaults.standard
        let today = Self.todayString()
        statsDate = d.string(forKey: statsDateKey) ?? today
        if statsDate == today {
            todayDeletedCount = d.integer(forKey: todayDeletedKey)
        } else {
            statsDate = today
            todayDeletedCount = 0
        }
        totalDeletedCount = d.integer(forKey: totalDeletedKey)
        totalFreedBytes = Int64(d.integer(forKey: totalFreedBytesKey))
        if let n = d.object(forKey: totalFreedBytesKey) as? NSNumber {
            totalFreedBytes = n.int64Value
        }
    }

    private static func estimateTargetBytes(_ path: String) -> Int64 {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: path, isDirectory: &isDir) else { return 0 }
        if !isDir.boolValue {
            if let attrs = try? fm.attributesOfItem(atPath: path), let sz = attrs[.size] as? NSNumber {
                return sz.int64Value
            }
            return 0
        }
        var sum: Int64 = 0
        var count = 0
        if let e = fm.enumerator(at: URL(fileURLWithPath: path), includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]) {
            for case let u as URL in e {
                let rv = try? u.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
                if rv?.isRegularFile == true, let sz = rv?.fileSize {
                    sum += Int64(sz)
                }
                count += 1
                if count >= 300 { break }
            }
        }
        return sum
    }

    private func recordFeedStats(_ bytes: Int64) {
        let today = Self.todayString()
        if statsDate != today {
            statsDate = today
            todayDeletedCount = 0
        }
        todayDeletedCount += 1
        totalDeletedCount += 1
        if bytes > 0 { totalFreedBytes += bytes }
        let d = UserDefaults.standard
        d.set(statsDate, forKey: statsDateKey)
        d.set(todayDeletedCount, forKey: todayDeletedKey)
        d.set(totalDeletedCount, forKey: totalDeletedKey)
        d.set(NSNumber(value: totalFreedBytes), forKey: totalFreedBytesKey)
    }

    private func formatStatsLabel() -> String {
        let sizeStr: String
        if totalFreedBytes >= 1024 * 1024 * 1024 {
            sizeStr = String(format: "%.2f GB", Double(totalFreedBytes) / (1024.0 * 1024.0 * 1024.0))
        } else if totalFreedBytes >= 1024 * 1024 {
            sizeStr = String(format: "%.1f MB", Double(totalFreedBytes) / (1024.0 * 1024.0))
        } else if totalFreedBytes >= 1024 {
            sizeStr = String(format: "%.1f KB", Double(totalFreedBytes) / 1024.0)
        } else {
            sizeStr = "\(totalFreedBytes) B"
        }
        return "战绩：今\(todayDeletedCount) 累计\(totalDeletedCount) (\(sizeStr))"
    }

    private func drawSleepZzz(sx: CGFloat, sy: CGFloat) {
        let s = max(0.85, sizeScale)
        let chars = ["Z", "z", "Z"]
        for i in 0..<3 {
            let rawP = CGFloat(tickN) * 0.022 + CGFloat(i) * 0.333
            let p = rawP - floor(rawP)
            let px = sx + CGFloat(i) * 9.0 * s + sin(p * 6.283 + CGFloat(i)) * 7.0 * s
            let py = sy - p * 56.0 * s
            let alpha: CGFloat
            if p < 0.2 { alpha = (p / 0.2) * 0.94 }
            else if p > 0.72 { alpha = ((1.0 - p) / 0.28) * 0.94 }
            else { alpha = 0.94 }
            if alpha < 0.05 { continue }
            let fontSize = (14.0 + 10.0 * p) * s
            let font = NSFont.boldSystemFont(ofSize: fontSize)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: NSColor(srgbRed: 240.0 / 255.0, green: 152.0 / 255.0, blue: 34.0 / 255.0, alpha: alpha),
                .strokeColor: NSColor.white.withAlphaComponent(alpha),
                .strokeWidth: -4.5
            ]
            (chars[i] as NSString).draw(at: NSPoint(x: px, y: py), withAttributes: attrs)
        }
    }

    private func drawConfirmOrBubble() {
        btnRects.removeAll()
        if st == .confirm && !confirmTitle.isEmpty {
            drawVideoConfirmCard()
            return
        }
        if bubbleText.isEmpty { return }

        let s = max(0.85, sizeScale)
        let bodyAttrs: [NSAttributedString.Key: Any] = [
            .font: fBody,
            .foregroundColor: Self.colorTitle
        ]

        let maxw = winWidth * 0.78 - 30.0 * s
        let lines = wrapText(bubbleText, font: fBody, maxWidth: maxw)
        let sampleHeight = ("奶" as NSString).size(withAttributes: [.font: fBody]).height
        let lh = sampleHeight * 1.15

        var tw: CGFloat = 0
        for line in lines {
            let w2 = (line as NSString).size(withAttributes: [.font: fBody]).width
            if w2 > tw { tw = w2 }
        }

        let padx: CGFloat = 17.0 * s
        let pady: CGFloat = 13.0 * s
        let bw = tw + padx * 2.0
        let bh = lh * CGFloat(lines.count) + pady * 2.0

        let bottom = frogTop - 4.0 * s
        let top = max(4.0, bottom - bh)
        let left = (winWidth - bw) / 2.0
        let rect = NSRect(x: left, y: top, width: bw, height: bh)

        let tail = NSBezierPath()
        tail.move(to: NSPoint(x: winWidth / 2.0 - 11.0 * s, y: bottom - 8.0 * s))
        tail.line(to: NSPoint(x: winWidth / 2.0 + 11.0 * s, y: bottom - 8.0 * s))
        tail.line(to: NSPoint(x: winWidth / 2.0, y: bottom + 14.0 * s))
        tail.close()
        NSColor.white.setFill()
        tail.fill()

        let boxPath = NSBezierPath(roundedRect: rect, xRadius: 16.0 * s, yRadius: 16.0 * s)
        NSColor.white.setFill()
        boxPath.fill()
        Self.colorBubbleBorder.setStroke()
        boxPath.lineWidth = 2.0
        boxPath.stroke()

        let textTop = top + pady
        for (i, line) in lines.enumerated() {
            let y2 = textTop + CGFloat(i) * lh
            drawCenteredString(line, in: NSRect(x: left + padx, y: y2, width: bw - padx * 2.0, height: lh), attributes: bodyAttrs)
        }
    }

    private func drawVideoConfirmCard() {
        let s = max(0.85, sizeScale)
        let titleAttrs: [NSAttributedString.Key: Any] = [.font: fTitle, .foregroundColor: Self.colorTitle]
        let subAttrs: [NSAttributedString.Key: Any] = [.font: fSub, .foregroundColor: Self.colorSubText]

        let titleSize = (confirmTitle as NSString).size(withAttributes: titleAttrs)
        let subSize = (confirmSubtitle as NSString).size(withAttributes: subAttrs)

        let btnW: CGFloat = 104.0 * s
        let btnH: CGFloat = 36.0 * s
        let gap: CGFloat = 12.0 * s
        let padx: CGFloat = 20.0 * s
        let pady: CGFloat = 16.0 * s

        let contentW = max(btnW * 2.0 + gap, max(titleSize.width, subSize.width))
        let bw = contentW + padx * 2.0
        let bh = pady + titleSize.height + 6.0 * s + subSize.height + 14.0 * s + btnH + pady

        let bottom = frogTop - 6.0 * s
        let top = max(6.0, bottom - bh)
        let shift: CGFloat = pointCardOnLeft ? -28.0 * s : 28.0 * s
        let left = max(6.0, min(winWidth - bw - 6.0, (winWidth - bw) / 2.0 + shift))
        let cardRect = NSRect(x: left, y: top, width: bw, height: bh)

        let shadowRect = cardRect.offsetBy(dx: 0, dy: 3.0 * s)
        let shadowPath = NSBezierPath(roundedRect: shadowRect, xRadius: 18.0 * s, yRadius: 18.0 * s)
        Self.colorCardShadow.setFill()
        shadowPath.fill()

        let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: 18.0 * s, yRadius: 18.0 * s)
        NSColor.white.setFill()
        cardPath.fill()
        Self.colorCardBorder.setStroke()
        cardPath.lineWidth = 1.5
        cardPath.stroke()

        var curY = top + pady
        drawCenteredString(confirmTitle, in: NSRect(x: left + padx, y: curY, width: contentW, height: titleSize.height), attributes: titleAttrs)
        curY += titleSize.height + 6.0 * s
        drawCenteredString(confirmSubtitle, in: NSRect(x: left + padx, y: curY, width: contentW, height: subSize.height), attributes: subAttrs)
        curY += subSize.height + 14.0 * s

        let totalBtnW = btnW * 2.0 + gap
        var bx = left + (bw - totalBtnW) / 2.0
        let labels = ["是的就选它", "不对，搞错了"]
        let bgs = [Self.colorBtnYes, Self.colorBtnNo]
        let fgs = [NSColor.white, Self.colorBtnNoText]

        for i in 0..<2 {
            let br = NSRect(x: bx, y: curY, width: btnW, height: btnH)
            btnRects.append(br)
            let bp = NSBezierPath(roundedRect: br, xRadius: 10.0 * s, yRadius: 10.0 * s)
            bgs[i].setFill()
            bp.fill()
            drawCenteredString(labels[i], in: br, attributes: [.font: fBtn, .foregroundColor: fgs[i]])
            bx += btnW + gap
        }
    }

    private func drawCard() {
        if st == .confirm && !summonedNearCursor {
            let bob = sin(CGFloat(tickN) * 0.16) * 3.0 * sizeScale
            let cxC = winWidth / 2.0 + (pointCardOnLeft ? -0.34 : 0.34) * frogSize
            let cyC = frogTop + 0.48 * frogSize + bob
            let szC = 54.0 * sizeScale
            let rc = NSRect(x: cxC - szC / 2.0, y: cyC - szC / 2.0, width: szC, height: szC)
            if let icon = targetIcon {
                let hints: [NSImageRep.HintKey: Any] = [
                    .interpolation: NSNumber(value: NSImageInterpolation.high.rawValue)
                ]
                icon.draw(in: rc, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: hints)
            } else {
                let p = NSBezierPath(roundedRect: rc, xRadius: 9.0, yRadius: 9.0)
                NSColor.white.setFill()
                p.fill()
                Self.colorBubbleBorder.setStroke()
                p.lineWidth = 2.0
                p.stroke()
            }
            return
        }
        if st == .chew {
            let elC = elapsedMs()
            if elC >= 840 { return }
            let mx = winWidth / 2.0 + 0.07 * frogSize
            let my = frogTop + 0.24 * frogSize
            let pt = CGFloat((elC / 240.0).truncatingRemainder(dividingBy: 1.0))
            let alphaR = max(0.0, min(1.0, 1.0 - pt))
            NSColor(srgbRed: 244.0 / 255.0, green: 198.0 / 255.0, blue: 92.0 / 255.0, alpha: alphaR * 0.9).setFill()
            let offs: [(CGFloat, CGFloat)] = [(-14.0, -6.0), (15.0, -5.0), (-10.0, 8.0), (12.0, 9.0)]
            for off in offs {
                let cx3 = mx + off.0 * (0.4 + 0.8 * pt) * sizeScale
                let cy3 = my + off.1 * (0.4 + 0.8 * pt) * sizeScale + pt * pt * 8.0 * sizeScale
                let cr = (4.2 - 1.8 * pt) * sizeScale
                NSBezierPath(ovalIn: NSRect(x: cx3 - cr / 2.0, y: cy3 - cr / 2.0, width: cr, height: cr)).fill()
            }
            return
        }
        guard st == .eat else { return }
        let el = elapsedMs()
        if el >= 1100 { return }

        let xSide = winWidth / 2.0 + (pointCardOnLeft ? -0.24 : 0.24) * frogSize
        let ySide = frogTop + 0.50 * frogSize
        let xHold = winWidth / 2.0 + 0.08 * frogSize
        let yHold = frogTop + 0.36 * frogSize
        let xMouth = winWidth / 2.0 + 0.0961 * frogSize
        let yMouth = frogTop + 0.2190 * frogSize

        let cx2: CGFloat
        let cy2: CGFloat
        let s: CGFloat
        let spinDeg: CGFloat
        var alpha: CGFloat = 1.0

        if el < 220 {
            let p = CGFloat(el / 220.0)
            cx2 = xSide
            cy2 = ySide
            s = (38.0 + 38.0 * p) * sizeScale
            spinDeg = (1.0 - p) * -12.0
            alpha = 0.5 + 0.5 * p
        } else if el < 500 {
            let p = CGFloat((el - 220.0) / 280.0)
            let ease = p * p * (3.0 - 2.0 * p)
            cx2 = xSide + (xHold - xSide) * ease
            cy2 = ySide + (yHold - ySide) * ease - sin(p * .pi) * 16.0 * sizeScale
            s = (76.0 - 6.0 * ease) * sizeScale
            spinDeg = sin(p * .pi * 2.0) * 8.0
        } else {
            let u = min(1.0, CGFloat((el - 500.0) / 600.0))
            cx2 = xHold + (xMouth - xHold) * u
            cy2 = yHold + (yMouth - yHold) * (u * u) - sin(u * .pi) * 28.0 * sizeScale
            s = max(4.0, 70.0 * sizeScale * (1.0 - 0.88 * u))
            spinDeg = u * 220.0
            if u > 0.82 { alpha = max(0.0, (1.0 - u) / 0.18) }
        }

        NSGraphicsContext.saveGraphicsState()
        let xform = NSAffineTransform()
        xform.translateX(by: cx2, yBy: cy2)
        xform.rotate(byDegrees: spinDeg)
        xform.concat()

        let r = NSRect(x: -s / 2.0, y: -s / 2.0, width: s, height: s)
        if let icon = targetIcon {
            let hints: [NSImageRep.HintKey: Any] = [
                .interpolation: NSNumber(value: NSImageInterpolation.high.rawValue)
            ]
            icon.draw(in: r, from: .zero, operation: .sourceOver, fraction: alpha, respectFlipped: true, hints: hints)
        } else {
            let p = NSBezierPath(roundedRect: r, xRadius: 9.0, yRadius: 9.0)
            NSColor.white.withAlphaComponent(alpha).setFill()
            p.fill()
            Self.colorBubbleBorder.withAlphaComponent(alpha).setStroke()
            p.lineWidth = 2.0
            p.stroke()
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    private func drawCenteredString(_ text: String, in rect: NSRect, attributes: [NSAttributedString.Key: Any]) {
        let ns = text as NSString
        let size = ns.size(withAttributes: attributes)
        let pt = NSPoint(
            x: rect.origin.x + (rect.width - size.width) / 2.0,
            y: rect.origin.y + (rect.height - size.height) / 2.0
        )
        ns.draw(at: pt, withAttributes: attributes)
    }

    private func wrapText(_ text: String, font: NSFont, maxWidth: CGFloat) -> [String] {
        var result: [String] = []
        let paras = text.components(separatedBy: "\n")
        for para in paras {
            var line = ""
            for ch in para {
                let candidate = line + String(ch)
                let w = (candidate as NSString).size(withAttributes: [.font: font]).width
                if w > maxWidth && !line.isEmpty {
                    result.append(line)
                    line = String(ch)
                } else {
                    line = candidate
                }
            }
            result.append(line)
        }
        return result
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var window: PetWindow?
    private var petView: PetView?
    private var statusItem: NSStatusItem?
    private var statusMenu: NSMenu?
    private var pendingURLs: [URL] = []

    func application(_ application: NSApplication, open urls: [URL]) {
        if let view = petView {
            view.handleExternalURLs(urls)
        } else {
            pendingURLs.append(contentsOf: urls)
        }
    }

    private static func parseCLIPath() -> (path: String?, warning: String?) {
        var paths: [String] = []
        var endOfOptions = false
        for arg in CommandLine.arguments.dropFirst() {
            if !endOfOptions {
                if arg == "--" {
                    endOfOptions = true
                    continue
                }
                if arg == "--feed" || arg == "--summon" || arg == "-f" {
                    continue
                }
                if arg.hasPrefix("-psn_") || arg.hasPrefix("-Apple") || arg.hasPrefix("-NS") {
                    continue
                }
            }
            paths.append(arg)
        }
        if paths.isEmpty { return (nil, nil) }
        if paths.count > 1 { return (nil, "一次只能吃一个文件哦～") }
        let expanded = (paths[0] as NSString).expandingTildeInPath
        return (expanded, nil)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        petView?.populateMenu(menu)
    }

    private func setupStatusBar(_ view: PetView) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let btn = item.button {
            if let url = view.resourceURL("idle", ext: "png"), let img = NSImage(contentsOf: url) {
                img.size = NSSize(width: 18, height: 18)
                btn.image = img
            } else {
                btn.title = "🐸"
            }
            btn.toolTip = "奶蛙桌宠 & 文件删除器"
        }
        let menu = NSMenu(title: "奶蛙菜单")
        menu.delegate = self
        item.menu = menu
        self.statusItem = item
        self.statusMenu = menu
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        var initialPath: String?
        var warning: String?

        let localPending = pendingURLs.filter { $0.isFileURL }
        if localPending.count > 1 {
            warning = "一次只能吃一个文件哦～"
        } else if let first = localPending.first {
            initialPath = first.path
        } else {
            let cli = Self.parseCLIPath()
            initialPath = cli.path
            warning = cli.warning
        }

        let s = PetView.readBoundedScale()
        let w = PetView.baseFrog * s * 1.62
        let h = PetView.baseFrog * s * 1.76

        let visible = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let x = visible.maxX - w - 30.0
        let y = visible.minY + 30.0
        let rect = NSRect(x: x, y: y, width: w, height: h)

        let win = PetWindow(contentRect: rect, alwaysOnTop: PetView.readAlwaysOnTop())
        let view = PetView(
            frame: NSRect(x: 0, y: 0, width: w, height: h),
            initialPath: initialPath,
            startupWarning: warning
        )
        win.contentView = view
        win.makeKeyAndOrderFront(nil)

        self.window = win
        self.petView = view
        setupStatusBar(view)
        view.start()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
