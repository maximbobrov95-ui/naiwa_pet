// 奶蛙文件删除器 & 桌面宠物 —— macOS 原生版本（Swift + AppKit 逐像素透明窗口 + 菜单栏状态图标 + 访达右键快捷操作）
import Cocoa
import Darwin
import Foundation

enum PetState {
    case idle
    case dialog
    case confirm
    case eat
    case deleting
    case chew
    case laugh
    case rest
    case sad
    case peek
    case throwOut
}

struct FileIdentity: Equatable {
    let dev: dev_t
    let ino: ino_t
}

final class PetWindow: NSWindow {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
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
    private var imgLaughs: [NSImage] = []
    private var imgWalks: [NSImage] = []
    private var idleBitmapRep: NSBitmapImageRep?

    private var sdBaji: NSSound?
    private var sdGulp: NSSound?
    private var sdLaugh: NSSound?

    private var fTitle: NSFont!
    private var fBody: NSFont!
    private var fSub: NSFont!
    private var fBtn: NSFont!

    private var timer: Timer?
    private var tickN: Int = 0
    private var pendingTick: Int = -1
    private var pendingAction: (() -> Void)?
    private var doubleClickWorkItem: DispatchWorkItem?

    private var st: PetState = .idle
    private var t0: TimeInterval = ProcessInfo.processInfo.systemUptime
    private var bubbleText: String = ""
    private var confirmTitle: String = ""
    private var confirmSubtitle: String = ""
    private var btnRects: [NSRect] = []

    private var dragging: Bool = false
    private var moved: Bool = false
    private var downScreen: NSPoint = .zero
    private var downWin: NSPoint = .zero

    private var springPos: CGFloat = 0.0
    private var springVel: CGFloat = 0.0
    private var eyeOffset: NSPoint = .zero
    private var isBlinking: Bool = false
    private var blinkEndTick: Int = 0
    private var nextBlinkTick: Int = 140
    private var recentClickTimes: [TimeInterval] = []
    private var laughFromEating: Bool = false

    private var strollStepsLeft: Int = 0
    private var strollDir: CGFloat = 1.0
    private var nextStrollTick: Int = 220

    private var chewN: Int = 0
    private var rotIdx: Int = 0
    private var tvx: CGFloat = 0
    private var tvy: CGFloat = 0
    private var targetPath: String = ""
    private var targetIcon: NSImage?
    private var confirmedIdentity: FileIdentity?
    private var startupWarning: String?

    private let autoThrowKey = "autoThrowAfterEat"
    private let autoStrollKey = "autoStroll"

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
        imgLaughs = (1...6).map { loadImage("laugh\($0)", ext: "png") }
        imgWalks = (1...8).map { loadImage("walk\($0)", ext: "png") }
        if let tiff = imgIdle.tiffRepresentation {
            idleBitmapRep = NSBitmapImageRep(data: tiff)
        }

        sdBaji = loadSound("baji", ext: "wav")
        sdGulp = loadSound("gulp", ext: "wav")
        sdLaugh = loadSound("laugh", ext: "wav")

        if let p = initialPath, Self.existsPath(p) {
            targetPath = p
        } else if let p = initialPath, !p.isEmpty, self.startupWarning == nil {
            self.startupWarning = "找不到这个文件：\n\(Self.shortName(p))"
        }

        registerForDraggedTypes([.fileURL])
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

    private func loadSound(_ name: String, ext: String) -> NSSound? {
        guard let url = resourceURL(name, ext: ext) else { return nil }
        return NSSound(contentsOf: url, byReference: true)
    }

    private func playSound(_ sound: NSSound?) {
        guard let s = sound else { return }
        s.stop()
        s.play()
    }

    // MARK: - 访达右键服务「喂给奶蛙吃」安装

