import AppKit
import SwiftUI

// MARK: - Settings & Persistence

final class PauseStore: ObservableObject {
    @Published var breakIntervalMin: Int {
        didSet { UserDefaults.standard.set(breakIntervalMin, forKey: "breakIntervalMin") }
    }
    @Published var breakDurationSec: Int {
        didSet { UserDefaults.standard.set(breakDurationSec, forKey: "breakDurationSec") }
    }
    @Published var waterIntervalMin: Int {
        didSet { UserDefaults.standard.set(waterIntervalMin, forKey: "waterIntervalMin") }
    }
    @Published var breakDeadline: Date
    @Published var waterDeadline: Date
    @Published var breaksToday: Int
    @Published var waterToday: Int
    @Published var activeMode: ReminderMode? = nil
    @Published var remainingOverlaySec: Int = 0
    @Published var message: String = ""
    @Published var pinUntilDone: Bool {
        didSet { UserDefaults.standard.set(pinUntilDone, forKey: "pinUntilDone") }
    }

    enum ReminderMode {
        case eyeBreak
        case water
    }

    private var dayKey: String

    init() {
        let ud = UserDefaults.standard
        let bi = ud.integer(forKey: "breakIntervalMin")
        let bd = ud.integer(forKey: "breakDurationSec")
        let wi = ud.integer(forKey: "waterIntervalMin")
        let bVal = (1...60).contains(bi) ? bi : 20
        let dVal = (5...60).contains(bd) ? bd : 20
        let wVal = (5...240).contains(wi) ? wi : 60
        let today = Self.makeDayKey()
        let savedDay = ud.string(forKey: "dayKey") ?? today
        let sameDay = savedDay == today

        self.breakIntervalMin = bVal
        self.breakDurationSec = dVal
        self.waterIntervalMin = wVal
        self.pinUntilDone = ud.bool(forKey: "pinUntilDone")
        self.dayKey = today
        self.breaksToday = sameDay ? ud.integer(forKey: "breaksToday") : 0
        self.waterToday = sameDay ? ud.integer(forKey: "waterToday") : 0

        let now = Date()
        self.breakDeadline = now.addingTimeInterval(Double(bVal * 60))
        self.waterDeadline = now.addingTimeInterval(Double(wVal * 60))
    }

    func saveCounts() {
        let ud = UserDefaults.standard
        ud.set(dayKey, forKey: "dayKey")
        ud.set(breaksToday, forKey: "breaksToday")
        ud.set(waterToday, forKey: "waterToday")
    }

    func checkDayRollover() {
        let today = Self.makeDayKey()
        if dayKey != today {
            dayKey = today
            breaksToday = 0
            waterToday = 0
            saveCounts()
        }
    }

    static func makeDayKey() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }
}

// MARK: - Non-activating Floating Avatar Panel (zero dimming, all Spaces)

final class PeekPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .floating
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        ignoresMouseEvents = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        isReleasedWhenClosed = false
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

// MARK: - Avatar-only SwiftUI View (no background screen or overlay)

struct AvatarPeekView: View {
    @ObservedObject var store: PauseStore
    let avatarImage: NSImage?
    let onDoneBreak: () -> Void
    let onDrinkWater: () -> Void
    let onSnoozeWater: () -> Void

    @State private var appeared = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Spacer(minLength: 0)

            // Speech bubble (sole message surface)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    if store.activeMode == .eyeBreak && !store.pinUntilDone {
                        Text("\(store.remainingOverlaySec)s")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.accentColor.opacity(0.14))
                            .clipShape(Capsule())
                    }
                    Text(store.message)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 6) {
                    if store.activeMode == .eyeBreak {
                        Button("Done", action: onDoneBreak)
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                    } else if store.activeMode == .water {
                        Button("Drink", action: onDrinkWater)
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        Button("Snooze 10m", action: onSnoozeWater)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.18), radius: 12, x: 0, y: 6)
            .padding(.bottom, 54)
            .opacity(appeared ? 1 : 0)
            .offset(x: appeared ? 0 : 18)

            // Miniature cutout avatar peeking from the right screen edge
            Group {
                if let img = avatarImage {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 148, height: 170)
                } else {
                    Image(systemName: "figure.wave.circle.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 96, height: 96)
                        .foregroundColor(.accentColor)
                }
            }
            .shadow(color: .black.opacity(0.28), radius: 14, x: 0, y: 8)
            .offset(x: appeared ? 10 : 120)
        }
        .padding(.trailing, 0)
        .frame(width: 390, height: 196, alignment: .bottomTrailing)
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) {
                appeared = true
            }
        }
    }
}

