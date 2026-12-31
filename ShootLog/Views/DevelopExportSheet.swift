import SwiftUI

/// 現像書き出しのモーダルシート。設定 → 実行中 → 完了 / 失敗 を状態で切り替える。
struct DevelopExportSheet: View {
    @Bindable var contentViewModel: ContentViewModel
    @Bindable var viewModel: DevelopExportViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xLarge + Spacing.xSmall) {
            SheetHeader(
                title: "develop.export.title",
                subtitle: "develop.export.editsBakedNote",
                systemImage: "square.and.arrow.up"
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

    // シート外周の余白。見出し・フォームのカード・ボタン列の左右端をこの値で揃える
    private static let sheetPadding: CGFloat = 20

    // MARK: - 設定

    private var configuringView: some View {
        VStack(alignment: .leading, spacing: Spacing.xLarge) {
            FormCard {
                LabeledContent("develop.export.format") {
                    Picker("develop.export.format", selection: $viewModel.outputFormat) {
                        ForEach(DevelopExportViewModel.OutputFormat.allCases) { format in
                            Text(format.displayName).tag(format)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel("develop.export.format")
                }

                if viewModel.outputFormat == .jpeg {
                    LabeledContent("develop.export.jpegQuality") {
                        Picker("develop.export.jpegQuality", selection: $viewModel.jpegQuality) {
                            ForEach(UpscaleExportViewModel.JPEGQuality.allCases) { quality in
                                Text(quality.displayName).tag(quality)
                            }
                        }
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityLabel("develop.export.jpegQuality")
                    }
                }

                LabeledContent("develop.export.colorSpace") {
                    Picker("develop.export.colorSpace", selection: $viewModel.colorSpace) {
                        ForEach(ExportColorSpace.allCases) { space in
                            Text(space.displayName).tag(space)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel("develop.export.colorSpace")
                }
                .disabled(viewModel.applySuperResolution)

                if viewModel.applySuperResolution, viewModel.colorSpace != .sRGB {
                    Text("develop.export.colorSpace.superResolutionNote")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                superResolutionSection
            }
            .pickerStyle(.menu)

            HStack {
                Spacer()
                Button("common.cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("develop.export.start") { contentViewModel.startDevelopExport() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!viewModel.canStart)
            }
        }
    }

    @ViewBuilder
    private var superResolutionSection: some View {
        LabeledContent("develop.export.superResolution") {
            Toggle("develop.export.superResolution", isOn: $viewModel.applySuperResolution)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }

        if viewModel.applySuperResolution {
            LabeledContent("develop.export.superResolution.scale") {
                Picker("develop.export.superResolution.scale", selection: $viewModel.superResolutionScale) {
                    ForEach(viewModel.availableSuperResolutionScales) { scale in
                        Text(scale.displayName).tag(scale)
                    }
                }
                .labelsHidden()
                .fixedSize()
                .accessibilityLabel("develop.export.superResolution.scale")
            }

            if viewModel.exceedsSizeLimit {
                VStack(alignment: .leading, spacing: Spacing.small) {
                    Text("develop.export.superResolution.tooLarge")
                        .font(.caption)
                        .foregroundStyle(Color.statusCritical)
                    if viewModel.canReduceSuperResolutionScale {
                        Button("develop.export.superResolution.reduceScale") {
                            viewModel.reduceSuperResolutionScale()
                        }
                        .controlSize(.small)
                    }
                }
            }
        }
    }

    // MARK: - 実行中

    private var runningView: some View {
        VStack(alignment: .leading, spacing: Spacing.xLarge) {
            switch viewModel.stage {
            case .developing:
                ProgressView { Text("develop.export.stage.developing") }
                    .accessibilityLabel("develop.export.stage.developing")
            case .upscaling:
                ProgressView(value: viewModel.upscaleProgress) {
                    Text("develop.export.stage.upscaling")
                }
                .accessibilityLabel("develop.export.stage.upscaling")
            }

            HStack {
                if viewModel.state.isCancelling {
                    Text("develop.export.cancelling")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("common.cancel") { viewModel.cancel() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(viewModel.state.isCancelling)
            }
        }
    }

    // MARK: - 完了

    private func finishedView(url: URL) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xLarge) {
            ExportResultRow(title: "develop.export.finished.title", url: url)

            HStack {
                ExternalAppMenu(
                    apps: contentViewModel.externalApps,
                    onSelect: { adapter in contentViewModel.openInExternalApp(url: url, adapter: adapter) }
                )

                Button("develop.export.finished.revealInFinder") {
                    contentViewModel.revealDevelopExportOutputInFinder()
                }

                Spacer()

                Button("common.close") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    // MARK: - 失敗

    private func failedView(error: ShootLogError) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xLarge) {
            ExportFailureRow(title: "develop.export.failed.title", message: error.errorDescription ?? "")

            HStack {
                Spacer()
                Button("common.close") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("develop.export.failed.retry") { viewModel.state = .configuring }
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}

private extension DevelopExportViewModel.State {
    var isCancelling: Bool {
        if case .cancelling = self { return true }
        return false
    }
}
