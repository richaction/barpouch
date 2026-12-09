import AppKit
import CoreText
import CoreWLAN
import SystemConfiguration

enum AppLanguage: String, CaseIterable {
    case english = "en"
    case simplifiedChinese = "zh-Hans"

    private static let preferenceKey = "displayLanguage"

    static var preferred: Self {
        get {
            UserDefaults.standard.string(forKey: preferenceKey).flatMap(Self.init(rawValue:)) ?? .english
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: preferenceKey)
        }
    }

    var menuTitle: String {
        switch self {
        case .english: "English"
        case .simplifiedChinese: "简体中文"
        }
    }

    func text(_ english: String, _ chinese: String) -> String {
        self == .english ? english : chinese
    }
}

enum LinkKind {
    case ethernet
    case wifi
}

struct Link {
    let kind: LinkKind
    let device: String
    let name: String?
    let connected: Bool
    let rate: Int?

    var title: String {
        guard connected, let rate else { return "—" }
        return "\(rate)M"
    }

    var symbolName: String {
        switch (kind, connected) {
        case (.ethernet, true): "network"
        case (.wifi, true): "wifi"
        case (.ethernet, false): "network.slash"
        case (.wifi, false): "wifi.slash"
        }
    }

    func displayName(in language: AppLanguage) -> String {
        name ?? language.text("Ethernet", "以太网")
    }

    func detail(in language: AppLanguage) -> String {
        guard connected else { return language.text("Disconnected", "未连接") }
        guard let rate else { return language.text("Unknown speed", "速率未知") }
        return "\(rate) Mbps"
    }
}

func ethernetRate(from media: String?) -> Int? {
    guard let media = media?.lowercased(), let base = media.range(of: "base") else {
        return nil
    }
    let prefix = media[..<base.lowerBound]
    if prefix.hasSuffix("g"), let gigabits = Double(prefix.dropLast()) {
        return Int((gigabits * 1_000).rounded())
    }
    return Int(prefix)
}

func readLinks() -> [Link] {
    let interfaces = SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] ?? []
    return interfaces.compactMap { interface -> Link? in
        guard let device = SCNetworkInterfaceGetBSDName(interface) as String?,
              let type = SCNetworkInterfaceGetInterfaceType(interface) as String? else {
            return nil
        }
        if type == kSCNetworkInterfaceTypeEthernet as String {
            let name = SCNetworkInterfaceGetLocalizedDisplayName(interface) as String?
            let carrier = readEthernetCarrier(device)
            guard carrier != 0 else {
                return Link(kind: .ethernet, device: device, name: name, connected: false, rate: nil)
            }

            var active: Unmanaged<CFDictionary>?
            var rate: Int?
            if SCNetworkInterfaceCopyMediaOptions(interface, nil, &active, nil, false),
               let media = active?.takeRetainedValue() as? [String: Any] {
                rate = ethernetRate(from: media[kSCPropNetEthernetMediaSubType as String] as? String)
            }
            return Link(kind: .ethernet, device: device, name: name, connected: carrier == 1 || rate != nil, rate: rate)
        }
        if type == kSCNetworkInterfaceTypeIEEE80211 as String {
            let rate = CWWiFiClient.shared().interface(withName: device)?.transmitRate() ?? 0
            let mbps = rate.isFinite && rate > 0 ? Int(rate.rounded()) : nil
            return Link(kind: .wifi, device: device, name: "Wi-Fi", connected: mbps != nil, rate: mbps)
        }
        return nil
    }.sorted {
        if $0.kind != $1.kind { return $0.kind == .ethernet }
        return $0.device.localizedStandardCompare($1.device) == .orderedAscending
    }
}

func displayedLink(in links: [Link], pinnedDevice: String?) -> Link? {
    if let pinnedDevice {
        return links.first { $0.device == pinnedDevice }
    }
    return links.first { $0.connected }
}

// Draw icon and text in one template image so the status button tints both together.
func menuBarImage(symbol: String, title: String) -> NSImage {
    let icon = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: 13, weight: .semibold))
    let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
    let text = NSAttributedString(string: title, attributes: [.font: font, .foregroundColor: NSColor.black])
    let line = CTLineCreateWithAttributedString(text)
    let glyphs = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    let iconWidth: CGFloat = 17
    let textStart = iconWidth + 5
    let size = NSSize(width: ceil(textStart + glyphs.width) + 1, height: 18)
    let image = NSImage(size: size, flipped: false) { rect in
        if let icon {
            icon.draw(in: NSRect(
                origin: NSPoint(x: (iconWidth - icon.size.width) / 2, y: rect.midY - icon.size.height / 2),
                size: icon.size
            ))
        }
        guard let context = NSGraphicsContext.current?.cgContext else { return false }
        context.textPosition = CGPoint(x: textStart - glyphs.minX, y: rect.midY - glyphs.midY)
        CTLineDraw(line, context)
        return true
    }
    image.isTemplate = true
    return image
}

