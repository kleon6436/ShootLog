# ShootLog — AGENTS.md

ShootLogの実装・保守時に参照する開発規約。詳細な背景と設計判断は
`Docs/ShootLog_プロジェクト規約書.md`、UIの参考資料は `Docs/UI_モックアップ.html` を参照する。

## プロジェクト概要

macOS向けの写真管理・閲覧アプリ。ユーザーが選択したフォルダの写真を読み込み、EXIF情報の表示、撮影設定の分析、複数の閲覧モード、非破壊編集を提供する。

### 現在の対応環境

| 項目 | 値 |
|------|----|
| 対象OS | macOS 27.2以降 |
| Swift | 6.0 |
| UI | SwiftUI / AppKit |
| 永続化 | SwiftData |
| Bundle ID | `com.shootlog.app` |
| Sandbox | 有効 |
| プロジェクト設定 | `project.yml`（XcodeGen） |

### 必須Entitlements

```xml
<key>com.apple.security.app-sandbox</key><true/>
<key>com.apple.security.files.user-selected.read-write</key><true/>
<key>com.apple.security.files.bookmarks.app-scope</key><true/>
<key>com.apple.security.personal-information.photos-library</key><true/>
```

`personal-information.photos-library` はiCloud写真ライブラリ統合（`PhotosLibraryPermissionService`）向け。Info.plistの `NSPhotoLibraryUsageDescription` とセットで必要（無いと権限ダイアログ自体が出ず `.denied` になる）。

## 現在のディレクトリ構成

```text
ShootLog/
├── Core/
│   ├── Integration/             # 外部アプリ連携プロトコル・アダプター
│   ├── Services/                # EXIF・画像ロード・写真URLスキャン
│   └── ShootLogError.swift
├── Models/                      # SwiftDataモデル
├── ViewModels/                  # @Observableの状態管理
├── Views/                       # SwiftUI画面・共通UI
├── Resources/                   # Localizable.xcstrings（日本語・英語）
├── Assets.xcassets/
├── Info.plist
└── ShootLog.entitlements
```

新しいコードは、現在の責務に最も近い既存ディレクトリへ追加する。現在の構成を維持し、無関係な大規模移動は行わない。

## アーキテクチャ

MVVMを採用し、レイヤーの責務を分離する。

```text
View（SwiftUI）        — レイアウトと表示。状態変更はViewModelへ委譲
  └─ ViewModel         — @Observable + @MainActor。画面状態と操作を管理
       └─ Model        — SwiftData @Modelエンティティ
            └─ Service — EXIF取得、ファイルI/O、画像キャッシュ
```

- ViewModelはView型を直接生成しない。
- 表示モードの切り替えは `ContentView` が `currentModeID` を見て行う。
- `ViewModeRegistry` はモードとモード用ViewModelの登録を管理する。

## ローカライズ

日本語（開発言語）と英語に対応する。翻訳はすべて `ShootLog/Resources/Localizable.xcstrings`（String Catalog）で管理し、
言語の切り替えはmacOSのシステム設定「言語と地域」のアプリ個別言語に委ねる。アプリ内に言語切替UIは持たない。

### 文字列の書き方

UIに表示する文字列は、日本語をコードに直接書かず、ASCIIのシンボリックキーで書く。

| 層 | 使用API | 例 |
|----|---------|-----|
| SwiftUI View 内のリテラル | そのまま記述（`LocalizedStringKey`へ自動変換） | `Text("analysis.title")` |
| ViewModel / Model / Service | `String(localized:)` | `String(localized: "photo.tag.light")` |
| ViewからViewModelへ渡す表示名 | `LocalizedStringResource` | `var displayName: LocalizedStringResource` |

キーは `<スコープ>.<要素>[.<用途>]` 形式とし、`common.` `error.` `toolbar.` `menu.` `exif.` `analysis.` `settings.`
`empty.` `viewMode.` `photo.tag.` `a11y.` `viewer.` `inspector.` `openPanel.` `sidebar.` `editor.` `externalApp.`
`integration.` `slideshow.` `toast.` `crop.` `upscale.` `superResolution.` `develop.` `photosLibrary.` `ai.` `contextMenu.` のいずれかで始める。
`menu.` はメニューバー専用、`contextMenu.` は右クリックメニュー専用とし、互いに流用しない。`a11y.` は表示ラベルをそのまま流用できない場合にだけ新設する。

