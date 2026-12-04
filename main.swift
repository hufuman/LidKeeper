import Cocoa
import ServiceManagement

// MARK: - 温度读取（Apple Silicon，通过 IOHID 私有接口，无需 root）
typealias HIDPtr = UnsafeMutableRawPointer
@_silgen_name("IOHIDEventSystemClientCreate") func hidClientCreate(_ a: CFAllocator?) -> HIDPtr?
@_silgen_name("IOHIDEventSystemClientSetMatching") func hidSetMatching(_ c: HIDPtr, _ m: CFDictionary) -> Int32
@_silgen_name("IOHIDEventSystemClientCopyServices") func hidCopyServices(_ c: HIDPtr) -> Unmanaged<CFArray>?
@_silgen_name("IOHIDServiceClientCopyEvent") func hidCopyEvent(_ s: HIDPtr, _ type: Int64, _ opt: Int32, _ ts: Int64) -> HIDPtr?
@_silgen_name("IOHIDEventGetFloatValue") func hidGetFloat(_ e: HIDPtr, _ field: Int32) -> Double

final class TempReader {
    private let client: HIDPtr?
    init() {
        client = hidClientCreate(kCFAllocatorDefault)
        if let c = client {
            _ = hidSetMatching(c, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
        }
    }
    /// 返回所有温度传感器中的最高值（℃）
    func maxTemperature() -> Double? {
        guard let c = client, let arr = hidCopyServices(c)?.takeRetainedValue() else { return nil }
        var maxT: Double?
        for i in 0..<CFArrayGetCount(arr) {
            guard let raw = CFArrayGetValueAtIndex(arr, i) else { continue }
            let svc = UnsafeMutableRawPointer(mutating: raw)
            guard let ev = hidCopyEvent(svc, 15, 0, 0) else { continue }
            let t = hidGetFloat(ev, 15 << 16)
            Unmanaged<AnyObject>.fromOpaque(ev).release()
            if t > 0 && t < 150 { maxT = max(maxT ?? 0, t) }
        }
        return maxT
    }
}

// MARK: - pmset 控制（disablesleep 需要 root，一次性安装 sudoers 免密规则）
enum Power {
    static let sudoersPath = "/etc/sudoers.d/lidkeeper"

    static func run(_ path: String, _ args: [String]) -> Int32 {
        let p = Process(); p.executableURL = URL(fileURLWithPath: path); p.arguments = args
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        do { try p.run(); p.waitUntilExit(); return p.terminationStatus } catch { return -1 }
    }

    /// sudo -n -l <cmd>：只检查该命令能否免密执行（返回 0 即可），不真正执行
    static var helperInstalled: Bool { run("/usr/bin/sudo", ["-n", "-l", "/usr/bin/pmset", "-a", "disablesleep", "1"]) == 0 }

    /// 弹一次管理员授权，写入仅允许 pmset disablesleep 0/1 的免密规则
    static func installHelper() -> Bool {
        let user = NSUserName()
        let rule = "\(user) ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1\n"
        let tmp = NSTemporaryDirectory() + "lidkeeper.sudoers"
        do { try rule.write(toFile: tmp, atomically: true, encoding: .utf8) } catch { return false }
        let script = "do shell script \"/usr/sbin/visudo -cf '\(tmp)' && /usr/bin/install -m 440 -o root -g wheel '\(tmp)' \(sudoersPath)\" with administrator privileges"
        var err: NSDictionary?
        NSAppleScript(source: script)?.executeAndReturnError(&err)
        try? FileManager.default.removeItem(atPath: tmp)
        return err == nil
    }

