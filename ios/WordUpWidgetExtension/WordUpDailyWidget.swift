import SwiftUI
import WidgetKit

private let wordUpGroup = "group.com.wordupdaily.wordupDaily"

private func readWidgetStringList(_ defaults: UserDefaults?, _ key: String) -> [String] {
    guard let raw = defaults?.string(forKey: key),
          let data = raw.data(using: .utf8),
          let values = try? JSONSerialization.jsonObject(with: data) as? [String]
    else { return [] }
    return values
}

private func writeWidgetStringList(_ values: [String], _ defaults: UserDefaults?, _ key: String) {
    guard let data = try? JSONSerialization.data(withJSONObject: values),
          let raw = String(data: data, encoding: .utf8) else { return }
    defaults?.set(raw, forKey: key)
}

struct WordUpEntry: TimelineEntry {
    let date: Date
    let wordId: String
    let word: String
    let meaning: String
    let level: String
    let pronunciation: String
    let example: String
    let exampleTr: String
    let studyCount: Int
    let dailyGoal: Int
    let streakCount: Int
    let recallRevealed: Bool
    let surpriseRevealed: Bool
}

struct WordUpProvider: TimelineProvider {
    func placeholder(in context: Context) -> WordUpEntry {
        WordUpEntry(date: .now, wordId: "", word: "resilient", meaning: "dayanıklı, kolay pes etmeyen", level: "B1", pronunciation: "/rɪˈzɪl.jənt/", example: "Successful people are often resilient in the face of failure.", exampleTr: "Başarılı insanlar başarısızlıklar karşısında dayanıklıdır.", studyCount: 4, dailyGoal: 10, streakCount: 3, recallRevealed: false, surpriseRevealed: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (WordUpEntry) -> Void) {
        completion(makeEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WordUpEntry>) -> Void) {
        let entry = makeEntry()
        let defaults = UserDefaults(suiteName: wordUpGroup)
        let nextWordChange = ISO8601DateFormatter().date(
            from: defaults?.string(forKey: "widget_next_change_at") ?? ""
        ) ?? .distantFuture
        let nextMidnight = Calendar.current.date(
            byAdding: .day,
            value: 1,
            to: Calendar.current.startOfDay(for: .now)
        ) ?? nextWordChange
        completion(Timeline(entries: [entry], policy: .after(min(nextWordChange, nextMidnight))))
    }

    private func makeEntry() -> WordUpEntry {
        let defaults = UserDefaults(suiteName: wordUpGroup)
        advanceIfDue(defaults)
        let data = (defaults?.string(forKey: "widget_word_catalog") ?? "[]").data(using: .utf8)
        let words = (try? JSONSerialization.jsonObject(with: data ?? Data())) as? [[String: Any]] ?? []
        let day = Calendar.current.ordinality(of: .day, in: .year, for: .now).map { $0 - 1 } ?? 0
        let offset = defaults?.integer(forKey: "widget_word_offset") ?? 0
        let index = words.isEmpty ? 0 : (day + offset) % words.count
        let currentId = defaults?.string(forKey: "widget_current_word_id") ?? ""
        let word = words.first(where: { ($0["id"] as? String) == currentId })
            ?? (words.isEmpty ? nil : words[index])
        return WordUpEntry(
            date: .now,
            wordId: word?["id"] as? String ?? "",
            word: word?["word"] as? String ?? "WordUp Daily",
            meaning: word?["meaning_tr"] as? String ?? "Günün kelimesi",
            level: word?["level"] as? String ?? "A1",
            pronunciation: word?["pronunciation"] as? String ?? "",
            example: word?["example_en"] as? String ?? "",
            exampleTr: word?["example_tr"] as? String ?? "",
            studyCount: defaults?.integer(forKey: "widget_study_count") ?? 0,
            dailyGoal: max(defaults?.integer(forKey: "widget_daily_goal") ?? 10, 1),
            streakCount: activeStreak(defaults),
            recallRevealed: defaults?.bool(forKey: "widget_recall_revealed") ?? false,
            surpriseRevealed: defaults?.bool(forKey: "widget_surprise_revealed") ?? false,
        )
    }

    private func activeStreak(_ defaults: UserDefaults?) -> Int {
        guard let defaults,
              let lastStudyRaw = defaults.string(forKey: "widget_streak_last_study_date"),
              !lastStudyRaw.isEmpty else { return 0 }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        guard let lastStudy = formatter.date(from: lastStudyRaw),
              let daysApart = Calendar.current.dateComponents(
                [.day],
                from: Calendar.current.startOfDay(for: lastStudy),
                to: Calendar.current.startOfDay(for: .now)
              ).day,
              (0...1).contains(daysApart) else { return 0 }
        return defaults.integer(forKey: "widget_streak_count")
    }

    private func advanceIfDue(_ defaults: UserDefaults?) {
        guard let defaults,
              let nextAt = ISO8601DateFormatter().date(from: defaults.string(forKey: "widget_next_change_at") ?? ""),
              nextAt <= .now else { return }
        let order = readWidgetStringList(defaults, "widget_selection_order")
        guard !order.isEmpty else { return }
        let current = defaults.string(forKey: "widget_current_word_id") ?? ""
        let index = order.firstIndex(of: current) ?? -1
        let nextId = order[(index + 1) % order.count]
        var recent = readWidgetStringList(defaults, "widget_recent_ids")
        recent.removeAll(where: { $0 == nextId })
        recent.append(nextId)
        writeWidgetStringList(Array(recent.suffix(8)), defaults, "widget_recent_ids")
        let dayFormatter = DateFormatter()
        dayFormatter.locale = Locale(identifier: "en_US_POSIX")
        dayFormatter.timeZone = .current
        dayFormatter.dateFormat = "yyyy-MM-dd"
        let today = dayFormatter.string(from: .now)
        var shown = readWidgetStringList(defaults, "widget_shown_today")
        if defaults.string(forKey: "widget_shown_date") != today { shown = [] }
        if !shown.contains(nextId) { shown.append(nextId) }
        var seenIds = readWidgetStringList(defaults, "widget_seen_word_ids")
        let seenBefore = seenIds.contains(nextId)
        if !seenBefore { seenIds.append(nextId) }
        let studyDate = defaults.string(forKey: "widget_study_date") ?? ""
        var studyCount = studyDate == today ? defaults.integer(forKey: "widget_study_count") : 0
        let goal = max(defaults.integer(forKey: "widget_daily_goal"), 0)
        let progressData = (defaults.string(forKey: "widget_progress_catalog") ?? "{}").data(using: .utf8)
        let progress = (try? JSONSerialization.jsonObject(with: progressData ?? Data())) as? [String: [String: Any]] ?? [:]
        let status = progress[nextId]?["status"] as? String ?? "new"
        if !seenBefore && status == "new" && studyCount < goal { studyCount += 1 }
        defaults.set(today, forKey: "widget_shown_date")
        writeWidgetStringList(shown, defaults, "widget_shown_today")
        writeWidgetStringList(seenIds, defaults, "widget_seen_word_ids")
        defaults.set(studyCount, forKey: "widget_study_count")
        defaults.set(today, forKey: "widget_study_date")
        let mode = defaults.string(forKey: "widget_mode") ?? "smart"
        let hours = defaults.integer(forKey: "widget_interval_hours")
        let nextDate: Date
        if mode == "daily" {
            nextDate = Calendar.current.startOfDay(for: .now).addingTimeInterval(24 * 60 * 60)
        } else if hours <= 0 {
            nextDate = .distantFuture
        } else {
            nextDate = .now.addingTimeInterval(TimeInterval(hours * 60 * 60))
        }
        defaults.set(nextId, forKey: "widget_current_word_id")
        defaults.set(ISO8601DateFormatter().string(from: nextDate), forKey: "widget_next_change_at")
        defaults.set(false, forKey: "widget_recall_revealed")
        defaults.set(false, forKey: "widget_surprise_revealed")
    }
}

enum WordUpWidgetDesign {
    case minimal, contextual, journal, recall
}

struct WordUpWidgetView: View {
    let entry: WordUpProvider.Entry
    let design: WordUpWidgetDesign
    @Environment(\.widgetFamily) private var family