補間を含む文字列は位置指定プレースホルダ（`%1$@` 形式）を使い、語順が言語で変わってもよいようにする。
「〜枚」「〜件」のような数を伴う表現は、String Catalog の複数形（plural variation）を必ず設定する。

### ローカライズしないもの

- `ViewModeProtocol.id`、`SuccessTagCategory` の raw value、`AppSettingsKeys` のキーなど永続化される識別子
- SF Symbols 名、バンドルID、ファイル拡張子
- `EXIFService` の `dateFormat`（EXIF規格固定。`locale` は `en_US_POSIX` に固定する）
- `f/`、`mm`、`ISO`、`s` などの国際共通の単位表記（数値部のロケール対応のみ行う）
- 開発者向けの `fatalError` メッセージ

### 表示文言と識別子の分離

列挙型の raw value に表示文言を持たせない。raw value は安定したASCIIとし、表示名は `displayName` に分ける
（`SuccessTagCategory`、`AnalysisViewModel.AnalysisPage`、`AnalysisViewModel.ChartSeries` が参考例）。
特にチャートの系列名は凡例と `chartForegroundStyleScale` の照合キーを兼ねるため、生の文字列ではなく必ず
`ChartSeries.displayName` を経由する。

### 検証

コードが使っているキーとString Catalogの定義が一致しているかは、`.stringsdata` を出力してから突き合わせる。

```text
xcodebuild -project ShootLog.xcodeproj -scheme ShootLog -sdk macosx build CODE_SIGNING_ALLOWED=NO SWIFT_EMIT_LOC_STRINGS=YES
```

英語表示の確認はアプリを次の引数付きで起動する。

```text
ShootLog.app/Contents/MacOS/ShootLog -AppleLanguages "(en)"
```

## 非同期処理とファイルI/O

- `@MainActor`上で同期的なファイル読み込みを行わない。
- セルが画面外へ移動した場合など、キャンセルを考慮する。
- 非同期処理は async/await を使い、Combine / DispatchQueue は使わない。

## 対応画像とフォルダ読み込み

対応拡張子は `.nef` `.dng` `.arw` `.cr3` `.raf` `.jpg` `.jpeg` `.heic` `.tiff` `.png`。拡張子は大文字小文字を区別しない。

