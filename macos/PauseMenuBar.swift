import AppKit
import ServiceManagement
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
    @Published var dailyBreakGoal: Int {
        didSet { UserDefaults.standard.set(dailyBreakGoal, forKey: "dailyBreakGoal") }
    }
    @Published var dailyWaterGoal: Int {
        didSet { UserDefaults.standard.set(dailyWaterGoal, forKey: "dailyWaterGoal") }
    }
    @Published var breakDeadline: Date
    @Published var waterDeadline: Date
    @Published var pausedUntil: Date?
    @Published var pauseRemainingBreakSec: TimeInterval
    @Published var pauseRemainingWaterSec: TimeInterval
    @Published var systemSleeping: Bool = false
    @Published var breaksToday: Int
    @Published var waterToday: Int
    @Published var skipsToday: Int
    @Published var waterLog: [Double]
    @Published var completedDays: [String]
    @Published var dailyHistory: [String: [String: Int]]
    @Published var lastBreakPromptIdx: Int
    @Published var focusSessionStart: Date
    @Published var waterCupLevel: Double = 1.0
    @Published var waterDraining: Bool = false
    @Published var activeMode: ReminderMode? = nil
    @Published var remainingOverlaySec: Int = 0
    @Published var message: String = ""
    @Published var pinUntilDone: Bool {
        didSet { UserDefaults.standard.set(pinUntilDone, forKey: "pinUntilDone") }
    }
    @Published var celebrating: Bool = false
    @Published var colorTheme: String {
        didSet { UserDefaults.standard.set(colorTheme, forKey: "colorTheme") }
    }
    @Published var statusCostume: String {
        didSet { UserDefaults.standard.set(statusCostume, forKey: "statusCostume") }
    }
    @Published var focusProfile: String {
        didSet { UserDefaults.standard.set(focusProfile, forKey: "focusProfile") }
    }
    @Published var meetingMode: Bool {
        didSet { UserDefaults.standard.set(meetingMode, forKey: "meetingMode") }
    }
    @Published var autoSnoozeInMeeting: Bool {
        didSet { UserDefaults.standard.set(autoSnoozeInMeeting, forKey: "autoSnoozeInMeeting") }
    }
    @Published var meetingSnoozeMin: Int {
        didSet { UserDefaults.standard.set(meetingSnoozeMin, forKey: "meetingSnoozeMin") }
    }
    @Published var profileOverrides: [String: [String: Int]] = [:]

    struct FocusProfilePreset {
        let id: String
        let title: String
        let breakIntervalMin: Int
        let breakDurationSec: Int
        let waterIntervalMin: Int
        let meetingSnoozeMin: Int
        let autoSnoozeInMeeting: Bool
    }

    static let focusProfiles: [FocusProfilePreset] = [
        FocusProfilePreset(id: "balanced", title: "Balanced", breakIntervalMin: 20, breakDurationSec: 20, waterIntervalMin: 60, meetingSnoozeMin: 10, autoSnoozeInMeeting: false),
        FocusProfilePreset(id: "coding", title: "Coding", breakIntervalMin: 25, breakDurationSec: 25, waterIntervalMin: 50, meetingSnoozeMin: 15, autoSnoozeInMeeting: true),
        FocusProfilePreset(id: "writing", title: "Writing", breakIntervalMin: 30, breakDurationSec: 30, waterIntervalMin: 60, meetingSnoozeMin: 15, autoSnoozeInMeeting: true),
        FocusProfilePreset(id: "design", title: "Design", breakIntervalMin: 20, breakDurationSec: 25, waterIntervalMin: 55, meetingSnoozeMin: 10, autoSnoozeInMeeting: true),
        FocusProfilePreset(id: "reading", title: "Reading", breakIntervalMin: 35, breakDurationSec: 30, waterIntervalMin: 65, meetingSnoozeMin: 20, autoSnoozeInMeeting: false)
    ]

    static let meetingSnoozeChoices: [Int] = [5, 10, 15, 20, 30]

    static let themeOptions: [(id: String, title: String)] = [
        ("ocean", "Default Blue"),
        ("forest", "Forest Sage"),
        ("sunset", "Sunset Amber"),
        ("indigo", "Midnight Indigo")
    ]

    static let costumeOptions: [(id: String, title: String)] = [
        ("auto", "Auto (by status)"),
        ("none", "Classic"),
        ("vacation", "Vacation"),
        ("deep-focus", "Deep Focus"),
        ("stretching", "Stretching"),
        ("binging", "Binging"),
        ("meeting", "In a Call"),
        ("hydrated", "Hydrated"),
        ("night-owl", "Night Owl"),
        ("coffee", "Coffee Break")
    ]

    var themeAccent: Color {
        switch colorTheme {
        case "forest":
            return Color(red: 0.27, green: 0.56, blue: 0.43)
        case "sunset":
            return Color(red: 0.85, green: 0.47, blue: 0.08)
        case "indigo":
            return Color(red: 0.37, green: 0.38, blue: 0.85)
        default:
            return Color.accentColor
        }
    }

    enum ReminderMode {
        case eyeBreak
        case water
    }

    static let breakPrompts: [String] = [
        "Look 20 ft away",
        "Blink slowly 5 times",
        "Trace a slow figure-8",
        "Focus on the far corner",
        "Relax jaw & shoulders",
        "Look toward natural light",
        "Rest eyes & breathe slow",
        "Shift gaze left to right"
    ]

    private var dayKey: String

    init() {
        let ud = UserDefaults.standard
        let bi = ud.integer(forKey: "breakIntervalMin")
        let bd = ud.integer(forKey: "breakDurationSec")
        let wi = ud.integer(forKey: "waterIntervalMin")
        let bg = ud.integer(forKey: "dailyBreakGoal")
        let wg = ud.integer(forKey: "dailyWaterGoal")
        let bVal = (1...60).contains(bi) ? bi : 20
        let dVal = (5...60).contains(bd) ? bd : 20
        let wVal = (5...240).contains(wi) ? wi : 60
        let bgVal = (1...60).contains(bg) ? bg : 8
        let wgVal = (1...30).contains(wg) ? wg : 8
        let today = Self.makeDayKey()
        let savedDay = ud.string(forKey: "dayKey") ?? today
        let sameDay = savedDay == today

        self.breakIntervalMin = bVal
        self.breakDurationSec = dVal
        self.waterIntervalMin = wVal
        self.dailyBreakGoal = bgVal
        self.dailyWaterGoal = wgVal
        self.pinUntilDone = ud.bool(forKey: "pinUntilDone")
        let savedTheme = ud.string(forKey: "colorTheme") ?? "ocean"
        self.colorTheme = Self.themeOptions.contains(where: { $0.id == savedTheme }) ? savedTheme : "ocean"
        let savedCostume = ud.string(forKey: "statusCostume") ?? "auto"
        self.statusCostume = Self.costumeOptions.contains(where: { $0.id == savedCostume }) ? savedCostume : "auto"
        let savedProfile = ud.string(forKey: "focusProfile") ?? "balanced"
        let validProfile = Self.focusProfiles.contains(where: { $0.id == savedProfile }) || savedProfile == "custom"
        self.focusProfile = validProfile ? savedProfile : "balanced"
        self.meetingMode = ud.bool(forKey: "meetingMode")
        self.autoSnoozeInMeeting = ud.object(forKey: "autoSnoozeInMeeting") != nil ? ud.bool(forKey: "autoSnoozeInMeeting") : true
        let ms = ud.integer(forKey: "meetingSnoozeMin")
        self.meetingSnoozeMin = (5...60).contains(ms) ? ms : 10
        if let rawOverrides = ud.dictionary(forKey: "profileOverrides") as? [String: [String: Int]] {
            self.profileOverrides = rawOverrides
        }
        self.dayKey = today
        let bToday = sameDay ? ud.integer(forKey: "breaksToday") : 0
        self.breaksToday = bToday
        self.skipsToday = sameDay ? ud.integer(forKey: "skipsToday") : 0
        let savedLog = sameDay ? ((ud.array(forKey: "waterLog") as? [Double]) ?? []) : []
        let filteredLog = Array(savedLog.filter { $0.isFinite && $0 > 0 }.suffix(200))
        self.waterLog = filteredLog
        let legacyWater = sameDay ? ud.integer(forKey: "waterToday") : 0
        let wToday = sameDay ? max(filteredLog.count, legacyWater) : 0
        self.waterToday = wToday
        let savedDays = (ud.array(forKey: "completedDays") as? [String]) ?? []
        self.completedDays = Array(Set(savedDays).sorted().suffix(400))

        var history = (ud.dictionary(forKey: "dailyHistory") as? [String: [String: Int]]) ?? [:]
        history[today] = ["b": bToday, "w": wToday]
        self.dailyHistory = Self.pruneHistory(history)
        self.lastBreakPromptIdx = ud.object(forKey: "lastBreakPromptIdx") != nil
            ? ud.integer(forKey: "lastBreakPromptIdx")
            : -1

        let now = Date()
        let savedFocusTs = ud.double(forKey: "focusSessionStart")
        self.focusSessionStart = (savedFocusTs > 0 && savedFocusTs <= now.timeIntervalSince1970)
            ? Date(timeIntervalSince1970: savedFocusTs)
            : now
        let savedPausedTs = ud.double(forKey: "pausedUntil")
        let savedPauseBreak = max(0, ud.double(forKey: "pauseRemainingBreakSec"))
        let savedPauseWater = max(0, ud.double(forKey: "pauseRemainingWaterSec"))
        if savedPausedTs > now.timeIntervalSince1970 {
            let remBreak = savedPauseBreak > 0 ? savedPauseBreak : Double(bVal * 60)
            let remWater = savedPauseWater > 0 ? savedPauseWater : Double(wVal * 60)
            self.pausedUntil = Date(timeIntervalSince1970: savedPausedTs)
            self.pauseRemainingBreakSec = remBreak
            self.pauseRemainingWaterSec = remWater
            self.breakDeadline = now.addingTimeInterval(remBreak)
            self.waterDeadline = now.addingTimeInterval(remWater)
        } else {
            self.pausedUntil = nil
            self.pauseRemainingBreakSec = 0
            self.pauseRemainingWaterSec = 0
            self.breakDeadline = now.addingTimeInterval(savedPauseBreak > 0 ? savedPauseBreak : Double(bVal * 60))
            self.waterDeadline = now.addingTimeInterval(savedPauseWater > 0 ? savedPauseWater : Double(wVal * 60))
        }
    }

    var isPaused: Bool {
        if systemSleeping { return true }
        if let until = pausedUntil { return Date() < until }
        return false
    }

    func nextBreakPrompt() -> String {
        let next = (lastBreakPromptIdx + 1) % Self.breakPrompts.count
        lastBreakPromptIdx = max(0, next)
        UserDefaults.standard.set(lastBreakPromptIdx, forKey: "lastBreakPromptIdx")
        return Self.breakPrompts[lastBreakPromptIdx]
    }

    func savePauseState() {
        let ud = UserDefaults.standard
        if let until = pausedUntil {
            ud.set(until.timeIntervalSince1970, forKey: "pausedUntil")
            ud.set(pauseRemainingBreakSec, forKey: "pauseRemainingBreakSec")
            ud.set(pauseRemainingWaterSec, forKey: "pauseRemainingWaterSec")
        } else {
            ud.removeObject(forKey: "pausedUntil")
            ud.removeObject(forKey: "pauseRemainingBreakSec")
            ud.removeObject(forKey: "pauseRemainingWaterSec")
        }
    }

    func pauseForMinutes(_ minutes: Int) {
        let now = Date()
        let bRem = (pausedUntil != nil) ? pauseRemainingBreakSec : max(0, breakDeadline.timeIntervalSince(now))
        let wRem = (pausedUntil != nil) ? pauseRemainingWaterSec : max(0, waterDeadline.timeIntervalSince(now))
        pauseRemainingBreakSec = bRem
        pauseRemainingWaterSec = wRem
        pausedUntil = now.addingTimeInterval(Double(minutes * 60))
        savePauseState()
    }

    func resumeFromPause() {
        guard pausedUntil != nil else { return }
        let now = Date()
        let bRem = pauseRemainingBreakSec > 0 ? pauseRemainingBreakSec : Double(breakIntervalMin * 60)
        let wRem = pauseRemainingWaterSec > 0 ? pauseRemainingWaterSec : Double(waterIntervalMin * 60)
        breakDeadline = now.addingTimeInterval(bRem)
        waterDeadline = now.addingTimeInterval(wRem)
        pausedUntil = nil
        pauseRemainingBreakSec = 0
        pauseRemainingWaterSec = 0
        savePauseState()
    }

    func saveCounts() {
        recordTodayHistory()
        let ud = UserDefaults.standard
        ud.set(dayKey, forKey: "dayKey")
        ud.set(breaksToday, forKey: "breaksToday")
        ud.set(waterToday, forKey: "waterToday")
        ud.set(skipsToday, forKey: "skipsToday")
        ud.set(Array(waterLog.suffix(200)), forKey: "waterLog")
        ud.set(Array(completedDays.suffix(400)), forKey: "completedDays")
        ud.set(dailyHistory, forKey: "dailyHistory")
        ud.set(focusSessionStart.timeIntervalSince1970, forKey: "focusSessionStart")
    }

    func resetFocusSession() {
        focusSessionStart = Date()
        UserDefaults.standard.set(focusSessionStart.timeIntervalSince1970, forKey: "focusSessionStart")
    }

    func streakMood(now: Date = Date()) -> String {
        let today = Self.makeDayKey(for: now)
        let doneToday = completedDays.contains(today)
        let streak = currentStreak()
        let hour = Calendar.current.component(.hour, from: now)
        if doneToday || streak >= 3 { return "thriving" }
        if streak > 0 && !doneToday && hour >= 17 { return "at-risk" }
        return "steady"
    }

    func focusMood(now: Date = Date()) -> String {
        let mins = max(0, now.timeIntervalSince(focusSessionStart) / 60.0)
        if mins >= 60 { return "deep" }
        if mins >= 25 { return "focused" }
        return "fresh"
    }

    func avatarMood(now: Date = Date()) -> String {
        let today = Self.makeDayKey(for: now)
        let doneToday = completedDays.contains(today)
        let hour = Calendar.current.component(.hour, from: now)
        let unmetLate = !doneToday && hour >= 20 && (breaksToday == 0 || waterToday == 0)
        if skipsToday >= 4 || unmetLate { return "unhappy" }
        if skipsToday >= 2 || focusMood(now: now) == "deep" || streakMood(now: now) == "at-risk" {
            return "tired"
        }
        if streakMood(now: now) == "thriving" { return "thriving" }
        return "steady"
    }

    func activeBreakSnoozeMin() -> Int {
        return meetingMode ? meetingSnoozeMin : 5
    }

    func activeWaterSnoozeMin() -> Int {
        return meetingMode ? meetingSnoozeMin : 10
    }

    func effectiveConfig(for profileId: String) -> FocusProfilePreset? {
        guard let base = Self.focusProfiles.first(where: { $0.id == profileId }) else { return nil }
        let ov = profileOverrides[profileId] ?? [:]
        return FocusProfilePreset(
            id: base.id,
            title: base.title,
            breakIntervalMin: (1...60).contains(ov["breakIntervalMin"] ?? 0) ? ov["breakIntervalMin"]! : base.breakIntervalMin,
            breakDurationSec: (5...60).contains(ov["breakDurationSec"] ?? 0) ? ov["breakDurationSec"]! : base.breakDurationSec,
            waterIntervalMin: (5...240).contains(ov["waterIntervalMin"] ?? 0) ? ov["waterIntervalMin"]! : base.waterIntervalMin,
            meetingSnoozeMin: (5...60).contains(ov["meetingSnoozeMin"] ?? 0) ? ov["meetingSnoozeMin"]! : base.meetingSnoozeMin,
            autoSnoozeInMeeting: base.autoSnoozeInMeeting
        )
    }

    func applyFocusProfile(_ profileId: String, now: Date = Date()) {
        guard let cfg = effectiveConfig(for: profileId) else { return }
        focusProfile = cfg.id
        breakIntervalMin = cfg.breakIntervalMin
        breakDurationSec = cfg.breakDurationSec
        waterIntervalMin = cfg.waterIntervalMin
        meetingSnoozeMin = cfg.meetingSnoozeMin
        autoSnoozeInMeeting = cfg.autoSnoozeInMeeting
        if pausedUntil != nil {
            pauseRemainingBreakSec = Double(cfg.breakIntervalMin * 60)
            pauseRemainingWaterSec = Double(cfg.waterIntervalMin * 60)
        } else {
            breakDeadline = now.addingTimeInterval(Double(cfg.breakIntervalMin * 60))
            waterDeadline = now.addingTimeInterval(Double(cfg.waterIntervalMin * 60))
        }
    }

    func saveMeetingSnoozeOverride(_ mins: Int) {
        let clamped = min(60, max(5, mins))
        meetingSnoozeMin = clamped
        if focusProfile != "custom" {
            var ov = profileOverrides[focusProfile] ?? [:]
            ov["meetingSnoozeMin"] = clamped
            profileOverrides[focusProfile] = ov
            UserDefaults.standard.set(profileOverrides, forKey: "profileOverrides")
        }
    }

    func updateSchedule(breakMin: Int? = nil, breakSec: Int? = nil, waterMin: Int? = nil) {
        let now = Date()
        if let bm = breakMin {
            let clamped = min(60, max(1, bm))
            breakIntervalMin = clamped
            if pausedUntil != nil {
                pauseRemainingBreakSec = Double(clamped * 60)
                savePauseState()
            } else {
                breakDeadline = now.addingTimeInterval(Double(clamped * 60))
            }
        }
        if let bs = breakSec {
            breakDurationSec = min(60, max(5, bs))
        }
        if let wm = waterMin {
            let clamped = min(240, max(5, wm))
            waterIntervalMin = clamped
            if pausedUntil != nil {
                pauseRemainingWaterSec = Double(clamped * 60)
                savePauseState()
            } else {
                waterDeadline = now.addingTimeInterval(Double(clamped * 60))
            }
        }
        if focusProfile != "custom" {
            var ov = profileOverrides[focusProfile] ?? [:]
            if let bm = breakMin { ov["breakIntervalMin"] = min(60, max(1, bm)) }
            if let bs = breakSec { ov["breakDurationSec"] = min(60, max(5, bs)) }
            if let wm = waterMin { ov["waterIntervalMin"] = min(240, max(5, wm)) }
            profileOverrides[focusProfile] = ov
            UserDefaults.standard.set(profileOverrides, forKey: "profileOverrides")
        }
    }

    func resolvedCostume(now: Date = Date()) -> String {
        if statusCostume != "auto" { return statusCostume }
        if activeMode == .eyeBreak { return "stretching" }
        if meetingMode { return "meeting" }
        let mins = max(0, now.timeIntervalSince(focusSessionStart) / 60.0)
        if isPaused || mins >= 25 { return "deep-focus" }
        let today = Self.makeDayKey(for: now)
        if completedDays.contains(today) { return "hydrated" }
        let hour = Calendar.current.component(.hour, from: now)
        if hour >= 21 || hour < 5 { return "night-owl" }
        if skipsToday >= 2 { return "coffee" }
        return "none"
    }

    func recordTodayHistory() {
        let today = Self.makeDayKey()
        dailyHistory[today] = ["b": breaksToday, "w": waterToday]
        dailyHistory = Self.pruneHistory(dailyHistory)
    }

    private static func pruneHistory(_ map: [String: [String: Int]]) -> [String: [String: Int]] {
        let keys = map.keys.sorted()
        guard keys.count > 30 else { return map }
        var out: [String: [String: Int]] = [:]
        for k in keys.suffix(30) {
            if let v = map[k] { out[k] = v }
        }
        return out
    }

    @discardableResult
    func syncTodayGoalCompletion() -> Bool {
        let today = Self.makeDayKey()
        let met = breaksToday >= dailyBreakGoal && waterToday >= dailyWaterGoal
        if met {
            if !completedDays.contains(today) {
                completedDays.append(today)
                completedDays.sort()
                if completedDays.count > 400 {
                    completedDays = Array(completedDays.suffix(400))
                }
                return true
            }
        } else {
            completedDays.removeAll { $0 == today }
        }
        return false
    }

    func currentStreak() -> Int {
        let set = Set(completedDays)
        let today = Date()
        let cal = Calendar.current
        let todayStr = Self.makeDayKey(for: today)
        var cursor = set.contains(todayStr) ? today : (cal.date(byAdding: .day, value: -1, to: today) ?? today)
        var count = 0
        while set.contains(Self.makeDayKey(for: cursor)) {
            count += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return count
    }

    @discardableResult
    func logWaterDrink(at date: Date = Date()) -> Bool {
        waterLog.append(date.timeIntervalSince1970)
        if waterLog.count > 200 {
            waterLog = Array(waterLog.suffix(200))
        }
        waterToday = max(waterToday + 1, waterLog.count)
        waterDeadline = date.addingTimeInterval(Double(waterIntervalMin * 60))
        let newlyHit = syncTodayGoalCompletion()
        saveCounts()
        return newlyHit
    }

    func undoLastWater() {
        guard !waterLog.isEmpty else { return }
        waterLog.removeLast()
        waterToday = max(0, waterToday - 1)
        syncTodayGoalCompletion()
        saveCounts()
    }

    func checkDayRollover() {
        let today = Self.makeDayKey()
        if dayKey != today {
            dailyHistory[dayKey] = ["b": breaksToday, "w": waterToday]
            dayKey = today
            breaksToday = 0
            waterToday = 0
            skipsToday = 0
            waterLog = []
            saveCounts()
        }
    }

    static func makeDayKey(for date: Date = Date()) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}