    @discardableResult static func setDisableSleep(_ on: Bool) -> Bool {
        run("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "-a", "disablesleep", on ? "1" : "0"]) == 0
    }
    static func sleepNow() { _ = run("/usr/bin/pmset", ["sleepnow"]) }

    /// 立即锁屏：优先用系统 login.framework 的 SACLockScreenImmediate（同 ⌃⌘Q），失败则让显示器睡眠
    static func lockScreen() {
        typealias LockFn = @convention(c) () -> Int32
        if let h = dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/Current/login", RTLD_NOW),
           let sym = dlsym(h, "SACLockScreenImmediate") {
            _ = unsafeBitCast(sym, to: LockFn.self)()
        } else {
            _ = run("/usr/bin/pmset", ["displaysleepnow"])
        }
    }

    /// 卸载用：弹管理员授权，恢复正常睡眠并删除免密规则
    static func removeHelper() -> Bool {
        let script = "do shell script \"/usr/bin/pmset -a disablesleep 0; /bin/rm -f \(sudoersPath)\" with administrator privileges"
        var err: NSDictionary?
        NSAppleScript(source: script)?.executeAndReturnError(&err)
        return err == nil
    }
}

// MARK: - 多语言（应用内切换，不依赖 .lproj）
enum Lang: String, CaseIterable {
    case system, zhHans = "zh-Hans", zhHant = "zh-Hant", en, ja
    var nativeName: String {
        switch self {
        case .system: return ""
        case .zhHans: return "简体中文"
        case .zhHant: return "繁體中文"
        case .en: return "English"
        case .ja: return "日本語"
        }
    }
    static var current: Lang {
        let saved = Lang(rawValue: UserDefaults.standard.string(forKey: "lang") ?? "") ?? .system
        if saved != .system { return saved }
        let p = (Locale.preferredLanguages.first ?? "en").lowercased()
        if p.hasPrefix("zh-hant") || p.hasPrefix("zh-tw") || p.hasPrefix("zh-hk") || p.hasPrefix("zh-mo") { return .zhHant }
        if p.hasPrefix("zh") { return .zhHans }
        if p.hasPrefix("ja") { return .ja }
        return .en
    }
}

/// 文案表：[简体, 繁體, English, 日本語]
let strings: [String: [String]] = [
    "temp":        ["当前温度：%@", "目前溫度：%@", "Temperature: %@", "現在の温度：%@"],
    "unknown":     ["未知", "未知", "Unknown", "不明"],
    "lock":        ["立即锁屏", "立即鎖定螢幕", "Lock Screen", "画面をロック"],
    "sleep":       ["立即睡眠", "立即睡眠", "Sleep Now", "今すぐスリープ"],
    "keep":        ["保持唤醒（合盖也不睡眠）", "保持喚醒（闔上也不睡眠）", "Stay Awake (Even with Lid Closed)", "スリープしない（蓋を閉じても）"],
    "settings":    ["设置", "設定", "Settings", "設定"],
    "guard":       ["温度保护", "溫度保護", "Overheat Protection", "高温保護"],
    "guardHint":   ["保持唤醒时，超过该温度自动睡眠", "保持喚醒時，超過此溫度自動睡眠", "Sleep automatically above this while staying awake", "スリープ防止中にこの温度を超えると自動スリープ"],
    "off":         ["关闭", "關閉", "Off", "オフ"],
    "language":    ["语言", "語言", "Language", "言語"],
    "followSys":   ["跟随系统", "跟隨系統", "System Default", "システムに従う"],
    "login":       ["开机自启", "登入時啟動", "Launch at Login", "ログイン時に起動"],
    "uninstall":   ["卸载 LidKeeper…", "解除安裝 LidKeeper…", "Uninstall LidKeeper…", "LidKeeper をアンインストール…"],
    "quit":        ["退出", "結束", "Quit", "終了"],
    "cancel":      ["取消", "取消", "Cancel", "キャンセル"],
    "authTitle":   ["需要一次性授权", "需要一次性授權", "One-Time Authorization Required", "一度だけ認証が必要です"],
    "authBody":    ["“合盖不睡眠”需要管理员权限执行 pmset。将安装一条仅允许 pmset disablesleep 0/1 的免密规则（%@），之后无需再输入密码。",
                    "「闔上不睡眠」需要管理者權限執行 pmset。將安裝一條僅允許 pmset disablesleep 0/1 的免密碼規則（%@），之後不需再輸入密碼。",
                    "Staying awake with the lid closed needs admin rights to run pmset. A rule allowing only “pmset disablesleep 0/1” without a password will be installed at %@. You won’t be asked again.",
                    "蓋を閉じてもスリープしないようにするには、管理者権限で pmset を実行する必要があります。pmset disablesleep 0/1 のみをパスワードなしで許可するルールを %@ にインストールします。以後パスワードは不要です。"],
    "authorize":   ["授权", "授權", "Authorize", "認証"],
    "overheat":    ["温度过高 %d℃，已进入睡眠", "溫度過高 %d℃，已進入睡眠", "Too hot (%d℃). Going to sleep.", "高温（%d℃）のためスリープしました"],
    "loginFail":   ["设置开机自启失败", "設定登入時啟動失敗", "Couldn’t Set Launch at Login", "ログイン時の起動を設定できません"],
    "loginFailBody": ["%@\n请把 LidKeeper.app 放到 /Applications 后重试。", "%@\n請將 LidKeeper.app 放到 /Applications 後重試。", "%@\nMove LidKeeper.app to /Applications and try again.", "%@\nLidKeeper.app を /Applications に移動してから再試行してください。"],
    "unTitle":     ["卸载 LidKeeper？", "解除安裝 LidKeeper？", "Uninstall LidKeeper?", "LidKeeper をアンインストールしますか？"],
    "unBody":      ["将依次：恢复系统正常睡眠、删除免密规则 %@（需要输入一次管理员密码）、取消开机自启、清除设置，并把 LidKeeper.app 移到废纸篓后退出。",
                    "將依序：恢復系統正常睡眠、刪除免密碼規則 %@（需要輸入一次管理者密碼）、取消登入時啟動、清除設定，並將 LidKeeper.app 移到垃圾桶後結束。",
                    "This will restore normal sleep, remove the rule at %@ (admin password required once), turn off Launch at Login, clear settings, move LidKeeper.app to the Trash, and quit.",
                    "通常のスリープに戻し、%@ のルールを削除し（管理者パスワードが一度必要）、ログイン時の起動を解除し、設定を消去してから LidKeeper.app をゴミ箱に移動して終了します。"],
    "unButton":    ["卸载", "解除安裝", "Uninstall", "アンインストール"],
    "unCanceled":  ["卸载已取消", "已取消解除安裝", "Uninstall Canceled", "アンインストールを中止しました"],
    "unCanceledBody": ["未获得管理员授权，免密规则未删除。", "未取得管理者授權，免密碼規則未刪除。", "Admin authorization was not granted. The rule was not removed.", "管理者の認証が得られなかったため、ルールは削除されていません。"],
    "cleaned":     ["已清理系统设置", "已清理系統設定", "System Settings Cleaned Up", "システム設定を元に戻しました"],
    "cleanedBody": ["但无法把 App 移到废纸篓（%@），请手动删除：%@", "但無法將 App 移到垃圾桶（%@），請手動刪除：%@", "But the app couldn’t be moved to the Trash (%@). Please delete it manually: %@", "ただし App をゴミ箱に移動できませんでした（%@）。手動で削除してください：%@"],
    "uninstalled": ["已卸载，App 已移到废纸篓", "已解除安裝，App 已移到垃圾桶", "Uninstalled. The app was moved to the Trash.", "アンインストールしました。App はゴミ箱に移動されました"],
]

func L(_ key: String, _ args: CVarArg...) -> String {
    let idx: Int
    switch Lang.current { case .zhHans, .system: idx = 0; case .zhHant: idx = 1; case .en: idx = 2; case .ja: idx = 3 }
    let fmt = strings[key]?[idx] ?? key
    return args.isEmpty ? fmt : String(format: fmt, arguments: args)
}

// MARK: - App
final class AppDelegate: NSObject, NSApplicationDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let reader = TempReader()
    let defaults = UserDefaults.standard
    /// 用户意愿：只有用户在菜单里主动取消才会变 false，持久化保存，重启后仍然生效
    var keepAwake: Bool {
        get { defaults.bool(forKey: "keepAwake") }
        set { defaults.set(newValue, forKey: "keepAwake") }
    }
    /// 因过热或“立即睡眠”而临时放开睡眠，唤醒后自动恢复（不改变用户意愿）
    var suspended = false
    var timer: Timer?
    var currentTemp: Double?
    let thresholds = [0, 60, 70, 80, 90, 95]   // 0 = 关闭温度保护

