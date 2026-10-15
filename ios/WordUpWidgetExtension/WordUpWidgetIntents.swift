import AppIntents
import AVFoundation
import WidgetKit

private let widgetAppGroup = "group.com.wordupdaily.wordupDaily"
private let wordUpWidgetKinds = [
    "WordUpMinimalWidget",
    "WordUpContextualWidget",
    "WordUpDailyWidget",
    "WordUpRecallWidget"
]

private func readIntentStringList(_ defaults: UserDefaults?, _ key: String) -> [String] {
    guard let raw = defaults?.string(forKey: key),
          let data = raw.data(using: .utf8),
          let values = try? JSONSerialization.jsonObject(with: data) as? [String]
    else { return [] }
    return values
}

private func writeIntentStringList(_ values: [String], _ defaults: UserDefaults?, _ key: String) {
    guard let data = try? JSONSerialization.data(withJSONObject: values),
          let raw = String(data: data, encoding: .utf8) else { return }
    defaults?.set(raw, forKey: key)
}

@available(iOS 17.0, *)
private func reloadWordUpWidgets() {
    wordUpWidgetKinds.forEach { WidgetCenter.shared.reloadTimelines(ofKind: $0) }
}

@available(iOS 17.0, *)
struct NextWidgetWordIntent: AppIntent {
    static var title: LocalizedStringResource = "Yeni kelime"
    static var description = IntentDescription("Widget'ta gösterilen kelimeyi değiştirir.")

    func perform() async throws -> some IntentResult {
        let defaults = UserDefaults(suiteName: widgetAppGroup)
        let order = readIntentStringList(defaults, "widget_selection_order")
        let current = defaults?.string(forKey: "widget_current_word_id") ?? ""
        if !order.isEmpty {
            let index = order.firstIndex(of: current) ?? -1
            let nextId = order[(index + 1) % order.count]
            defaults?.set(nextId, forKey: "widget_current_word_id")
            var recent = readIntentStringList(defaults, "widget_recent_ids")
            recent.removeAll(where: { $0 == nextId })
            recent.append(nextId)
            writeIntentStringList(Array(recent.suffix(8)), defaults, "widget_recent_ids")
            let dateFormatter = DateFormatter()
            dateFormatter.locale = Locale(identifier: "en_US_POSIX")
            dateFormatter.timeZone = .current
            dateFormatter.dateFormat = "yyyy-MM-dd"
            let today = dateFormatter.string(from: .now)
            var shown = readIntentStringList(defaults, "widget_shown_today")
            if defaults?.string(forKey: "widget_shown_date") != today {
                shown = []
            }
            if !shown.contains(nextId) { shown.append(nextId) }
            var seenIds = readIntentStringList(defaults, "widget_seen_word_ids")
            let seenBefore = seenIds.contains(nextId)
            if !seenBefore { seenIds.append(nextId) }
            let newShownDate = defaults?.string(forKey: "widget_new_shown_date") ?? ""
            var newShown = newShownDate == today
                ? readIntentStringList(defaults, "widget_new_shown_today")
                : []
            let progressData = (defaults?.string(forKey: "widget_progress_catalog") ?? "{}").data(using: .utf8)
            let progress = (try? JSONSerialization.jsonObject(with: progressData ?? Data())) as? [String: [String: Any]] ?? [:]
            let status = progress[nextId]?["status"] as? String ?? "new"
            let studyDate = defaults?.string(forKey: "widget_study_date") ?? ""
            let studyCount = studyDate == today ? (defaults?.integer(forKey: "widget_study_count") ?? 0) : 0
            let goal = max(defaults?.integer(forKey: "widget_daily_goal") ?? 10, 0)
            if !seenBefore && status == "new" && max(studyCount, newShown.count) < goal {
                newShown.append(nextId)
            }
            defaults?.set(today, forKey: "widget_shown_date")
            writeIntentStringList(shown, defaults, "widget_shown_today")
            writeIntentStringList(seenIds, defaults, "widget_seen_word_ids")
            defaults?.set(today, forKey: "widget_new_shown_date")
            writeIntentStringList(newShown, defaults, "widget_new_shown_today")
        } else {
            let next = (defaults?.integer(forKey: "widget_word_offset") ?? 0) + 1
            defaults?.set(next, forKey: "widget_word_offset")
        }
        let mode = defaults?.string(forKey: "widget_mode") ?? "smart"
        let hours = defaults?.integer(forKey: "widget_interval_hours") ?? 2
        let nextDate: Date
        if mode == "daily" {
            nextDate = Calendar.current.startOfDay(for: .now).addingTimeInterval(24 * 60 * 60)
        } else if hours <= 0 {
            nextDate = .distantFuture
        } else {
            nextDate = .now.addingTimeInterval(TimeInterval(hours * 60 * 60))
        }
        defaults?.set(ISO8601DateFormatter().string(from: nextDate), forKey: "widget_next_change_at")
        defaults?.set(false, forKey: "widget_recall_revealed")
        defaults?.set(false, forKey: "widget_surprise_revealed")
        reloadWordUpWidgets()
        return .result()
    }
}

@available(iOS 17.0, *)
struct RevealSurpriseWidgetIntent: AppIntent {
    static var title: LocalizedStringResource = "Sürprizi aç"
    static var description = IntentDescription("Kelimenin anlamını ve örnek cümlenin çevirisini gösterir.")

    func perform() async throws -> some IntentResult {
        UserDefaults(suiteName: widgetAppGroup)?.set(true, forKey: "widget_surprise_revealed")
        reloadWordUpWidgets()
        return .result()
    }
}

@available(iOS 17.0, *)
struct ToggleRecallWidgetIntent: AppIntent {
    static var title: LocalizedStringResource = "Cevabı göster"
    static var description = IntentDescription("Kelimenin Türkçe anlamını gösterir veya gizler.")

    func perform() async throws -> some IntentResult {
        let defaults = UserDefaults(suiteName: widgetAppGroup)
        let revealed = defaults?.bool(forKey: "widget_recall_revealed") ?? false
        defaults?.set(!revealed, forKey: "widget_recall_revealed")
        reloadWordUpWidgets()
        return .result()
    }
}

@available(iOS 17.0, *)
struct SpeakWidgetWordIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource = "İngilizceyi seslendir"
    static var description = IntentDescription("İngilizce kelimeyi veya örnek cümleyi sesli okur.")

    @Parameter(title: "Kelime") var word: String

    init() { word = "" }
    init(word: String) { self.word = word }

    func perform() async throws -> some IntentResult {
        await WidgetSpeechPlayer.shared.speak(word)
        return .result()
    }
}

@MainActor
private final class WidgetSpeechPlayer: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = WidgetSpeechPlayer()

    private let synthesizer = AVSpeechSynthesizer()
    private var continuation: CheckedContinuation<Void, Never>?
    private var activeUtterance: ObjectIdentifier?

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String) async {
        let word = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty else { return }

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
            continuation?.resume()
            continuation = nil
            activeUtterance = nil
        }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)

        await withCheckedContinuation { continuation in
            self.continuation = continuation
            let utterance = AVSpeechUtterance(string: word)
            activeUtterance = ObjectIdentifier(utterance)
            utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
            utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.88
            synthesizer.speak(utterance)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            guard activeUtterance == ObjectIdentifier(utterance) else { return }
            activeUtterance = nil
            continuation?.resume()
            continuation = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            guard activeUtterance == ObjectIdentifier(utterance) else { return }
            activeUtterance = nil
            continuation?.resume()
            continuation = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}
