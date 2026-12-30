import Foundation

/// テスト用 `UserDefaults` のスイート名を発行する。
///
/// 名前だけのスイートは、`removePersistentDomain(forName:)` で中身を消しても
/// `~/Library/Preferences/<名前>.plist` が空のまま残る。名前に UUID を混ぜると、テストを回すたびに
/// そのファイルが増え続ける。絶対パスをスイート名にすると plist はそのパス（＋ `.plist`）に作られるので、
/// 一時ディレクトリの下に置いて、プロセスの終了時にディレクトリごと消す。
enum TestDefaultsSuite {
    private static let directory: URL = {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("TestDefaultsSuite-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        atexit { try? FileManager.default.removeItem(at: TestDefaultsSuite.directory) }
        return url
    }()

    /// 呼ぶたびに別のスイート名（絶対パス）を返す。`label` は plist のファイル名に入り、どのテストのものかを示す。
    static func name(_ label: String = #function) -> String {
        let safeLabel = label.replacingOccurrences(of: "/", with: "_")
        return directory.appendingPathComponent("\(safeLabel).\(UUID().uuidString)").path
    }
}