    private var isSmall: Bool { family == .systemSmall }
    private var isLarge: Bool { family == .systemLarge }
    private var streakLabel: String {
        entry.streakCount == 0 ? "🔥 Serini başlat" : "🔥 \(entry.streakCount) gün"
    }

    var body: some View {
        Group {
            switch design {
            case .minimal: minimalCard
            case .contextual: contextualCard
            case .journal: journalCard
            case .recall: recallCard
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(design == .minimal ? 14 : 18)
        .background(LinearGradient(colors: [Palette.paper, Palette.paperShade], startPoint: .topLeading, endPoint: .bottomTrailing))
        .widgetURL(actionURL("learn", wordId: entry.wordId))
    }

    private var minimalCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Circle().fill(Palette.olive).frame(width: 5, height: 5)
                Text("WORDUP")
                    .font(.system(size: 8, weight: .bold, design: .rounded)).tracking(0.5)
                    .foregroundStyle(Palette.muted)
                Spacer()
                Text(streakLabel)
                    .font(.system(size: 8, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.amber)
                Text(entry.level)
                    .font(.system(size: 8, weight: .bold, design: .rounded))
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(Palette.sageWash, in: RoundedRectangle(cornerRadius: 5))
                    .foregroundStyle(Palette.olive)
            }
            Spacer(minLength: 0)
            Text(entry.word)
                .font(.system(size: 24, weight: .semibold, design: .serif))
                .foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.7)
            Text(entry.meaning)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(Palette.secondary).lineLimit(1)
            Spacer(minLength: 0)
            actionRow
        }
    }

