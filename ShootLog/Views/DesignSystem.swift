import SwiftUI

// MARK: - デザイントークン一元管理
//
// アプリ全体で散在していた角丸・余白・シャドウ・フォントをこのファイルに集約する。
// 値の変更はここ1箇所で行い、各Viewはトークンを参照するだけにする。
// 色だけは Assets.xcassets/Colors/ の Color Set が定義元になる（後述のカラートークン節を参照）。

// MARK: - 角丸

// 散在していた 2/3/4/5/6/8/12/20pt を4段階に整理・集約したもの。
// マッピング方針:
//   2/3/4/5pt → small(4)   … コーナーハンドル・サムネイル枠・小バッジ等の微小角丸
//   6/8pt     → medium(8)  … ボタン・カード等の標準角丸（6は4と8の中間だがカード系は8へ寄せる）
//   12pt      → large(12)  … 大きめのパネル・コンテナ
//   20pt      → pill(20)   … 再生コントロール等のピル形状
enum CornerRadius {
    static let small: CGFloat = 4
    static let medium: CGFloat = 8
    static let large: CGFloat = 12
    static let pill: CGFloat = 20
    // サムネイル画像の角丸。選択リング（外側）は thumbnail + リングのギャップ幅で同心にする
    static let thumbnail: CGFloat = 6
    // インスペクタ・空状態・現像セクションなどコンテンツ層のカード
    static let card: CGFloat = 10
}

// MARK: - 余白

// 散在していた 4/6/8/10/12pt のパディング値を5段階に整理・集約したもの。
// マッピング方針:
//   4pt  → xSmall(4)  … トグルボタン内の微小パディング
//   6pt  → small(6)   … ボタン間の狭い間隔（編集ツールバー内側等）
//   8pt  → medium(8)  … 標準間隔（グリッド外周・ボタン間隔の標準値）
//   10pt → large(10)  … パネル内余白・写真端からの距離
//   12pt → xLarge(12) … 大きめコンテナの外周
enum Spacing {
    static let xSmall: CGFloat = 4
    static let small: CGFloat = 6
    static let medium: CGFloat = 8
    static let large: CGFloat = 10
    static let xLarge: CGFloat = 12
}

// MARK: - 余白階層の方針（グリッド系レイアウト）
//
// Apple純正グリッド（写真.appのサムネイルグリッド等）は「セル間隔 < コンテナ
// 外周余白」で階層を作るのが通例。PhotoListView.swiftではグリッド外周
// padding・セル間隔spacingが現状同値(medium/8)で階層が無いため、外周側を
// large(10)またはxLarge(12)へ引き上げる方向で見直す
// （値の変更自体はPhotoListView.swift側のタスクで行う。ここでは方針のみ明記）。

// MARK: - シャドウ（Elevation）

// 既存の2箇所（CropOverlayView のコーナーハンドル、PhotoListView のお気に入りバッジ）の
// ドロップシャドウを単一トークンに統合したもの。どちらも黒背景/写真上に浮かぶ
// 小要素の視認性確保が目的で、パラメータがほぼ同一のため card に集約する。
enum Elevation {
    case card

    // シャドウ色。ライト/ダークで濃度を変える必要があるため Color Set 側で定義する
    var color: Color {
        switch self {
        case .card: Color.cardShadow
        }
    }

    // ぼかし半径
    var radius: CGFloat {
        switch self {
        case .card: 2
        }
    }

    // 縦方向オフセット
    var yOffset: CGFloat {
        switch self {
        case .card: 1
        }
    }
}

extension View {
    // Elevation トークンを使ってドロップシャドウを適用する
    func elevation(_ elevation: Elevation) -> some View {
        shadow(color: elevation.color, radius: elevation.radius, x: 0, y: elevation.yOffset)
    }
}

// MARK: - HUD 用タイポグラフィ（固定サイズ）
//
// これらは意図的に Dynamic Type を使わない固定サイズフォント。
// フルスクリーン/スライドショー/トリミングオーバーレイなど、黒背景の
// 写真ビューア上に重ねる HUD オーバーレイ専用で、写真の上に一定サイズの
// コントロールとして表示する必要があるため。アプリの他画面（EXIFパネル・
// 分析・空状態等）は通常どおり Dynamic Type（.title2/.caption 等）を使う。
// この差異は設計上の意図であり、対応漏れではない。
enum HUDTypography {
    // キーボードヒント・秒数ラベル等の最小テキスト
    static let caption = Font.system(size: 10)
    // ページカウンター・速度切替等のラベル
    static let label = Font.system(size: 11, weight: .medium)
    // お気に入り・閉じる等のアイコン
    static let icon = Font.system(size: 16)
    // 前後ナビゲーション等の操作アイコン
    static let control = Font.system(size: 18, weight: .semibold)
    // 再生/一時停止等の主要操作アイコン
    static let controlLarge = Font.system(size: 20)
}

