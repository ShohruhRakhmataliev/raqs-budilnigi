import SwiftUI

struct HomeView: View {
    @Binding var s: Settings
    let wakes: [Wake]
    let note: String
    let test: () -> Void
    private let names = [(2, "Du"), (3, "Se"), (4, "Ch"), (5, "Pa"), (6, "Ju"), (7, "Sh"), (1, "Ya")]

    private var time: Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: s.hour, minute: s.minute, second: 0, of: .now) ?? .now },
            set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0); s.hour = c.hour ?? 6; s.minute = c.minute ?? 30 })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Raqs budilnigi").font(.system(.title, design: .rounded).weight(.heavy))
                Image("Hero").resizable().scaledToFit().frame(height: 190).frame(maxWidth: .infinity).accessibilityHidden(true)
                VStack(spacing: 4) {
                    Toggle("Budilnik", isOn: $s.on).font(.headline)
                    DatePicker("Uyg‘onish vaqti", selection: time, displayedComponents: .hourAndMinute).datePickerStyle(.wheel).labelsHidden().frame(maxWidth: .infinity)
                    if !note.isEmpty { Text(note).font(.subheadline.bold()).frame(maxWidth: .infinity) }
                }.padding(18).background(Color.cream, in: .rect(cornerRadius: 28))
                title("Kunlar", s.days.isEmpty ? "bir marta" : "har hafta")
                HStack(spacing: 6) {
                    ForEach(names, id: \.0) { n, label in
                        chip(label, s.days.contains(n)) { if s.days.contains(n) { s.days.remove(n) } else { s.days.insert(n) } }
                    }
                }
                title("Topshiriq", "")
                HStack(spacing: 8) {
                    ForEach(Mission.allCases) { m in chip(m.name, s.mission == m) { var n = s; n.mission = m; n.amount = m.amounts[0]; s = n } }
                }
                title("Miqdori", s.mission.unit)
                HStack(spacing: 8) { ForEach(s.mission.amounts, id: \.self) { a in chip("\(a)", s.amount == a) { s.amount = a } } }
                Button("Hozir sinab ko‘rish", action: test).buttonStyle(Big(color: .brick))
                stats
                guardHelp
            }.padding(20)
        }.foregroundStyle(Color.ink).background(Color.sun.ignoresSafeArea())
    }

    private func title(_ a: String, _ b: String) -> some View { HStack { Text(a).font(.headline); Spacer(); Text(b).font(.subheadline) } }

    private func chip(_ t: String, _ on: Bool, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(t).font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, minHeight: 48)
                .foregroundStyle(on ? Color.cream : .ink).background(on ? Color.ink : Color.white.opacity(0.45), in: .rect(cornerRadius: 16))
        }.accessibilityAddTraits(on ? .isSelected : [])
    }

    private var guardHelp: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 12) {
                Text("Budilnik jiringlagach, tanlagan ilovalaringiz vazifa tugaguncha sizni shu yerga qaytaradi. Bir marta sozlanadi:")
                step(1, "Shortcuts → Automation → + → App ni tanlang.")
                step(2, "Choose ni bosib, yopilishi kerak ilovalarni belgilang: Instagram, Telegram, YouTube, Safari…")
                step(3, "Is Opened va Run Immediately ni belgilang, Next ni bosing.")
                step(4, "Qidiruvga “Raqs budilnigi” yozing va “Topshiriqni tekshirish” ni tanlang.")
                Text("Telefon va Xabarlar’ni belgilamang: kerak bo‘lsa, qo‘ng‘iroq qila olishingiz lozim.").bold()
                Button("Shortcuts’ni ochish") { if let u = URL(string: "shortcuts://") { UIApplication.shared.open(u) } }.buttonStyle(Big(color: .ink))
            }.font(.subheadline).padding(.top, 12)
        } label: { Text("Boshqa ilovalarni yopib turish").font(.headline) }
        .padding(18).background(Color.cream, in: .rect(cornerRadius: 28))
    }

    private func step(_ n: Int, _ t: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) { Text("\(n)").bold().foregroundStyle(Color.brick); Text(t) }
    }

    private var stats: some View {
        let cal = Calendar.current
        let days = Set(wakes.map { cal.startOfDay(for: $0.date) })
        var day = cal.startOfDay(for: .now), streak = 0
        if !days.contains(day) { day = cal.date(byAdding: .day, value: -1, to: day)! }
        while days.contains(day) { streak += 1; day = cal.date(byAdding: .day, value: -1, to: day)! }
        let mins = wakes.suffix(30).map { cal.component(.hour, from: $0.date) * 60 + cal.component(.minute, from: $0.date) }
        let avg = mins.isEmpty ? "–" : String(format: "%02d:%02d", mins.reduce(0, +) / mins.count / 60, mins.reduce(0, +) / mins.count % 60)
        return HStack {
            stat("\(streak)", "kun ketma-ket"); stat("\(wakes.count)", "uyg‘onish"); stat(avg, "o‘rtacha vaqt")
        }.padding(18).foregroundStyle(.white).background(Color.brick, in: .rect(cornerRadius: 28))
    }

    private func stat(_ a: String, _ b: String) -> some View {
        VStack { Text(a).font(.system(.title, design: .rounded).weight(.heavy)); Text(b).font(.caption) }.frame(maxWidth: .infinity)
    }
}
