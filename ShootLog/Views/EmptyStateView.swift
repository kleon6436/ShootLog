import AppKit
import SwiftData
import SwiftUI

// フォルダ未選択時の空状態ビュー。フォルダ履歴があれば一覧も表示する
struct EmptyStateView: View {
    var onOpenFolder: () -> Void
    var onOpenPhotosLibrary: () -> Void = {}
    var folderHistories: [FolderHistory] = []
    var onRestoreHistory: (FolderHistory) -> Void = { _ in }
    var onDeleteHistory: (FolderHistory) -> Void = { _ in }

    // 削除ボタンを表示する行。行の外へカーソルが出たら nil に戻す
    @State private var hoveredHistoryID: PersistentIdentifier?

    // 履歴行のアイコン square からファイル名までのインセット。Divider の leading と揃える
    private static let historyRowIconLeading: CGFloat = 12
    private static let historyRowIconSize: CGFloat = 30
    private static let historyRowContentGap: CGFloat = 12
    private static let appIconSize: CGFloat = 96

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            // メインの空状態UI。Xcode・写真.app のウェルカム画面と同じく、アプリのアイコンを主役に置く
            VStack(spacing: 20) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: Self.appIconSize, height: Self.appIconSize)
                    .accessibilityHidden(true)

                VStack(spacing: 6) {
                    Text("empty.title")
                        .font(.title.weight(.semibold))
                    Text("empty.subtitle")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 460)
                }

                HStack(spacing: 12) {
                    Button(action: onOpenFolder) {
                        Label("empty.openFolder.button", systemImage: "folder")
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityLabel("common.openFolder")
                    Button(action: onOpenPhotosLibrary) {
                        Label("photosLibrary.openButton", systemImage: "photo.on.rectangle.angled")
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("photosLibrary.openButton")
                }
                .controlSize(.large)

                Text("empty.supportedFormats")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            // フォルダ履歴リスト
            if !folderHistories.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("empty.recentFolders")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.leading, Self.historyRowIconLeading)

                    VStack(spacing: 0) {
                        ForEach(Array(folderHistories.enumerated()), id: \.element.persistentModelID) { index, history in
                            if index > 0 {
                                Divider()
                                    .padding(.leading, Self.historyRowIconLeading + Self.historyRowIconSize + Self.historyRowContentGap)
                            }
                            historyRow(history)
                        }
                    }
                    // 行のホバー塗りがカードの角丸からはみ出さないよう切り抜く
                    .clipShape(RoundedRectangle(cornerRadius: CornerRadius.card))
                    .contentCard(padding: 0)
                }
                .frame(width: 480)
                .padding(.top, 36)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    // 履歴1行分。「開く」と「削除」は入れ子にせず兄弟として並べる。
    // Buttonのlabel内に別のButtonを置くとmacOSでヒットテストが期待どおりに動かないため
    private func historyRow(_ history: FolderHistory) -> some View {
        let isHovered = hoveredHistoryID == history.persistentModelID

        return HStack(spacing: Self.historyRowContentGap) {
            Button {
                onRestoreHistory(history)
            } label: {
                HStack(spacing: Self.historyRowContentGap) {
                    RoundedRectangle(cornerRadius: CornerRadius.medium)
                        .fill(Color.accentColor)
                        .frame(width: Self.historyRowIconSize, height: Self.historyRowIconSize)
                        .overlay {
                            Image(systemName: "folder.fill")
                                .font(.system(size: 16))
                                .foregroundStyle(Color.onAccent)
                        }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(history.displayName)
                            .font(.body.weight(.medium))
                            .lineLimit(1)
                        Text(history.url.path)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }

                    Spacer()

                    Text(history.lastAccessedAt.formatted(.relative(presentation: .named)))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .layoutPriority(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("a11y.history.open \(history.displayName)")
            // 削除ボタンはホバー中しか見えず（不透明度0の間は支援技術からも見えない）、
            // VoiceOver・キーボード操作では届かないため、行のアクションとしても用意する
            .accessibilityAction(named: Text("empty.history.delete.help")) {
                onDeleteHistory(history)
            }

            // シェブロンと削除ボタンは同じ末尾スロットを共有する（ホバーで置き換わって見える）。
            // 「開く」ボタンのlabel内に別のButtonを置くとmacOSでヒットテストが期待どおりに
            // 動かないため、ZStackで兄弟として重ね、削除ボタン自体は「開く」ボタンの外に置く
            ZStack {
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .opacity(isHovered ? 0 : 1)
                    .accessibilityHidden(true)

                Button {
                    onDeleteHistory(history)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .opacity(isHovered ? 1 : 0)
                .help("empty.history.delete.help")
                .accessibilityLabel("a11y.history.delete \(history.displayName)")
            }
            .frame(width: 20, height: 20)
        }
        .padding(.horizontal, Self.historyRowIconLeading)
        .frame(height: 52)
        // ホバー中の行を薄く塗り、押せる行だと分かるようにする（Finder・設定のリスト行と同じ反応）
        .background(isHovered ? AnyShapeStyle(.quaternary.opacity(0.5)) : AnyShapeStyle(.clear))
        .contentShape(Rectangle())
        .onHover { isHovering in
            hoveredHistoryID = isHovering ? history.persistentModelID : nil
        }
        // ホバーの「×」に気づかなくても、右クリックから同じ操作に届くようにする
        .contextMenu {
            Button("contextMenu.history.open") { onRestoreHistory(history) }
            Divider()
            Button("contextMenu.history.remove", role: .destructive) { onDeleteHistory(history) }
        }
    }
}

#Preview {
    EmptyStateView(onOpenFolder: {})
}