// MARK: - HUD 用ボタンスタイル

// 黒背景 HUD 上のボタン共通スタイル。ホバー時に円形ハイライト、押下時に軽く減光・縮小してネイティブな反応を出す。
// FullscreenModeView / SlideshowModeView で重複定義されていたものをここに集約。
struct HUDButtonStyle: ButtonStyle {
    var font: Font?

    func makeBody(configuration: Configuration) -> some View {
        // ButtonStyle（値型）は makeBody 内に直接 @State を持てないため、
        // ホバー状態の保持だけを目的に専用の View へ分離する
        HUDButtonBody(configuration: configuration, font: font)
    }
}

private struct HUDButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let font: Font?
    @State private var isHovered = false

    var body: some View {
        configuration.label
            .font(font)
            // clipShape(Circle())等は見た目のクリップのみでヒットテストには影響しないため、
            // ここで明示的にラベル全体（frameで指定した矩形）をヒット領域にする
            .contentShape(Rectangle())
            // ホバー中は円形ハイライトを背後に重ね、押せるボタンだと分かるようにする。
            // ハイライト色は外観で反転する（ライトでは暗く、ダークでは明るく乗せる）
            .background {
                Circle().fill(Color.hudHoverHighlight.opacity(isHovered ? 1 : 0))
            }
            .opacity(configuration.isPressed ? 0.55 : 1)
            .scaleEffect(configuration.isPressed ? 0.92 : (isHovered ? 1.06 : 1))
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.15), value: isHovered)
            .onHover { isHovered = $0 }
    }
}

// MARK: - カラートークン
//
// 色は Assets.xcassets/Colors/ の Color Set で定義し、ライト/ダークの2スロットを持たせる。
// Xcode が Color Set から Asset Symbol を自動生成するため、ここに手書きのアクセサは置かない
// （置くと `invalid redeclaration` でビルドが通らない）。各Viewからは自動生成された
// `Color.viewerCanvas` のようなプロパティを使う。Color Set 名のタイポは
// 自動生成シンボル経由なら実行時ではなくコンパイル時に検出される。
//
// 現在のトークンと用途:
//   ViewerCanvas             … 写真ビューアの背景。ライトは中間グレー、ダークは黒。
//                              ライトで純白を使わないのは、写真の白飛び・ハイライトを
//                              目視判定できなくなるため
//   OnViewerCanvas           … ビューア背景上の主要テキスト/アイコン色
//   OnViewerCanvasSecondary  … 同・副次/減光要素
//   CropMask                 … トリミング範囲外を覆うマスク。ライトでは背景が明るい分だけ薄くする
//   CropFrame                … トリミングの枠・ガイド・ハンドル。写真の上に載るため両外観とも明色
//   CardShadow               … Elevation.card のドロップシャドウ色。ライト背景では影を弱める
//   HUDHoverHighlight        … HUDボタンのホバーハイライト。ライトでは暗く、ダークでは明るく乗せる
//   CardFill / CardBorder    … コンテンツ層カード（contentCard）の塗りと 0.5pt 輪郭。外観別に濃度を持つ
//   HistogramWell            … ヒストグラムを描く暗い面。加算合成の山が見えるよう、ライト外観でも暗くする
//   OnAccent                 … アクセント色で塗り潰したボタン・チップの上に置く前景色（両外観とも白）。
//                              .borderedProminent と同じ考え方で、塗り側がアクセントのときだけ使う
//
// 写真ビューアの背景は以前 .black 固定だったが、その上に重ねる Material /
// Liquid Glass がシステム外観に追従するため、ライトモードでは「明るい背景に
// 白い前景」という判読不能な組み合わせが生じていた。背景側も外観追従にすることで、
// Material / Glass は自動的に正しい明度で描画され、前景色の指定だけで整合が取れる。

// MARK: - コンテンツ層のカード
//
// 機能層（ツールバー・フローティング操作・HUD・進捗・Toast）は Liquid Glass / Material、
// コンテンツ層（インスペクタのカード・リスト行・現像セクション・履歴行）は塗りで階層を付ける。
// カードにグラスは使わない（CLAUDE.md「色の扱い」）。

extension View {
    // コンテンツ層のカード。.quaternary の塗り＋角丸 card。
    // .quaternary の薄い塗りだけではダーク外観で境界がほぼ見えないため、
    // 外観別に濃度を定めた CardFill と 0.5pt の CardBorder で輪郭を出す。
    func contentCard(padding: CGFloat = Spacing.large) -> some View {
        self
            .padding(padding)
            .background(Color.cardFill, in: RoundedRectangle(cornerRadius: CornerRadius.card))
            .overlay {
                RoundedRectangle(cornerRadius: CornerRadius.card)
                    .strokeBorder(Color.cardBorder, lineWidth: 0.5)
            }
    }
}