- 対象は選択フォルダの直下のみ。サブフォルダは再帰読み込みしない。
- 非対応拡張子や隠しファイルはスキップする。
- ファイル一覧は `PhotoRepository.scanImageURLs(in:)` で取得し、作成日時順に並べる。
- フォルダはOpen PanelまたはFinderからのドラッグ＆ドロップで開く。
- 同時に表示するフォルダは1つだけ。
- 開いたフォルダ（ルート、`ContentViewModel.rootFolderURL`）配下のサブフォルダへは、サイドバー上部のフォルダツリー（`FolderTreeView` / `FolderTreeViewModel`）とビューア下端のパスバー（`FolderPathBar`）、表示メニューの「親フォルダへ移動」（`⌘↑`）で移動できる（`ContentViewModel.navigateToFolder`）。一覧は表示フォルダ（`currentFolderURL`）の直下だけで、再帰読み込みはしない。
- フォルダを開いたとき（`selectFolder` / `restoreFolder`）に上位フォルダの許可が無ければ、Open Panelを自動で非モーダルに出す（`ContentViewModel.promptTreeAccessIfNeeded`、写真の読み込みは止めない）。同じボリューム内の祖先（途中の階層でも可）を許可すると、ツリーの根・パスバー・`⌘↑`の移動範囲が許可したフォルダまで広がり、兄弟フォルダへも移動できる（`ContentViewModel.treeAccessURL` / `navigationBoundaryURL`、`rootFolderURL`の意味は変えない）。パネルをキャンセルしたボリュームと許可を解除したボリュームでは、アプリを終了するまで自動で出し直さない（`declinedTreeAccessVolumePaths`、永続化しない）。パネル表示中にルートが変わったら選択は捨てる。ルートがボリュームのルートなら出さない。許可がなければ移動範囲はルートまで。Sandboxの制約でこのパネルは省略できず、OSのTCCダイアログにも置き換えられない。パネルのボタンはOS既定の表記のままにし、説明文は1文にする。範囲の注意書きは許可が他のボリュームにも及びうる起動ディスク上のルートでだけ出す（`FolderTreeAccessPanelDelegate.message(forRoot:)`）。
- 許可は読み取り専用のセキュリティスコープブックマークで、`FolderTreeAccessStore`がUserDefaultsへボリュームごとに1件保存し、同じボリュームのフォルダを開くとダイアログなしで復元する。解決後のURLが今のルートの祖先で同じボリューム内か（`FolderPathComponents.isValidTreeAccess`）を毎回検証し、外れていれば使わずルートを根に戻す（保存データは消さない）。`/` の許可は他のボリュームにも及ぶため、ボリュームのルートはパスで判定し（`/Volumes/X` 配下は `/Volumes/X`、それ以外は `/`）、別ボリュームの祖先は受け付けない。無効な選択はパネルの `panel(_:validate:)`（`FolderTreeAccessPanelDelegate`）で理由を示して拒否し、パネルを閉じた後にも検証する。
- 許可のスコープは`bookmarkScopedURL`とは別に持ち、新しいルートが範囲外になったとき・ルートがnilになったときに`cancelPhotoStaging`の後で解放する。解除はツリー見出しの右クリックから行い、表示中のフォルダが範囲外ならルートへ戻してから解放する（解放すると兄弟フォルダはすぐ読めなくなるため）。書き出しは入力写真ごとに読み取り専用ブックマークでジョブ自身がスコープを持つ（`SecurityScopedBookmark`）。
- ルートの範囲内・許可の範囲内の移動（ツリー・パスバー・`⌘↑`）はルートを変えず、ルートのスコープも解放しない。移動先を読み込めたら、そのフォルダのブックマーク（ルートのスコープ配下は読み書き、許可の配下は読み取り専用）を作って履歴の先頭へ追加する（`ContentViewModel.recordNavigationHistory`）。読み込みに失敗してルートへ戻った場合とブックマークを作れなかった場合は追加しない。履歴から開くとそのフォルダがルートになる。範囲内の判定は `standardizedFileURL.pathComponents` 単位の前方一致（`FolderPathComponents`、シンボリックリンク非解決）で、ツリーは隠しフォルダ・パッケージ・シンボリックリンクを出さない（`FolderTreeRepository`）。
- 超解像・現像書き出しはルートの変更（別フォルダを開く・写真ライブラリへ切替）でだけ中断し、サブフォルダや許可範囲内の兄弟フォルダへの移動では中断しない。書き出しの入力（表示フォルダ・写真一覧・回転・トリミング・現像パラメータ）はジョブ開始時に固定する（`UpscaleExportInput` / `DevelopExportInput`）。
- 表示中のルート以外のフォルダが消えていた場合や権限で読めない場合は、アラートを出さずにルートへ戻してトーストで知らせる。それ以外の読み込みエラー（NASのI/Oエラーなど）とルート自体を読めない場合はアラート。

## 画像ロード戦略

現行実装は以下の順で読み込む。

1. ファイルURL一覧を取得し、グリッドにプレースホルダーを表示する。
2. `ImageLoader` が埋め込みプレビューを優先してサムネイルを非同期取得する。
3. 埋め込みプレビューが小さすぎる場合は、ImageIOで最大768pxのサムネイルを生成する。
4. 写真選択時または分析画面表示時に、必要な写真のEXIFを遅延取得する。

キャッシュとネットワーク対応:

- メモリキャッシュは `NSCache<NSURL, NSImage>` を使用する。
- ディスクキャッシュは `~/Library/Caches/com.shootlog.app/thumbnails-v5/` に保存する。キーは URL・更新日時・ファイルサイズで、同名で上書きされた原本は別キーになる。
- ネットワークボリュームではサムネイル同時取得数を4件に制限する。
- キャッシュ待機中のタスクがキャンセルされた場合は待機列から取り除く。
- フルサイズ画像はビューア用に別キャッシュへ保存し、必要なときだけデコードする。
- キャッシュを通常操作で手動全消去しない。設定画面「ディスクキャッシュを削除」はサムネイル・プレビュープロキシ・現像ベースの3キャッシュをまとめて消す。

### プレビュープロキシ層（RAW読み込み高速化）

- `PreviewCacheStore`（`Sendable`）: 長辺 `previewProxyLongEdge`（既定3200px、設定可）のプロキシを HEIC/JPEG で `previews-v2/` へ、CGImage を `NSCache` へ永続キャッシュ。ファイル名 `sha256(url + mtime + size + proxyLongEdge)` で自動失効。上限 `previewCacheMaxBytes`（既定4GiB）で mtime 昇順 eviction。`ImageDecodeThrottle.shared`（`max(2, min(4, コア数))`、`ImageLoader` のローカルボリューム用スロットと共用）でビューア対話要求とバックグラウンド生成がデコード枠を共有。
- `ImageLoader.proxyImage(for:)` がラッパ。`PhotoImageViewModel.load` は サムネ → プロキシ → 表示領域超過時のみ `highResImage` の段階表示。
- `PreviewGenerator`（actor）: フォルダ読み込み時に全プロキシを `.utility` でバックグラウンド生成（近傍優先、フォルダ切替でキャンセル）。
- `HighResPrefetcher`: 前後の先読み枚数をボリューム別に（ローカル ±3 / ネットワーク ±1）、呼び先は `proxyImage`。
- 現像 Stage A の中立ベース（`rawParamsHash == 0`）は PNG ロスレスで `develop-base-v1/`（上限 `developBaseCacheMaxBytes`、既定2GiB）へ永続化。書き出し（`renderFull`）は常にフル解像度 `CIRAWFilter` でこの層を通らない。**RAW の現像ベースにビューアプロキシは流用しない**（WYSIWYG 維持）。
- ディスク入出力は `ImageFileCache` に集約。起動時に `PreviewCacheStore.warmUp()` / `ImageDevelopmentEngine.warmUpCaches()`。

## フォルダアクセスと履歴

ユーザーが選択したフォルダは、選択時にセキュリティスコープブックマークを作成して `FolderHistory` に保存する。履歴から開く際はブックマークを復元し、アクセス終了時にスコープを解放する。

- 履歴は最近アクセスした順に最大10件保持する。
- 同じフォルダを開いた場合は重複させず先頭へ移動する。
- ブックマークがstaleの場合は更新して保存する。
- アクセス拒否・ブックマーク復元失敗は `ShootLogError` として画面に通知する。

## 現在実装されている機能