final class MenuBarApp: NSObject, NSApplicationDelegate, NSMenuDelegate, CWEventDelegate {
    private static let preference = "pinnedInterface"
    private let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "BarPouch"
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let windowSnap = WindowSnap()
    private let wifiClient = CWWiFiClient.shared()
    private var networkStore: SCDynamicStore?
    private var fallbackTimer: Timer?
    private var displayedWiFi: String?
    private var wifiQualitySubscribed = false
    private var pendingWiFiReading: Link?
    private var wifiUpdateQueued = false
    private var displayedLabel: (symbol: String, title: String)?
    private var language = AppLanguage.preferred

    private var pinnedDevice: String? {
        UserDefaults.standard.string(forKey: Self.preference)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem.autosaveName = "linkrate" // Preserve the menu bar position for existing installations.
        statusItem.button?.imagePosition = .imageOnly
        statusItem.menu = menu
        menu.delegate = self
        windowSnap.start()
        watchNetworkLinks()
        wifiClient.delegate = self
        try? wifiClient.startMonitoringEvent(with: .linkDidChange)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(didWake(_:)), name: NSWorkspace.didWakeNotification, object: nil
        )
        refresh()

        let timer = Timer(timeInterval: 30, target: self, selector: #selector(refresh), userInfo: nil, repeats: true)
        timer.tolerance = 3
        RunLoop.main.add(timer, forMode: .common)
        fallbackTimer = timer
    }

    func applicationWillTerminate(_ notification: Notification) {
        windowSnap.stop()
        fallbackTimer?.invalidate()
        if let networkStore { SCDynamicStoreSetDispatchQueue(networkStore, nil) }
        try? wifiClient.stopMonitoringAllEvents()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    private func watchNetworkLinks() {
        var context = SCDynamicStoreContext(
            version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil, release: nil, copyDescription: nil
        )
        let callback: SCDynamicStoreCallBack = { _, _, info in
            guard let info else { return }
            Unmanaged<MenuBarApp>.fromOpaque(info).takeUnretainedValue().refresh()
        }
        let keys = ["State:/Network/Interface"] as CFArray
        let patterns = ["^State:/Network/Interface/[^/]+/Link$", "^Setup:/Network/Service/[^/]+/Interface$"] as CFArray
        if let store = SCDynamicStoreCreate(nil, appName as CFString, callback, &context),
           SCDynamicStoreSetNotificationKeys(store, keys, patterns),
           SCDynamicStoreSetDispatchQueue(store, .main) {
            networkStore = store
        }
    }

    @objc private func didWake(_ notification: Notification) { refresh() }

    func linkDidChangeForWiFiInterface(withName interfaceName: String) {
        DispatchQueue.main.async { [weak self] in self?.refresh() }
    }

    func linkQualityDidChangeForWiFiInterface(withName interfaceName: String, rssi: Int, transmitRate: Double) {
        guard transmitRate.isFinite, transmitRate > 0 else { return }
        let reading = Link(
            kind: .wifi, device: interfaceName, name: "Wi-Fi",
            connected: true, rate: Int(transmitRate.rounded())
        )
        DispatchQueue.main.async { [weak self] in self?.queueWiFiReading(reading) }
    }

    private func queueWiFiReading(_ reading: Link) {
        guard reading.device == displayedWiFi else { return }
        pendingWiFiReading = reading.title == displayedLabel?.title ? nil : reading
        guard pendingWiFiReading != nil, !wifiUpdateQueued else { return }
        wifiUpdateQueued = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self else { return }
            self.wifiUpdateQueued = false
            if let reading = self.pendingWiFiReading, reading.device == self.displayedWiFi {
                self.renderStatus(reading)
            }
            self.pendingWiFiReading = nil
        }
    }

    @objc private func refresh() {
        updateStatus(from: readLinks())
    }

    private func updateStatus(from links: [Link]) {
        let link = displayedLink(in: links, pinnedDevice: pinnedDevice)
        pendingWiFiReading = nil
        displayedWiFi = link?.kind == .wifi && link?.connected == true ? link?.device : nil
        let needsQuality = displayedWiFi != nil
        if wifiQualitySubscribed != needsQuality {
            do {
                if needsQuality {
                    try wifiClient.startMonitoringEvent(with: .linkQualityDidChange)
                } else {
                    try wifiClient.stopMonitoringEvent(with: .linkQualityDidChange)
                }
                wifiQualitySubscribed = needsQuality
            } catch {
                // The fallback timer still covers an unavailable subscription.
            }
        }
        renderStatus(link)
    }

