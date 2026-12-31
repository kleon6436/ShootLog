import SwiftUI
import AppKit

// セルの右クリックメニューが呼ぶアクション束。PhotoListView を presentational なまま保つため
// （ViewModel を直接注入しない）、組み立ては呼び出し側（SidebarModeView）の責務とする。
// 各アクションは対象写真を選択状態にしてから既存の選択依存APIを呼ぶ実装を想定する
struct PhotoContextMenuActions {
    // 「外部アプリで開く」に並べるアダプター一覧。Launch Services への照会が
    // セル数×アダプタ数だけ走らないよう、呼び出し側で1度だけ評価して渡す
    let externalApps: [any ExternalAppProtocol]
    let openInExternalApp: (Photo, any ExternalAppProtocol) -> Void
    let toggleFavorite: (Photo) -> Void
    let toggleSuccessTag: (Photo, SuccessTagCategory) -> Void
    let showDevelopPanel: (Photo) -> Void
    let rotate: (Photo) -> Void
    let copyFileName: (Photo) -> Void
    let copyFilePath: (Photo) -> Void
    let reanalyzeAI: (Photo) -> Void
}

// 左サイドバーの写真一覧（adaptiveグリッド。幅に応じて1↔2列に自動切替）
struct PhotoListView: View {
    let photos: [Photo]
    @Binding var selection: Photo?
    let contextMenuActions: PhotoContextMenuActions
    // フォルダスキャン時の属性スナップショット。サムネイルのディスクキャッシュキー算出で再利用する
    var fileAttributesSnapshots: [URL: FileAttributesSnapshot] = [:]
    // ダブルクリックで写真を大きく開く（写真.app・Finder と同じ「ダブルクリック＝開く」）
    var onOpen: (Photo) -> Void = { _ in }

    // minimum/maximum のみ指定し、閾値は意図的にハードコードしない（LazyVGridのadaptive挙動に一任）
    // セル間隔(10) < 外周padding(Spacing.xLarge=12)で階層をつくる
    private let columns = [GridItem(.adaptive(minimum: 120, maximum: 240), spacing: 10)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(photos) { photo in
                    PhotoGridCell(
                        photo: photo,
                        isSelected: selection?.id == photo.id,
                        snapshot: fileAttributesSnapshots[photo.fileURL],
                        actions: contextMenuActions,
                        onSelect: { selection = photo },
                        onOpen: {
                            selection = photo
                            onOpen(photo)
                        }
                    )
                }
            }
            .padding(Spacing.xLarge)
        }
    }
}

// MARK: - Grid Cell

private struct PhotoGridCell: View {
    let photo: Photo
    let isSelected: Bool
    let snapshot: FileAttributesSnapshot?
    let actions: PhotoContextMenuActions
    let onSelect: () -> Void
    let onOpen: () -> Void
    @State private var vm = PhotoThumbnailViewModel()
    @State private var isHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // セルの縦横比。写真の向きに関わらず全セルを同じ形に揃える
    private static let cellAspectRatio: CGFloat = 3 / 2
    // 選択リングの太さと、画像との間に空けるギャップ
    private static let selectionRingWidth: CGFloat = 2.5
    private static let selectionRingGap: CGFloat = 2

    private var availability: PhotoActionAvailability {
        PhotoActionAvailability(photo: photo, hasExternalApps: !actions.externalApps.isEmpty)
    }