- お気に入りの登録・解除、Favorites Only絞り込み
- サイドバーモードのフォルダツリー（サイドバー上部、展開時の遅延列挙・高さ/折りたたみの保存、許可した上位フォルダからの表示）とビューア下端のパスバー（ルート以下の階層クリックで移動、右クリックでパスコピー/Finderで表示）。写真ライブラリ表示中はどちらも出さない
- 写真メモの表示（EXIFパネルに保存済みの `Photo.note` を表示するのみ。編集UI・保存経路は未実装）
- ImageIOによるカメラ、レンズ、絞り、シャッター速度、ISO、焦点距離、撮影日時のEXIF取得
- サイドバー、フルスクリーン、スライドショーの3表示モード
- 左サイドバーと右EXIFパネルの表示切り替え
- 回転・トリミング情報のSwiftData保存（元ファイルは変更しない）
- 絞り、シャッター速度、ISOなどの分析画面
- Capture One、Lightroom、Photoshop、Affinity Photo、Preview、Finder向けアダプターによる写真起動
- RAW現像編集（サイドバーモードの右インスペクタ「編集」タブ）: 露出・コントラスト・ハイライト/シャドウ・白黒レベル・ホワイトバランス（色温度スライダー＋色かぶり、As Shot 実測/推定ケルビン表示）・自然な彩度/彩度・トーンカーブ（RGB/チャンネル別）・カラー別HSL・4ホイールのトーン域マスク カラーグレーディング（Master/Shadow/Midtone/Highlight）・シャープ・ノイズ低減、RAWのレンズプロファイル補正トグル、非RAW/プロファイル無しRAW向けの手動レンズ補正（歪曲・周辺光量・色収差）。Core Image ベース、非破壊（`DevelopSettings` に保存、`schemaVersion` 6）。RAWの露出・色温度・色かぶり・レンズ補正は`CIRAWFilter`側へ委譲（`RAWDevelopMapping`、schemaVersion 2）。撮影時WBは RAW が `CIRAWFilter` の as-shot 実測値、非RAW は EXIF/グレーワールド推定（`ImageDevelopmentEngine.asShotNeutral`）。プレビューは現像調整に加え回転・トリミングも焼き込んで書き出しと同じ構図で表示する
- 現像調整プリセット（`DevelopPreset` に保存、写真をまたいで適用）、調整のコピー＆ペースト、プリセット/ペースト適用の1段Undo。プリセット適用は「置き換え」に加え「現在の調整に加算」（相対適用、`DevelopParameters.applying(delta:)`）を選べる。加算系は加算＋クランプ、トーンカーブは関数合成、`lensCorrectionEnabled` は OR
- 現像編集の Before/After スプリット比較（`BeforeAfterSplitView`、現像パネル内トグル `⌘⇧Y`）。1枚を縦境界で左右分割（左=編集前・右=編集後）、ドラッグ・←→キー・VoiceOver で境界移動。編集前は `DevelopViewModel.beforeImage` を比較モード時のみ遅延生成（`renderPreview(parameters: .neutral, useRAWParameterMapping: rawMappingActive, rotation:, cropRect:)` で After と同一ジオメトリ・同一 RAW デコード経路にしてピクセル一致）。`parameters` 変更では再生成しない。全画面 Before（`isShowingBefore` / `⌘⌥B`）と相互排他
- ローカル調整（`DevelopParameters.masks` / `MaskLayer`）: 線形・放射グラデーション、輝度範囲、AI（前景被写体・人物、`SubjectMaskGenerator`）を生成元に、ブラシ編集（追加/消去）を合成する。描画順は index 0 が最下層で下から累積。AIマスクのラスタは blob に含めず子 `@Model` の `MaskRaster` へ分離する。UIは `MaskSectionView` / `MaskEditOverlayView`
- 現像結果のJPEG/TIFF書き出し（調整・回転・トリミングを焼き込み、原本は保護）。出力カラースペースはsRGB / Display P3を選択可。書き出し時に超解像を続けて適用する現像→超解像チェーンにも対応（回転は現像段で焼き込み済みのため超解像へは `rotation:0` を渡す）
- プレビュープロキシの永続キャッシュ（`PreviewCacheStore`、`previews-v2`）とフォルダ読み込み時のバックグラウンド生成（`PreviewGenerator`）、現像 Stage A 中立ベースの永続化（`develop-base-v1`）。設定画面でプレビュー解像度・キャッシュ上限を変更可。詳細は「画像ロード戦略 > プレビュープロキシ層」

## SwiftDataモデル

主なモデルは `Photo`、`EditInfo`、`DevelopSettings`、`DevelopPreset`、`MaskRaster`、`LensCorrectionProfile`、`FolderHistory`。

- `Photo`: ファイルURL、撮影日時、EXIF、`isFavorite`、`note`、`exifFetchedAt`、`shootingDateFromMetadata`（撮影日時がEXIF由来か。optional・軽量マイグレーション。false/未取得のフォルダ写真はEXIFパネルに撮影日時を出さない）、撮影時ホワイトバランス（`asShotTemperatureKelvin` ほか optional 4 プロパティ、`loadEXIFIfNeeded` が EXIF と独立に取得・保存）
- `EditInfo`: 写真ID、回転角度、正規化されたトリミング矩形、作成日時
- `DevelopSettings`: 写真ID、現像調整値（`DevelopParameters` の JSON blob）、スキーマ版（新規は 6。2〜4 は編集時に現行世代へ自動バンプ（旧方式のカラーグレーディングが中立でない間は 4 で止める）、1 は据え置き。5=トーン域マスク カラーグレーディング。6=`masks`（ローカル調整）を含む blob 世代の記録で読み取り分岐には使わない）、更新日時。`EditInfo` とは独立
- `DevelopSettings` の兄弟 `DevelopPreset`: 名前、現像調整値の JSON blob、スキーマ版、作成日時、並び順。特定の写真に紐付かないグローバルなプリセット
- `FolderHistory`: フォルダURL、セキュリティブックマーク、最終アクセス日時、表示名