// MARK: - Non-activating Floating Avatar Panel (zero dimming, all Spaces & browsers)

final class PeekPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .screenSaver
        hidesOnDeactivate = false
        worksWhenModal = true
        becomesKeyOnlyIfNeeded = true
        canBecomeVisibleWithoutLogin = true
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        ignoresMouseEvents = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        isReleasedWhenClosed = false
    }

    func ensureAboveAllWindows() {
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        level = .screenSaver
        hidesOnDeactivate = false
        worksWhenModal = true
        orderFrontRegardless()
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

// MARK: - Animated Draining Water Cup

struct WaterCupShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let topInset = rect.width * 0.14
        let botInset = rect.width * 0.24
        path.move(to: CGPoint(x: topInset, y: rect.height * 0.16))
        path.addLine(to: CGPoint(x: rect.width - topInset, y: rect.height * 0.16))
        path.addLine(to: CGPoint(x: rect.width - botInset, y: rect.height * 0.88))
        path.addLine(to: CGPoint(x: botInset, y: rect.height * 0.88))
        path.closeSubpath()
        return path
    }
}

struct WaterCupView: View {
    let level: Double
    let isDraining: Bool
    var tint: Color = Color.accentColor

    var body: some View {
        let clamped = max(0, min(1, level))
        ZStack {
            WaterCupShape()
                .fill(Color.primary.opacity(0.10))

            WaterCupShape()
                .fill(Color.clear)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(tint)
                        .frame(height: 24 * clamped)
                        .overlay(alignment: .top) {
                            Rectangle()
                                .fill(Color.white.opacity(0.55))
                                .frame(height: 2)
                        }
                        .animation(
                            isDraining
                                ? .easeInOut(duration: 0.62)
                                : .linear(duration: 0.45),
                            value: clamped
                        )
                }
                .clipShape(WaterCupShape())

            WaterCupShape()
                .stroke(Color.primary.opacity(0.62), style: StrokeStyle(lineWidth: 1.7, lineJoin: .round))
        }
        .frame(width: 28, height: 32)
        .rotationEffect(.degrees(isDraining ? -15 : 0))
        .animation(.easeInOut(duration: 0.35), value: isDraining)
    }
}

