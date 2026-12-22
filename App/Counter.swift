import CoreGraphics
import Foundation

enum Joint: Int, CaseIterable { case lShoulder, rShoulder, lElbow, rElbow, lWrist, rWrist, lHip, rHip, lKnee, rKnee, lAnkle, rAnkle }
typealias Body = [Joint: CGPoint]   // pixels, y grows downward

/// Turns body positions into progress: seconds of dancing, or full repetitions.
struct Counter {
    let mission: Mission
    var done = 0.0
    var hint = "Kameraga ko‘rining"
    var level = 0.0
    private var prev: Body?, prevT = 0.0, energy = 0.0, down = false

    init(_ m: Mission) { mission = m }

    mutating func feed(_ b: Body?, at t: Double) {
        guard let b, b.count >= 4 else { prev = nil; level = 0; hint = "Uzoqroq turing, gavdangiz ko‘rinsin"; return }
        mission == .dance ? dance(b, t) : reps(b)
    }

    private mutating func dance(_ b: Body, _ t: Double) {
        defer { prev = b; prevT = t }
        guard let p = prev, t > prevT, let size = torso(b) else { return }
        let dt = min(0.3, t - prevT)
        let v = b.compactMap { j, q in p[j].map { hypot(q.x - $0.x, q.y - $0.y) / size / (t - prevT) } }.sorted(by: >).prefix(4)
        let e = v.count == 4 ? v.reduce(0, +) / 4 : 0
        energy += (Double(e) - energy) * min(1, dt * 5)
        level = min(1, energy / 1.2)
        if energy > 0.6 { done += dt; hint = "Zo‘r, davom eting!" } else { hint = "Ko‘proq qimirlang!" }
    }

    private mutating func reps(_ b: Body) {
        let sides: [(Joint, Joint, Joint)] = mission == .squat
            ? [(.lHip, .lKnee, .lAnkle), (.rHip, .rKnee, .rAnkle)]
            : [(.lShoulder, .lElbow, .lWrist), (.rShoulder, .rElbow, .rWrist)]
        let angles = sides.compactMap { s -> Double? in
            guard let a = b[s.0], let m = b[s.1], let c = b[s.2] else { return nil }
            if mission == .push && c.y < a.y { return nil }
            return angle(a, m, c)
        }
        guard !angles.isEmpty else { level = 0; hint = mission == .push ? "Qo‘llaringizni yerga tirang" : "Oyoqlaringiz ham ko‘rinsin"; return }
        let a = angles.reduce(0, +) / Double(angles.count)
        level = max(0, min(1, (160 - a) / 60))
        if a < 105 { down = true } else if a > 150 && down { down = false; done += 1 }
        hint = down ? "Endi ko‘tariling!" : "Pastga tushing!"
    }

    private func torso(_ b: Body) -> CGFloat? {
        for (s, h) in [(Joint.lShoulder, Joint.lHip), (.rShoulder, .rHip)] {
            if let x = b[s], let y = b[h] { return max(60, hypot(x.x - y.x, x.y - y.y)) }
        }
        if let l = b[.lShoulder], let r = b[.rShoulder] { return max(60, hypot(l.x - r.x, l.y - r.y) * 1.4) }
        return nil
    }

    private func angle(_ a: CGPoint, _ m: CGPoint, _ c: CGPoint) -> Double {
        let q = abs(atan2(a.y - m.y, a.x - m.x) - atan2(c.y - m.y, c.x - m.x)) * 180 / .pi
        return Double(q > 180 ? 360 - q : q)
    }
}