元画像は上書きしない。編集情報はSwiftDataに保持し、表示時に適用する。

## EXIFとSigma fp L

EXIF読み取りは `EXIFService` のactorでImageIOを使って行う。Sigma fp LのPictureModeは、ImageIOがMakerNoteを辞書として返す場合の読み取りと、既知のモード名をMakerNoteのバイナリから検索する暫定処理を行う。

Sigma fp Lのカラーモード検出は実機サンプルで十分に検証されていない。取得できない場合は `nil` とし、検出を完成機能として扱わない。ExifTool、libexifなどの外部依存は現時点で導入しない。

## UIルール

- 操作可能な要素には、用途が伝わる `.accessibilityLabel` を付ける。
- 写真ビューア（フルスクリーン・スライドショー・サイドバーモードの右ペイン）の背景は `Color.viewerCanvas` を使い、システム外観に追従させる。ライトでは中間グレー、ダークでは黒になる。ライトで純白を使わないのは、写真の白飛び・ハイライトを目視判定できなくなるため。
- 最低OSが macOS 27.2 のため、Liquid Glass は `#available` で分岐せず常に使う（代替UIは持たない）。形状ごとの指定は `DesignSystem.swift` の `glass(cornerRadius:)` / `glassCapsule()` / `glassCircle()` ヘルパーにまとめる。
- UIのレイアウトやインタラクションは `Docs/UI_モックアップ.html` とApple HIGを参照する。
- ウィンドウタイトルはツールバーに表示する（`windowToolbarStyle(.unified)`）。タイトルは開いているフォルダ名（写真ライブラリはその名称、未選択時はアプリ名）、サブタイトルは写真の枚数で、3表示モード共通の `photoSourceWindowTitle(source:photoCount:)`（`ModeToolbarComponents.swift`）で付ける。
- サムネイルは1回クリックで選択、ダブルクリックでフルスクリーン表示へ切り替える（`PhotoListView` の `onOpen`）。セルは写真の縦横に関わらず 3:2 に揃える。
- 書き出し系シートは `SheetHeader`（記号タイル・タイトル・補足）→ `FormCard`（`LabeledContent` の設定行）→ 補足 → ボタン列の順で組み、左右端を揃える。完了・失敗は `ExportResultRow` / `ExportFailureRow` で示す。シート内で `Form(.grouped)` を使わない（独自の余白でカードの端が見出しからずれる）。
- 幅に合わせて折り返すチップ列は `FlowLayout`（`DesignSystem.swift`）を使う。`LazyVGrid(.adaptive)` は列幅が固定になり、長い文言が切れる。
- ヒストグラムは加算合成で描くため、ライト外観でも暗い面（`Color.histogramWell`）に載せる。
- 星の記号は「写真をお気に入りに登録」専用にする。ツールバーの「お気に入りのみ表示」は絞り込みの記号（`line.3.horizontal.decrease.circle`）で示し、ONのときだけ塗り＋`Color.favoriteStar`にする。
- トリミング中は編集ツールバーを隠し、同じ位置（ビューア下端中央）に「キャンセル / 適用」を出す（Esc / Return）。枠・ガイド・ハンドルは写真の上に載るため、外観に関わらず明色の `Color.cropFrame` で描く。

### 色の扱い

Viewに色リテラルを直書きせず、以下のいずれかを使う。

| 種類 | 使い方 |
|------|--------|
| システムのセマンティックカラー | `.primary` `.secondary` `.quaternary` `.tint` `Color.accentColor` |
| アプリ固有の色 | `ShootLog/Assets.xcassets/Colors/` にColor Setを追加し、Xcodeが自動生成するシンボル（`Color.viewerCanvas` 等）で参照する |

