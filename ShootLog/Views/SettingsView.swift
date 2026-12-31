import SwiftUI

// アプリ設定画面（Settings Scene から⌘,またはアプリメニュー「設定…」で開かれる）
// 「一般」タブで起動時の既定値とパフォーマンス設定を、「連携アプリ」タブで外部アプリ連携を管理する
struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsTab()
                .tabItem {
                    Label("settings.tab.general", systemImage: "gearshape")
                }

            IntegrationSettingsTab()
                .tabItem {
                    Label("settings.tab.integration", systemImage: "app.connected.to.app.below.fill")
                }

            AcknowledgementsView()
                .tabItem {
                    Label("settings.tab.acknowledgements", systemImage: "text.book.closed")
                }
        }
        // 高さは小さい画面でも収まる値に固定する。「一般」タブは5セクションあり、収まらない分はスクロールする
        .frame(width: 460, height: 600)
    }
}

// 「一般」タブの中身。設定値はすべて UserDefaults（AppSettingsKeys）へ保存し、
// ContentViewModel / SlideshowViewModel / ImageLoader が起動時に既定値として読み込む
private struct GeneralSettingsTab: View {
    @AppStorage(AppSettingsKeys.defaultViewModeID)
    private var defaultViewModeID = AppSettingsKeys.defaultViewModeIDDefault
    @AppStorage(AppSettingsKeys.defaultFavoritesOnly)
    private var defaultFavoritesOnly = AppSettingsKeys.defaultFavoritesOnlyDefault
    @AppStorage(AppSettingsKeys.defaultInspectorVisible)
    private var defaultInspectorVisible = AppSettingsKeys.defaultInspectorVisibleDefault
    @AppStorage(AppSettingsKeys.slideshowAutoplay)
    private var slideshowAutoplay = AppSettingsKeys.slideshowAutoplayDefault
    @AppStorage(AppSettingsKeys.slideshowInterval)
    private var slideshowInterval = AppSettingsKeys.slideshowIntervalDefault
    @AppStorage(AppSettingsKeys.thumbnailQuality)
    private var thumbnailQualityRaw = ThumbnailQuality.standard.rawValue
    @AppStorage(AppSettingsKeys.networkConcurrency)
    private var networkConcurrency = AppSettingsKeys.networkConcurrencyDefault
    @AppStorage(AppSettingsKeys.previewProxyLongEdge)
    private var previewProxyLongEdge = AppSettingsKeys.previewProxyLongEdgeDefault
    @AppStorage(AppSettingsKeys.previewCacheMaxBytes)
    private var previewCacheMaxBytes = AppSettingsKeys.previewCacheMaxBytesDefault
    @AppStorage(AppSettingsKeys.developBaseCacheMaxBytes)
    private var developBaseCacheMaxBytes = AppSettingsKeys.developBaseCacheMaxBytesDefault
    @AppStorage(AppSettingsKeys.folderHistoryLimit)
    private var folderHistoryLimit = AppSettingsKeys.folderHistoryLimitDefault

    @State private var showClearCacheConfirm = false
    @State private var showQualityChangeNotice = false

    // プレビュー解像度の選択肢（長辺px）。24〜45MPの全画面Retina表示で劣化を感じにくい範囲。
    private static let previewProxyOptions = [2560, 3200, 4096]
    private static let bytesPerGB = 1024 * 1024 * 1024

    // UserDefaults にはバイト数で保存し、UI では GB 単位で増減する
    private var previewCacheLimitGB: Binding<Int> {
        Binding(
            get: { max(1, previewCacheMaxBytes / Self.bytesPerGB) },
            set: { previewCacheMaxBytes = $0 * Self.bytesPerGB }
        )
    }
    private var developBaseCacheLimitGB: Binding<Int> {
        Binding(
            get: { max(1, developBaseCacheMaxBytes / Self.bytesPerGB) },
            set: { developBaseCacheMaxBytes = $0 * Self.bytesPerGB }
        )
    }