// MARK: - シートの見出し
//
// 書き出し系シートの先頭に置く見出し。記号のタイル＋タイトル＋補足の3点で、
// macOS のシート（共有・書き出し・プリント）と同じ「何をするシートか」を最初に示す構成にする。

struct SheetHeader: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    let systemImage: String

    private static let tileSize: CGFloat = 36

    var body: some View {
        HStack(spacing: Spacing.xLarge) {
            RoundedRectangle(cornerRadius: CornerRadius.medium)
                .fill(.tint.opacity(0.15))
                .frame(width: Self.tileSize, height: Self.tileSize)
                .overlay {
                    Image(systemName: systemImage)
                        .font(.title3)
                        .foregroundStyle(.tint)
                }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// 書き出し完了の表示。成功の記号・見出し・保存先のパスを1つのカードにまとめる
struct ExportResultRow: View {
    let title: LocalizedStringKey
    let url: URL

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.large) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title2)
                .foregroundStyle(Color.statusPositive)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.medium))
                Text(verbatim: url.path)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
            }
            Spacer(minLength: 0)
        }
        .contentCard()
    }
}

// 書き出し失敗の表示。ExportResultRow と同じ形で、記号と色だけを変える
struct ExportFailureRow: View {
    let title: LocalizedStringKey
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.large) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundStyle(Color.statusCritical)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.medium))
                Text(verbatim: message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            Spacer(minLength: 0)
        }
        .contentCard()
    }
}

// シート内の設定行をまとめるカード。Form(.grouped) はシート内で独自の余白を持ち、
// カードの端が見出し・ボタン列より内側へずれるため、行の並びと区切り線を自前で組む。
// 行は LabeledContent（ラベル左・コントロール右）で書く
struct FormCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: content) { subviews in
                ForEach(Array(subviews.enumerated()), id: \.offset) { index, subview in
                    if index > 0 {
                        Divider().padding(.leading, Spacing.xLarge)
                    }
                    subview
                        .padding(.horizontal, Spacing.xLarge)
                        .padding(.vertical, Spacing.medium)
                        .frame(maxWidth: .infinity, minHeight: Self.minRowHeight, alignment: .leading)
                }
            }
        }
        .labeledContentStyle(FormCardRowStyle())
        .contentCard(padding: 0)
    }

    private static var minRowHeight: CGFloat { 38 }
}

private struct FormCardRowStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Spacing.xLarge) {
            configuration.label
            Spacer(minLength: Spacing.xLarge)
            configuration.content
        }
    }
}

// MARK: - 折り返しレイアウト
//
// チップ（タグ・カテゴリ）を内容の幅のまま左から並べ、入りきらなければ次の行へ送る。
// LazyVGrid(.adaptive) は列幅が均等になるため、長い名前のチップが「構図…」のように切れる。

struct FlowLayout: Layout {
    var spacing: CGFloat = Spacing.small

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews: subviews, maxWidth: proposal.width ?? .infinity)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews: subviews, maxWidth: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                // 1つで行幅を超えるチップは行幅に収めて省略表示させる
                let width = min(size.width, bounds.width)
                subviews[index].place(
                    at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                    proposal: ProposedViewSize(width: width, height: size.height)
                )
                x += width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(subviews: Subviews, maxWidth: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let itemWidth = min(size.width, maxWidth)
            let needed = current.indices.isEmpty ? itemWidth : current.width + spacing + itemWidth
            if !current.indices.isEmpty, needed > maxWidth {
                rows.append(current)
                current = Row(indices: [index], width: itemWidth, height: size.height)
            } else {
                current.indices.append(index)
                current.width = needed
                current.height = max(current.height, size.height)
            }
        }
        if !current.indices.isEmpty { rows.append(current) }
        return rows
    }
}

// MARK: - リキッドグラスヘルパー（同一モジュール内で使用可能）
//
// ToastView.swift から移設。責務の所在をデザインシステムに一元化する。
// 形状ごとの glassEffect 指定を呼び出し側へ散らさないためにヘルパーとして残す。

extension View {
    // 角丸背景
    func glass(cornerRadius: CGFloat) -> some View {
        glassEffect(in: RoundedRectangle(cornerRadius: cornerRadius))
    }

    // カプセル形状版。ガラスは外観に追従するため、前景も固定色にせず .primary にする
    func glassCapsule() -> some View {
        foregroundStyle(.primary)
            .glassEffect(in: Capsule())
    }

    // 真円版（ナビゲーションボタン用）
    func glassCircle() -> some View {
        glassEffect(in: Circle())
    }
}
