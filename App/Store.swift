import Foundation

enum Mission: String, CaseIterable, Codable, Identifiable {
    case dance, squat, push
    var id: String { rawValue }
    var name: String { self == .dance ? "Raqs" : self == .squat ? "O‘tirib-turish" : "Otjimaniya" }
    var unit: String { self == .dance ? "soniya" : "marta" }
    var amounts: [Int] { self == .dance ? [10, 20, 30, 60] : [5, 10, 15, 20] }
}

struct Settings: Codable, Equatable {
    var hour = 6, minute = 30
    var days: Set<Int> = []          // Calendar weekday, 1 = Sunday. Empty = once
    var mission = Mission.dance
    var amount = 10
    var on = false
}

struct Wake: Codable { var date: Date }

/// Everything is kept on the phone, in UserDefaults.
enum Disk {
    private static let d = UserDefaults.standard
    static var settings: Settings {
        get { load("settings") ?? Settings() }
        set { save(newValue, "settings") }
    }
    static var wakes: [Wake] {
        get { load("wakes") ?? [] }
        set { save(Array(newValue.suffix(400)), "wakes") }
    }
    /// Set when the alarm is stopped, cleared only when the task is finished.
    /// It lapses after an hour, so a fault can never keep other apps closed for good.
    static var pending: Bool {
        get {
            guard d.bool(forKey: "pending") else { return false }
            guard let since = d.object(forKey: "pendingSince") as? Date else { d.set(Date.now, forKey: "pendingSince"); return true }
            if Date.now.timeIntervalSince(since) < 3600 { return true }
            pending = false
            return false
        }
        set {
            if !newValue { d.removeObject(forKey: "pendingSince") } else if d.object(forKey: "pendingSince") == nil { d.set(Date.now, forKey: "pendingSince") }
            d.set(newValue, forKey: "pending")
        }
    }
    static var mainID: UUID? {
        get { d.string(forKey: "main").flatMap(UUID.init) }
        set { d.set(newValue?.uuidString, forKey: "main") }
    }
    static var backupIDs: [UUID] {
        get { (d.stringArray(forKey: "backups") ?? []).compactMap(UUID.init) }
        set { d.set(newValue.map(\.uuidString), forKey: "backups") }
    }
    private static func load<T: Decodable>(_ k: String) -> T? {
        d.data(forKey: k).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }
    private static func save<T: Encodable>(_ v: T, _ k: String) {
        d.set(try? JSONEncoder().encode(v), forKey: k)
    }
}