// MARK: - Menu Bar App Delegate

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let store = PauseStore()
    private var panel: PeekPanel?
    private var timer: Timer?
    private var avatarImage: NSImage?
    private var queuedWater = false

    private let menuBreakItem = NSMenuItem(title: "Next eye break: --:--", action: nil, keyEquivalent: "")
    private let menuWaterItem = NSMenuItem(title: "Next water: --:--", action: nil, keyEquivalent: "")
    private let menuStatsItem = NSMenuItem(title: "Today: 0 breaks · 0 water", action: nil, keyEquivalent: "")
    private let menuPinItem = NSMenuItem(title: "Keep until I click Done", action: #selector(togglePin), keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory) // Menu bar only, no Dock icon
        avatarImage = loadAvatarImage()
        setupStatusBar()

        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.tick()
        }
        if let t = timer {
            RunLoop.main.add(t, forMode: .common)
        }
        tick()
    }

    private func loadAvatarImage() -> NSImage? {
        let exeDir = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        var dirs: [URL] = []
        if let resURL = Bundle.main.resourceURL {
            dirs.append(resURL)
        }
        dirs.append(exeDir)
        dirs.append(cwd)
        let names = ["avatar.png", "avatar.webp"]
        for dir in dirs {
            for name in names {
                let url = dir.appendingPathComponent(name)
                if let img = NSImage(contentsOf: url) {
                    return img
                }
            }
        }
        return nil
    }

    private func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "eye", accessibilityDescription: "Pause")
            button.imagePosition = .imageLeading
            button.title = ""
        }

        let menu = NSMenu()
        menuBreakItem.isEnabled = false
        menuWaterItem.isEnabled = false
        menuStatsItem.isEnabled = false
        menu.addItem(menuBreakItem)
        menu.addItem(menuWaterItem)
        menu.addItem(menuStatsItem)
        menu.addItem(.separator())

        menu.addItem(withTitle: "Take break now", action: #selector(breakNow), keyEquivalent: "b")
        menu.addItem(withTitle: "Water now", action: #selector(waterNow), keyEquivalent: "w")
        menu.addItem(withTitle: "Skip next", action: #selector(skipNext), keyEquivalent: "s")
        menu.addItem(withTitle: "Reset timers", action: #selector(resetTimers), keyEquivalent: "r")
        menu.addItem(.separator())

        menuPinItem.state = store.pinUntilDone ? .on : .off
        menu.addItem(menuPinItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Pause", action: #selector(quitApp), keyEquivalent: "q")

        for item in menu.items where item.action != nil {
            item.target = self
        }
        statusItem.menu = menu
    }

    private func formatClock(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(ceil(seconds)))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    private func tick() {
        store.checkDayRollover()
        let now = Date()

        // Update active reminder countdown (never blocks or dims screen)
        if let mode = store.activeMode {
            if !store.pinUntilDone {
                if store.remainingOverlaySec > 0 {
                    // Decrement roughly once per second via timestamp comparison
                    if let target = activeEndTime {
                        let left = max(0, Int(ceil(target.timeIntervalSince(now))))
                        store.remainingOverlaySec = left
                        if left == 0 {
                            if mode == .eyeBreak {
                                finishBreak(counted: true)
                            } else {
                                dismissWater(logged: false, snooze: false)
                            }
                        }
                    }
                }
            }
        } else {
            if now >= store.breakDeadline {
                showBreakPeek()
            } else if now >= store.waterDeadline {
                showWaterPeek()
            }
        }

        let bRem = max(0, store.breakDeadline.timeIntervalSince(now))
        let wRem = max(0, store.waterDeadline.timeIntervalSince(now))
        menuBreakItem.title = "Next eye break: \(formatClock(bRem))"
        menuWaterItem.title = "Next water: \(formatClock(wRem))"
        menuStatsItem.title = "Today: \(store.breaksToday) breaks · \(store.waterToday) water"

        if let button = statusItem.button {
            button.title = store.activeMode == nil ? " \(formatClock(min(bRem, wRem)))" : " •"
        }
    }

    private var activeEndTime: Date? = nil

    private func showPanel() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let width: CGFloat = 390
        let height: CGFloat = 196
        let originX = screen.visibleFrame.maxX - width
        let originY = screen.visibleFrame.minY + 18
        let rect = NSRect(x: originX, y: originY, width: width, height: height)

        if panel == nil {
            panel = PeekPanel(contentRect: rect)
        } else {
            panel?.setFrame(rect, display: true)
        }

        let view = AvatarPeekView(
            store: store,
            avatarImage: avatarImage,
            onDoneBreak: { [weak self] in self?.finishBreak(counted: true) },
            onDrinkWater: { [weak self] in self?.dismissWater(logged: true, snooze: false) },
            onSnoozeWater: { [weak self] in self?.dismissWater(logged: false, snooze: true) }
        )
        panel?.contentView = NSHostingView(rootView: view)
        panel?.orderFrontRegardless()
    }

    private func hidePanel() {
        panel?.orderOut(nil)
        activeEndTime = nil
    }

    private func showBreakPeek() {
        if store.activeMode == .water {
            queuedWater = true
        }
        store.activeMode = .eyeBreak
        store.remainingOverlaySec = store.breakDurationSec
        store.message = "Look 20 ft away"
        activeEndTime = store.pinUntilDone ? nil : Date().addingTimeInterval(Double(store.breakDurationSec))
        showPanel()
    }

    private func showWaterPeek() {
        if store.activeMode == .eyeBreak {
            queuedWater = true
            return
        }
        store.activeMode = .water
        store.remainingOverlaySec = 15
        store.message = "Drink water"
        activeEndTime = store.pinUntilDone ? nil : Date().addingTimeInterval(15)
        showPanel()
    }

    private func finishBreak(counted: Bool) {
        if counted {
            store.breaksToday += 1
            store.saveCounts()
        }
        store.activeMode = nil
        store.breakDeadline = Date().addingTimeInterval(Double(store.breakIntervalMin * 60))
        hidePanel()
        if queuedWater {
            queuedWater = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.showWaterPeek()
            }
        }
    }

    private func dismissWater(logged: Bool, snooze: Bool) {
        if logged {
            store.waterToday += 1
            store.saveCounts()
        }
        store.activeMode = nil
        store.waterDeadline = Date().addingTimeInterval(snooze ? 600 : Double(store.waterIntervalMin * 60))
        hidePanel()
    }

    @objc private func breakNow() { showBreakPeek() }
    @objc private func waterNow() { showWaterPeek() }

    @objc private func skipNext() {
        if store.breakDeadline <= store.waterDeadline {
            store.breakDeadline = Date().addingTimeInterval(Double(store.breakIntervalMin * 60))
        } else {
            store.waterDeadline = Date().addingTimeInterval(Double(store.waterIntervalMin * 60))
        }
        tick()
    }

    @objc private func resetTimers() {
        let now = Date()
        store.breakDeadline = now.addingTimeInterval(Double(store.breakIntervalMin * 60))
        store.waterDeadline = now.addingTimeInterval(Double(store.waterIntervalMin * 60))
        store.activeMode = nil
        queuedWater = false
        hidePanel()
        tick()
    }

    @objc private func togglePin() {
        store.pinUntilDone.toggle()
        menuPinItem.state = store.pinUntilDone ? .on : .off
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