    private var contextualCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            header(label: "BAĞLAM İÇİNDE ÖĞREN")
            HStack(spacing: 7) {
                Text(entry.word)
                    .font(.system(size: 25, weight: .semibold, design: .serif))
                    .foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.7)
                speakButton(iconOnly: true)
                nextButton(iconOnly: true)
            }
            Text(entry.meaning).font(.system(size: 13, weight: .medium)).foregroundStyle(Palette.olive).lineLimit(1)
            Divider().overlay(Palette.rule)
            HStack {
                Text("ÖRNEK").font(.system(size: 8, weight: .bold)).tracking(0.8).foregroundStyle(Palette.muted)
                Spacer()
                speakButton(iconOnly: true, text: entry.example)
            }
            Text(entry.example.isEmpty ? "Günün kelimesini bir örnekle öğren." : entry.example)
                .font(.system(size: 11, weight: .medium, design: .serif).italic())
                .foregroundStyle(Palette.secondary).lineLimit(1)
            if !entry.exampleTr.isEmpty {
                Text(entry.exampleTr).font(.system(size: 10)).foregroundStyle(Palette.muted).lineLimit(1)
            }
        }
    }

    private var journalCard: some View {
        VStack(alignment: .leading, spacing: isLarge ? 12 : 8) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("BUGÜNÜN KELİMESİ").font(.system(size: 8, weight: .bold)).tracking(0.7).foregroundStyle(Palette.muted)
                    Text(entry.date, style: .date).font(.system(size: 9, weight: .medium)).foregroundStyle(Palette.secondary)
                }
                Spacer()
                Text(streakLabel).font(.system(size: 8, weight: .bold)).foregroundStyle(Palette.amber)
                levelBadge
            }
            Divider().overlay(Palette.rule)
            HStack(spacing: 7) {
                Text(entry.word)
                    .font(.system(size: isLarge ? 30 : 24, weight: .semibold, design: .serif))
                    .foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.65)
                speakButton(iconOnly: true)
            }
            Text(entry.surpriseRevealed ? entry.meaning : "Cümleden anlamını tahmin et!")
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(Palette.olive).lineLimit(2)
            if !entry.pronunciation.isEmpty {
                Text(entry.pronunciation).font(.system(size: 10, weight: .medium, design: .rounded)).foregroundStyle(Palette.muted)
            }
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("ÖRNEK").font(.system(size: 8, weight: .bold)).tracking(0.8).foregroundStyle(Palette.muted)
                    Spacer()
                    speakButton(iconOnly: true, text: entry.example)
                }
                Text(entry.example.isEmpty ? "Günün kelimesini bir örnekle öğren." : entry.example)
                    .font(.system(size: 11, weight: .medium, design: .serif))
                    .foregroundStyle(Palette.secondary).lineLimit(isLarge ? 2 : 1)
                if isLarge && entry.surpriseRevealed && !entry.exampleTr.isEmpty {
                    Text(entry.exampleTr).font(.system(size: 10)).foregroundStyle(Palette.muted).lineLimit(2)
                }
            }
            .padding(10).frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.wash, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            if isLarge {
                if !entry.surpriseRevealed {
                    revealSurpriseButton
                }
            }
            Spacer(minLength: 0)
            HStack {
                Text("GÜNLÜK İLERLEME").font(.system(size: 8, weight: .bold)).tracking(0.5).foregroundStyle(Palette.muted)
                Spacer()
                Text("\(entry.studyCount) / \(entry.dailyGoal) kelime").font(.system(size: 9, weight: .semibold)).foregroundStyle(Palette.olive)
            }
            ProgressView(value: min(Double(entry.studyCount) / Double(entry.dailyGoal), 1)).tint(Palette.olive)
            HStack {
                Text("●  WORDUP DAILY").font(.system(size: 8, weight: .bold)).tracking(0.4).foregroundStyle(Palette.olive)
                Spacer()
                nextButton(iconOnly: false)
            }
        }
    }

    private var recallCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            header(label: "AKTİF HATIRLAMA")
            HStack(spacing: 7) {
                Text(entry.word)
                    .font(.system(size: isLarge ? 29 : 25, weight: .semibold, design: .serif))
                    .foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.65)
                speakButton(iconOnly: true)
                nextButton(iconOnly: true)
            }
            Divider().overlay(Palette.rule)
            Text("Anlamını hatırlıyor musun?")
                .font(.system(size: 10, weight: .medium)).foregroundStyle(Palette.secondary)
            Text(entry.recallRevealed ? entry.meaning : "················")
                .font(.system(size: 18, weight: .semibold, design: .serif))
                .foregroundStyle(Palette.olive).lineLimit(2)
            if isLarge {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("ÖRNEK CÜMLE").font(.system(size: 8, weight: .bold)).tracking(0.7).foregroundStyle(Palette.muted)
                        Spacer()
                        speakButton(iconOnly: true, text: entry.example)
                    }
                    Text(entry.example.isEmpty ? "Kelimeyi bir örnek içinde keşfet." : entry.example)
                        .font(.system(size: 12, weight: .medium, design: .serif).italic())
                        .foregroundStyle(Palette.secondary).lineLimit(2)
                    if entry.recallRevealed && !entry.exampleTr.isEmpty {
                        Text(entry.exampleTr).font(.system(size: 10)).foregroundStyle(Palette.muted).lineLimit(2)
                    }
                }
                .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                .background(Palette.wash, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            Spacer(minLength: 0)
            recallButton
        }
    }

    private func header(label: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(Palette.olive).frame(width: 5, height: 5)
            Text(label).font(.system(size: 8, weight: .bold)).tracking(0.6).foregroundStyle(Palette.muted)
            Spacer()
            Text(streakLabel).font(.system(size: 8, weight: .bold)).foregroundStyle(Palette.amber)
            levelBadge
        }
    }

    private var levelBadge: some View {
        Text(entry.level).font(.system(size: 8, weight: .bold))
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(Palette.sageWash, in: RoundedRectangle(cornerRadius: 5))
            .foregroundStyle(Palette.olive)
    }

    @ViewBuilder private var actionRow: some View {
        HStack(spacing: 6) {
            speakButton(iconOnly: true)
            nextButton(iconOnly: true)
        }
    }

    @ViewBuilder private func speakButton(iconOnly: Bool, text: String? = nil) -> some View {
        let spokenText = text ?? entry.word
        if #available(iOS 17.0, *) {
            Button(intent: SpeakWidgetWordIntent(word: spokenText)) {
                HStack(spacing: 4) {
                    Image(systemName: "speaker.wave.2.fill")
                    if !iconOnly { Text("Dinle") }
                }
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Palette.olive)
                    .padding(7).background(Palette.sageWash, in: RoundedRectangle(cornerRadius: 8))
            }.buttonStyle(.plain)
        } else {
            Link(destination: actionURL("widget-audio", word: spokenText)) {
                Image(systemName: "speaker.wave.2.fill").font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Palette.olive).padding(7).background(Palette.sageWash, in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    @ViewBuilder private func nextButton(iconOnly: Bool) -> some View {
        if #available(iOS 17.0, *) {
            Button(intent: NextWidgetWordIntent()) {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.right")
                    if !iconOnly { Text("Yeni kelime") }
                }
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Palette.olive)
                    .padding(7).background(Palette.sageWash, in: RoundedRectangle(cornerRadius: 8))
            }.buttonStyle(.plain)
        } else {
            Link(destination: actionURL("widget-next")) {
                Image(systemName: "arrow.right").font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Palette.olive).padding(7).background(Palette.sageWash, in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    @ViewBuilder private var recallButton: some View {
        if #available(iOS 17.0, *) {
            Button(intent: ToggleRecallWidgetIntent()) {
                Label(entry.recallRevealed ? "Tekrarla" : "Cevabı gör", systemImage: entry.recallRevealed ? "arrow.counterclockwise" : "eye")
                    .font(.system(size: 10, weight: .semibold)).foregroundStyle(Palette.olive)
                    .padding(.horizontal, 11).padding(.vertical, 8)
                    .background(Palette.sageWash, in: Capsule())
            }.buttonStyle(.plain)
        } else {
            Link(destination: actionURL("widget-recall")) {
                Label(entry.recallRevealed ? "Tekrarla" : "Cevabı gör", systemImage: entry.recallRevealed ? "arrow.counterclockwise" : "eye")
                    .font(.system(size: 10, weight: .semibold)).foregroundStyle(Palette.olive)
                    .padding(.horizontal, 11).padding(.vertical, 8)
                    .background(Palette.sageWash, in: Capsule())
            }
        }
    }

    private func actionURL(_ path: String, word: String? = nil, wordId: String? = nil) -> URL {
        var components = URLComponents()
        components.scheme = "wordupdaily"
        components.path = "/\(path)"
        components.queryItems = [
            word.map { URLQueryItem(name: "word", value: $0) },
            wordId.map { URLQueryItem(name: "wordId", value: $0) }
        ].compactMap { $0 }
        return components.url ?? URL(string: "wordupdaily:///learn")!
    }

    @ViewBuilder private var revealSurpriseButton: some View {
        if #available(iOS 17.0, *) {
            Button(intent: RevealSurpriseWidgetIntent()) {
                Label("Sürprizi Aç", systemImage: "sparkles")
                    .font(.system(size: 11, weight: .bold)).foregroundStyle(Palette.coral)
                    .padding(.horizontal, 13).padding(.vertical, 8)
                    .background(Palette.coralWash, in: Capsule())
            }.buttonStyle(.plain)
        } else {
            Link(destination: actionURL("widget-surprise")) {
                Label("Sürprizi Aç", systemImage: "sparkles")
                    .font(.system(size: 11, weight: .bold)).foregroundStyle(Palette.coral)
                    .padding(.horizontal, 13).padding(.vertical, 8)
                    .background(Palette.coralWash, in: Capsule())
            }
        }
    }

}