    var body: some View {
        Form {
            Section("settings.section.display") {
                Picker("settings.startupMode", selection: $defaultViewModeID) {
                    ForEach(ViewModeRegistry.shared.enabledModes, id: \.id) { mode in
                        Text(mode.displayName).tag(mode.id)
                    }
                }
                .accessibilityLabel("settings.startupMode")
                Toggle("settings.startupFavoritesOnly", isOn: $defaultFavoritesOnly)
                Toggle("settings.startupInspector", isOn: $defaultInspectorVisible)
            }

            Section("settings.section.slideshow") {
                Toggle("settings.slideshow.autoplay", isOn: $slideshowAutoplay)
                Stepper(
                    "settings.slideshow.interval \(slideshowInterval, specifier: "%.1f")",
                    value: $slideshowInterval, in: 1.0...10.0, step: 0.5
                )
                .accessibilityLabel("a11y.settings.slideshowInterval")
            }

            Section("settings.section.performance") {
                Picker("settings.thumbnailQuality", selection: $thumbnailQualityRaw) {
                    ForEach(ThumbnailQuality.allCases) { quality in
                        Text(quality.displayName).tag(quality.rawValue)
                    }
                }
                .accessibilityLabel("settings.thumbnailQuality")
                .onChange(of: thumbnailQualityRaw) { _, _ in
                    showQualityChangeNotice = true
                }
                Stepper(
                    "settings.networkConcurrency \(networkConcurrency)",
                    value: $networkConcurrency, in: 1...8
                )
                .accessibilityLabel("a11y.settings.networkConcurrency")
                Picker("settings.previewResolution", selection: $previewProxyLongEdge) {
                    ForEach(Self.previewProxyOptions, id: \.self) { edge in
                        Text(verbatim: "\(edge) px").tag(edge)
                    }
                }
                .accessibilityLabel("settings.previewResolution")
                Text("settings.performance.note")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("settings.section.cache") {
                Stepper(
                    "settings.previewCacheLimit \(previewCacheLimitGB.wrappedValue)",
                    value: previewCacheLimitGB, in: 1...32
                )
                .accessibilityLabel("a11y.settings.previewCacheLimit")
                Stepper(
                    "settings.developBaseCacheLimit \(developBaseCacheLimitGB.wrappedValue)",
                    value: developBaseCacheLimitGB, in: 1...16
                )
                .accessibilityLabel("a11y.settings.developBaseCacheLimit")
                Button("settings.cache.clear", role: .destructive) {
                    showClearCacheConfirm = true
                }
                .accessibilityLabel("settings.cache.clear")
            }

            Section("settings.section.folderHistory") {
                Stepper("settings.folderHistory.limit \(folderHistoryLimit)", value: $folderHistoryLimit, in: 5...20)
                    .accessibilityLabel("a11y.settings.folderHistoryLimit")
            }
        }
        .formStyle(.grouped)
        .alert("settings.cache.clear.confirm.title", isPresented: $showClearCacheConfirm) {
            Button("common.delete", role: .destructive) {
                // サムネイル・プレビュープロキシ・現像ベースの3キャッシュをまとめて削除する。
                // ファイル削除はMainActor外で実行する
                Task.detached(priority: .utility) { ImageLoader.shared.clearDiskCache() }
                Task { await PreviewCacheStore.shared.clearAll() }
                Task { await ImageDevelopmentEngine.shared.clearDiskCaches() }
                Task { await PhotosLibraryAssetExporter.shared.clearAll() }
            }
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("settings.cache.clear.confirm.message")
        }
        .alert("settings.quality.changed.title", isPresented: $showQualityChangeNotice) {
            Button("common.ok") {}
        } message: {
            Text("settings.quality.changed.message")
        }
    }
}

#Preview {
    SettingsView()
        .modelContainer(for: IntegrationAppSetting.self, inMemory: true)
}