// MARK: - Avatar-only SwiftUI View (no background screen or overlay)

struct CelebrationBurstView: View {
    let tint: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false
    @State private var fallen = false

    private var confettiPalette: [Color] {
        [
            tint,
            Color(red: 0.96, green: 0.62, blue: 0.04),
            Color(red: 0.13, green: 0.77, blue: 0.37),
            Color(red: 0.93, green: 0.28, blue: 0.60),
            Color(red: 0.22, green: 0.74, blue: 0.97),
            Color(red: 0.66, green: 0.33, blue: 0.97),
            Color(red: 0.99, green: 0.88, blue: 0.28)
        ]
    }

    var body: some View {
        if !reduceMotion {
            ZStack {
                Circle()
                    .stroke(tint.opacity(expanded ? 0 : 0.5), lineWidth: 2)
                    .frame(width: 82, height: 82)
                    .scaleEffect(expanded ? 1.7 : 0.55)

                ForEach(0..<12, id: \.self) { idx in
                    let angle = (Double(idx) / 12.0) * .pi * 2.0 - .pi / 2.0
                    let dist: CGFloat = idx % 2 == 0 ? 74 : 58
                    let dx = cos(angle) * dist
                    let dy = sin(angle) * dist - 6
                    RoundedRectangle(cornerRadius: idx % 3 == 2 ? 2 : 4, style: .continuous)
                        .fill(idx % 3 == 2 ? tint.opacity(0.65) : tint)
                        .frame(width: idx % 3 == 0 ? 8 : 6, height: idx % 3 == 0 ? 8 : 6)
                        .rotationEffect(.degrees(expanded ? (idx % 2 == 0 ? 110 : -110) : 0))
                        .offset(x: expanded ? dx : 0, y: expanded ? dy : 0)
                        .opacity(expanded ? 0 : 0.92)
                        .scaleEffect(expanded ? 0.2 : 0.4)
                }

                ForEach(0..<20, id: \.self) { j in
                    let spread = (Double(j) / 19.0) * 2.0 - 1.0
                    let peakX = CGFloat(spread * 90.0 + Double(((j * 37) % 11) - 5) * 2.0)
                    let peakY = -CGFloat(68 + ((j * 29) % 48))
                    let endX = peakX + CGFloat(spread * 28.0)
                    let endY = CGFloat(26 + ((j * 23) % 36))
                    let spin = j % 2 == 0 ? 1.0 : -1.0
                    let isDot = j % 5 == 0
                    let isRibbon = !isDot && j % 2 == 0
                    RoundedRectangle(cornerRadius: isDot ? 3 : 1.5, style: .continuous)
                        .fill(confettiPalette[j % confettiPalette.count])
                        .frame(width: isDot ? 6 : (isRibbon ? 5 : 7), height: isDot ? 6 : (isRibbon ? 11 : 7))
                        .rotationEffect(.degrees(fallen ? spin * 380.0 : (expanded ? spin * 150.0 : 0)))
                        .rotation3DEffect(.degrees(fallen ? 540.0 : (expanded ? 180.0 : 0)), axis: (x: 1, y: 0.3, z: 0))
                        .offset(x: fallen ? endX : (expanded ? peakX : 0), y: fallen ? endY : (expanded ? peakY : 0))
                        .opacity(fallen ? 0 : (expanded ? 1 : 0))
                        .scaleEffect(fallen ? 0.72 : (expanded ? 1.0 : 0.45))
                }
            }
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.easeOut(duration: 0.62)) {
                    expanded = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) {
                    withAnimation(.easeIn(duration: 1.05)) {
                        fallen = true
                    }
                }
            }
        }
    }
}

struct CostumeOverlayView: View {
    let costume: String
    let tint: Color

    @ViewBuilder
    private var badgeIcon: some View {
        switch costume {
        case "vacation":
            Image(systemName: "sun.max.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(Color(red: 0.92, green: 0.56, blue: 0.08))
        case "deep-focus":
            Image(systemName: "headphones")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(tint)
        case "stretching":
            if #available(macOS 13.0, *) {
                Image(systemName: "figure.flexibility")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(tint)
            } else {
                Image(systemName: "sparkles")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(tint)
            }
        case "binging":
            if #available(macOS 13.0, *) {
                Image(systemName: "popcorn.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Color(red: 0.86, green: 0.22, blue: 0.22))
            } else {
                Image(systemName: "film.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Color(red: 0.86, green: 0.22, blue: 0.22))
            }
        case "meeting":
            Image(systemName: "mic.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(Color(red: 0.13, green: 0.68, blue: 0.36))
        case "hydrated":
            Image(systemName: "drop.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(tint)
        case "night-owl":
            Image(systemName: "moon.stars.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(Color(red: 0.38, green: 0.40, blue: 0.95))
        case "coffee":
            Image(systemName: "cup.and.saucer.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(Color(red: 0.55, green: 0.37, blue: 0.20))
        default:
            EmptyView()
        }
    }

    var body: some View {
        if costume != "none" && !costume.isEmpty {
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    badgeIcon
                        .frame(width: 30, height: 30)
                        .background(.regularMaterial, in: Circle())
                        .overlay(Circle().stroke(tint.opacity(0.42), lineWidth: 1.5))
                        .shadow(color: .black.opacity(0.18), radius: 5, x: 0, y: 2)
                        .padding(.trailing, 10)
                        .padding(.bottom, 8)
                }
            }
        }
    }
}

struct MoodFaceBadgeView: View {
    let mood: String
    let tint: Color

    private var strokeColor: Color {
        switch mood {
        case "thriving": return tint
        case "tired": return Color(red: 0.39, green: 0.45, blue: 0.55)
        case "unhappy": return Color(red: 0.71, green: 0.33, blue: 0.04)
        default: return .secondary
        }
    }

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let s = strokeColor
            let style = StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round)
            switch mood {
            case "thriving":
                var leftEye = Path()
                leftEye.move(to: CGPoint(x: w * 0.24, y: h * 0.42))
                leftEye.addQuadCurve(to: CGPoint(x: w * 0.44, y: h * 0.42), control: CGPoint(x: w * 0.34, y: h * 0.28))
                ctx.stroke(leftEye, with: .color(s), style: style)
                var rightEye = Path()
                rightEye.move(to: CGPoint(x: w * 0.56, y: h * 0.42))
                rightEye.addQuadCurve(to: CGPoint(x: w * 0.76, y: h * 0.42), control: CGPoint(x: w * 0.66, y: h * 0.28))
                ctx.stroke(rightEye, with: .color(s), style: style)
                var mouth = Path()
                mouth.move(to: CGPoint(x: w * 0.26, y: h * 0.60))
                mouth.addQuadCurve(to: CGPoint(x: w * 0.74, y: h * 0.60), control: CGPoint(x: w * 0.50, y: h * 0.84))
                ctx.stroke(mouth, with: .color(s), style: style)
            case "tired":
                var leftLid = Path()
                leftLid.move(to: CGPoint(x: w * 0.24, y: h * 0.42))
                leftLid.addLine(to: CGPoint(x: w * 0.44, y: h * 0.42))
                ctx.stroke(leftLid, with: .color(s), style: style)
                var rightLid = Path()
                rightLid.move(to: CGPoint(x: w * 0.56, y: h * 0.42))
                rightLid.addLine(to: CGPoint(x: w * 0.76, y: h * 0.42))
                ctx.stroke(rightLid, with: .color(s), style: style)
                let yawn = Path(ellipseIn: CGRect(x: w * 0.40, y: h * 0.58, width: w * 0.20, height: h * 0.16))
                ctx.stroke(yawn, with: .color(s), style: style)
            case "unhappy":
                var browL = Path()
                browL.move(to: CGPoint(x: w * 0.24, y: h * 0.30))
                browL.addLine(to: CGPoint(x: w * 0.42, y: h * 0.37))
                ctx.stroke(browL, with: .color(s), style: style)
                var browR = Path()
                browR.move(to: CGPoint(x: w * 0.76, y: h * 0.30))
                browR.addLine(to: CGPoint(x: w * 0.58, y: h * 0.37))
                ctx.stroke(browR, with: .color(s), style: style)
                ctx.fill(Path(ellipseIn: CGRect(x: w * 0.30, y: h * 0.43, width: 2.8, height: 2.8)), with: .color(s))
                ctx.fill(Path(ellipseIn: CGRect(x: w * 0.60, y: h * 0.43, width: 2.8, height: 2.8)), with: .color(s))
                var frown = Path()
                frown.move(to: CGPoint(x: w * 0.28, y: h * 0.72))
                frown.addQuadCurve(to: CGPoint(x: w * 0.72, y: h * 0.72), control: CGPoint(x: w * 0.50, y: h * 0.54))
                ctx.stroke(frown, with: .color(s), style: style)
            default:
                ctx.fill(Path(ellipseIn: CGRect(x: w * 0.30, y: h * 0.38, width: 2.8, height: 2.8)), with: .color(s))
                ctx.fill(Path(ellipseIn: CGRect(x: w * 0.60, y: h * 0.38, width: 2.8, height: 2.8)), with: .color(s))
                var smile = Path()
                smile.move(to: CGPoint(x: w * 0.32, y: h * 0.60))
                smile.addQuadCurve(to: CGPoint(x: w * 0.68, y: h * 0.60), control: CGPoint(x: w * 0.50, y: h * 0.74))
                ctx.stroke(smile, with: .color(s), style: style)
            }
        }
        .frame(width: 22, height: 22)
        .padding(3)
        .background(.regularMaterial, in: Circle())
        .overlay(Circle().stroke(strokeColor.opacity(0.65), lineWidth: 1.4))
    }
}

