import SwiftUI

// AI超解像書き出しのモーダルシート。設定 → 実行中 → 完了 の3段階を状態で切り替える
struct UpscaleExportSheet: View {
    @Bindable var contentViewModel: ContentViewModel
    @Bindable var viewModel: UpscaleExportViewModel
    @Environment(\.dismiss) private var dismiss

    // シート外周の余白。見出し・フォームのカード・ボタン列の左右端をこの値で揃える
    private static let sheetPadding: CGFloat = 20

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xLarge + Spacing.xSmall) {
            // AI生成物であることの開示は設定→実行中→完了を通じて常に見える位置（見出しの補足）に置く
            // (isTrainedAlgorithmicMediaがtrueになるのはaiSuperResolution選択時のみ。
            // 従来方式(Lanczos)は学習済みモデルではないため対象外)
            SheetHeader(
                title: "upscale.configuring.title",
                subtitle: showsAIGeneratedNotice ? "upscale.aiGeneratedDetail.notice" : nil,
                systemImage: "wand.and.sparkles"
            )

            switch viewModel.state {
            case .configuring:
                configuringView
            case .running, .cancelling:
                runningView
            case .finished(let url):
                finishedView(url: url)
            case .failed(let error):
                failedView(error: error)
            }
        }
        .padding(Self.sheetPadding)
        .frame(width: 440)
    }

    private var showsAIGeneratedNotice: Bool {
        viewModel.engineKind == .aiSuperResolution && !viewModel.state.isFailed
    }

    // MARK: - 設定

    private var configuringView: some View {
        VStack(alignment: .leading, spacing: Spacing.xLarge) {
            FormCard {
                LabeledContent("upscale.scaleFactor") {
                    Picker("upscale.scaleFactor", selection: $viewModel.scaleFactor) {
                        ForEach(viewModel.availableScaleFactors) { factor in
                            Text(factor.displayName).tag(factor)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel("upscale.scaleFactor")
                }

                LabeledContent("upscale.engine") {
                    Picker("upscale.engine", selection: $viewModel.engineKind) {
                        ForEach(UpscaleExportViewModel.EngineKind.allCases) { kind in
                            Text(kind.displayName).tag(kind)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel("upscale.engine")
                }

                LabeledContent("upscale.outputFormat") {
                    Picker("upscale.outputFormat", selection: $viewModel.outputFormat) {
                        ForEach(UpscaleExportViewModel.OutputFormat.allCases) { format in
                            Text(format.displayName).tag(format)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel("upscale.outputFormat")
                }

                // TIFF/PNGは可逆形式のため品質の概念が存在せず、選択肢自体を出さない
                if viewModel.outputFormat == .jpeg {
                    LabeledContent("upscale.jpegQuality") {
                        Picker("upscale.jpegQuality", selection: $viewModel.jpegQuality) {
                            ForEach(UpscaleExportViewModel.JPEGQuality.allCases) { quality in
                                Text(quality.displayName).tag(quality)
                            }
                        }
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel("upscale.jpegQuality")
                    }
                }
            }
            .pickerStyle(.menu)

            // 補足はカードの外へ出し、設定行（操作できるもの）と説明（読むだけのもの）を分ける
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                if let duration = viewModel.estimatedDuration {
                    Label(
                        String(localized: "upscale.estimatedDuration \(Self.formattedDuration(duration))"),
                        systemImage: "clock"
                    )
                }
                Label("upscale.editsApplied.note", systemImage: "info.circle")
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            if viewModel.exceedsSizeLimit {
                sizeLimitPrompt
            }

            HStack {
                Spacer()
                Button("common.cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityLabel("common.cancel")
                Button("upscale.start") { contentViewModel.startUpscaleExport() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!viewModel.canStart)
                    .accessibilityLabel("upscale.start")
            }
        }
    }

    // 上限超過時の3択:「倍率を下げる」「縮小して処理する」「中止」
    private var sizeLimitPrompt: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Label("upscale.sizeLimit.exceeded", systemImage: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(Color.statusWarning)

            HStack {
                Button("upscale.sizeLimit.reduceScale") { viewModel.reduceScale() }
                    .disabled(viewModel.engineKind == .aiSuperResolution || viewModel.scaleFactor == .double)
                    .accessibilityLabel("upscale.sizeLimit.reduceScale")
                Button("upscale.sizeLimit.downscaleThenProcess") { viewModel.acceptDownscaledProcessing() }
                    .accessibilityLabel("upscale.sizeLimit.downscaleThenProcess")
                Button("upscale.sizeLimit.abort", role: .cancel) { dismiss() }
                    .accessibilityLabel("upscale.sizeLimit.abort")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
    }

    // MARK: - 実行中

    private var runningView: some View {
        VStack(alignment: .leading, spacing: Spacing.xLarge) {
            HStack(spacing: Spacing.xLarge) {
                ProgressView(value: progressFraction)
                    .accessibilityLabel("upscale.progress")
                    .accessibilityValue(Text(progressPercentText))
                // 進み具合を数値でも示す。桁が変わっても幅が揺れないよう等幅数字にする
                Text(progressPercentText)
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 40, alignment: .trailing)
                    .accessibilityHidden(true)
            }

            HStack {
                if viewModel.state.isCancelling {
                    Text("upscale.cancelling")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("common.cancel") { viewModel.cancel() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(viewModel.state.isCancelling)
                    .accessibilityLabel("common.cancel")
            }
        }
    }

    private var progressFraction: Double {
        if case .running(let fraction) = viewModel.state { return fraction }
        return 0
    }

    private var progressPercentText: String {
        "\(Int(progressFraction * 100))%"
    }

    // MARK: - 完了

    private func finishedView(url: URL) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xLarge) {
            ExportResultRow(title: "upscale.finished.title", url: url)

            HStack {
                ExternalAppMenu(
                    apps: contentViewModel.externalApps,
                    onSelect: { adapter in contentViewModel.openInExternalApp(url: url, adapter: adapter) }
                )

                Button("upscale.finished.revealInFinder") { contentViewModel.revealUpscaleOutputInFinder() }
                    .accessibilityLabel("upscale.finished.revealInFinder")

                Spacer()

                Button("common.close") { dismiss() }
                    .keyboardShortcut(.defaultAction)
                    .accessibilityLabel("common.close")
            }
        }
    }

    // MARK: - 失敗

    private func failedView(error: ShootLogError) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xLarge) {
            ExportFailureRow(title: "upscale.failed.title", message: error.errorDescription ?? "")

            HStack {
                Spacer()
                Button("common.close") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityLabel("common.close")
                Button("upscale.failed.retry") { viewModel.state = .configuring }
                    .keyboardShortcut(.defaultAction)
                    .accessibilityLabel("upscale.failed.retry")
            }
        }
    }

    private static func formattedDuration(_ duration: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = duration >= 60 ? [.minute, .second] : [.second]
        formatter.unitsStyle = .abbreviated
        return formatter.string(from: duration) ?? ""
    }
}

private extension UpscaleExportViewModel.State {
    var isCancelling: Bool {
        if case .cancelling = self { return true }
        return false
    }

    var isFailed: Bool {
        if case .failed = self { return true }
        return false
    }
}
