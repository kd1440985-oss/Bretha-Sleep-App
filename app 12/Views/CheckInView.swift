import SwiftUI

// MARK: - おやすみ前チェック

struct CheckInView: View {
    var onStart: (CheckIn) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var checkIn = CheckIn()

    private var bedtimeText: String {
        SleepAnalyzer.timeText(AppSettings.bedtimeMinutes)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("今日の様子をえらんでください")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)

                    HStack(spacing: 12) {
                        Image(systemName: "clock").foregroundStyle(Theme.accentLight)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("目標の就寝時刻").font(.caption2).foregroundStyle(Theme.muted)
                            Text("今日 \(bedtimeText)").font(.subheadline.bold())
                        }
                        Spacer()
                        Text("プロフィールで変更").font(.caption2).foregroundStyle(Theme.faint)
                    }
                    .card()

                    OptionRow(title: "今日の調子", selection: $checkIn.condition)
                    OptionRow(title: "寝る前の食事", selection: $checkIn.meal)
                    OptionRow(title: "お酒", selection: $checkIn.alcohol)
                    OptionRow(title: "カフェイン", selection: $checkIn.caffeine)
                    OptionRow(title: "寝る姿勢", selection: $checkIn.posture)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("メモ（任意）").font(.subheadline.weight(.medium))
                        TextField("例：夕食が遅かった、仕事が忙しかった", text: $checkIn.note, axis: .vertical)
                            .lineLimit(2...4)
                            .padding(12)
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: 0x3A3166)))
                            .onChange(of: checkIn.note) { _, value in
                                if value.count > 200 { checkIn.note = String(value.prefix(200)) }
                            }
                        Text("\(checkIn.note.count) / 200")
                            .font(.caption2)
                            .foregroundStyle(Theme.faint)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }

                    Label("Phone は枕の下ではなく、枕元の台に置いてください。",
                          systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
                .padding(20)
            }
            .background(NightBackground())
            .safeAreaInset(edge: .bottom) {
                Button {
                    onStart(checkIn)
                } label: {
                    Label("計測スタート", systemImage: "moon.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(Theme.bg)
            }
            .navigationTitle("おやすみ前チェック")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }
}

/// 選択肢を横に並べた1行
struct OptionRow<Option: CheckInOption>: View {
    let title: String
    @Binding var selection: Option

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.medium))
            HStack(spacing: 8) {
                ForEach(Option.allCases) { option in
                    ChipButton(title: option.title, selected: option == selection) {
                        selection = option
                    }
                }
            }
        }
    }
}