Color Setはライト・ダークの2スロットを必ず定義する。Xcodeが Asset Symbol を自動生成するため、
`DesignSystem.swift` に手書きのアクセサを定義してはならない（`invalid redeclaration` でビルドが通らない）。

Material・Liquid Glassはシステム外観に追従するため、その上に載せる前景色を固定色にしない。
またこれらは機能層（ツールバー・フローティングコントロール・HUD）にのみ使い、コンテンツ層
（EXIFカード・履歴行などのリスト項目）には `.quaternary` 等の塗りで階層を付ける。

チャートのデータ系列色（`AnalysisView` の `chartForegroundStyleScale`）は系列識別が目的の
意図的な固定色であり、この規約の対象外とする。

## エラー処理

- フォルダ操作などユーザー操作の直接結果はAlertで表示する。
- サムネイルなどバックグラウンド処理の失敗は、処理全体を止めず適切なインライン通知を検討する。
- 一時的な成功通知はToastで表示し、現在のToastは約2秒で消去する。

## 開発状況

### 実装済み

フォルダ読み込み、セキュリティスコープ付き履歴、基本EXIF取得、サムネイル/高解像度画像ロード、SwiftData永続化、お気に入り・メモ表示、3表示モード、非破壊回転・トリミング、分析画面、外部アプリ起動連携、RAW現像編集（Core Image ベース、プレビューに回転・トリミングも反映、RAWの露出・WBはCIRAWFilter委譲、撮影時WBの実測/推定表示、4ホイールのトーン域マスク カラーグレーディング、RAWレンズ補正トグル、非RAW/プロファイル無しRAW向け手動レンズ補正、`schemaVersion` 6）、現像の Before/After スプリット比較（`⌘⇧Y`）、現像調整プリセット・コピー＆ペースト、現像結果のJPEG/TIFF書き出し（sRGB/Display P3、現像→超解像チェーン対応）、プレビュープロキシの永続キャッシュ＋バックグラウンド生成＋現像 Stage A 中立ベースの永続化（RAW読み込み高速化、WYSIWYG 維持）。

### 制限付き・検証継続中

