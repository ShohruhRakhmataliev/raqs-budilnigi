import SwiftUI

extension Color {
    static let sun = Color(red: 1, green: 0.765, blue: 0.157)
    static let ink = Color(red: 0.19, green: 0.063, blue: 0.059)
    static let brick = Color(red: 0.886, green: 0.188, blue: 0.29)
    static let cream = Color(red: 1, green: 0.953, blue: 0.824)
    static let night = Color(red: 0.07, green: 0.024, blue: 0.031)
}

struct Big: ButtonStyle {
    var color: Color
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(.title3, design: .rounded).bold()).foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 60)
            .background(color.opacity(c.isPressed ? 0.7 : 1), in: .capsule)
    }
}

struct Pill: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.subheadline).foregroundStyle(.white).padding(.horizontal, 18).padding(.vertical, 12).background(.black.opacity(0.5), in: .capsule)
    }
}

@main
struct RaqsApp: App {
    var body: some Scene { WindowGroup { RootView().preferredColorScheme(.light).tint(.brick) } }
}

struct RootView: View {
    @Environment(\.scenePhase) private var phase
    @State private var s = Disk.settings
    @State private var wakes = Disk.wakes
    @State private var mission: Run?
    @State private var note = ""
    @State private var failed = false
    @State private var job: Task<Void, Never>?
    @State private var queue: Task<Void, Never>?
    enum Run: String, Identifiable { case real, test; var id: String { rawValue } }

    var body: some View {
        HomeView(s: $s, wakes: wakes, note: note) { mission = .test }
            .onChange(of: s) { old, new in
                Disk.settings = new
                guard old.on || new.on else { return }
                // Wait until the wheel settles, so only the last choice is scheduled.
                job?.cancel()
                job = Task { try? await Task.sleep(for: .milliseconds(500)); if !Task.isCancelled { inOrder { await apply(new) } } }
            }
            .onChange(of: phase) { if phase == .active { check() } else if phase == .background { left() } }
            .onReceive(NotificationCenter.default.publisher(for: .missionPending)) { _ in check() }
            .onAppear(perform: check)
            .fullScreenCover(item: $mission) { run in
                MissionView(settings: s, test: run == .test) { ok in done(run, ok) }
            }
    }

    /// Opens the task if an alarm rang and it has not been finished yet.
    private func check() {
        if Alarms.ringing { Disk.pending = true }
        guard Disk.pending else { return }
        Alarms.silence()
        if mission != .real { mission = .real }
        let now = s
        inOrder { await Alarms.backups(from: .now.addingTimeInterval(60), now) }
    }

    /// Left the app with the task unfinished: ring again in 20 seconds.
    private func left() {
        guard mission == .real, Disk.pending else { return }
        let now = s
        let id = UIApplication.shared.beginBackgroundTask()
        inOrder {
            await Alarms.backups(from: .now.addingTimeInterval(-100), now)
            UIApplication.shared.endBackgroundTask(id)
        }
    }

    /// Alarm changes run one after another, so an older one can't undo a newer one.
    private func inOrder(_ work: @escaping @MainActor () async -> Void) {
        let before = queue
        queue = Task { @MainActor in await before?.value; await work() }
    }

    private func done(_ run: Run, _ ok: Bool) {
        mission = nil
        guard run == .real else { return }
        Disk.pending = false
        if ok { wakes.append(Wake(date: .now)); Disk.wakes = wakes }
        inOrder {
            Alarms.cancelBackups()
            if s.days.isEmpty { s.on = false } else { await apply(s) }
        }
    }

    private func apply(_ new: Settings) async {
        guard new.on else { Alarms.cancelAll(); if !failed { note = "" }; failed = false; return }
        guard await Alarms.allowed() else { note = "Budilnikka ruxsat yo‘q: Sozlamalar → Raqs budilnigi"; failed = true; s.on = false; return }
        do {
            try await Alarms.schedule(new)
            note = "Jiringlaydi: " + Alarms.next(new).formatted(.dateTime.day().month().hour().minute())
        } catch { note = "Budilnik qo‘yilmadi: \(error.localizedDescription)"; failed = true; s.on = false }
    }
}