    private func renderStatus(_ link: Link?) {
        guard let button = statusItem.button else { return }
        let symbol = link?.symbolName ?? "network.slash"
        let title = link?.title ?? "—"
        if displayedLabel?.symbol != symbol || displayedLabel?.title != title {
            button.image = menuBarImage(symbol: symbol, title: title)
            displayedLabel = (symbol, title)
        }
        let detail = link.map {
            "\($0.displayName(in: language)) (\($0.device)) · \($0.detail(in: language))"
        } ?? language.text("No connected interface", "网口未连接")
        button.toolTip = detail
        button.setAccessibilityLabel(language.text("Link speed, \(detail)", "链路速率，\(detail)"))
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let links = readLinks()
        updateStatus(from: links)
        menu.removeAllItems()

        let automatic = NSMenuItem(
            title: language.text("Automatic (Ethernet preferred)", "自动（有线优先）"),
            action: #selector(selectInterface(_:)),
            keyEquivalent: ""
        )
        automatic.target = self
        automatic.state = pinnedDevice == nil ? .on : .off
        menu.addItem(automatic)

        if !links.isEmpty { menu.addItem(.separator()) }
        for link in links {
            let item = NSMenuItem(
                title: "\(link.displayName(in: language)) (\(link.device))    \(link.detail(in: language))",
                action: #selector(selectInterface(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = link.device
            item.state = pinnedDevice == link.device ? .on : .off
            menu.addItem(item)
        }
        if let pinnedDevice, !links.contains(where: { $0.device == pinnedDevice }) {
            let detail = language.text("Disconnected", "未连接")
            let item = NSMenuItem(title: "\(pinnedDevice)    \(detail)", action: nil, keyEquivalent: "")
            item.state = .on
            menu.addItem(item)
        }

        menu.addItem(.separator())
        let snapItem = NSMenuItem(
            title: language.text("Drag to Top to Maximize", "拖到顶边时最大化"),
            action: #selector(toggleWindowSnap(_:)),
            keyEquivalent: ""
        )
        snapItem.target = self
        snapItem.state = windowSnap.isEnabled ? .on : .off
        menu.addItem(snapItem)

        if windowSnap.isEnabled, !windowSnap.hasAccessibilityAccess {
            let permissionItem = NSMenuItem(
                title: language.text("Request Accessibility Access…", "请求辅助功能权限…"),
                action: #selector(requestWindowSnapAccess(_:)),
                keyEquivalent: ""
            )
            permissionItem.target = self
            menu.addItem(permissionItem)
        }

        menu.addItem(.separator())
        let languageItem = NSMenuItem(title: language.text("Language", "语言"), action: nil, keyEquivalent: "")
        let languages = NSMenu(title: languageItem.title)
        for option in AppLanguage.allCases {
            let item = NSMenuItem(title: option.menuTitle, action: #selector(selectLanguage(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = option.rawValue
            item.state = option == language ? .on : .off
            languages.addItem(item)
        }
        languageItem.submenu = languages
        menu.addItem(languageItem)

        let about = NSMenuItem(
            title: language.text("About \(appName)", "关于 \(appName)"),
            action: #selector(showAbout(_:)),
            keyEquivalent: ""
        )
        about.target = self
        menu.addItem(about)

        let quit = NSMenuItem(
            title: language.text("Quit \(appName)", "退出 \(appName)"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        quit.target = NSApp
        menu.addItem(quit)
    }

    @objc private func showAbout(_ item: NSMenuItem) {
        let description = language.text(
            "Everyday tools for your Mac menu bar.\nCheck Ethernet link speed and Wi-Fi transmit rate. Drag windows to the top edge to maximize them.",
            "macOS 菜单栏里的日常工具包。\n查看有线链路速率和 Wi-Fi 发送速率。开启窗口最大化后，将窗口拖到屏幕顶边即可铺满可用区域。"
        )
        let link = NSAttributedString(
            string: language.text("Source on GitHub · MIT License", "GitHub 源码 · MIT 许可证"),
            attributes: [.link: "https://github.com/richaction/barpouch"]
        )
        let credits = NSMutableAttributedString(string: "\(description)\n\n")
        credits.append(link)
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: appName,
            .credits: credits
        ])
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func toggleWindowSnap(_ item: NSMenuItem) {
        windowSnap.toggle()
    }

    @objc private func requestWindowSnapAccess(_ item: NSMenuItem) {
        windowSnap.requestAccessibilityAccess()
    }

    @objc private func selectLanguage(_ item: NSMenuItem) {
        guard let value = item.representedObject as? String, let selected = AppLanguage(rawValue: value) else {
            return
        }
        language = selected
        AppLanguage.preferred = selected
        refresh()
    }

    @objc private func selectInterface(_ item: NSMenuItem) {
        if let device = item.representedObject as? String {
            UserDefaults.standard.set(device, forKey: Self.preference)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.preference)
        }
        refresh()
    }
}

if CommandLine.arguments.dropFirst().first == "--status" {
    let language = AppLanguage.preferred
    let links = readLinks()
    for link in links {
        print("\(link.device) \(link.displayName(in: language)): \(link.detail(in: language))")
    }
    let title = displayedLink(in: links, pinnedDevice: nil)?.title ?? "—"
    print("\(language.text("Automatic", "自动")): \(title)")
} else {
    let app = NSApplication.shared
    let delegate = MenuBarApp()
    app.setActivationPolicy(.accessory)
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
}