struct GenieMistView: View {
    let tint: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var swirling = false
    @State private var dissipated = false

    var body: some View {
        if !reduceMotion {
            ZStack {
                Ellipse()
                    .fill(
                        RadialGradient(
                            gradient: Gradient(colors: [
                                tint.opacity(dissipated ? 0 : 0.42),
                                Color.white.opacity(dissipated ? 0 : 0.25),
                                tint.opacity(0)
                            ]),
                            center: .center,
                            startRadius: 2,
                            endRadius: 56
                        )
                    )
                    .frame(width: swirling ? 136 : 44, height: swirling ? 34 : 16)
                    .offset(y: 4)

                ForEach(0..<14, id: \.self) { idx in
                    let norm = (Double(idx) / 13.0) * 2.0 - 1.0
                    let swayX = CGFloat(norm * 54.0 + Double(((idx * 31) % 9) - 4) * 2.5)
                    let riseY = -CGFloat(28 + ((idx * 37) % 108))
                    let sz: CGFloat = idx % 3 == 0 ? 9 : (idx % 2 == 0 ? 6 : 4.5)
                    let isStar = idx % 4 == 0
                    RoundedRectangle(cornerRadius: isStar ? 1.5 : sz * 0.5, style: .continuous)
                        .fill(idx % 3 == 0 ? Color.white.opacity(0.9) : tint.opacity(0.82))
                        .frame(width: sz, height: sz)
                        .rotationEffect(.degrees(swirling ? (isStar ? 135 : 45) : 0))
                        .scaleEffect(dissipated ? 0.15 : (swirling ? 1.0 : 0.25))
                        .offset(
                            x: swirling ? swayX : CGFloat(norm * 6.0),
                            y: swirling ? riseY : 8
                        )
                        .opacity(dissipated ? 0 : (swirling ? 0.92 : 0))
                }
            }
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.timingCurve(0.18, 1.0, 0.30, 1.0, duration: 0.48)) {
                    swirling = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) {
                    withAnimation(.easeOut(duration: 0.52)) {
                        dissipated = true
                    }
                }
            }
        }
    }
}

struct AvatarPeekView: View {
    @ObservedObject var store: PauseStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let avatarImage: NSImage?
    let costumeImages: [String: NSImage]
    let onDoneBreak: () -> Void
    let onSnoozeBreak: () -> Void
    let onDrinkWater: () -> Void
    let onSnoozeWater: () -> Void

    @State private var genieStage: Int = 0
    @State private var bubbleAppeared = false

    private var avatarSaturation: Double {
        if store.isPaused { return 0.55 }
        switch store.avatarMood() {
        case "unhappy": return 0.56
        case "tired": return 0.74
        case "thriving": return 1.1
        default: return 1.0
        }
    }

    private var avatarOpacity: Double {
        if reduceMotion { return genieStage > 0 ? 1.0 : 0.0 }
        if genieStage == 0 { return 0.0 }
        if store.isPaused { return 0.68 }
        switch store.avatarMood() {
        case "unhappy": return 0.78
        case "tired": return 0.84
        default: return store.focusMood() == "focused" ? 0.94 : 1.0
        }
    }

    private var avatarOffsetY: CGFloat {
        if reduceMotion { return 0 }
        if store.isPaused { return 10 }
        switch store.avatarMood() {
        case "unhappy": return 11
        case "tired": return 8
        default: return store.focusMood() == "focused" ? 4 : 0
        }
    }

    private var avatarScale: CGFloat {
        if reduceMotion { return 1.0 }
        if store.isPaused { return 0.95 }
        switch store.avatarMood() {
        case "unhappy": return 0.94
        case "tired": return 0.96
        default: return store.focusMood() == "focused" ? 0.985 : 1.0
        }
    }

    private var avatarTiltDeg: Double {
        if reduceMotion { return 0 }
        switch store.avatarMood() {
        case "unhappy": return 4.0
        case "tired": return -3.5
        default: return 0
        }
    }

    private var genieOffsetY: CGFloat {
        if reduceMotion { return 0 }
        switch genieStage {
        case 0: return 235
        case 1: return -14
        default: return 0
        }
    }

    private var genieScaleX: CGFloat {
        if reduceMotion { return 1.0 }
        switch genieStage {
        case 0: return 0.16
        case 1: return 1.12
        default: return 1.0
        }
    }

    private var genieScaleY: CGFloat {
        if reduceMotion { return 1.0 }
        switch genieStage {
        case 0: return 1.52
        case 1: return 0.93
        default: return 1.0
        }
    }

