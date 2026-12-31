import SwiftUI

// 一時的な通知を表示するトーストビュー（2秒で自動消去）
struct ToastView: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.subheadline)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .glassCapsule()
    }
}

extension AnyTransition {
    // トーストの出入り。下端からわずかに浮き上がって現れ、沈みながら消える。
    // 移動量は小さく抑え、「視差効果を減らす」設定でも気にならない程度にする
    static var toast: AnyTransition {
        .opacity
            .combined(with: .offset(y: 8))
            .combined(with: .scale(scale: 0.96))
    }
}

// リキッドグラスヘルパー（glass 系）は DesignSystem.swift に移設。
// 同一モジュール内のためここでは import 不要でそのまま参照できる。
