import Foundation
import AVFoundation
import SoundAnalysis
import Observation
import SwiftData

// MARK: - Mic → Apple AI (SoundAnalysis) pipeline
// Background thread ပေါ်မှာ run လို့ nonisolated ထားတယ်

nonisolated final class SoundPipeline: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private var analyzer: SNAudioStreamAnalyzer?
    private var observer: ResultsObserver?

    func start(onResults: @escaping @Sendable ([(String, Double)]) -> Void) throws {
        // Screen ပိတ်ထားလည်း ဆက်အလုပ်လုပ်ဖို့ Background Modes → Audio ဖွင့်ထားရမယ်
        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.record, mode: .measurement)
        try audioSession.setActive(true)

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)

        let analyzer = SNAudioStreamAnalyzer(format: format)
        let request = try SNClassifySoundRequest(classifierIdentifier: .version1)
        let observer = ResultsObserver(onResults: onResults)
        try analyzer.add(request, withObserver: observer)
        self.analyzer = analyzer
        self.observer = observer

        input.installTap(onBus: 0, bufferSize: 8192, format: format) { [weak self] buffer, time in
            // အသံကို AI ဆီ တိုက်ရိုက်ပို့ (ဖိုင်အဖြစ် လုံးဝ မသိမ်း)
            self?.analyzer?.analyze(buffer, atAudioFramePosition: time.sampleTime)
        }

        engine.prepare()
        try engine.start()
    }

    /// ဖုန်းဝင်လာတာစတဲ့ ကြားဖြတ်မှုပြီးရင် ပြန်စ
    func resume() {
        guard !engine.isRunning else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        try? engine.start()
    }

    func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        analyzer?.completeAnalysis()
        analyzer = nil
        observer = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

nonisolated final class ResultsObserver: NSObject, SNResultsObserving, @unchecked Sendable {
    private let onResults: @Sendable ([(String, Double)]) -> Void

    init(onResults: @escaping @Sendable ([(String, Double)]) -> Void) {
        self.onResults = onResults
    }

    func request(_ request: SNRequest, didProduce result: SNResult) {
        guard let result = result as? SNClassificationResult else { return }
        // ထိပ်ဆုံး ၅ ခုကို ပို့ (ဟောက်သံက ဒုတိယ/တတိယ နေရာမှာ ရှိနေတတ်လို့)
        let top = result.classifications.prefix(5).map { ($0.identifier, $0.confidence) }
        onResults(top)
    }

    func request(_ request: SNRequest, didFailWithError error: Error) {
        print("Sound analysis failed: \(error)")
    }
}

// MARK: - UI နဲ့ ချိတ်ပြီး ရလဒ်ကို မှတ်တမ်းတင်တဲ့ အပိုင်း

@MainActor
@Observable
final class SleepRecorder {
    private(set) var isRunning = false
    private(set) var liveLabel = "—"
    private(set) var eventCount = 0
    var errorMessage: String?

    /// AI သေချာမှု ဒီထက်နိမ့်ရင် မရေတွက် (မှားသတိပေးမှု လျှော့ဖို့)
    static let threshold = 0.8
    /// ဒီစက္ကန့်အတွင်း ထပ်ကြားရင် ဖြစ်ရပ်တစ်ခုတည်းအဖြစ် ပေါင်း
    static let mergeGap: TimeInterval = 3

    @ObservationIgnored private let pipeline = SoundPipeline()
    @ObservationIgnored private var session: SleepSession?
    @ObservationIgnored private var context: ModelContext?
    @ObservationIgnored private var openEvent: SoundEvent?
    @ObservationIgnored private var openEventLastSeen = Date.distantPast
    @ObservationIgnored private var interruptionToken: NSObjectProtocol?

    func start(session: SleepSession, context: ModelContext) async {
        errorMessage = nil
        let granted = await AVAudioApplication.requestRecordPermission()
        guard granted else {
            errorMessage = "マイクの使用が許可されていません。設定アプリから許可してください。"
            return
        }

        self.session = session
        self.context = context
        eventCount = 0
        liveLabel = "🤫 静か"

        do {
            try pipeline.start { [weak self] results in
                Task { @MainActor in self?.handle(results) }
            }
            isRunning = true
            observeInterruptions()
        } catch {
            errorMessage = "記録を開始できませんでした: \(error.localizedDescription)"
        }
    }

    func stop() {
        pipeline.stop()
        session?.endDate = .now
        try? context?.save()
        if let interruptionToken {
            NotificationCenter.default.removeObserver(interruptionToken)
        }
        interruptionToken = nil
        isRunning = false
        openEvent = nil
        session = nil
    }

    private func handle(_ results: [(String, Double)]) {
        let now = Date()
        if let match = results.first(where: { SoundKind(rawValue: $0.0) != nil && $0.1 >= Self.threshold }),
           let kind = SoundKind(rawValue: match.0) {
            liveLabel = "\(kind.emoji) \(kind.title) \(Int(match.1 * 100))%"
            record(kind, confidence: match.1, at: now)
        } else {
            // စကားပြောသံ စတာတွေကို ပြလည်းမပြ၊ သိမ်းလည်းမသိမ်း (privacy)
            liveLabel = results.first?.0 == "silence" ? "🤫 静か" : "…"
        }
    }

    private func record(_ kind: SoundKind, confidence: Double, at now: Date) {
        if let event = openEvent,
           event.label == kind.rawValue,
           now.timeIntervalSince(openEventLastSeen) <= Self.mergeGap {
            event.duration = now.timeIntervalSince(event.startDate)
            event.confidence = max(event.confidence, confidence)
        } else {
            guard let session, let context else { return }
            let event = SoundEvent(startDate: now, duration: 1, label: kind.rawValue, confidence: confidence)
            context.insert(event)
            event.session = session
            openEvent = event
            eventCount += 1
        }
        openEventLastSeen = now
    }

    private func observeInterruptions() {
        interruptionToken = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard raw == AVAudioSession.InterruptionType.ended.rawValue else { return }
            Task { @MainActor in self?.pipeline.resume() }
        }
    }
}