private enum Palette {
    static let paper = Color(hex: 0xFAF6F0)
    static let paperShade = Color(hex: 0xF2ECE4)
    static let ink = Color(hex: 0x302722)
    static let secondary = Color(hex: 0x75685F)
    static let muted = Color(hex: 0x9A8D83)
    static let olive = Color(hex: 0x6F8F7D)
    static let amber = Color(hex: 0xB88743)
    static let sageWash = Color(hex: 0xE3EEE7)
    static let wash = Color(hex: 0xF2ECE4)
    static let rule = Color(hex: 0xE8DED3)
    static let coral = Color(hex: 0xBD7057)
    static let coralWash = Color(hex: 0xF5E1D8)
}

private extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

struct MinimalWordWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WordUpMinimalWidget", provider: WordUpProvider()) { entry in
            WordUpWidgetView(entry: entry, design: .minimal)
        }
        .configurationDisplayName("Minimal Kelime Kartı")
        .description("Kelimeyi ve anlamını ana ekranda sade biçimde gösterir.")
        .supportedFamilies([.systemSmall])
    }
}

struct ContextualExampleWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WordUpContextualWidget", provider: WordUpProvider()) { entry in
            WordUpWidgetView(entry: entry, design: .contextual)
        }
        .configurationDisplayName("Örnek Cümle Kartı")
        .description("Kelimeyi İngilizce ve Türkçe örnek cümleyle öğren.")
        .supportedFamilies([.systemMedium])
    }
}

struct DailyLearningJournalWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WordUpDailyWidget", provider: WordUpProvider()) { entry in
            WordUpWidgetView(entry: entry, design: .journal)
        }
        .configurationDisplayName("Günlük Öğrenme Günlüğü")
        .description("Kelime, örnek cümle ve günlük ilerlemeni takip et.")
        .supportedFamilies([.systemLarge])
    }
}

struct InteractiveRecallWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WordUpRecallWidget", provider: WordUpProvider()) { entry in
            WordUpWidgetView(entry: entry, design: .recall)
        }
        .configurationDisplayName("Etkileşimli Hatırlama")
        .description("Anlamı hatırlamaya çalış, sonra cevabı aç.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

@main
struct WordUpWidgetBundle: WidgetBundle {
    var body: some Widget {
        MinimalWordWidget()
        ContextualExampleWidget()
        DailyLearningJournalWidget()
        InteractiveRecallWidget()
    }
}