    var body: some View {
        // 画像自身の縦横比でセルの高さが変わらないよう、枠（Color.clear）で形を決めてから画像を重ねる。
        // 画像に直接 aspectRatio(.fit) を掛けると、縦位置の写真だけセルが縦長になり列が不揃いになる
        Color.clear
            .aspectRatio(Self.cellAspectRatio, contentMode: .fit)
            .overlay { thumbnailView }
            .animation(.easeOut(duration: 0.2), value: vm.thumbnail != nil)
            .clipShape(RoundedRectangle(cornerRadius: CornerRadius.thumbnail))
            .overlay {
                // 暗い写真が暗い背景に溶けないよう、ごく薄い輪郭を内側に引く
                RoundedRectangle(cornerRadius: CornerRadius.thumbnail)
                    .strokeBorder(Color.cardBorder, lineWidth: 0.5)
            }
            .overlay(alignment: .bottomTrailing) {
                if photo.isFavorite {
                    favoriteBadge
                        .transition(.scale(scale: 0.5).combined(with: .opacity))
                }
            }
            .animation(.snappy(duration: 0.2), value: photo.isFavorite)
            .overlay {
                // 選択リングは画像の外側にギャップを空けて同心に描く（Listの選択ハイライトの代替）
                if isSelected {
                    RoundedRectangle(cornerRadius: CornerRadius.thumbnail + Self.selectionRingGap + Self.selectionRingWidth)
                        .strokeBorder(Color.accentColor, lineWidth: Self.selectionRingWidth)
                        .padding(-(Self.selectionRingGap + Self.selectionRingWidth))
                }
            }
            .scaleEffect(isHovering && !reduceMotion ? 1.02 : 1)
            // .elevation(.card)相当のシャドウをホバー時のみ適用する（選択変更では動かさないためisHoveringにだけ紐付ける）
            .shadow(
                color: isHovering ? Elevation.card.color : .clear,
                radius: isHovering ? Elevation.card.radius : 0,
                x: 0,
                y: isHovering ? Elevation.card.yOffset : 0
            )
            .animation(.easeOut(duration: 0.15), value: isHovering)
            .onHover { isHovering = $0 }
            .contentShape(Rectangle())
            .onTapGesture { onSelect() } // Listの暗黙選択動作の代替
            // 1回目のクリックで選択を待たせないよう、ダブルクリックは同時認識にする
            .simultaneousGesture(TapGesture(count: 2).onEnded { onOpen() })
            // メニュー項目自体は対象写真を選択してから実行するため、ここでは選択を先取りしない
            // （メニューを開いただけで選択が動くのを避ける）
            .contextMenu { contextMenuItems }
            .help(photo.displayFileName) // キャプション行を廃止したため、ファイル名はツールチップで提供する
            .accessibilityLabel(accessibilityLabelText)
            .accessibilityAddTraits(.isButton)
            // タップ系のジェスチャーが2つあるため、VoiceOver などの既定アクションは「選択」と明示する
            .accessibilityAction { onSelect() }
            .task { await vm.load(photo: photo, snapshot: snapshot) }
    }

    private var favoriteBadge: some View {
        Circle()
            .fill(Color.photoBadgeScrim)
            .frame(width: 18, height: 18)
            .overlay {
                Image(systemName: "star.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.favoriteStar)
            }
            .padding(5)
            .accessibilityHidden(true) // 状態はセル全体のaccessibilityLabelで伝える
    }

    // 型チェックの負荷を避けるため、メニュー本体は body から切り出す
    @ViewBuilder
    private var contextMenuItems: some View {
        Menu("contextMenu.openWith") {
            ForEach(actions.externalApps, id: \.id) { adapter in
                Button { actions.openInExternalApp(photo, adapter) } label: {
                    Label(adapter.displayName, systemImage: adapter.symbolName)
                }
            }
        }
        .disabled(!availability.canOpenExternally)

        Button(photo.isFavorite ? "contextMenu.favorite.remove" : "contextMenu.favorite.add") {
            actions.toggleFavorite(photo)
        }

        Menu("contextMenu.successTag") {
            ForEach(SuccessTagCategory.allCases, id: \.self) { tag in
                // チェックマークの描画はOS標準のメニュー用Toggleに任せる（AICategoryFilterMenuと同じ方式）
                Toggle(isOn: successTagBinding(for: tag)) {
                    Text(tag.displayName)
                }
            }
        }

        Divider()

        Button("contextMenu.develop") { actions.showDevelopPanel(photo) }
            .disabled(!availability.canDevelop)

        Button("contextMenu.rotate") { actions.rotate(photo) }

        // 分類・診断の済み／失敗に関わらず、この写真の被写体認識と画質診断をやり直す
        Button("contextMenu.reanalyzeAI") { actions.reanalyzeAI(photo) }

        Divider()

        Button("contextMenu.copyFileName") { actions.copyFileName(photo) }

        // iCloud写真のパスは eviction 対象の一時キャッシュを指すため項目自体を出さない
        if availability.canCopyPath {
            Button("contextMenu.copyPath") { actions.copyFilePath(photo) }
        }
    }

    private func successTagBinding(for tag: SuccessTagCategory) -> Binding<Bool> {
        Binding(
            get: { photo.successTags.contains(tag) },
            set: { _ in actions.toggleSuccessTag(photo, tag) }
        )
    }

    private var accessibilityLabelText: String {
        photo.isFavorite
            ? String(localized: "a11y.photo.favorite \(photo.displayFileName)")
            : photo.displayFileName
    }

    @ViewBuilder
    private var thumbnailView: some View {
        if let thumbnail = vm.thumbnail {
            Image(nsImage: thumbnail)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fill)
                .transition(.opacity)
        } else {
            // 読み込み中はスピナーを並べず、静かなプレースホルダーにする（数百枚のセルで一斉に回ると騒がしい）
            Rectangle()
                .fill(.quaternary)
                .overlay {
                    Image(systemName: "photo")
                        .font(.title3)
                        .foregroundStyle(.quaternary)
                        .accessibilityHidden(true)
                }
        }
    }
}
