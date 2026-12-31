import SwiftUI

/// RGB ヒストグラム。各チャンネルを加算合成で重ねて描く。
/// データが無い間はプレースホルダの枠だけ出す。
struct HistogramView: View {
    let data: HistogramData?
    var showsClippingWarnings = true

    private let height: CGFloat = 68

    var body: some View {
        ZStack {
            if let data {
                Canvas { context, size in
                    draw(channel: data.red, color: .red, in: &context, size: size)
                    draw(channel: data.green, color: .green, in: &context, size: size)
                    draw(channel: data.blue, color: .blue, in: &context, size: size)
                }
                .blendMode(.plusLighter)
                .padding(2)
                if showsClippingWarnings && (data.hasHighlightClipping || data.hasShadowClipping) {
                    VStack {
                        HStack {
                            if data.hasShadowClipping { Label("develop.clipping.shadow", systemImage: "circle.fill") }
                            Spacer()
                            if data.hasHighlightClipping { Label("develop.clipping.highlight", systemImage: "circle.fill") }
                        }
                        .font(.caption2)
                        .foregroundStyle(.primary)
                        .padding(4)
                        Spacer()
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        // 加算合成（plusLighter）の山は暗い面の上でしか見えないため、ライト外観でも暗い井戸に描く。
        // 警告ラベルの前景をこの面に合わせるため、中身だけダーク外観として解決させる
        // （背景より先に指定し、HistogramWell 自体は実際の外観で解決させる）
        .environment(\.colorScheme, .dark)
        .background(Color.histogramWell)
        .clipShape(RoundedRectangle(cornerRadius: CornerRadius.card))
        .overlay {
            RoundedRectangle(cornerRadius: CornerRadius.card)
                .strokeBorder(Color.cardBorder, lineWidth: 0.5)
        }
        .accessibilityLabel("develop.histogram")
        .accessibilityHidden(data == nil)
    }

    private func draw(channel bins: [Int], color: Color, in context: inout GraphicsContext, size: CGSize) {
        guard let peak = bins.max(), peak > 0, bins.count > 1 else { return }
        let stepX = size.width / CGFloat(bins.count - 1)

        var path = Path()
        path.move(to: CGPoint(x: 0, y: size.height))
        for (index, value) in bins.enumerated() {
            let x = CGFloat(index) * stepX
            let normalized = CGFloat(value) / CGFloat(peak)
            let y = size.height - normalized * size.height
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.closeSubpath()

        context.fill(path, with: .color(color.opacity(0.55)))
    }
}
