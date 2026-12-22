import ActivityKit
import AlarmKit
import AppIntents
import SwiftUI

struct RaqsMeta: AlarmMetadata {}

extension Notification.Name { static let missionPending = Notification.Name("missionPending") }

/// Runs when the alarm is stopped or "Boshlash" is tapped: both open the app on the task.
struct OpenMissionIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Topshiriqni boshlash"
    static var openAppWhenRun = true
    init() {}
    func perform() async throws -> some IntentResult {
        Disk.pending = true
        await MainActor.run { NotificationCenter.default.post(name: .missionPending, object: nil) }
        return .result()
    }
}

/// Used by a Shortcuts automation ("when Instagram, Telegram… is opened"):
/// does nothing on a normal day, and brings this app forward while a task is unfinished.
struct GuardIntent: AppIntent {
    static var title: LocalizedStringResource = "Topshiriqni tekshirish"
    static var description = IntentDescription("Budilnik topshirig‘i tugamagan bo‘lsa, Raqs budilnigini ochadi.")
    static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }
    init() {}
    func perform() async throws -> some IntentResult {
        if Alarms.ringing { Disk.pending = true }
        guard Disk.pending else { return .result() }
        try await continueInForeground(alwaysConfirm: false)
        await MainActor.run { NotificationCenter.default.post(name: .missionPending, object: nil) }
        return .result()
    }
}

enum Alarms {
    static let sound = "qongiroq.wav"

    static func allowed() async -> Bool {
        let m = AlarmManager.shared
        if m.authorizationState == .authorized { return true }
        return (try? await m.requestAuthorization()) == .authorized
    }

    static func next(_ s: Settings, after now: Date = .now) -> Date {
        let cal = Calendar.current
        let days = s.days.isEmpty ? Set(1...7) : s.days
        let dates = days.compactMap {
            cal.nextDate(after: now, matching: DateComponents(hour: s.hour, minute: s.minute, second: 0, weekday: $0), matchingPolicy: .nextTime)
        }
        return dates.min() ?? now.addingTimeInterval(86_400)
    }

    /// The main alarm, plus five repeats two minutes apart in case the task is skipped.
    static func schedule(_ s: Settings) async throws {
        cancelAll()
        guard s.on else { return }
        let first = next(s)
        let id = UUID()
        let plan: Alarm.Schedule = s.days.isEmpty
            ? .fixed(first)
            : .relative(.init(time: .init(hour: s.hour, minute: s.minute), repeats: .weekly(s.days.sorted().map(weekday))))
        Disk.mainID = id
        _ = try await AlarmManager.shared.schedule(id: id, configuration: config(plan, s))
        await backups(from: first, s)
    }

    static func backups(from start: Date, _ s: Settings) async {
        cancelBackups()
        var ids: [UUID] = []
        for i in 1...5 {
            let id = UUID()
            let when = start.addingTimeInterval(Double(i) * 120)
            if (try? await AlarmManager.shared.schedule(id: id, configuration: config(.fixed(when), s))) != nil { ids.append(id) }
        }
        Disk.backupIDs = ids
    }

    static func cancelBackups() {
        Disk.backupIDs.forEach { try? AlarmManager.shared.cancel(id: $0) }
        Disk.backupIDs = []
    }

    static func cancelAll() {
        for a in (try? AlarmManager.shared.alarms) ?? [] { try? AlarmManager.shared.cancel(id: a.id) }
        Disk.backupIDs = []
        Disk.mainID = nil
    }

    static var ringing: Bool { ((try? AlarmManager.shared.alarms) ?? []).contains { $0.state == .alerting } }

    static func silence() {
        for a in (try? AlarmManager.shared.alarms) ?? [] where a.state == .alerting { try? AlarmManager.shared.stop(id: a.id) }
    }

    private static func config(_ plan: Alarm.Schedule, _ s: Settings) -> AlarmManager.AlarmConfiguration<RaqsMeta> {
        let alert = AlarmPresentation.Alert(
            title: "Turing! Topshiriq kutmoqda",
            stopButton: AlarmButton(text: "To‘xtatish", textColor: .white, systemImageName: "stop.fill"),
            secondaryButton: AlarmButton(text: "Boshlash", textColor: .black, systemImageName: "figure.dance"),
            secondaryButtonBehavior: .custom)
        let look = AlarmAttributes<RaqsMeta>(presentation: AlarmPresentation(alert: alert), metadata: RaqsMeta(), tintColor: Color.sun)
        return AlarmManager.AlarmConfiguration(
            countdownDuration: nil, schedule: plan, attributes: look,
            stopIntent: OpenMissionIntent(), secondaryIntent: OpenMissionIntent(), sound: .named(sound))
    }

    private static func weekday(_ n: Int) -> Locale.Weekday {
        let all: [Locale.Weekday] = [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday]
        return all[n - 1]
    }
}
