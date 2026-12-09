import AppKit

/* =====================================================
 * 奶龙桌宠 · macOS 原生版
 * 透明无边框悬浮窗 / 全 Space 可见 / 无 Dock 图标
 * 玩法与原版对齐：
 *   单击 → 微笑；1.2s 内连点 5 次 → 大笑
 *   拖拽松手 → 受重力落地弹跳；落地大笑
 *   右键 → 菜单（大笑 / 哭哭 / 退出）
 *   90 秒无互动 → 哭哭撒娇
 * ===================================================== */

final class PetView: NSImageView {
    var onTap: (() -> Void)?
    var onMenu: (() -> Void)?
    var onDragStart: (() -> Void)?
    var onDragEnd: ((_ vx: CGFloat, _ vy: CGFloat) -> Void)?
    var onZoom: ((_ delta: CGFloat) -> Void)?
    var zoomFlags: NSEvent.ModifierFlags = .command

    private var downPoint = NSPoint.zero
    private var dragged = false
    private var lastMove = (t: Date(), p: NSPoint.zero)
    private var prevMove = (t: Date(), p: NSPoint.zero)

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        downPoint = event.locationInWindow
        dragged = false
        lastMove = (Date(), event.locationInWindow)
        prevMove = lastMove
    }

    override func mouseDragged(with event: NSEvent) {
        if !dragged { onDragStart?() }
        dragged = true
        let loc = event.locationInWindow
        if let w = window {
            var f = w.frame
            f.origin.x += loc.x - downPoint.x
            f.origin.y += loc.y - downPoint.y
            w.setFrameOrigin(f.origin)
        }
        prevMove = lastMove
        lastMove = (Date(), loc)
    }

    override func mouseUp(with event: NSEvent) {
        if dragged {
            let dt = CGFloat(lastMove.t.timeIntervalSince(prevMove.t))
            var vx: CGFloat = 0, vy: CGFloat = 0
            if dt > 0.004 && dt < 0.3 {
                vx = (lastMove.p.x - prevMove.p.x) / dt
                vy = (lastMove.p.y - prevMove.p.y) / dt
                let cap: CGFloat = 2600
                vx = max(-cap, min(cap, vx))
                vy = max(-cap, min(cap, vy))
            }
            onDragEnd?(vx, vy)
        } else {
            onTap?()
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        onMenu?()
    }

    override func scrollWheel(with event: NSEvent) {
        // 修饰键 + 滚轮 / 双指滑动 → 无级缩放（修饰键可在右键菜单更换）
        guard !zoomFlags.isEmpty, event.modifierFlags.contains(zoomFlags) else { super.scrollWheel(with: event); return }
        let d = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY * 1.5 : event.scrollingDeltaY * 12
        guard d != 0 else { return }
        onZoom?(d)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    // 预设尺寸档位（宽度，高按 718/518 比例换算）；⌘+滚轮可无级缩放
    static let widths: [CGFloat] = [100, 150, 230, 320, 420]
    static let sizeNames = ["迷你", "小", "中", "大", "超大"]
    static let minW: CGFloat = 60
    static let maxW: CGFloat = 600

    // 缩放修饰键选项（最后一个为空 = 关闭滚轮缩放）
    static let modFlags: [NSEvent.ModifierFlags] = [.command, .option, .shift, .control, []]
    static let modNames = ["⌘ Command", "⌥ Option", "⇧ Shift", "⌃ Control", "关闭滚轮缩放"]

    var width: CGFloat = 230
    var zoomTag: Int = 0
    var curW: CGFloat { width }
    var curH: CGFloat { width * 718.0 / 518.0 }

    var window: NSPanel!
    var pet: PetView!

    var lib: [String: [NSImage]] = [:]
    let counts = ["idle": 58, "laugh": 68, "cry": 39, "smile": 9]

    var mode = "idle"
    var idx = 0
    var oneShot = false

    var animTimer: Timer?
    var physicsTimer: Timer?
    var vx: CGFloat = 0
    var vy: CGFloat = 0

    var lastInteract = Date()
    var clickTimes: [Date] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        loadAssets()
        if let saved = UserDefaults.standard.object(forKey: "petWidthV3") as? Double {
            width = min(Self.maxW, max(Self.minW, CGFloat(saved)))
        }
        if let savedMod = UserDefaults.standard.object(forKey: "zoomModV1") as? Int,
           Self.modFlags.indices.contains(savedMod) {
            zoomTag = savedMod
        }

        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let start = NSRect(x: screen.maxX - curW - 60, y: screen.minY + 16, width: curW, height: curH)

        let win = NSPanel(contentRect: start,
                          styleMask: [.borderless, .nonactivatingPanel],
                          backing: .buffered, defer: false)
        win.isOpaque = false
        win.backgroundColor = .clear
        win.hasShadow = false
        win.level = .floating
        win.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        win.isReleasedWhenClosed = false
        win.hidesOnDeactivate = false
        window = win

        let v = PetView(frame: NSRect(origin: .zero, size: start.size))
        v.imageScaling = .scaleProportionallyUpOrDown
        v.image = lib["idle"]?.first
        win.contentView = v
        pet = v

        v.onTap = { [weak self] in self?.handleTap() }
        v.onMenu = { [weak self] in self?.showMenu() }
        v.onDragStart = { [weak self] in
            self?.stopPhysics()
            self?.poke()
        }
        v.onDragEnd = { [weak self] vx, vy in self?.startPhysics(vx0: vx, vy0: vy) }
        v.onZoom = { [weak self] d in self?.setWidth((self?.width ?? 230) + d, animate: false) }
        v.zoomFlags = Self.modFlags[zoomTag]

        win.orderFrontRegardless()

        let t = Timer(timeInterval: 1.0 / 14.0, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        animTimer = t
    }

    /* ---------------- 尺寸调节 ---------------- */
    func setWidth(_ w: CGFloat, animate: Bool = true) {
        let newW = min(Self.maxW, max(Self.minW, w))
        guard abs(newW - width) > 0.5 else { return }
        width = newW
        UserDefaults.standard.set(Double(width), forKey: "petWidthV3")
        let old = window.frame
        // 脚踩地面、水平中心不变
        var f = NSRect(x: old.midX - curW / 2, y: old.minY, width: curW, height: curH)
        if let vf = (window.screen ?? NSScreen.main)?.visibleFrame {
            f.origin.x = max(vf.minX, min(f.origin.x, vf.maxX - f.width))
            f.origin.y = max(vf.minY, min(f.origin.y, vf.maxY - f.height))
        }
        window.setFrame(f, display: true, animate: animate)
        pet.frame = NSRect(origin: .zero, size: f.size)
    }

    /* ---------------- 素材 ---------------- */
    func loadAssets() {
        for (name, count) in counts {
            var arr: [NSImage] = []
            for i in 1...count {
                let n = String(format: "%@_%02d", name, i)
                if let url = Bundle.main.url(forResource: n, withExtension: "png", subdirectory: "assets/\(name)"),
                   let img = NSImage(contentsOf: url) {
                    arr.append(img)
                }
            }
            if arr.isEmpty { NSLog("NailongPet: 素材缺失 \(name)") }
            lib[name] = arr
        }
    }

    /* ---------------- 动画状态机 ---------------- */
    func poke() { lastInteract = Date() }

    func play(_ name: String) {
        guard lib[name]?.isEmpty == false else { return }
        mode = name
        idx = 0
        oneShot = true
    }

    func tick() {
        if mode == "idle" && Date().timeIntervalSince(lastInteract) > 90 {
            play("cry") // 无聊撒娇
        }
        guard let frames = lib[mode], !frames.isEmpty else {
            mode = "idle"; oneShot = false; idx = 0
            if let f = lib["idle"]?.first { pet.image = f }
            return
        }
        idx += 1
        if idx >= frames.count {
            if oneShot {
                mode = "idle"; oneShot = false
            }
            idx = 0
        }
        let cur = lib[mode] ?? []
        if !cur.isEmpty { pet.image = cur[min(idx, cur.count - 1)] }
    }

    /* ---------------- 点击 ---------------- */
    func handleTap() {
        poke()
        let now = Date()
        clickTimes = clickTimes.filter { now.timeIntervalSince($0) < 1.2 }
        clickTimes.append(now)
        if clickTimes.count >= 5 {
            clickTimes.removeAll()
            play("laugh")
        } else {
            play("smile")
        }
    }

    /* ---------------- 拖拽物理 ---------------- */
    func startPhysics(vx0: CGFloat, vy0: CGFloat) {
        vx = vx0 * 0.8
        vy = vy0 * 0.8
        physicsTimer?.invalidate()
        let t = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in self?.physicsTick() }
        RunLoop.main.add(t, forMode: .common)
        physicsTimer = t
    }

    func stopPhysics() {
        physicsTimer?.invalidate()
        physicsTimer = nil
    }

    func physicsTick() {
        guard let screen = window.screen ?? NSScreen.main else { stopPhysics(); return }
        let vf = screen.visibleFrame
        let dt: CGFloat = 1.0 / 60.0
        vy -= 2600 * dt
        var f = window.frame
        f.origin.x += vx * dt
        f.origin.y += vy * dt

        if f.origin.x < vf.minX { f.origin.x = vf.minX; vx = -vx * 0.5 }
        if f.origin.x + f.width > vf.maxX { f.origin.x = vf.maxX - f.width; vx = -vx * 0.5 }

        if f.origin.y <= vf.minY {
            f.origin.y = vf.minY
            if abs(vy) > 240 {
                vy = -vy * 0.42
                vx *= 0.7
            } else {
                window.setFrameOrigin(f.origin)
                stopPhysics()
                play("laugh") // 落地乐一下
                return
            }
        }
        vx *= 0.995
        window.setFrameOrigin(f.origin)
    }

    /* ---------------- 右键菜单 ---------------- */
    func showMenu() {
        poke()
        let m = NSMenu()
        m.addItem(withTitle: "😆 大笑一次", action: #selector(menuLaugh), keyEquivalent: "")
        m.addItem(withTitle: "😢 撒娇哭哭", action: #selector(menuCry), keyEquivalent: "")

        // 大小子菜单
        let sizeItem = NSMenuItem(title: "📏 大小（⌘+滚轮无级缩放）", action: nil, keyEquivalent: "")
        let sub = NSMenu()
        for (i, name) in Self.sizeNames.enumerated() {
            let it = NSMenuItem(title: name, action: #selector(menuSize(_:)), keyEquivalent: "")
            it.tag = i
            it.target = self
            it.state = abs(width - Self.widths[i]) < 1 ? .on : .off
            sub.addItem(it)
        }
        sizeItem.submenu = sub
        m.addItem(sizeItem)

        // 缩放快捷键子菜单
        let modItem = NSMenuItem(title: "🔍 缩放快捷键", action: nil, keyEquivalent: "")
        let msub = NSMenu()
        for (i, name) in Self.modNames.enumerated() {
            let it = NSMenuItem(title: name, action: #selector(menuZoomMod(_:)), keyEquivalent: "")
            it.tag = i
            it.target = self
            it.state = (i == zoomTag) ? .on : .off
            msub.addItem(it)
        }
        modItem.submenu = msub
        m.addItem(modItem)

        m.addItem(NSMenuItem.separator())
        m.addItem(withTitle: "👋 退出桌宠", action: #selector(menuQuit), keyEquivalent: "q")
        m.items.forEach { if $0.submenu == nil { $0.target = self } }
        m.popUp(positioning: m.items.first, at: NSPoint(x: 12, y: curH * 0.55), in: pet)
    }

    @objc func menuSize(_ sender: NSMenuItem) {
        poke()
        if Self.widths.indices.contains(sender.tag) { setWidth(Self.widths[sender.tag]) }
    }
    @objc func menuZoomMod(_ sender: NSMenuItem) {
        poke()
        guard Self.modFlags.indices.contains(sender.tag) else { return }
        zoomTag = sender.tag
        UserDefaults.standard.set(zoomTag, forKey: "zoomModV1")
        pet.zoomFlags = Self.modFlags[zoomTag]
    }
    @objc func menuLaugh() { poke(); play("laugh") }
    @objc func menuCry() { poke(); play("cry") }
    @objc func menuQuit() { NSApp.terminate(nil) }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

/* ---------------- 入口 ---------------- */
let app = NSApplication.shared
app.setActivationPolicy(.accessory) // 无 Dock 图标
let delegate = AppDelegate()        // 全局强引用（app.delegate 是弱引用）
app.delegate = delegate
app.run()
