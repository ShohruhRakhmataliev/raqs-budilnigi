import AVFoundation
import SwiftUI

struct MissionView: View {
    let settings: Settings
    let test: Bool
    let finish: (Bool) -> Void          // true = the task was done
    @StateObject private var cam: Camera
    @State private var player: AVAudioPlayer?
    @State private var taps = 0
    @State private var ended = false
    @State private var success = false
    @State private var holding = false

    init(settings: Settings, test: Bool, finish: @escaping (Bool) -> Void) {
        self.settings = settings; self.test = test; self.finish = finish
        _cam = StateObject(wrappedValue: Camera(settings.mission))
    }

    private var goal: Double { cam.failed ? Double(settings.amount * 4) : Double(settings.amount) }
    private var done: Double { cam.failed ? Double(taps) : cam.counter.done }

    var body: some View {
        ZStack {
            Color.night.ignoresSafeArea()
            if success { celebration } else {
                if !cam.failed {
                    Preview(session: cam.session).ignoresSafeArea()
                    Skeleton(points: cam.body, frame: cam.frame).stroke(.white, style: .init(lineWidth: 5, lineCap: .round, lineJoin: .round)).ignoresSafeArea()
                }
                VStack(spacing: 16) {
                    ring
                    Text(cam.failed ? "Kamera yo‘q. Turing va navbat bilan bosing" : cam.counter.hint)
                        .font(.headline).foregroundStyle(Color.ink).padding(.horizontal, 18).padding(.vertical, 10).background(Color.sun, in: .capsule)
                    if cam.failed { pads } else { Spacer() }
                    if !cam.failed { Button("Kamerani almashtirish") { cam.flip() }.buttonStyle(Pill()) }
                    if test { Button("Yopish") { end(false) }.buttonStyle(Pill()) } else { skip }
                }.padding()
            }
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true; cam.start(); sound() }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false; cam.stop(); player?.stop() }
        .onChange(of: done) { if done >= goal && !ended { ended = true; player?.stop(); cam.stop(); success = true } }
    }

    private var ring: some View {
        ZStack {
            Circle().fill(.black.opacity(0.45))
            Circle().stroke(.white.opacity(0.25), lineWidth: 14)
            Circle().trim(from: 0, to: min(1, done / goal)).stroke(Color.sun, style: .init(lineWidth: 14, lineCap: .round)).rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(max(0, Int((goal - done).rounded(.up))))").font(.system(size: 62, weight: .heavy, design: .rounded)).monospacedDigit()
                Text((cam.failed ? "marta" : settings.mission.unit) + " qoldi").font(.subheadline)
            }.foregroundStyle(.white)
        }.frame(width: 180, height: 180)
    }

    private var pads: some View {
        HStack(spacing: 14) {
            ForEach(0..<2, id: \.self) { i in
                let on = taps % 2 == i
                Button { if on { taps += 1 } } label: {
                    Text(i == 0 ? "Chap" : "O‘ng").font(.title.bold()).frame(maxWidth: .infinity, maxHeight: .infinity)
                        .foregroundStyle(on ? Color.ink : .white).background(on ? Color.sun : Color.white.opacity(0.15), in: .rect(cornerRadius: 32))
                }
            }
        }
    }

    private var skip: some View {
        Text(holding ? "Bosib turing…" : "Bajara olmayman: 10 soniya bosib turing")
            .font(.subheadline).foregroundStyle(.white).padding(.horizontal, 18).padding(.vertical, 12).background(.black.opacity(0.5), in: .capsule)
            .onLongPressGesture(minimumDuration: 10, maximumDistance: 60, perform: { end(false) }, onPressingChanged: { holding = $0 })
    }

    private var celebration: some View {
        VStack(spacing: 18) {
            Image("Hero").resizable().scaledToFit().frame(height: 220)
            Text("Xayrli tong!").font(.system(size: 38, weight: .heavy, design: .rounded))
            Text("\(settings.amount) \(settings.mission.unit) bajardingiz. Budilnik o‘chdi.")
            Button("Tayyor") { finish(true) }.buttonStyle(Big(color: .brick))
        }.foregroundStyle(Color.ink).padding(28).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.sun.ignoresSafeArea())
    }

    private func end(_ ok: Bool) { guard !ended else { return }; ended = true; player?.stop(); finish(ok) }

    private func sound() {
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)
        guard let url = Bundle.main.url(forResource: "raqs", withExtension: "wav") else { return }
        player = try? AVAudioPlayer(contentsOf: url)
        player?.numberOfLoops = -1
        player?.play()
    }
}