    private static var finderWorkflowURL: URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home.appendingPathComponent("Library/Services/喂给奶娃吃.workflow")
    }

    static func isFinderServiceInstalled() -> Bool {
        return FileManager.default.fileExists(atPath: finderWorkflowURL.path)
    }

    static func setFinderService(installed: Bool) -> Bool {
        let wfURL = finderWorkflowURL
        let fm = FileManager.default
        if !installed {
            do {
                if fm.fileExists(atPath: wfURL.path) {
                    try fm.removeItem(at: wfURL)
                }
                flushServicesCache()
                return true
            } catch {
                return false
            }
        }

        let contentsDir = wfURL.appendingPathComponent("Contents")
        do {
            try fm.createDirectory(at: contentsDir, withIntermediateDirectories: true)
            let infoPlist: [String: Any] = [
                "NSServices": [[
                    "NSMenuItem": ["default": "喂给奶娃吃"],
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

    // MARK: - 生命周期与主循环

    func start() {
        let t = Timer.scheduledTimer(timeInterval: 0.025, target: self, selector: #selector(onTick(_:)), userInfo: nil, repeats: true)
        RunLoop.main.add(t, forMode: .common)
        timer = t

        if !targetPath.isEmpty {
            confirmEat(targetPath)
        } else if let warn = startupWarning {
            showTemporaryBubble(warn, durationMs: 2600)
        } else {
            showTemporaryBubble("点我 Q 弹 / 连点5下大笑\n双击、拖文件或右键快速操作喂我～", durationMs: 4000)
        }
    }

    func showFromStatusBar() {
        guard let win = window else { return }
        if !win.isVisible {
            win.orderFrontRegardless()
        }
        if st == .peek {
            unpeekToIdle()
        } else if st == .rest {
            setState(.idle)
            springPos = -0.06
            springVel = 0.32
        }
        needsDisplay = true
    }

    func handleExternalURLs(_ urls: [URL]) {
        let localURLs = urls.filter { $0.isFileURL }
        guard !localURLs.isEmpty else { return }
        showFromStatusBar()
        if localURLs.count > 1 {
            if st == .idle {
                showTemporaryBubble("一次只能吃一个文件哦～", durationMs: 2200)
            }
            return
        }
        let path = localURLs[0].path
        guard Self.existsPath(path) else {
            if st == .idle {
                showTemporaryBubble("找不到这个文件：\n\(Self.shortName(path))", durationMs: 2400)
            }
            return
        }
        if st == .rest || st == .peek || st == .sad {
            setState(.idle)
        }
        guard st == .idle else { return }
        bubbleText = ""
        confirmEat(path)
    }

    private func elapsedMs() -> Double {
        return (ProcessInfo.processInfo.systemUptime - t0) * 1000.0
    }

    private func setState(_ newState: PetState) {
        doubleClickWorkItem?.cancel()
        doubleClickWorkItem = nil
        st = newState
        t0 = ProcessInfo.processInfo.systemUptime
    }

    private func later(_ ms: Int, _ action: @escaping () -> Void) {
        pendingAction = action
        pendingTick = tickN + Int(Double(ms) / 25.0)
    }

    private func showTemporaryBubble(_ text: String, durationMs: Int) {
        confirmTitle = ""
        confirmSubtitle = ""
        bubbleText = text
        needsDisplay = true
        later(durationMs) { [weak self] in
            self?.clearBubbleIfIdle()
        }
    }

    private func runPending() {
        if pendingTick >= 0 && tickN >= pendingTick {
            let action = pendingAction
            pendingTick = -1
            pendingAction = nil
            action?()
        }
    }

    @objc private func onTick(_ sender: Timer) {
        tickN += 1
        runPending()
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

            if !isBlinking && strollStepsLeft <= 0 && updateEyeTracking() {
                redraw = true
            }

            if autoStroll && !dragging && bubbleText.isEmpty && strollStepsLeft <= 0 && tickN >= nextStrollTick {
                strollStepsLeft = Int.random(in: 36...72)
                strollDir = Bool.random() ? 1.0 : -1.0
                nextStrollTick = tickN + Int.random(in: 180...340)
            }
            if strollStepsLeft > 0 && !dragging {
                if !isCursorOverFrog() {
                    stepStroll()
                    redraw = true
                } else if tickN % 2 == 0 {
                    redraw = true
                }
            } else if tickN % 2 == 0 {
                redraw = true
            }

        case .rest:
            if tickN % 2 == 0 { redraw = true }

        case .sad:
            if elapsedMs() > 1800 {
                setState(.idle)
                bubbleText = ""
                redraw = true
            }

        case .peek:
            if tickN % 4 == 0 { redraw = true }

        case .dialog, .confirm, .deleting:
            break

        case .eat:
            let el = elapsedMs()
            if el > 380 && !bubbleText.isEmpty {
                bubbleText = ""
                redraw = true
            }
            if el <= 1050 {
                redraw = true
            }
            if el >= 1050 {
                doDelete()
            }

        case .chew:
            let el = elapsedMs()
            chewN = Int(el / 160.0)
            redraw = true
            if chewN >= 7 {
                goLaugh(fromEating: true)
            }

        case .laugh:
            redraw = true
            if elapsedMs() > 2200 {
                if laughFromEating && autoThrowAfterEat {
                    goThrow()
                } else {
                    setState(.idle)
                    targetIcon = nil
                    if laughFromEating {
                        showTemporaryBubble("嗝～真香！\n还可以继续喂我哦～", durationMs: 2400)
                    } else {
                        bubbleText = ""
                        needsDisplay = true
                    }
                }
            }

        case .throwOut:
            stepThrow()
            redraw = true
        }

        if redraw {
            needsDisplay = true
        }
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

    private func updateEyeTracking() -> Bool {
        guard let win = window else { return false }
        let geom = currentIdleGeometry()
        let dst = geom.dst
        let mouseScreen = NSEvent.mouseLocation
        let winOrigin = win.frame.origin

        let pupilWinX = dst.origin.x + Self.pupilCenterNorm.x * dst.width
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
        strollStepsLeft = 0
        confirmTitle = ""
        confirmSubtitle = ""
        bubbleText = ""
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

    // MARK: - 拖放文件支持

    private func isOpaqueOnFrog(_ pointInWindow: NSPoint) -> Bool {
        let p = convert(pointInWindow, from: nil)
        let frogRect = (st == .peek)
            ? NSRect(x: winWidth - frogSize, y: frogTop, width: frogSize, height: frogSize)
            : currentIdleGeometry().dst
        guard frogRect.contains(p) else { return false }
        if st != .idle { return true }
        guard let rep = idleBitmapRep, rep.pixelsWide > 0, rep.pixelsHigh > 0 else {
            return true
        }
        let u = (p.x - frogRect.minX) / frogRect.width
        let v = (p.y - frogRect.minY) / frogRect.height
        let px = min(rep.pixelsWide - 1, max(0, Int(u * CGFloat(rep.pixelsWide))))
        let py = min(rep.pixelsHigh - 1, max(0, Int(v * CGFloat(rep.pixelsHigh))))
        if let color = rep.colorAt(x: px, y: py) {
            return color.alphaComponent > 0.08
        }
        return true
    }

    private func canAcceptDropNow() -> Bool {
        return st == .idle || st == .rest || st == .peek || st == .sad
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
        bubbleText = ""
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
        if st == .throwOut || st == .deleting { return }
        strollStepsLeft = 0
        dragging = true
        moved = false
        downScreen = NSEvent.mouseLocation
        downWin = window?.frame.origin ?? .zero
    }

    override func mouseDragged(with event: NSEvent) {
        if !dragging || st == .throwOut || st == .dialog || st == .deleting { return }
        let cur = NSEvent.mouseLocation
        let dx = cur.x - downScreen.x
        let dy = cur.y - downScreen.y
        if !moved && (abs(dx) > 4 || abs(dy) > 4) {
            moved = true
            doubleClickWorkItem?.cancel()
            doubleClickWorkItem = nil
            if st == .peek || st == .rest {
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
            springPos = -0.07
            springVel = 0.36
            needsDisplay = true
            return
        }

        let p = convert(event.locationInWindow, from: nil)
        if st == .confirm {
            for (i, rect) in btnRects.enumerated() {
                if rect.contains(p) {
                    if i == 0 {
                        startEat()
                    } else {
                        refuse()
                    }
                    return
                }
            }
            return
        }
        if st == .peek {
            unpeekToIdle()
            return
        }
        if st == .rest || st == .sad {
            setState(.idle)
            bubbleText = ""
            springPos = 0.07
            springVel = -0.32
            needsDisplay = true
            return
        }
        if st == .idle {
            handleIdleClick()
        }
    }

    private func handleIdleClick() {
        let now = ProcessInfo.processInfo.systemUptime
        recentClickTimes = recentClickTimes.filter { now - $0 <= 2.5 }
        recentClickTimes.append(now)

        springPos = 0.08
        springVel = -0.34
        needsDisplay = true

        if recentClickTimes.count >= 5 {
            doubleClickWorkItem?.cancel()
            doubleClickWorkItem = nil
            recentClickTimes.removeAll()
            goLaugh(fromEating: false)
            return
        }

        let n = recentClickTimes.count
        let dblGap = min(0.38, max(0.22, NSEvent.doubleClickInterval))
        if n >= 2 && (recentClickTimes[n - 1] - recentClickTimes[n - 2]) <= dblGap {
            if n == 2 {
                doubleClickWorkItem?.cancel()
                let item = DispatchWorkItem { [weak self] in
                    guard let self = self, self.st == .idle else { return }
                    self.recentClickTimes.removeAll()
                    self.askFile()
                }
                doubleClickWorkItem = item
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.28, execute: item)
            } else {
                doubleClickWorkItem?.cancel()
                doubleClickWorkItem = nil
            }
        }
    }

    func populateMenu(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.autoenablesItems = false

        let isVisible = window?.isVisible ?? true
        let visItem = NSMenuItem(title: isVisible ? "隐藏到菜单栏" : "显示奶蛙", action: #selector(menuToggleVisible), keyEquivalent: "")
        visItem.target = self
        menu.addItem(visItem)

        let canInteract = (st == .idle || st == .rest || st == .peek || st == .sad)
        let feedItem = NSMenuItem(title: "喂它吃个文件…", action: #selector(menuAskFile), keyEquivalent: "")
        feedItem.target = self
        feedItem.isEnabled = canInteract
        menu.addItem(feedItem)

        let actSub = NSMenu(title: "动作表演")
        actSub.autoenablesItems = false
        for (title, sel) in [
            ("捧腹大笑！", #selector(menuLaughNow)),
            ("躺平休息", #selector(menuRestPose)),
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

        menu.addItem(.separator())

        let strollItem = NSMenuItem(title: "自主散步", action: #selector(menuToggleStroll), keyEquivalent: "")
        strollItem.target = self
        strollItem.state = autoStroll ? .on : .off
        menu.addItem(strollItem)

        let finderItem = NSMenuItem(title: "访达右键「喂给奶娃吃」", action: #selector(menuToggleFinderService), keyEquivalent: "")
        finderItem.target = self
        finderItem.state = Self.isFinderServiceInstalled() ? .on : .off
        menu.addItem(finderItem)

        let autoItem = NSMenuItem(title: "吃完后旋转飞走退出", action: #selector(menuToggleAutoThrow), keyEquivalent: "")
        autoItem.target = self
        autoItem.state = autoThrowAfterEat ? .on : .off
        menu.addItem(autoItem)

        let sizeSubmenu = NSMenu(title: "大小")
        sizeSubmenu.autoenablesItems = false
        for (label, val) in [("小 (0.75x)", CGFloat(0.75)), ("中 (1.0x)", CGFloat(1.0)), ("大 (1.25x)", CGFloat(1.25))] {
            let si = NSMenuItem(title: label, action: #selector(menuChangeSize(_:)), keyEquivalent: "")
            si.target = self
            si.representedObject = NSNumber(value: Double(val))
            si.state = abs(sizeScale - val) < 0.05 ? .on : .off
            sizeSubmenu.addItem(si)
        }
        let sizeRoot = NSMenuItem(title: "调整大小", action: nil, keyEquivalent: "")
        sizeRoot.submenu = sizeSubmenu
        menu.addItem(sizeRoot)

        let throwItem = NSMenuItem(title: "现在就旋转飞走！", action: #selector(menuThrowNow), keyEquivalent: "")
        throwItem.target = self
        throwItem.isEnabled = (st != .throwOut && st != .deleting)
        menu.addItem(throwItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "退出", action: #selector(menuQuit), keyEquivalent: "")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    override func rightMouseUp(with event: NSEvent) {
        guard st != .throwOut && st != .deleting else { return }
        let menu = NSMenu(title: "奶蛙菜单")
        populateMenu(menu)
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    @objc private func menuToggleVisible() {
        guard let win = window else { return }
        if win.isVisible {
            win.orderOut(nil)
        } else {
            showFromStatusBar()
        }
    }

    @objc private func menuAskFile() {
        showFromStatusBar()
        if st == .idle {
            askFile()
        }
    }

    @objc private func menuLaughNow() {
        showFromStatusBar()
        if st == .idle {
            goLaugh(fromEating: false)
        }
    }

    @objc private func menuRestPose() {
        showFromStatusBar()
        strollStepsLeft = 0
        bubbleText = ""
        setState(.rest)
        needsDisplay = true
    }

    @objc private func menuPeekPose() {
        enterPeekMode()
    }

    @objc private func menuIdlePose() {
        showFromStatusBar()
        setState(.idle)
        bubbleText = ""
        needsDisplay = true
    }

    @objc private func menuToggleStroll() {
        autoStroll.toggle()
        if !autoStroll {
            strollStepsLeft = 0
        }
        if st == .idle && (window?.isVisible ?? false) {
            showTemporaryBubble(autoStroll ? "好嘞～我闲着就溜达两步！" : "好嘞～我就乖乖站着！", durationMs: 2000)
        }
    }

    @objc private func menuToggleFinderService() {
        let next = !Self.isFinderServiceInstalled()
        let ok = Self.setFinderService(installed: next)
        if st == .idle && (window?.isVisible ?? false) {
            if !ok {
                showTemporaryBubble("配置访达右键失败…", durationMs: 2200)
            } else if next {
                showTemporaryBubble("已安装！在访达右键文件\n选「快速操作 → 喂给奶娃吃」～", durationMs: 2800)
            } else {
                showTemporaryBubble("已移除访达右键「喂给奶娃吃」", durationMs: 2000)
            }
        }
    }

    @objc private func menuToggleAutoThrow() {
        autoThrowAfterEat.toggle()
        if st == .idle && (window?.isVisible ?? false) {
            let msg = autoThrowAfterEat ? "好嘞～下次吃完就飞走！" : "好嘞～吃完会留在桌面陪你！"
            showTemporaryBubble(msg, durationMs: 2000)
        }
    }

    @objc private func menuChangeSize(_ sender: NSMenuItem) {
        guard let num = sender.representedObject as? NSNumber else { return }
        let rawVal = num.doubleValue
        guard rawVal.isFinite else { return }
        let newScale = min(1.5, max(0.5, CGFloat(rawVal)))
        guard abs(newScale - sizeScale) > 0.01, let win = window else { return }
        let oldOrigin = win.frame.origin
        let oldBottomCenter = NSPoint(x: oldOrigin.x + winWidth / 2.0, y: oldOrigin.y + (winHeight - frogBottom))
        sizeScale = newScale
        rebuildFonts()
        let newW = winWidth
        let newH = winHeight
        let newOrigin = clampedWindowOrigin(NSPoint(x: oldBottomCenter.x - newW / 2.0, y: oldBottomCenter.y - (newH - frogBottom)))
        win.setFrame(NSRect(origin: newOrigin, size: NSSize(width: newW, height: newH)), display: true)
        frame = NSRect(x: 0, y: 0, width: newW, height: newH)
        if st == .peek { enterPeekMode() }
        else { needsDisplay = true }
    }

    @objc private func menuThrowNow() {
        guard st != .throwOut && st != .deleting else { return }
        showFromStatusBar()
        playSound(sdLaugh)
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
        bubbleText = "你想让我吃掉什么呀？\n挑一个倒霉鬼给我～"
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
        if resp == .OK, let url = panel.url, Self.existsPath(url.path) {
            confirmEat(url.path)
            return
        }

        setState(.sad)
        bubbleText = "那好吧…委屈巴巴…"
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
        bubbleText = ""
        needsDisplay = true
    }

    private func refuse() {
        confirmedIdentity = nil
        targetIcon = nil
        confirmTitle = ""
        confirmSubtitle = ""
        setState(.sad)
        bubbleText = "哼…那我也不吃了…"
        needsDisplay = true
    }

    private func startEat() {
        btnRects.removeAll()
        confirmTitle = ""
        confirmSubtitle = ""
        bubbleText = "啊——张嘴！"
        setState(.eat)
        needsDisplay = true
        later(420) { [weak self] in
            self?.playSound(self?.sdGulp)
        }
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
                    self.setState(.chew)
                    self.chewN = 0
                    self.bubbleText = "吧唧…吧唧…吧唧…"
                    self.playSound(self.sdBaji)
                    self.needsDisplay = true
                }
            }
        }
    }

    private func goLaugh(fromEating: Bool) {
        laughFromEating = fromEating
        setState(.laugh)
        targetIcon = nil
        confirmTitle = ""
        confirmSubtitle = ""
        bubbleText = fromEating ? "嗝～真香！\n哇哈哈哈哈哈！" : "哇哈哈哈哈哈！"
        playSound(sdLaugh)
        needsDisplay = true
    }

    private func goThrow() {
        setState(.throwOut)
        targetIcon = nil
        confirmTitle = ""
        confirmSubtitle = ""
        bubbleText = ""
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
        drawCard()
    }

    private func laughImageForElapsed(_ el: Double) -> NSImage {
        let idx: Int
        if el < 280 {
            idx = 0
        } else if el < 640 {
            idx = 1
        } else if el < 1050 {
            idx = 2
        } else if el < 1450 {
            idx = 3
        } else if el < 1820 {
            idx = 4
        } else {
            idx = 5
        }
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
                if strollStepsLeft > 0 && !isCursorOverFrog() {
                    img = imgWalks[(tickN / 4) % 8]
                    flipX = (strollDir > 0)
                } else {
                    if isBlinking {
                        img = imgBlink
                    } else {
                        img = imgIdleNoPupil
                        drawEyes = true
                    }
                    let breath = sin(CGFloat(tickN) * 0.14)
                    scaleX = 1.0 + 0.010 * breath + springPos
                    scaleY = 1.0 - 0.008 * breath - springPos * 0.85
                }
            case .dialog:
                img = imgIdle
            case .rest:
                img = imgRest
                let breath = sin(CGFloat(tickN) * 0.08)
                scaleX = 1.0 + 0.012 * breath
                scaleY = 1.0 - 0.012 * breath
            case .sad:
                img = imgSad
            case .peek:
                let dst = NSRect(x: winWidth - size, y: frogBottom - size, width: size, height: size)
                imgPeek.draw(in: dst, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: hints)
                return
            case .confirm, .eat, .deleting:
                img = imgMouth
                let pulse = st == .eat ? sin(CGFloat(elapsedMs()) * 0.015) * 0.025 : 0.0
                scaleX = 1.02 + pulse
                scaleY = 0.99 - pulse
            case .chew:
                img = (chewN % 2 == 0) ? imgChew : imgBlink
                let phase = sin(CGFloat(elapsedMs()) * 0.022)
                scaleX = 1.0 + 0.040 * phase
                scaleY = 1.0 - 0.036 * phase
                offsetY = -abs(phase) * 5.0 * sizeScale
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

        let drawBodyAndEyes: (NSRect) -> Void = { dst in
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
                let pcx = dst.origin.x + Self.pupilCenterNorm.x * dst.width + self.eyeOffset.x * scaleX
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
            drawBodyAndEyes(dst)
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
            drawBodyAndEyes(dst)
            NSGraphicsContext.restoreGraphicsState()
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
        let left = (winWidth - bw) / 2.0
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
        var bx = (winWidth - totalBtnW) / 2.0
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
        guard st == .eat else { return }
        let el = elapsedMs()
        if el < 380 || el >= 1050 { return }
        let t = min(1.0, CGFloat((el - 380.0) / 670.0))
        let x0 = winWidth / 2.0
        let y0 = frogTop - 34.0 * sizeScale
        let x1 = winWidth / 2.0 + 0.0961 * frogSize
        let y1 = frogTop + 0.2190 * frogSize
        let cx2 = x0 + (x1 - x0) * t
        let cy2 = y0 + (y1 - y0) * (t * t)
        let s0: CGFloat = 76.0 * sizeScale
        let s = max(4.0, s0 * (1.0 - 0.88 * t))
        let alpha: CGFloat = t > 0.8 ? max(0.0, (1.0 - t) / 0.2) : 1.0
        let spinDeg = t * 230.0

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

        let win = PetWindow(contentRect: rect)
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