    var threshold: Int {
        get { defaults.object(forKey: "threshold") == nil ? 85 : defaults.integer(forKey: "threshold") }
        set { defaults.set(newValue, forKey: "threshold") }
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        // 按保存的用户意愿恢复：开启过“保持唤醒”的（含重启后开机自启），继续保持
        if keepAwake, Power.helperInstalled { Power.setDisableSleep(true) } else { Power.setDisableSleep(false) }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(didWake),
                                                          name: NSWorkspace.didWakeNotification, object: nil)
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.tick() }
    }
    /// 退出（含关机/重启/注销）时放开睡眠，避免 App 不在时没有温度保护；用户意愿保留，下次启动恢复
    func applicationWillTerminate(_ n: Notification) { if keepAwake { Power.setDisableSleep(false) } }

    /// 唤醒后恢复保持唤醒（过热睡眠、手动睡眠、低电量等任何原因）
    @objc func didWake(_ n: Notification) {
        suspended = false
        if keepAwake { Power.setDisableSleep(true) }
        refresh()
    }

    /// 临时睡眠：放开 disablesleep 再睡，不改用户意愿
    func sleepKeepingPreference() {
        if keepAwake { suspended = true; Power.setDisableSleep(false) }
        Power.sleepNow()
    }

    func tick() {
        currentTemp = reader.maxTemperature()
        if keepAwake, !suspended, threshold > 0, let t = currentTemp, t >= Double(threshold) {
            notify(L("overheat", Int(t)))
            sleepKeepingPreference()
        }
        refresh()
    }

    func setKeepAwake(_ on: Bool) {
        if on {
            if !Power.helperInstalled {
                let a = NSAlert()
                a.messageText = L("authTitle")
                a.informativeText = L("authBody", Power.sudoersPath)
                a.addButton(withTitle: L("authorize")); a.addButton(withTitle: L("cancel"))
                NSApp.activate(ignoringOtherApps: true)
                guard a.runModal() == .alertFirstButtonReturn, Power.installHelper() else { return }
            }
            guard Power.setDisableSleep(true) else { return }
            keepAwake = true
            suspended = false
            // 重启后也要保持，需要开机自启来恢复
            if SMAppService.mainApp.status != .enabled { try? SMAppService.mainApp.register() }
        } else {
            Power.setDisableSleep(false)
            keepAwake = false
        }
        refresh()
    }

    func notify(_ text: String) {
        let safe = text.replacingOccurrences(of: "\"", with: "'")
        NSAppleScript(source: "display notification \"\(safe)\" with title \"LidKeeper\"")?.executeAndReturnError(nil)
    }

    func refresh() {
        let name = keepAwake ? "cup.and.saucer.fill" : "moon.zzz"
        item.button?.image = NSImage(systemSymbolName: name, accessibilityDescription: "LidKeeper")
        if let t = currentTemp { item.button?.title = " \(Int(t))°" } else { item.button?.title = "" }
        item.menu = buildMenu()
    }

    /// 创建带 SF Symbol 图标的菜单项；symbols 按顺序尝试，兼容旧系统没有的符号
    func menuItem(_ title: String, _ symbols: [String], _ action: Selector?, key: String = "", tag: Int = 0,
                  on: Bool = false, enabled: Bool = true) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = action == nil ? nil : self
        i.image = symbols.lazy.compactMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }.first
        i.tag = tag; i.state = on ? .on : .off; i.isEnabled = enabled
        return i
    }

    func buildMenu() -> NSMenu {
        let m = NSMenu()
        m.autoenablesItems = false
        let temp = currentTemp.map { String(format: "%.0f℃", $0) } ?? L("unknown")
        m.addItem(menuItem(L("temp", temp), ["thermometer.medium", "thermometer"], nil, enabled: false))
        m.addItem(.separator())

        m.addItem(menuItem(L("lock"), ["lock"], #selector(lockAction)))
        m.addItem(menuItem(L("sleep"), ["moon.zzz"], #selector(sleepAction)))
        m.addItem(menuItem(L("keep"), [keepAwake ? "cup.and.saucer.fill" : "cup.and.saucer"], #selector(keepAction), on: keepAwake))
        m.addItem(.separator())

        // 设置子菜单
        let settings = menuItem(L("settings"), ["gearshape"], nil)
        let sm = NSMenu(); sm.autoenablesItems = false

        let guardItem = menuItem(L("guard"), ["thermometer.high", "thermometer"], nil)
        let gm = NSMenu(); gm.autoenablesItems = false
        gm.addItem(menuItem(L("guardHint"), [], nil, enabled: false))
        gm.addItem(.separator())
        var values = thresholds
        if !values.contains(threshold) { values.append(threshold); values.sort() }
        for v in values {
            gm.addItem(menuItem(v == 0 ? L("off") : "\(v)℃", [], #selector(thresholdAction(_:)), tag: v, on: v == threshold))
        }
        guardItem.submenu = gm; sm.addItem(guardItem)

        let langItem = menuItem(L("language"), ["globe"], nil)
        let lm = NSMenu(); lm.autoenablesItems = false
        let saved = Lang(rawValue: defaults.string(forKey: "lang") ?? "") ?? .system
        for (idx, lang) in Lang.allCases.enumerated() {
            let title = lang == .system ? L("followSys") : lang.nativeName
            lm.addItem(menuItem(title, [], #selector(languageAction(_:)), tag: idx, on: lang == saved))
            if lang == .system { lm.addItem(.separator()) }
        }
        langItem.submenu = lm; sm.addItem(langItem)

        sm.addItem(menuItem(L("login"), ["power"], #selector(loginAction), on: SMAppService.mainApp.status == .enabled))
        sm.addItem(.separator())
        sm.addItem(menuItem(L("uninstall"), ["trash"], #selector(uninstallAction)))
        settings.submenu = sm; m.addItem(settings)

        m.addItem(.separator())
        m.addItem(menuItem(L("quit"), ["rectangle.portrait.and.arrow.right", "xmark.circle"], #selector(quit), key: "q"))
        return m
    }

    @objc func lockAction() { Power.lockScreen() }
    @objc func sleepAction() { sleepKeepingPreference() }
    @objc func keepAction() { setKeepAwake(!keepAwake) }
    @objc func thresholdAction(_ s: NSMenuItem) { threshold = s.tag; refresh() }
    @objc func languageAction(_ s: NSMenuItem) {
        let lang = Lang.allCases[s.tag]
        if lang == .system { defaults.removeObject(forKey: "lang") } else { defaults.set(lang.rawValue, forKey: "lang") }
        refresh()
    }
    @objc func loginAction() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            let a = NSAlert(); a.messageText = L("loginFail"); a.informativeText = L("loginFailBody", error.localizedDescription)
            NSApp.activate(ignoringOtherApps: true); a.runModal()
        }
        refresh()
    }
    @objc func uninstallAction() {
        let a = NSAlert()
        a.messageText = L("unTitle")
        a.informativeText = L("unBody", Power.sudoersPath)
        a.alertStyle = .warning
        a.addButton(withTitle: L("unButton")); a.addButton(withTitle: L("cancel"))
        NSApp.activate(ignoringOtherApps: true)
        guard a.runModal() == .alertFirstButtonReturn else { return }

        keepAwake = false
        let needAdmin = FileManager.default.fileExists(atPath: Power.sudoersPath)
        if needAdmin, !Power.removeHelper() {
            Power.setDisableSleep(false)
            let e = NSAlert(); e.messageText = L("unCanceled"); e.informativeText = L("unCanceledBody")
            e.runModal(); refresh(); return
        }
        if SMAppService.mainApp.status == .enabled { try? SMAppService.mainApp.unregister() }
        let msg = L("uninstalled")   // 先取文案，清除设置后语言会回到跟随系统
        if let id = Bundle.main.bundleIdentifier { defaults.removePersistentDomain(forName: id) }

        let appURL = Bundle.main.bundleURL
        do {
            try FileManager.default.trashItem(at: appURL, resultingItemURL: nil)
            notify(msg)
        } catch {
            let e = NSAlert(); e.messageText = L("cleaned")
            e.informativeText = L("cleanedBody", error.localizedDescription, appURL.path)
            e.runModal()
        }
        NSApp.terminate(nil)
    }
    @objc func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
