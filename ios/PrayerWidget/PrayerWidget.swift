import SwiftUI
import WidgetKit

private var prayerZone: TimeZone {
    let name = UserDefaults(suiteName: "group.com.example.muslim")?.string(forKey: "prayerZone")
    return name.flatMap { TimeZone(identifier: $0) } ?? .current
}

struct PrayerEntry: TimelineEntry {
    let date: Date
    let times: [String]
    let next: Int?
    var nextDate: Date?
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
        calendar.timeZone = prayerZone
        format.timeZone = calendar.timeZone
        func event(_ time: String, on day: Date) -> Date? {
            let parts = time.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]) else { return nil }
            return calendar.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: day)
        }
        var result = [PrayerEntry]()
        for offset in 0...7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: now) else { continue }
            let start = offset == 0 ? now : calendar.startOfDay(for: day)
            guard let times = days[format.string(from: day)], times.count == 5 else {
                result.append(PrayerEntry(date: start, times: [], next: nil))
                continue
            }
            let events = times.compactMap { event($0, on: day) }
            guard events.count == times.count else {
                result.append(PrayerEntry(date: start, times: [], next: nil))
                continue
            }
            let dawn = calendar.date(byAdding: .day, value: 1, to: day).flatMap { tomorrow in
                days[format.string(from: tomorrow)]?.first.flatMap { event($0, on: tomorrow) }
            }
            for date in [start] + events.filter({ $0 > start }).sorted() {
                let next = events.firstIndex { $0 > date }
                result.append(PrayerEntry(date: date, times: times, next: next,
                                         nextDate: next.map { events[$0] } ?? dawn))
            }
        }
        return result
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerEntry>) -> Void) {
        // Keep every cached transition in case WidgetKit defers the daily reload.
        let timeline = entries()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = prayerZone
        let midnight = calendar.dateInterval(of: .day, for: timeline[0].date)?.end
        completion(Timeline(entries: timeline, policy: midnight.map { .after($0) } ?? .atEnd))
    }
}

struct PrayerPanel: View {
    let entry: PrayerEntry
    @Environment(\.widgetFamily) private var family
    private let english = UserDefaults(suiteName: "group.com.example.muslim")?.string(forKey: "language") == "en"
    private var labels: [String] { english ? ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"] : ["الفجر", "الظهر", "العصر", "المغرب", "العشاء"] }
    private let gold = Color(red: 1, green: 222 / 255, blue: 161 / 255)
    private let mint = Color(red: 178 / 255, green: 245 / 255, blue: 216 / 255)
    private let gradient = LinearGradient(
        gradient: Gradient(colors: [
            Color(red: 8 / 255, green: 116 / 255, blue: 95 / 255),
            Color(red: 6 / 255, green: 59 / 255, blue: 54 / 255)
        ]),
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    private var background: some View {
        gradient.overlay(
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(mint.opacity(0.10), lineWidth: 1)
                        .frame(width: 118, height: 118)
                        .rotationEffect(.degrees(Double(i) * 30))
                }
            }
            .offset(y: -58),
            alignment: .topTrailing
        ).clipped()
    }

    private var nextName: String {
        if let next = entry.next { return labels[next] }
        if entry.nextDate != nil { return english ? "Fajr tomorrow" : "فجر الغد" }
        return english ? "Prayer times" : "مواقيت الصلاة"
    }

    @ViewBuilder private var countdown: some View {
        if let date = entry.nextDate {
            Text(date, style: .timer)
                .font(.system(size: family == .systemSmall ? 22 : 17, weight: .semibold, design: .rounded))
                .foregroundColor(gold)
                .environment(\.layoutDirection, .leftToRight)
        }
    }

    private func slot(_ index: Int) -> some View {
        let next = index == entry.next
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return VStack(spacing: 2) {
            Text(labels[index])
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(next ? gold : .white.opacity(0.9))
            Text(entry.times[index])
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundColor(next ? gold : .white)
                .environment(\.layoutDirection, .leftToRight)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(shape.fill(Color.black.opacity(next ? 0.18 : 0)))
        .overlay(shape.stroke(gold.opacity(next ? 0.5 : 0), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    var body: some View {
        let compact = family == .systemSmall
        let panel = VStack(spacing: 8) {
            if entry.nextDate != nil {
                if compact {
                    Image(systemName: "moon.stars.fill").foregroundColor(gold)
                    Text(nextName).font(.system(size: 19, weight: .bold, design: .rounded))
                    if let date = entry.nextDate {
                        Text(date, style: .time).font(.system(size: 15, weight: .medium, design: .rounded))
                    }
                    countdown.multilineTextAlignment(.center)
                } else {
                    HStack(spacing: 6) {
                        Image(systemName: "moon.stars.fill").foregroundColor(gold)
                        Text(english ? "Next · " + nextName : "القادمة · " + nextName)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(mint)
                            .layoutPriority(1)
                        countdown.multilineTextAlignment(english ? .trailing : .leading)
                    }
                }
            } else {
                Label(nextName, systemImage: "moon.stars.fill")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(mint)
            }
            if entry.times.isEmpty || (compact && entry.nextDate == nil) {
                Text(english ? "Open Muslim to update times" : "افتح مُسْلِم لتحديث المواقيت")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .lineLimit(2)
            } else if !compact {
                HStack(spacing: 2) {
                    ForEach(labels.indices, id: \.self) { index in
                        slot(index)
                    }
                }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .foregroundColor(.white)
        .environment(\.layoutDirection, english ? .leftToRight : .rightToLeft)
        .environment(\.timeZone, prayerZone)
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
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}