    private var genieTiltDeg: Double {
        if reduceMotion { return 0 }
        switch genieStage {
        case 0: return -14.0
        case 1: return 5.5
        default: return 0
        }
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Spacer(minLength: 0)

            // Compact speech bubble (billows out beside the genie avatar)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    if store.activeMode == .eyeBreak && !store.pinUntilDone {
                        Text(store.remainingOverlaySec > 0 ? "\(store.remainingOverlaySec)s" : "✓")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(store.themeAccent.opacity(0.18))
                            .clipShape(Capsule())
                    } else if store.activeMode == .water {
                        WaterCupView(level: store.waterCupLevel, isDraining: store.waterDraining, tint: store.themeAccent)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.message)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                        if store.activeMode == .water {
                            Text(store.waterDraining ? "Draining & logging..." : "\(store.waterToday) logged today")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .monospacedDigit()
                        } else if store.activeMode == .eyeBreak {
                            Text(store.remainingOverlaySec == 0 && !store.pinUntilDone
                                 ? "Click Done to start next timer"
                                 : "Acknowledge when ready")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                    }
                }

                if store.activeMode == .eyeBreak {
                    HStack(spacing: 6) {
                        Button("Done", action: onDoneBreak)
                            .buttonStyle(.borderedProminent)
                            .tint(store.themeAccent)
                            .controlSize(.small)
                        Button("Snooze \(store.activeBreakSnoozeMin())m", action: onSnoozeBreak)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    }
                } else if store.activeMode == .water {
                    HStack(spacing: 6) {
                        Button(store.waterDraining ? "Logging..." : "Drink", action: onDrinkWater)
                            .buttonStyle(.borderedProminent)
                            .tint(store.themeAccent)
                            .controlSize(.small)
                            .disabled(store.waterDraining)
                        if !store.waterDraining {
                            Button("Snooze \(store.activeWaterSnoozeMin())m", action: onSnoozeWater)
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                        }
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
            .padding(.bottom, 58)
            .scaleEffect(bubbleAppeared ? 1.0 : (reduceMotion ? 1.0 : 0.34), anchor: .bottomTrailing)
            .offset(
                x: bubbleAppeared ? 0 : (reduceMotion ? 0 : 48),
                y: bubbleAppeared ? 0 : (reduceMotion ? 0 : 66)
            )
            .opacity(bubbleAppeared ? 1 : 0)

            // Miniature cutout avatar rising from below screen like a genie out of a bottle
            ZStack(alignment: .bottom) {
                GenieMistView(tint: store.themeAccent)
                    .padding(.bottom, 2)

                ZStack {
                    let activeCostume = store.resolvedCostume()
                    let dedicatedCutout = costumeImages[activeCostume]
                    if store.celebrating {
                        CelebrationBurstView(tint: store.themeAccent)
                    }
                    if let img = dedicatedCutout ?? avatarImage {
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
                    if dedicatedCutout == nil && activeCostume != "none" {
                        CostumeOverlayView(costume: activeCostume, tint: store.themeAccent)
                            .frame(width: 148, height: 170)
                            .allowsHitTesting(false)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    let mood = store.avatarMood()
                    if mood != "steady" {
                        MoodFaceBadgeView(mood: mood, tint: store.themeAccent)
                            .offset(x: -10, y: 10)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .saturation(avatarSaturation)
                .opacity(avatarOpacity)
                .scaleEffect(
                    x: avatarScale * genieScaleX,
                    y: avatarScale * genieScaleY,
                    anchor: .bottom
                )
                .rotationEffect(.degrees(avatarTiltDeg + genieTiltDeg), anchor: .bottom)
                .shadow(
                    color: store.streakMood() == "thriving"
                        ? store.themeAccent.opacity(0.32)
                        : .black.opacity(0.28),
                    radius: 14,
                    x: 0,
                    y: 8
                )
                .offset(x: -4, y: avatarOffsetY + genieOffsetY)
                .animation(
                    reduceMotion ? .easeInOut(duration: 0.25) : (
                        store.avatarMood() == "thriving"
                            ? .spring(response: 0.42, dampingFraction: 0.58)
                            : .easeInOut(duration: store.avatarMood() == "tired" ? 0.9 : 0.72)
                    ),
                    value: store.avatarMood()
                )
                .animation(.easeInOut(duration: 0.7), value: avatarSaturation)
                .animation(.easeInOut(duration: 0.7), value: avatarOpacity)
            }
            .frame(width: 162, height: 224, alignment: .bottom)
        }
        .padding(.trailing, 8)
        .padding(.bottom, 8)
        .frame(width: 404, height: 248, alignment: .bottomTrailing)
        .onAppear {
            if reduceMotion {
                withAnimation(.easeOut(duration: 0.22)) {
                    genieStage = 2
                    bubbleAppeared = true
                }
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
                withAnimation(.timingCurve(0.16, 1.0, 0.30, 1.0, duration: 0.36)) {
                    genieStage = 1
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.68)) {
                    bubbleAppeared = true
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
                withAnimation(.spring(response: 0.44, dampingFraction: 0.56)) {
                    genieStage = 2
                }
            }
        }
    }
}

// MARK: - Settings Window View (macOS 12+)

struct SettingsView: View {
    @ObservedObject var store: PauseStore
    let avatarImage: NSImage?
    let costumeImages: [String: NSImage]
    let launchAtLoginSupported: Bool
    @State var launchAtLoginEnabled: Bool
    let onSyncMenus: () -> Void
    let onSelectProfile: (String) -> Void
    let onToggleLaunchAtLogin: () -> Bool
    let onPreviewAvatar: () -> Void
    let onClose: () -> Void

    private var activeCostume: String {
        store.resolvedCostume()
    }

    private var previewImage: NSImage? {
        costumeImages[activeCostume] ?? avatarImage
    }

    private var activeCostumeTitle: String {
        PauseStore.costumeOptions.first(where: { $0.id == activeCostume })?.title ?? "Classic"
    }

    private var hasDedicatedCutout: Bool {
        costumeImages[activeCostume] != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            // Live avatar & costume preview header
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(store.themeAccent.opacity(0.10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(store.themeAccent.opacity(0.25), lineWidth: 1)
                        )
                    if let img = previewImage {
                        Image(nsImage: img)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 66, height: 74)
                            .padding(.top, 4)
                    } else {
                        Image(systemName: "figure.wave.circle.fill")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 44, height: 44)
                            .foregroundColor(store.themeAccent)
                    }
                    if !hasDedicatedCutout && activeCostume != "none" {
                        CostumeOverlayView(costume: activeCostume, tint: store.themeAccent)
                            .scaleEffect(0.65, anchor: .bottomTrailing)
                            .allowsHitTesting(false)
                    }
                }
                .frame(width: 78, height: 82)
                .clipped()

                VStack(alignment: .leading, spacing: 4) {
                    Text("Pause Settings")
                        .font(.system(size: 16, weight: .semibold))
                    Text("Avatar: \(activeCostumeTitle)" + (hasDedicatedCutout ? " (custom cutout)" : (activeCostume == "none" ? "" : " (badge overlay)")))
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    Button("Preview break peek", action: onPreviewAvatar)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .padding(.top, 2)
                }
                Spacer()
            }
            .padding(16)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    settingsCard(title: "Timers & Daily Goals") {
                        stepperRow(
                            label: "Eye break interval",
                            valueText: "\(store.breakIntervalMin) min",
                            value: Binding(
                                get: { store.breakIntervalMin },
                                set: {
                                    store.updateSchedule(breakMin: $0)
                                    onSyncMenus()
                                }
                            ),
                            range: 1...60
                        )
                        Divider()
                        stepperRow(
                            label: "Eye break duration",
                            valueText: "\(store.breakDurationSec) sec",
                            value: Binding(
                                get: { store.breakDurationSec },
                                set: {
                                    store.updateSchedule(breakSec: $0)
                                    onSyncMenus()
                                }
                            ),
                            range: 5...60,
                            step: 5
                        )
                        Divider()
                        stepperRow(
                            label: "Water interval",
                            valueText: "\(store.waterIntervalMin) min",
                            value: Binding(
                                get: { store.waterIntervalMin },
                                set: {
                                    store.updateSchedule(waterMin: $0)
                                    onSyncMenus()
                                }
                            ),
                            range: 5...240,
                            step: 5
                        )
                        Divider()
                        stepperRow(
                            label: "Daily break goal",
                            valueText: "\(store.dailyBreakGoal)",
                            value: Binding(
                                get: { store.dailyBreakGoal },
                                set: {
                                    store.dailyBreakGoal = min(60, max(1, $0))
                                    store.syncTodayGoalCompletion()
                                    store.saveCounts()
                                    onSyncMenus()
                                }
                            ),
                            range: 1...60
                        )
                        Divider()
                        stepperRow(
                            label: "Daily water goal",
                            valueText: "\(store.dailyWaterGoal)",
                            value: Binding(
                                get: { store.dailyWaterGoal },
                                set: {
                                    store.dailyWaterGoal = min(30, max(1, $0))
                                    store.syncTodayGoalCompletion()
                                    store.saveCounts()
                                    onSyncMenus()
                                }
                            ),
                            range: 1...30
                        )
                    }

                    settingsCard(title: "Focus Profile & Meetings") {
                        HStack {
                            Text("Focus profile")
                            Spacer()
                            Picker("", selection: Binding(
                                get: { store.focusProfile },
                                set: { onSelectProfile($0) }
                            )) {
                                ForEach(PauseStore.focusProfiles, id: \.id) { preset in
                                    Text(preset.title).tag(preset.id)
                                }
                                if store.focusProfile == "custom" {
                                    Text("Custom").tag("custom")
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: 170)
                        }
                        Divider()
                        Toggle("In a meeting", isOn: Binding(
                            get: { store.meetingMode },
                            set: {
                                store.meetingMode = $0
                                onSyncMenus()
                            }
                        ))
                        .toggleStyle(.switch)
                        Divider()
                        Toggle("Auto-snooze in meetings", isOn: Binding(
                            get: { store.autoSnoozeInMeeting },
                            set: {
                                store.autoSnoozeInMeeting = $0
                                onSyncMenus()
                            }
                        ))
                        .toggleStyle(.switch)
                        Divider()
                        HStack {
                            Text("Meeting snooze")
                            Spacer()
                            Picker("", selection: Binding(
                                get: { store.meetingSnoozeMin },
                                set: {
                                    store.saveMeetingSnoozeOverride($0)
                                    onSyncMenus()
                                }
                            )) {
                                ForEach(PauseStore.meetingSnoozeChoices, id: \.self) { mins in
                                    Text("\(mins) minutes").tag(mins)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: 170)
                        }
                    }

                    settingsCard(title: "Appearance & Avatar") {
                        HStack {
                            Text("Color theme")
                            Spacer()
                            Picker("", selection: Binding(
                                get: { store.colorTheme },
                                set: {
                                    store.colorTheme = $0
                                    onSyncMenus()
                                }
                            )) {
                                ForEach(PauseStore.themeOptions, id: \.id) { opt in
                                    Text(opt.title).tag(opt.id)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: 170)
                        }
                        Divider()
                        HStack {
                            Text("Status costume")
                            Spacer()
                            Picker("", selection: Binding(
                                get: { store.statusCostume },
                                set: {
                                    store.statusCostume = $0
                                    onSyncMenus()
                                }
                            )) {
                                ForEach(PauseStore.costumeOptions, id: \.id) { opt in
                                    Text(opt.title).tag(opt.id)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: 170)
                        }
                    }

                    settingsCard(title: "Behavior") {
                        Toggle("Keep water reminder until Done", isOn: Binding(
                            get: { store.pinUntilDone },
                            set: {
                                store.pinUntilDone = $0
                                onSyncMenus()
                            }
                        ))
                        .toggleStyle(.switch)
                        Divider()
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Launch at login")
                                if !launchAtLoginSupported {
                                    Text("Requires macOS 13 or later")
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                }
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { launchAtLoginEnabled },
                                set: { _ in
                                    launchAtLoginEnabled = onToggleLaunchAtLogin()
                                }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .disabled(!launchAtLoginSupported)
                        }
                    }
                }
                .padding(16)
            }

            Divider()

            HStack {
                Spacer()
                Button("Done", action: onClose)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .frame(width: 456, height: 610)
    }

    @ViewBuilder
    private func settingsCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.secondary)
            VStack(spacing: 10) {
                content()
            }
            .padding(12)
            .background(Color(NSColor.controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
        }
    }

    private func stepperRow(
        label: String,
        valueText: String,
        value: Binding<Int>,
        range: ClosedRange<Int>,
        step: Int = 1
    ) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(valueText)
                .font(.system(size: 12, weight: .medium))
                .monospacedDigit()
                .foregroundColor(.secondary)
                .frame(minWidth: 56, alignment: .trailing)
            Stepper("", value: value, in: range, step: step)
                .labelsHidden()
        }
    }
}