- Sigma fp LのPictureMode検出は暫定実装。
- サムネイル/一覧表示は引き続きImageIOの対応範囲でプレビューする（現像は「編集」タブ選択時のみ）。
- 現像編集: カラー別HSLはCore Imageに単一フィルタが無いためCPU生成の3D LUT（`CIColorCube`）による近似。書き出しはsRGB / Display P3を選択可（`develop`の作業空間linearSRGBと出力段のsRGB LUTは維持し、実体化時にのみP3へ変換）。プレビューは既定sRGB、P3ディスプレイ上ではそのディスプレイの色空間で現像してP3書き出しの見えと一致させる（`DevelopViewModel.setPreviewColorSpace`、`DisplayColorSpaceReader` がウィンドウのディスプレイ移動・構成変更に追従、v3 Phase 4）。作業空間linearSRGBと知覚ブラケットは不変で実体化時にのみ変換。ヒストグラムは常にsRGB基準。RAWの露出・色温度・色かぶりは`CIRAWFilter`のas-shot既定からのオフセットとして委譲（`RAWDevelopMapping`、`DevelopSettings.schemaVersion` 2）。version 1の既存RAWレコードは標準チェーンのまま。ノイズ低減・シャープ・コントラスト等は縮小デコードとフル解像度で効きが一致しないため標準`CIFilter`チェーンを維持。RAWの露出・WBスライダーはドラッグ中は標準チェーンで近似し、離した時点で`CIRAWFilter`再デコードで描き直す。RAWのレンズ補正は`CIRAWFilter.isLensCorrectionEnabled`のトグル、非RAW/プロファイル無しRAW向けに手動レンズ補正（歪曲・周辺光量・色収差、`LensCorrectionFilter`、`schemaVersion` 3）。カラーグレーディングはトーン域マスク方式（`schemaVersion` 5）: 入力輝度から shadow/mid/highlight マスクを作り 4 ホイールの色・輝度オフセットを加算する単一パス Metal `[[stitchable]]` カラーカーネル（`ColorGrading.ci.metal` / `ColorGradingFilter`）。`schemaVersion < 5` は旧 `applyColorBalanceLegacy` で描画し見た目を凍結。撮影時WBは RAW=`CIRAWFilter` 実測 / 非RAW=EXIF・グレーワールド推定（`ImageDevelopmentEngine.asShotNeutral`、`WhiteBalanceSample`）。非RAW Custom WB は as-shot 基準からのズレを 6500K 基準へ写像（`DevelopParameters.asShotTemperatureKelvin/asShotTint`）。ビルドには Metal Toolchain が必要。回転・トリミングはプレビューにも焼き込むが、トリミング編集中のオーバーレイはベース画像上で操作する。RAW実ファイルでのデコード経路は実機サンプル不足のため継続検証中。詳細は `Docs/ShootLog_設計書.md` 6章。
- 現像パイプラインの色管理は v3 Phase 1 で 2 ブラケットに統一済み: リニア光（ホワイトバランス・露出・ハイライト/シャドウ・シャープ・ノイズ低減）と ガンマ sRGB（コントラスト・自然な彩度/彩度・白黒レベル・トーンカーブ・カラー別HSL）。知覚ブラケットは `DevelopPipeline` 内で `CILinearToSRGBToneCurve` / `CISRGBToneCurveToLinear` で前後を挟み、区間内の `CIColorCurves` / `CIColorCubeWithColorSpace` は作業空間 linearSRGB を指定して再変換を避ける。span 定数（`contrastSpan` 等）のガンマ空間前提での実画像チューニングは A 系統作業として継続。
- 単体の超解像書き出し（`UpscaleExporter`）も `EditInfo.cropRect` を適用する（v3 Phase 2）。回転前の原本を表示画像基準の矩形へ逆変換して切り抜いてから回転・拡大するため、現像→超解像チェーンと同じ構図・寸法になる。上限判定・所要時間見積り（`UpscaleExportViewModel.croppedInputPixelSize`）も切り抜き後の画素数で行う。
- ネットワークドライブの性能最適化は継続改善する。
- 全操作要素のアクセシビリティ、エラー通知の網羅性、macOS 26のLiquid Glass対応は継続監査する。

### 未着手・スコープ外

- 写真メモの編集・保存UI
- レンズ補正プロファイルの自動適用/作成UI・外部プロファイル取り込み（lensfun形式等）
- 複数フォルダの同時表示
- 外部アプリとの双方向同期
- GPS地図表示、顔検出、比較ビュー

## Gitコミットルール

形式は `種別: 変更の概要` とし、日本語で記述する。

使用する種別は `追加`、`修正`、`変更`、`削除`、`設定`、`文書`。

```text
追加: サムネイルグリッド表示を実装
修正: EXIF読み取り時のクラッシュを修正
変更: ImageLoaderのキャッシュ戦略を更新
文書: 現行の実装状況をREADMEに反映
```

各機能は単体で動作確認できる状態にしてからコミットする。既存のユーザー変更を含むファイルを、無関係な目的で巻き戻さない。

## 表示モードの拡張

新しい表示モードは `ViewModeProtocol` に準拠する型を作り、`ViewModeRegistry` に登録する。`ViewModeProtocol` はView生成メソッドを持たない。ViewModelがView型を参照しないよう、モード切り替えとView生成は `ContentView` 側で行う。

```swift
protocol ViewModeProtocol: Identifiable {
    var id: String { get }
    var displayName: LocalizedStringResource { get }
    var symbolName: String { get }
    var keyboardShortcut: KeyEquivalent? { get }
}
```

## 検証

Xcodeプロジェクトのビルド確認には次を使用する。

```text
xcodebuild -project ShootLog.xcodeproj -scheme ShootLog -sdk macosx build CODE_SIGNING_ALLOWED=NO
```

ドキュメントの記載を変更した場合も、`project.yml`、主要Service、ViewModel、Modelの実装と内容を照合する。
