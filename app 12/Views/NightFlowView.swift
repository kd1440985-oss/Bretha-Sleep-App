import SwiftUI

// MARK: - 計測中 → 分析中 → 朝のレポート

enum NightPhase {
    case monitoring, analyzing, report
}

struct NightFlowView: View {
    var recorder: SleepRecorder
    let session: SleepSession
    var onStop: () -> Void
    var onCancel: () -> Void
    var onClose: () -> Void

    @State private var phase: NightPhase = .monitoring

    var body: some View {
        switch phase {
        case .monitoring:
            MonitoringView(recorder: recorder, session: session, onStop: {
                onStop()
                withAnimation { phase = .analyzing }
            }, onCancel: onCancel)
        case .analyzing:
            AnalyzingView {
                withAnimation { phase = .report }
            }
        case .report:
            NavigationStack {
                ReportView(session: session)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("閉じる", action: onClose)
                        }
                    }
            }
        }
    }
}

// MARK: - 計測中

struct MonitoringView: View {
    var recorder: SleepRecorder
    let session: SleepSession
    var onStop: () -> Void
    var onCancel: () -> Void

    @State private var confirmStop = false
    @State private var confirmCancel = false
    @State private var batteryLevel: Float = -1
    @State private var charging = false

    var body: some View {
        ZStack {
            Color(hex: 0x07060F).ignoresSafeArea()
            RadialGradient(colors: [Color(hex: 0x221A4D), .clear], center: .center, startRadius: 0, endRadius: 380)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Button { confirmCancel = true } label: {
                        Label("キャンセル", systemImage: "xmark").font(.subheadline)
                    }
                    .foregroundStyle(Theme.muted)
                    .confirmationDialog("記録を取り消しますか？", isPresented: $confirmCancel, titleVisibility: .visible) {
                        Button("取り消して戻る", role: .destructive, action: onCancel)
                        Button("記録を続ける", role: .cancel) {}
                    } message: {
                        Text("今夜の記録は保存されません。")
                    }
                    Spacer()
                    HStack(spacing: 8) {
                        Circle().fill(recorder.isRunning ? Theme.good : Theme.faint).frame(width: 8, height: 8)
                        Text(recorder.isRunning ? "記録中…" : "準備中…")
                    }
                    .font(.footnote)
                    .foregroundStyle(recorder.isRunning ? Theme.good : Theme.faint)
                }
                .padding(.top, 8)

                Spacer(minLength: 24)

                ZStack {
                    Circle().stroke(Theme.accentLight.opacity(0.25), lineWidth: 1).frame(width: 236, height: 236)
                    Circle()
                        .stroke(Theme.accentLight.opacity(0.55), lineWidth: 2)
                        .frame(width: 196, height: 196)
                        .shadow(color: Theme.accent.opacity(0.5), radius: 30)
                    Image(systemName: "waveform")
                        .font(.system(size: 64, weight: .medium))
                        .foregroundStyle(Theme.accentLight)
                        .symbolEffect(.variableColor.iterative, isActive: recorder.isRunning)
                }

                Text(session.startDate, style: .timer)
                    .font(.system(size: 52, weight: .light, design: .rounded))
                    .monospacedDigit()
                    .padding(.top, 36)
                Text("いびき・呼吸・咳を記録しています")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)

                if let error = recorder.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(Theme.stop)
                        .multilineTextAlignment(.center)
                        .padding(.top, 16)
                } else {
                    Text("いま：\(recorder.liveLabel)")
                        .font(.subheadline)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Theme.accent.opacity(0.16), in: Capsule())
                        .padding(.top, 18)
                }

                Spacer()

                HStack(spacing: 10) {
                    status("mic.fill", "マイク", recorder.isRunning ? "動作中" : "停止", Theme.good)
                    status("iphone", "画面オフOK", "裏で記録", Theme.accentLight)
                    status(charging ? "battery.100.bolt" : "battery.75", "バッテリー", batteryText, Theme.warn)
                }

                Button("計測を終了") { confirmStop = true }
                    .buttonStyle(PrimaryButtonStyle(color: Theme.stop))
                    .padding(.top, 18)
                    .confirmationDialog("計測を終了しますか？", isPresented: $confirmStop, titleVisibility: .visible) {
                        Button("終了して分析する", action: onStop)
                        Button("続ける", role: .cancel) {}
                    }

                Text("iPhoneは枕の下ではなく、枕元の台に置いてください")
                    .font(.caption2)
                    .foregroundStyle(Theme.faint)
                    .padding(.top, 10)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .foregroundStyle(Theme.text)
        .onAppear {
            // 画面は自動で消えてOK（発熱・電池の節約）
            UIApplication.shared.isIdleTimerDisabled = false
            UIDevice.current.isBatteryMonitoringEnabled = true
        }
        .task {
            while !Task.isCancelled {
                batteryLevel = UIDevice.current.batteryLevel
                charging = [.charging, .full].contains(UIDevice.current.batteryState)
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    private var batteryText: String {
        guard batteryLevel >= 0 else { return "—" }
        let percent = Int(batteryLevel * 100)
        return charging ? "充電中 \(percent)%" : "\(percent)%"
    }

    private func status(_ icon: String, _ title: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 20)).foregroundStyle(color)
            Text(title).font(.caption.bold())
            Text(value).font(.caption2).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(hex: 0x14102A), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(hex: 0x241D45)))
    }
}

// MARK: - 分析中

struct AnalyzingView: View {
    var onDone: () -> Void

    @State private var step = 0
    private let steps = [
        "一晩の音を集計しています",
        "いつもの眠りと比べています",
        "アドバイスを作成しています"
    ]

    var body: some View {
        ZStack {
            NightBackground()
            VStack(spacing: 28) {
                MoonView(size: 100)
                ProgressView()
                    .controlSize(.large)
                    .tint(Theme.accentLight)
                Text("眠りを分析しています…")
                    .font(.title3.bold())
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(steps.indices, id: \.self) { i in
                        HStack(spacing: 10) {
                            Image(systemName: i < step ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(i < step ? Theme.good : Theme.faint)
                            Text(steps[i])
                                .foregroundStyle(i <= step ? Theme.text : Theme.faint)
                        }
                        .font(.subheadline)
                    }
                }
            }
            .padding(32)
        }
        .foregroundStyle(Theme.text)
        .task {
            for i in 1...steps.count {
                try? await Task.sleep(for: .seconds(1.2))
                withAnimation { step = i }
            }
            try? await Task.sleep(for: .seconds(0.5))
            onDone()
        }
    }
}