// MARK: - Menu Bar App Delegate

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let store = PauseStore()
    private var panel: PeekPanel?
    private var hostingView: NSHostingView<AvatarPeekView>?
    private var settingsWindow: NSWindow?
    private var timer: Timer?
    private var avatarImage: NSImage?
    private var costumeAvatarImages: [String: NSImage] = [:]
    private var queuedWater = false
    private var sleepBreakRem: TimeInterval = 0
    private var sleepWaterRem: TimeInterval = 0
    private var workspaceObservers: [NSObjectProtocol] = []
    private var distributedObservers: [NSObjectProtocol] = []
    private var notificationObservers: [NSObjectProtocol] = []

    private let menuBreakItem = NSMenuItem(title: "Next eye break: --:--", action: nil, keyEquivalent: "")
    private let menuWaterItem = NSMenuItem(title: "Next water: --:--", action: nil, keyEquivalent: "")
    private let menuStatsItem = NSMenuItem(title: "Today: 0 breaks · 0 water", action: nil, keyEquivalent: "")
    private let menuHistoryItem = NSMenuItem(title: "Last 7 days", action: nil, keyEquivalent: "")
    private let historyMenu = NSMenu()
    private let menuWaterLogItem = NSMenuItem(title: "Water log", action: nil, keyEquivalent: "")
    private let waterLogMenu = NSMenu()
    private let menuPauseItem = NSMenuItem(title: "Pause for focus", action: nil, keyEquivalent: "")
    private let pauseMenu = NSMenu()
    private let menuProfileItem = NSMenuItem(title: "Focus profile", action: nil, keyEquivalent: "")
    private let profileMenu = NSMenu()
    private let menuMeetingItem = NSMenuItem(title: "In a meeting", action: #selector(toggleMeetingMode), keyEquivalent: "m")
    private let menuAutoSnoozeItem = NSMenuItem(title: "Auto-snooze in meetings", action: #selector(toggleAutoSnoozeMeeting), keyEquivalent: "")
    private let menuMeetingSnoozeItem = NSMenuItem(title: "Meeting snooze duration", action: nil, keyEquivalent: "")
    private let meetingSnoozeMenu = NSMenu()
    private let menuPinItem = NSMenuItem(title: "Keep water reminder until Done", action: #selector(togglePin), keyEquivalent: "")
    private let menuThemeItem = NSMenuItem(title: "Color theme", action: nil, keyEquivalent: "")
    private let themeMenu = NSMenu()
    private let menuCostumeItem = NSMenuItem(title: "Status costume", action: nil, keyEquivalent: "")
    private let costumeMenu = NSMenu()
    private let menuLaunchItem = NSMenuItem(title: "Launch at login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
    private let logTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory) // Menu bar only, no Dock icon
        avatarImage = loadAvatarImage()
        costumeAvatarImages = loadCostumeAvatarImages()
        setupStatusBar()
        setupSleepAndLockObservers()

        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.tick()
        }
        if let t = timer {
            RunLoop.main.add(t, forMode: .common)
        }
        tick()
        syncPanelVisibility(reassertOrder: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        let ws = NSWorkspace.shared.notificationCenter
        workspaceObservers.forEach { ws.removeObserver($0) }
        let dist = DistributedNotificationCenter.default()
        distributedObservers.forEach { dist.removeObserver($0) }
        let nc = NotificationCenter.default
        notificationObservers.forEach { nc.removeObserver($0) }
    }

    private func setupSleepAndLockObservers() {
        let ws = NSWorkspace.shared.notificationCenter
        let dist = DistributedNotificationCenter.default()
        let nc = NotificationCenter.default
        let sleepNames: [Notification.Name] = [
            NSWorkspace.willSleepNotification,
            NSWorkspace.screensDidSleepNotification
        ]
        let wakeNames: [Notification.Name] = [
            NSWorkspace.didWakeNotification,
            NSWorkspace.screensDidWakeNotification
        ]
        for name in sleepNames {
            workspaceObservers.append(ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.handleSystemPause()
            })
        }
        for name in wakeNames {
            workspaceObservers.append(ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.handleSystemResume()
            })
        }
        workspaceObservers.append(ws.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.handleSpaceOrAppChange(forceSpaceReattach: true)
        })
        workspaceObservers.append(ws.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            self?.handleSpaceOrAppChange(forceSpaceReattach: false)
        })
        notificationObservers.append(nc.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            self?.handleSpaceOrAppChange(forceSpaceReattach: true)
        })
        distributedObservers.append(dist.addObserver(forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            self?.handleSystemPause()
        })
        distributedObservers.append(dist.addObserver(forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            self?.handleSystemResume()
        })
    }

    private func handleSystemPause() {
        guard !store.systemSleeping else { return }
        let now = Date()
        sleepBreakRem = (store.pausedUntil != nil) ? store.pauseRemainingBreakSec : max(0, store.breakDeadline.timeIntervalSince(now))
        sleepWaterRem = (store.pausedUntil != nil) ? store.pauseRemainingWaterSec : max(0, store.waterDeadline.timeIntervalSince(now))
        store.systemSleeping = true
        tick()
    }

    private func handleSystemResume() {
        guard store.systemSleeping else { return }
        let now = Date()
        store.systemSleeping = false
        if store.pausedUntil == nil {
            store.breakDeadline = now.addingTimeInterval(sleepBreakRem > 0 ? sleepBreakRem : Double(store.breakIntervalMin * 60))
            store.waterDeadline = now.addingTimeInterval(sleepWaterRem > 0 ? sleepWaterRem : Double(store.waterIntervalMin * 60))
        }
        tick()
    }

    private func avatarSearchDirs() -> [URL] {
        let exeDir = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        var dirs: [URL] = []
        if let resURL = Bundle.main.resourceURL {
            dirs.append(resURL)
        }
        dirs.append(exeDir)
        dirs.append(cwd)
        return dirs
    }

    private func loadAvatarImage() -> NSImage? {
        let names = ["avatar.png", "avatar.webp"]
        for dir in avatarSearchDirs() {
            for name in names {
                let url = dir.appendingPathComponent(name)
                if let img = NSImage(contentsOf: url) {
                    return img
                }
            }
        }
        return nil
    }

    private func loadCostumeAvatarImages() -> [String: NSImage] {
        let costumes = ["vacation", "deep-focus", "stretching", "binging", "meeting", "hydrated", "night-owl", "coffee"]
        let exts = ["png", "webp"]
        let dirs = avatarSearchDirs()
        var found: [String: NSImage] = [:]
        for costume in costumes {
            outer: for dir in dirs {
                for ext in exts {
                    let url = dir.appendingPathComponent("avatar-\(costume).\(ext)")
                    if let img = NSImage(contentsOf: url) {
                        found[costume] = img
                        break outer
                    }
                }
            }
        }
        return found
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

        menuHistoryItem.submenu = historyMenu
        menu.addItem(menuHistoryItem)

        menuWaterLogItem.submenu = waterLogMenu
        menu.addItem(menuWaterLogItem)
        menu.addItem(.separator())

        menuProfileItem.submenu = profileMenu
        menu.addItem(menuProfileItem)
        menuMeetingItem.state = store.meetingMode ? .on : .off
        menu.addItem(menuMeetingItem)
        menuAutoSnoozeItem.state = store.autoSnoozeInMeeting ? .on : .off
        menu.addItem(menuAutoSnoozeItem)
        menuMeetingSnoozeItem.submenu = meetingSnoozeMenu
        menu.addItem(menuMeetingSnoozeItem)
        menuPauseItem.submenu = pauseMenu
        menu.addItem(menuPauseItem)

        menu.addItem(withTitle: "Take break now", action: #selector(breakNow), keyEquivalent: "b")
        menu.addItem(withTitle: "Water now", action: #selector(waterNow), keyEquivalent: "w")
        menu.addItem(withTitle: "Skip next", action: #selector(skipNext), keyEquivalent: "s")
        menu.addItem(withTitle: "Reset timers", action: #selector(resetTimers), keyEquivalent: "r")
        menu.addItem(.separator())

        menuThemeItem.submenu = themeMenu
        menu.addItem(menuThemeItem)
        menuCostumeItem.submenu = costumeMenu
        menu.addItem(menuCostumeItem)
        menuPinItem.state = store.pinUntilDone ? .on : .off
        menu.addItem(menuPinItem)
        syncLaunchAtLoginMenuItem()
        menu.addItem(menuLaunchItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        menu.addItem(withTitle: "Quit Pause", action: #selector(quitApp), keyEquivalent: "q")

        for item in menu.items where item.action != nil {
            item.target = self
        }
        rebuildProfileMenu()
        rebuildMeetingSnoozeMenu()
        rebuildThemeMenu()
        rebuildCostumeMenu()
        rebuildPauseMenu()
        rebuildHistoryMenu()
        rebuildWaterLogMenu()
        statusItem.menu = menu
    }

    private func rebuildProfileMenu() {
        profileMenu.removeAllItems()
        for preset in PauseStore.focusProfiles {
            guard let cfg = store.effectiveConfig(for: preset.id) else { continue }
            let item = NSMenuItem(title: "\(cfg.title) (\(cfg.breakIntervalMin)m / \(cfg.waterIntervalMin)m)", action: #selector(selectProfile(_:)), keyEquivalent: "")
            item.representedObject = cfg.id
            item.target = self
            item.state = store.focusProfile == cfg.id ? .on : .off
            profileMenu.addItem(item)
        }
        let activeName = PauseStore.focusProfiles.first(where: { $0.id == store.focusProfile })?.title ?? "Custom"
        menuProfileItem.title = "Focus profile: \(activeName)"
    }

    @objc private func selectProfile(_ sender: NSMenuItem) {
        guard let profileId = sender.representedObject as? String else { return }
        store.applyFocusProfile(profileId)
        menuAutoSnoozeItem.state = store.autoSnoozeInMeeting ? .on : .off
        rebuildProfileMenu()
        rebuildMeetingSnoozeMenu()
        tick()
    }

    private func rebuildMeetingSnoozeMenu() {
        meetingSnoozeMenu.removeAllItems()
        for mins in PauseStore.meetingSnoozeChoices {
            let item = NSMenuItem(title: "\(mins) minutes", action: #selector(selectMeetingSnooze(_:)), keyEquivalent: "")
            item.tag = mins
            item.target = self
            item.state = store.meetingSnoozeMin == mins ? .on : .off
            meetingSnoozeMenu.addItem(item)
        }
        menuMeetingSnoozeItem.title = "Meeting snooze: \(store.meetingSnoozeMin)m"
    }

    @objc private func selectMeetingSnooze(_ sender: NSMenuItem) {
        store.saveMeetingSnoozeOverride(sender.tag)
        rebuildMeetingSnoozeMenu()
    }

    @objc private func toggleMeetingMode() {
        store.meetingMode.toggle()
        menuMeetingItem.state = store.meetingMode ? .on : .off
        tick()
    }

    @objc private func toggleAutoSnoozeMeeting() {
        store.autoSnoozeInMeeting.toggle()
        menuAutoSnoozeItem.state = store.autoSnoozeInMeeting ? .on : .off
    }

    private func rebuildThemeMenu() {
        themeMenu.removeAllItems()
        for option in PauseStore.themeOptions {
            let item = NSMenuItem(title: option.title, action: #selector(selectTheme(_:)), keyEquivalent: "")
            item.representedObject = option.id
            item.target = self
            item.state = store.colorTheme == option.id ? .on : .off
            themeMenu.addItem(item)
        }
    }

    @objc private func selectTheme(_ sender: NSMenuItem) {
        guard let themeId = sender.representedObject as? String else { return }
        store.colorTheme = themeId
        rebuildThemeMenu()
    }

    private func rebuildCostumeMenu() {
        costumeMenu.removeAllItems()
        for option in PauseStore.costumeOptions {
            let item = NSMenuItem(title: option.title, action: #selector(selectCostume(_:)), keyEquivalent: "")
            item.representedObject = option.id
            item.target = self
            item.state = store.statusCostume == option.id ? .on : .off
            costumeMenu.addItem(item)
        }
    }

    @objc private func selectCostume(_ sender: NSMenuItem) {
        guard let costumeId = sender.representedObject as? String else { return }
        store.statusCostume = costumeId
        rebuildCostumeMenu()
    }

    private func syncLaunchAtLoginMenuItem() {
        if #available(macOS 13.0, *) {
            menuLaunchItem.isEnabled = true
            menuLaunchItem.title = "Launch at login"
            menuLaunchItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        } else {
            menuLaunchItem.isEnabled = false
            menuLaunchItem.title = "Launch at login (requires macOS 13+)"
            menuLaunchItem.state = .off
        }
    }

    private func rebuildPauseMenu() {
        pauseMenu.removeAllItems()
        let p30 = NSMenuItem(title: "30 minutes", action: #selector(pause30m), keyEquivalent: "")
        let p60 = NSMenuItem(title: "1 hour", action: #selector(pause60m), keyEquivalent: "")
        let p120 = NSMenuItem(title: "2 hours", action: #selector(pause120m), keyEquivalent: "")
        [p30, p60, p120].forEach {
            $0.target = self
            pauseMenu.addItem($0)
        }
        if store.pausedUntil != nil {
            pauseMenu.addItem(.separator())
            let resume = NSMenuItem(title: "Resume timers", action: #selector(resumeNow), keyEquivalent: "")
            resume.target = self
            pauseMenu.addItem(resume)
        }
    }

    private func rebuildHistoryMenu() {
        historyMenu.removeAllItems()
        let cal = Calendar.current
        let today = Date()
        let dayFmt = DateFormatter()
        dayFmt.dateFormat = "EEE"
        let completed = Set(store.completedDays)
        for offset in (-6...0).reversed() {
            guard let date = cal.date(byAdding: .day, value: offset, to: today) else { continue }
            let key = PauseStore.makeDayKey(for: date)
            let entry = offset == 0 ? ["b": store.breaksToday, "w": store.waterToday] : (store.dailyHistory[key] ?? ["b": 0, "w": 0])
            let b = entry["b"] ?? 0
            let w = entry["w"] ?? 0
            let label = offset == 0 ? "Today" : dayFmt.string(from: date)
            let mark = completed.contains(key) ? " ✓" : ""
            let row = NSMenuItem(title: "\(label): \(b)/\(store.dailyBreakGoal) breaks · \(w)/\(store.dailyWaterGoal) water\(mark)", action: nil, keyEquivalent: "")
            row.isEnabled = false
            historyMenu.addItem(row)
        }
    }

    private func rebuildWaterLogMenu() {
        waterLogMenu.removeAllItems()
        let logItem = NSMenuItem(title: "Log glass now", action: #selector(logGlassFromMenu), keyEquivalent: "")
        logItem.target = self
        waterLogMenu.addItem(logItem)

        if !store.waterLog.isEmpty {
            let undoItem = NSMenuItem(title: "Undo last glass", action: #selector(undoLastWater), keyEquivalent: "")
            undoItem.target = self
            waterLogMenu.addItem(undoItem)
        }
        waterLogMenu.addItem(.separator())

        let recent = Array(store.waterLog.suffix(12).reversed())
        let untimed = max(0, store.waterToday - store.waterLog.count)
        if recent.isEmpty && untimed == 0 {
            let empty = NSMenuItem(title: "No water logged yet today", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            waterLogMenu.addItem(empty)
            return
        }
        for (idx, ts) in recent.enumerated() {
            let num = store.waterToday - idx
            let timeStr = logTimeFormatter.string(from: Date(timeIntervalSince1970: ts))
            let row = NSMenuItem(title: "Glass #\(num) · \(timeStr)", action: nil, keyEquivalent: "")
            row.isEnabled = false
            waterLogMenu.addItem(row)
        }
        if untimed > 0 {
            let note = NSMenuItem(title: "+\(untimed) earlier (time not recorded)", action: nil, keyEquivalent: "")
            note.isEnabled = false
            waterLogMenu.addItem(note)
        }
    }

    private func formatClock(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(ceil(seconds)))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    private func tick() {
        let prevWaterCount = store.waterToday
        let prevBreakCount = store.breaksToday
        store.checkDayRollover()
        if store.waterToday != prevWaterCount || store.breaksToday != prevBreakCount {
            rebuildWaterLogMenu()
            rebuildHistoryMenu()
        }
        let now = Date()

        if let until = store.pausedUntil, now >= until {
            store.resumeFromPause()
            rebuildPauseMenu()
        }
        let paused = store.isPaused

        // Update active reminder countdown (eye breaks always wait for Done or Snooze 5m)
        if let mode = store.activeMode {
            if mode == .eyeBreak {
                if !store.pinUntilDone && store.remainingOverlaySec > 0, let target = activeEndTime {
                    let remSec = max(0, target.timeIntervalSince(now))
                    let left = max(0, Int(ceil(remSec)))
                    store.remainingOverlaySec = left
                    if left == 0 {
                        store.message = "Break complete"
                        activeEndTime = nil
                    }
                }
            } else if !store.pinUntilDone && !store.waterDraining {
                if store.remainingOverlaySec > 0, let target = activeEndTime {
                    let remSec = max(0, target.timeIntervalSince(now))
                    let left = max(0, Int(ceil(remSec)))
                    store.remainingOverlaySec = left
                    store.waterCupLevel = max(0, min(1, remSec / 15.0))
                    if left == 0 {
                        dismissWater(logged: false, snooze: false)
                    }
                }
            }
        } else if !paused {
            if now >= store.breakDeadline {
                if store.meetingMode && store.autoSnoozeInMeeting {
                    store.breakDeadline = now.addingTimeInterval(Double(store.meetingSnoozeMin * 60))
                } else {
                    showBreakPeek()
                }
            } else if now >= store.waterDeadline {
                if store.meetingMode && store.autoSnoozeInMeeting {
                    store.waterDeadline = now.addingTimeInterval(Double(store.meetingSnoozeMin * 60))
                } else {
                    showWaterPeek()
                }
            }
        }

        let bRem = store.systemSleeping
            ? sleepBreakRem
            : (store.pausedUntil != nil ? store.pauseRemainingBreakSec : max(0, store.breakDeadline.timeIntervalSince(now)))
        let wRem = store.systemSleeping
            ? sleepWaterRem
            : (store.pausedUntil != nil ? store.pauseRemainingWaterSec : max(0, store.waterDeadline.timeIntervalSince(now)))

        if paused {
            if let until = store.pausedUntil {
                let left = formatClock(until.timeIntervalSince(now))
                menuBreakItem.title = "Paused · \(left) left"
                menuWaterItem.title = "Timers resume automatically"
                menuPauseItem.title = "Paused (\(left) left)"
            } else {
                menuBreakItem.title = "Paused (screen sleeping/locked)"
                menuWaterItem.title = "Resumes when unlocked"
                menuPauseItem.title = "Pause for focus"
            }
        } else {
            menuPauseItem.title = "Pause for focus"
            menuBreakItem.title = store.activeMode == .eyeBreak
                ? "Eye break: waiting for Done"
                : "Next eye break: \(formatClock(bRem))\(store.meetingMode ? " (meeting)" : "")"
            menuWaterItem.title = "Next water: \(formatClock(wRem))"
        }
        let streak = store.currentStreak()
        menuStatsItem.title = "Streak: \(streak)d · Today: \(store.breaksToday)/\(store.dailyBreakGoal) breaks · \(store.waterToday)/\(store.dailyWaterGoal) water"

        if let button = statusItem.button {
            if paused {
                button.title = " Paused"
            } else {
                button.title = store.activeMode == nil ? " \(formatClock(min(bRem, wRem)))" : " •"
            }
        }

        syncPanelVisibility()
    }

    private var activeEndTime: Date? = nil
    private var spaceReassertWorkItem: DispatchWorkItem? = nil
    private var spaceReassertLateWorkItem: DispatchWorkItem? = nil

    private func handleSpaceOrAppChange(forceSpaceReattach: Bool) {
        guard store.activeMode != nil || store.celebrating else { return }
        if forceSpaceReattach, let p = panel {
            // Cycle orderOut -> orderFrontRegardless so WindowServer attaches the panel onto newly entered Full-Screen Spaces
            p.orderOut(nil)
        }
        syncPanelVisibility(reassertOrder: true)

        spaceReassertWorkItem?.cancel()
        spaceReassertLateWorkItem?.cancel()
        let first = DispatchWorkItem { [weak self] in
            guard let self = self, self.store.activeMode != nil || self.store.celebrating else { return }
            self.syncPanelVisibility(reassertOrder: true)
        }
        let late = DispatchWorkItem { [weak self] in
            guard let self = self, self.store.activeMode != nil || self.store.celebrating else { return }
            self.syncPanelVisibility(reassertOrder: true)
        }
        spaceReassertWorkItem = first
        spaceReassertLateWorkItem = late
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: first)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65, execute: late)
    }

    private func activeDisplayScreen() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        if let exact = NSScreen.screens.first(where: {
            mouse.x >= $0.frame.minX && mouse.x <= $0.frame.maxX &&
            mouse.y >= $0.frame.minY && mouse.y <= $0.frame.maxY
        }) {
            return exact
        }
        return NSScreen.screens.min(by: { a, b in
            let dxA = mouse.x - min(max(mouse.x, a.frame.minX), a.frame.maxX)
            let dyA = mouse.y - min(max(mouse.y, a.frame.minY), a.frame.maxY)
            let dxB = mouse.x - min(max(mouse.x, b.frame.minX), b.frame.maxX)
            let dyB = mouse.y - min(max(mouse.y, b.frame.minY), b.frame.maxY)
            return (dxA * dxA + dyA * dyA) < (dxB * dxB + dyB * dyB)
        }) ?? NSScreen.main ?? NSScreen.screens.first
    }

    private func syncPanelVisibility(reassertOrder: Bool = false) {
        let shouldShow = store.activeMode != nil || store.celebrating
        guard shouldShow else {
            if panel != nil || hostingView != nil {
                hidePanel()
            }
            return
        }
        showPanel(reassertOrder: reassertOrder)
    }

    private func showPanel(reassertOrder: Bool = false) {
        guard let screen = activeDisplayScreen() else { return }
        let width: CGFloat = 404
        let height: CGFloat = 248
        let vf = screen.visibleFrame
        let rect = NSRect(
            x: vf.maxX - width,
            y: vf.minY,
            width: width,
            height: height
        )

        if panel == nil {
            panel = PeekPanel(contentRect: rect)
        }
        if hostingView == nil {
            let view = AvatarPeekView(
                store: store,
                avatarImage: avatarImage,
                costumeImages: costumeAvatarImages,
                onDoneBreak: { [weak self] in self?.finishBreak(counted: true) },
                onSnoozeBreak: { [weak self] in self?.snoozeBreak() },
                onDrinkWater: { [weak self] in self?.dismissWater(logged: true, snooze: false) },
                onSnoozeWater: { [weak self] in self?.dismissWater(logged: false, snooze: true) }
            )
            let hv = NSHostingView(rootView: view)
            hostingView = hv
            panel?.contentView = hv
        }
        if let p = panel {
            if p.frame != rect {
                p.setFrame(rect, display: true)
            }
            if reassertOrder || !p.isVisible {
                p.ensureAboveAllWindows()
            }
        }
    }

    private func hidePanel() {
        spaceReassertWorkItem?.cancel()
        spaceReassertWorkItem = nil
        spaceReassertLateWorkItem?.cancel()
        spaceReassertLateWorkItem = nil
        if let p = panel {
            p.orderOut(nil)
            p.contentView = nil
            p.close()
        }
        panel = nil
        hostingView = nil
        activeEndTime = nil
    }

    private func showBreakPeek() {
        if store.pausedUntil != nil {
            store.resumeFromPause()
            rebuildPauseMenu()
        }
        if store.activeMode == .water {
            queuedWater = true
        }
        store.activeMode = .eyeBreak
        store.remainingOverlaySec = store.breakDurationSec
        store.message = store.nextBreakPrompt()
        activeEndTime = store.pinUntilDone ? nil : Date().addingTimeInterval(Double(store.breakDurationSec))
        syncPanelVisibility(reassertOrder: true)
    }

    private func snoozeBreak() {
        if !store.meetingMode {
            store.skipsToday += 1
            store.saveCounts()
        }
        store.activeMode = nil
        store.breakDeadline = Date().addingTimeInterval(Double(store.activeBreakSnoozeMin() * 60))
        activeEndTime = nil
        syncPanelVisibility(reassertOrder: true)
        tick()
    }

    private func showWaterPeek() {
        if store.pausedUntil != nil {
            store.resumeFromPause()
            rebuildPauseMenu()
        }
        if store.activeMode == .eyeBreak {
            queuedWater = true
            return
        }
        store.activeMode = .water
        store.remainingOverlaySec = 15
        store.waterCupLevel = 1.0
        store.waterDraining = false
        store.message = "Drink water"
        activeEndTime = store.pinUntilDone ? nil : Date().addingTimeInterval(15)
        syncPanelVisibility(reassertOrder: true)
    }

    private var celebrationWorkItem: DispatchWorkItem? = nil

    private func showCelebration() {
        celebrationWorkItem?.cancel()
        store.activeMode = nil
        store.celebrating = true
        store.message = "Goals met! \(store.currentStreak())-day streak."
        syncPanelVisibility(reassertOrder: true)
        let item = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.store.celebrating = false
            self.syncPanelVisibility()
        }
        celebrationWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.85, execute: item)
    }

    private func finishBreak(counted: Bool) {
        var newlyHit = false
        if counted {
            store.breaksToday += 1
            store.resetFocusSession()
            newlyHit = store.syncTodayGoalCompletion()
            store.saveCounts()
            rebuildHistoryMenu()
        }
        store.activeMode = nil
        activeEndTime = nil
        store.breakDeadline = Date().addingTimeInterval(Double(store.breakIntervalMin * 60))
        if queuedWater {
            queuedWater = false
            if newlyHit { showCelebration() } else { syncPanelVisibility() }
            DispatchQueue.main.asyncAfter(deadline: .now() + (newlyHit ? 1.5 : 0.35)) { [weak self] in
                self?.showWaterPeek()
            }
        } else if newlyHit {
            showCelebration()
        } else {
            syncPanelVisibility()
        }
    }

    private func dismissWater(logged: Bool, snooze: Bool) {
        if logged {
            guard !store.waterDraining else { return }
            store.waterDraining = true
            store.waterCupLevel = 0.0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) { [weak self] in
                guard let self = self else { return }
                let newlyHit = self.store.logWaterDrink()
                self.store.waterDraining = false
                self.store.waterCupLevel = 1.0
                self.store.activeMode = nil
                self.activeEndTime = nil
                self.rebuildWaterLogMenu()
                self.rebuildHistoryMenu()
                if newlyHit {
                    self.showCelebration()
                } else {
                    self.syncPanelVisibility()
                }
                self.tick()
            }
            return
        }
        store.waterDraining = false
        store.waterCupLevel = 1.0
        store.activeMode = nil
        activeEndTime = nil
        store.waterDeadline = Date().addingTimeInterval(Double((snooze ? store.activeWaterSnoozeMin() : store.waterIntervalMin) * 60))
        syncPanelVisibility()
    }

    @objc private func pause30m() { pauseFor(30) }
    @objc private func pause60m() { pauseFor(60) }
    @objc private func pause120m() { pauseFor(120) }

    private func pauseFor(_ minutes: Int) {
        celebrationWorkItem?.cancel()
        celebrationWorkItem = nil
        store.celebrating = false
        store.activeMode = nil
        store.waterDraining = false
        store.waterCupLevel = 1.0
        hidePanel()
        store.pauseForMinutes(minutes)
        rebuildPauseMenu()
        tick()
    }

    @objc private func resumeNow() {
        store.resumeFromPause()
        rebuildPauseMenu()
        tick()
        syncPanelVisibility(reassertOrder: true)
    }

    @objc private func breakNow() { showBreakPeek() }
    @objc private func waterNow() { showWaterPeek() }
    @objc private func logGlassFromMenu() {
        store.logWaterDrink()
        rebuildWaterLogMenu()
        rebuildHistoryMenu()
        tick()
    }
    @objc private func undoLastWater() {
        store.undoLastWater()
        rebuildWaterLogMenu()
        rebuildHistoryMenu()
        tick()
    }

    @objc private func skipNext() {
        if store.pausedUntil != nil {
            store.resumeFromPause()
            rebuildPauseMenu()
        }
        store.skipsToday += 1
        store.saveCounts()
        if store.breakDeadline <= store.waterDeadline {
            store.breakDeadline = Date().addingTimeInterval(Double(store.breakIntervalMin * 60))
        } else {
            store.waterDeadline = Date().addingTimeInterval(Double(store.waterIntervalMin * 60))
        }
        tick()
    }

    @objc private func resetTimers() {
        let now = Date()
        store.pausedUntil = nil
        store.pauseRemainingBreakSec = 0
        store.pauseRemainingWaterSec = 0
        store.savePauseState()
        store.breakDeadline = now.addingTimeInterval(Double(store.breakIntervalMin * 60))
        store.waterDeadline = now.addingTimeInterval(Double(store.waterIntervalMin * 60))
        store.resetFocusSession()
        store.activeMode = nil
        store.celebrating = false
        queuedWater = false
        activeEndTime = nil
        rebuildPauseMenu()
        tick()
        syncPanelVisibility(reassertOrder: true)
    }

    @objc private func togglePin() {
        store.pinUntilDone.toggle()
        menuPinItem.state = store.pinUntilDone ? .on : .off
    }

    @objc private func toggleLaunchAtLogin() {
        if #available(macOS 13.0, *) {
            do {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                } else {
                    try SMAppService.mainApp.register()
                }
            } catch {
                NSLog("Pause: failed to update launch-at-login setting: \(error.localizedDescription)")
            }
            syncLaunchAtLoginMenuItem()
        }
    }

    private func isLaunchAtLoginSupported() -> Bool {
        if #available(macOS 13.0, *) {
            return true
        }
        return false
    }

    private func isLaunchAtLoginEnabled() -> Bool {
        if #available(macOS 13.0, *) {
            return SMAppService.mainApp.status == .enabled
        }
        return false
    }

    private func syncMenusFromSettings() {
        menuMeetingItem.state = store.meetingMode ? .on : .off
        menuAutoSnoozeItem.state = store.autoSnoozeInMeeting ? .on : .off
        menuPinItem.state = store.pinUntilDone ? .on : .off
        rebuildProfileMenu()
        rebuildMeetingSnoozeMenu()
        rebuildThemeMenu()
        rebuildCostumeMenu()
        rebuildHistoryMenu()
        syncLaunchAtLoginMenuItem()
        tick()
    }

    private func makeSettingsView() -> SettingsView {
        SettingsView(
            store: store,
            avatarImage: avatarImage,
            costumeImages: costumeAvatarImages,
            launchAtLoginSupported: isLaunchAtLoginSupported(),
            launchAtLoginEnabled: isLaunchAtLoginEnabled(),
            onSyncMenus: { [weak self] in self?.syncMenusFromSettings() },
            onSelectProfile: { [weak self] profileId in
                guard let self = self else { return }
                self.store.applyFocusProfile(profileId)
                self.syncMenusFromSettings()
            },
            onToggleLaunchAtLogin: { [weak self] in
                guard let self = self else { return false }
                self.toggleLaunchAtLogin()
                return self.isLaunchAtLoginEnabled()
            },
            onPreviewAvatar: { [weak self] in self?.showBreakPeek() },
            onClose: { [weak self] in self?.settingsWindow?.close() }
        )
    }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 456, height: 610),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            win.title = "Pause Settings"
            win.isReleasedWhenClosed = false
            win.center()
            settingsWindow = win
        }
        settingsWindow?.contentView = NSHostingView(rootView: makeSettingsView())
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
