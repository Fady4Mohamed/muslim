import SwiftUI
import WidgetKit

struct PrayerEntry: TimelineEntry {
    let date: Date
    let times: [String]
    let next: Int?
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> PrayerEntry {
        PrayerEntry(date: Date(), times: Array(repeating: "--:--", count: 5), next: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (PrayerEntry) -> Void) {
        completion(entries()[0])
    }

    private func entries() -> [PrayerEntry] {
        let raw = UserDefaults(suiteName: "group.com.example.muslim")?.string(forKey: "prayerSchedule") ?? "{}"
        let days = (try? JSONDecoder().decode([String: [String]].self, from: Data(raw.utf8))) ?? [:]
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy-MM-dd"
        let now = Date()
        var calendar = Calendar(identifier: .gregorian)
        let zone = UserDefaults(suiteName: "group.com.example.muslim")?.string(forKey: "prayerZone")
        calendar.timeZone = zone.flatMap { TimeZone(identifier: $0) } ?? .current
        format.timeZone = calendar.timeZone
        var result = [PrayerEntry]()
        for offset in 0...7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: now) else { continue }
            let start = offset == 0 ? now : calendar.startOfDay(for: day)
            guard let times = days[format.string(from: day)], times.count == 5 else {
                result.append(PrayerEntry(date: start, times: [], next: nil))
                continue
            }
            let events = times.compactMap { time -> Date? in
                let parts = time.split(separator: ":").compactMap { Int($0) }
                guard parts.count == 2 else { return nil }
                return calendar.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: day)
            }
            for date in [start] + events.filter({ $0 > start }) {
                result.append(PrayerEntry(date: date, times: times, next: events.firstIndex { $0 > date }))
            }
        }
        return result
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerEntry>) -> Void) {
        completion(Timeline(entries: entries(), policy: .atEnd))
    }
}

struct PrayerPanel: View {
    let entry: PrayerEntry
    private let english = UserDefaults(suiteName: "group.com.example.muslim")?.string(forKey: "language") == "en"
    private var zone: TimeZone {
        let name = UserDefaults(suiteName: "group.com.example.muslim")?.string(forKey: "prayerZone")
        return name.flatMap { TimeZone(identifier: $0) } ?? .current
    }
    private var labels: [String] { english ? ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"] : ["الفجر", "الظهر", "العصر", "المغرب", "العشاء"] }
    private let gold = Color(red: 1, green: 0.87, blue: 0.62)
    private let background = LinearGradient(gradient: Gradient(colors: [Color(red: 0.02, green: 0.23, blue: 0.21), Color(red: 0.03, green: 0.45, blue: 0.37)]), startPoint: .topLeading, endPoint: .bottomTrailing)

    var body: some View {
        let panel = VStack(spacing: 12) {
            HStack {
                Label(english ? "Prayer times" : "مواقيت الصلاة", systemImage: "moon.stars.fill")
                Spacer()
                Text(entry.date, style: .date).font(.caption)
            }.foregroundColor(gold)
            if entry.times.isEmpty {
                Text(english ? "Open Muslim to update times" : "افتح مُسْلِم لتحديث المواقيت")
            } else {
                HStack(spacing: 2) {
                    ForEach(labels.indices, id: \.self) { index in
                        VStack(spacing: 6) {
                            Text(labels[index])
                            Text(entry.times[index])
                        }.frame(maxWidth: .infinity)
                            .foregroundColor(index == entry.next ? gold : .white)
                    }
                }
            }
        }.font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.65)
            .foregroundColor(.white).environment(\.layoutDirection, english ? .leftToRight : .rightToLeft)
            .environment(\.timeZone, zone)
            .environment(\.locale, Locale(identifier: english ? "en" : "ar"))
        if #available(iOS 17, *) {
            panel.containerBackground(for: .widget) { background }
        } else {
            panel.padding().frame(maxWidth: .infinity, maxHeight: .infinity).background(background)
        }
    }
}

@main
struct PrayerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PrayerWidget", provider: Provider()) { PrayerPanel(entry: $0) }
            .configurationDisplayName("مواقيت الصلاة")
            .description("صلوات اليوم مع تمييز الصلاة القادمة")
            .supportedFamilies([.systemMedium])
    }
}
