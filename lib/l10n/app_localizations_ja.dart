// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get addTitle => 'コレクションに追加';

  @override
  String get noPhoto => '写真なし';

  @override
  String get selectPhoto => '写真を選択';

  @override
  String get removePhoto => '写真を削除';

  @override
  String get actressNameRequired => '女優名（必須）';

  @override
  String get saveCard => 'カードを保存';

  @override
  String get avatarImportAndCrop => '画像を読み込んで切り抜く';

  @override
  String get avatarCropFromWork => '作品画像から切り抜く';

  @override
  String get avatarChooseWork => '作品を選択';

  @override
  String get avatarChooseWorkImage => '切り抜く作品画像を選択';

  @override
  String get avatarPortraitImage => '縦長画像';

  @override
  String get avatarLargeImage => '大きい画像';

  @override
  String get avatarNoWorksWithImages => 'この女優カードに使用できる作品画像はありません。';

  @override
  String get workActresses => '女優';

  @override
  String get workRuntime => '収録時間';

  @override
  String get fc2Seller => '販売者';

  @override
  String get changePhoto => '写真を変更';

  @override
  String get deletePhoto => '写真を削除';

  @override
  String get noAttributesSet => '属性未設定';

  @override
  String get bodyInfo => '詳細情報';

  @override
  String get heightCm => '身長';

  @override
  String get pickerYear => '年';

  @override
  String get pickerMonth => '月';

  @override
  String get pickerDay => '日';

  @override
  String get weightKg => '体重（kg）';

  @override
  String get cup => 'カップ';

  @override
  String get measurements => 'スリーサイズ';

  @override
  String get privateNotes => '非公開メモ';

  @override
  String get noNotes => 'メモなし';

  @override
  String get confirmDeleteTitle => '削除しますか？';

  @override
  String get deleteWarningWithPhoto => 'この操作は元に戻せません。写真ファイルも削除されます。';

  @override
  String get cancel => 'キャンセル';

  @override
  String get reload => '再読み込み';

  @override
  String get confirmDelete => '削除';

  @override
  String get edit => '編集';

  @override
  String get delete => '削除';

  @override
  String get appTitle => 'AVACA コレクションライブラリ';

  @override
  String get search => '検索';

  @override
  String get filterAndSort => '絞り込み・並べ替え';

  @override
  String get filterSection => '絞り込み';

  @override
  String get sortSection => '並べ替え';

  @override
  String get sortCreatedDesc => '追加日（新しい順）';

  @override
  String get sortCreatedAsc => '追加日（古い順）';

  @override
  String get sortModifiedDesc => '更新日（新しい順）';

  @override
  String get sortModifiedAsc => '更新日（古い順）';

  @override
  String get sortAgeAsc => '年齢（低い順）';

  @override
  String get sortAgeDesc => '年齢（高い順）';

  @override
  String get sortRatingFace => '顔の評価（高い順）';

  @override
  String get sortRatingChest => '胸の評価（高い順）';

  @override
  String get sortRatingBody => '体型の評価（高い順）';

  @override
  String get sortRatingCharm => '画面での魅力（高い順）';

  @override
  String get sortRatingAverage => '総合平均（高い順）';

  @override
  String get birthDate => '生年月日';

  @override
  String get setBirthDate => '生年月日を設定';

  @override
  String get clear => 'クリア';

  @override
  String get done => '完了';

  @override
  String ageWithBirthDate(int age, String date) {
    return '$age歳  $date';
  }

  @override
  String get add => '追加';

  @override
  String get settings => '設定';

  @override
  String get themeAndAppearance => 'テーマと外観';

  @override
  String get interfaceSettings => 'インターフェース';

  @override
  String loadFailed(String error) {
    return '読み込みに失敗しました: $error';
  }

  @override
  String get noData => 'データなし';

  @override
  String get searchNameHint => '女優・品番・タイトルを検索…';

  @override
  String globalSearchActresses(int count) {
    return '女優（$count）';
  }

  @override
  String globalSearchWorks(int count) {
    return '作品（$count）';
  }

  @override
  String get searchNoResults => '一致する女優や作品がありません';

  @override
  String searchShowingFirst(int count) {
    return '最初の$count件のみ表示';
  }

  @override
  String get clearSearch => '検索をクリア';

  @override
  String get applySettings => '設定を適用';

  @override
  String get appearance => '外観';

  @override
  String get appearanceLockedForGlass => 'すりガラスは固定のダーク表示を使います。';

  @override
  String get followSystem => 'システム設定に従う';

  @override
  String get lightTheme => 'ライト';

  @override
  String get darkTheme => 'ダーク';

  @override
  String get customTheme => 'カスタム配色';

  @override
  String get visualTheme => 'テーマ';

  @override
  String get visualThemeStandard => '標準';

  @override
  String get visualThemeFrostedGlass => 'すりガラス';

  @override
  String get motionEffects => 'モーション効果';

  @override
  String get motionPreviewDisable => 'アニメーション効果をオフにする';

  @override
  String get motionPreviewEnable => 'アニメーション効果をオンにする';

  @override
  String get motionEffectsSystemReduced => 'システムで視差効果を減らす設定が有効です';

  @override
  String get actressLabelBorders => '女優カードのタグ色ライン';

  @override
  String actressLabelColorPickerTitle(String label) {
    return '「$label」タグの色を調整';
  }

  @override
  String get appearanceSaveFailed => '外観設定を保存できませんでした';

  @override
  String get pureBlackAmoled => 'ピュアブラック AMOLED';

  @override
  String get pureBlackOnlyDark => 'ダークモードでのみ有効';

  @override
  String get colorSurface => '背景';

  @override
  String get colorSurfaceContainer => 'カード背景';

  @override
  String get colorOnSurface => 'メインテキスト';

  @override
  String get colorOnSurfaceVariant => 'サブテキスト';

  @override
  String get colorPrimary => 'メインアクセント';

  @override
  String get colorOnPrimary => 'アクセント上のテキスト';

  @override
  String get colorOutline => '境界線 / 区切り線';

  @override
  String get colorSnackbarBackground => 'スナックバーの背景';

  @override
  String adjustColorTitle(String colorLabel) {
    return '$colorLabelを調整';
  }

  @override
  String get apply => '適用';

  @override
  String get imageReadFailedUnsupportedFormat =>
      '画像を読み込めませんでした。対応していない形式の可能性があります。';

  @override
  String get enterName => '名前を入力してください';

  @override
  String get collectionAdded => 'コレクションに追加しました';

  @override
  String get alreadyInCollection => 'すでにコレクションに登録されています';

  @override
  String get dataDeleted => 'データを完全に削除しました';

  @override
  String get deleteFailed => '削除に失敗しました';

  @override
  String get photoCroppedRememberSave => '写真を切り抜きました。忘れずに保存してください。';

  @override
  String get detailSaved => '詳細を保存しました';

  @override
  String get saveFailedDuplicateName => '保存に失敗しました。同じ名前がすでに存在する可能性があります。';

  @override
  String get dataNotFound => 'データが見つかりません';

  @override
  String get attrCensored => 'モザイクあり';

  @override
  String get attrUncensored => '無修正';

  @override
  String get attrWestern => '洋物';

  @override
  String get attrFc2 => 'FC2';

  @override
  String get attrDomestic => '国内';

  @override
  String get filterAll => 'すべて';

  @override
  String get imageCropLoadErrorTitle => '画像の読み込みエラー';

  @override
  String get close => '閉じる';

  @override
  String get imageDecodeFailed => '画像のデコードに失敗しました';

  @override
  String get cropZoom => '拡大・縮小';

  @override
  String get cropPanX => '水平方向に移動';

  @override
  String get cropPanY => '垂直方向に移動';

  @override
  String get confirmCrop => '切り抜く';

  @override
  String get language => '言語';

  @override
  String get worksPageSize => '作品ページのサイズ';

  @override
  String get worksPageSizeSmall => '小';

  @override
  String get worksPageSizeLarge => '大';

  @override
  String get traditionalChineseTaiwan => '繁体字中国語（台湾）';

  @override
  String get english => '英語';

  @override
  String get simplifiedChinese => '簡体字中国語';

  @override
  String get japanese => '日本語';

  @override
  String get works => '作品';

  @override
  String get relatedActresses => '関連出演者';

  @override
  String get workStorageTitle => '作品保存記録';

  @override
  String get workStorageOptions => '保存項目';

  @override
  String get workStorageCracked => 'クラック版';

  @override
  String get workStorageOriginal => '原本';

  @override
  String get workStorageSubtitles => '字幕';

  @override
  String get workStorageSaved => '保存済み';

  @override
  String get workStorageNotSaved => '未保存';

  @override
  String get workStorageQuality => '画質';

  @override
  String get workStorageFrameRate => 'フレームレート';

  @override
  String get workStorageSave => '保存';

  @override
  String get workStorageUpdated => '作品保存記録を更新しました';

  @override
  String get workStorageUpdateFailed => '作品保存記録の更新に失敗しました';

  @override
  String get workStorageFilterStored => '保存済み';

  @override
  String get workStorageFilterNotStored => '未保存';

  @override
  String get workStorageFilterAll => 'すべて';

  @override
  String get aliases => '別名';

  @override
  String get manageAliases => '別名を管理';

  @override
  String get aliasInputHint => '別名を入力';

  @override
  String get addAlias => '別名を追加';

  @override
  String get saveAliases => '別名を保存';

  @override
  String get noAliases => '別名はありません';

  @override
  String get rating => '評価';

  @override
  String get ratingDialogTitle => '女優の主観評価';

  @override
  String get ratingFace => '顔';

  @override
  String get ratingChest => '胸';

  @override
  String get ratingBody => '体型';

  @override
  String get ratingCharm => '画面での魅力';

  @override
  String get ratingAverage => '総合平均';

  @override
  String get saveRating => '評価を保存';

  @override
  String get ratingCharmDescription => 'AV の雰囲気と演技を評価';

  @override
  String get unrated => '未評価';

  @override
  String get ratingSaveFailed => '評価を保存できませんでした';

  @override
  String get deleteWorks => '作品を削除';

  @override
  String get deleteWorksTitle => '選択した作品を削除しますか？';

  @override
  String get deleteWorksWarning => '選択した作品を全体から削除し、他の女優からの作品リンクも削除します。';

  @override
  String worksDeleted(int count) {
    return '$count 件の作品を削除しました';
  }

  @override
  String get loadFailedGeneric => '読み込みに失敗しました';

  @override
  String actressWorksTitle(String actressName) {
    return '$actressNameの出演作品';
  }

  @override
  String get searchWorks => '作品を検索';

  @override
  String get workCodeSearchHint => '品番を入力して検索...';

  @override
  String get noMatchingWorks => '一致する作品がありません';

  @override
  String get scrapeWorks => '作品情報を取得';

  @override
  String get scrapeSettings => '取得設定';

  @override
  String get scrapeExistingData => '既存データの処理';

  @override
  String get scrapeUpdateAll => '既存データも更新';

  @override
  String get scrapeWorkCategories => '作品分類';

  @override
  String get scrapeCategoryWhitelist => 'コレクション分類フィルター';

  @override
  String get scrapeCategoryWhitelistDescription =>
      '確認済みの分類に未選択のものがあれば除外します。すべて未選択の場合は絞り込みを無効にします。分類不明の作品は要確認として保存します。';

  @override
  String get scrapeCategorySingle => '単体';

  @override
  String get scrapeCategoryMulti => '多人';

  @override
  String get scrapeCategoryPhoto => '写真';

  @override
  String get scrapeCategoryRetrospective => '回顧';

  @override
  String get scrapeCategoryVr => 'VR';

  @override
  String get syncActressDetails => 'プロフィール詳細を同期';

  @override
  String get replaceActressImage => '女優画像を差し替える';

  @override
  String get scrapeAvatarUnavailable => '利用可能な女優画像が見つかりませんでした。';

  @override
  String get scrapeAvatarFailed => '女優画像の差し替えに失敗したため、元の画像を保持しました。';

  @override
  String get fillMissingOnly => '再取得時は未入力の情報のみ補完';

  @override
  String get startScrape => '取得を開始';

  @override
  String get noWorks => '作品はまだありません';

  @override
  String get randomWork => 'ランダムな作品';

  @override
  String get randomWorkScope => 'ホーム画面のランダム作品';

  @override
  String get randomWorkScopeAll => 'すべての作品';

  @override
  String get randomWorkScopeSavedOnly => '保存済みの作品のみ';

  @override
  String get randomWorkNoSavedWorks => '保存済みの作品はまだありません';

  @override
  String get randomWorkScopeSaveFailed => 'ランダム作品の設定を保存できませんでした';

  @override
  String durationMinutes(int minutes) {
    return '$minutes分';
  }

  @override
  String get studio => 'メーカー';

  @override
  String get publisher => 'レーベル';

  @override
  String get series => 'シリーズ';

  @override
  String scrapeComplete(int saved, int excluded, int failed) {
    return '取得完了: 保存 $saved件、除外 $excluded件、失敗 $failed件';
  }

  @override
  String scrapeCancelled(int saved, int excluded, int failed) {
    return '取得をキャンセルしました: 保存 $saved件、除外 $excluded件、失敗 $failed件';
  }

  @override
  String get scrapeFailed => '取得に失敗しました。もう一度お試しください。';

  @override
  String get scrapePhaseCollecting => '作品一覧を取得中';

  @override
  String get scrapePhaseSyncingActress => '女優情報を同期中';

  @override
  String get scrapePhaseFetchingDetails => '作品詳細を取得中';

  @override
  String get scrapePhaseResolvingWorks => '重複除去した作品を整理中';

  @override
  String get scrapePhaseSavingWorks => '作品を保存して画像をダウンロード中';

  @override
  String get scrapePhaseCompleted => '取得完了';

  @override
  String get scrapeSyncingTitle => 'スクレイピング中';

  @override
  String get scrapeSyncCompleted => 'スクレイピング完了';

  @override
  String get scrapeSyncPartial => 'スクレイピング完了（一部失敗）';

  @override
  String get scrapeSyncFailed => 'スクレイピングに失敗しました';

  @override
  String get scrapeSyncStopped => 'スクレイピングを停止しました';

  @override
  String get scrapeDetailsSection => '詳細情報';

  @override
  String get scrapeWorksSection => '作品';

  @override
  String get scrapeDownloadSection => 'ダウンロード';

  @override
  String scrapeCurrentWork(String code) {
    return '処理中：$code';
  }

  @override
  String get scrapeImagesLabel => '作品画像';

  @override
  String get scrapeSavedCount => '保存';

  @override
  String get scrapeExcludedCount => '除外';

  @override
  String get scrapeFailedCount => '失敗';

  @override
  String get scrapeStatusWaiting => '待機中';

  @override
  String get scrapeStatusSyncing => 'スクレイピング中';

  @override
  String get scrapeStatusCompleted => '完了';

  @override
  String get scrapeStatusPartial => '一部完了';

  @override
  String get scrapeStatusFailed => '失敗';

  @override
  String get scrapeStatusCancelled => '停止済み';

  @override
  String get scrapeStatusNoNewWorks => '完了（新しい作品なし）';

  @override
  String get scrapeStatusUnavailable => '利用不可';

  @override
  String get scrapeStatusBlocked => 'ページがブロックされました';

  @override
  String get scrapeStatusRateLimited => 'レート制限';

  @override
  String get scrapeStatusTimedOut => 'タイムアウト';

  @override
  String get stopScrape => '停止';

  @override
  String scrapeProgressSummary(int saved, int excluded, int failed) {
    return '保存 $saved件、除外 $excluded件、失敗 $failed件';
  }

  @override
  String scrapeFailedWorksTitle(int count) {
    return '失敗した作品（$count件）';
  }

  @override
  String scrapeImageFailuresTitle(int count) {
    return '画像ダウンロード失敗（$count件）';
  }

  @override
  String get scrapeFailureDetailsUnavailable => '利用可能な作品詳細を取得できませんでした';

  @override
  String get scrapeFailureDetailCodeMismatch => '作品詳細の番号が作品と一致しません';

  @override
  String get scrapeFailureInvalidCode => '作品番号を正規化できませんでした';

  @override
  String get scrapeFailurePerformerCountUnavailable => '出演者数を取得できませんでした';

  @override
  String get scrapeFailureDatabaseSave => '作品データの保存に失敗しました';

  @override
  String get scrapeImageFailureCard => 'ジャケット画像';

  @override
  String get scrapeImageFailureDetail => '詳細画像';

  @override
  String get scrapeImageFailureBoth => 'ジャケットと詳細画像';

  @override
  String get javBusVerificationTitle => 'JavBus の確認';

  @override
  String get javBusVerificationInstructions =>
      'JavBus では地域別の年齢確認を手動で行う必要があります。同じ安全なセッションで取得を続けるには、すべての質問に回答してください。';

  @override
  String get javBusVerificationSubmit => '確認を送信';

  @override
  String get settingsDataTransferTitle => 'データの入出力';

  @override
  String get settingsDataManagementTitle => 'データ管理';

  @override
  String get settingsDataTransferSubtitle =>
      '女優、作品、詳細情報、画像を ZIP でバックアップまたは復元します。';

  @override
  String get dataTransferExportTitle => 'データをエクスポート';

  @override
  String get dataTransferExportSingleActressImages => '女優1人の作品画像';

  @override
  String get dataTransferExportCollection => 'コレクションの完全バックアップ';

  @override
  String get dataTransferExportAllActressImages => '全女優の作品画像';

  @override
  String get dataTransferNoWorkImages => '書き出せる保存済みの作品画像がありません。';

  @override
  String get dataTransferImportTitle => 'データをインポート';

  @override
  String get dataTransferPreparing => 'データを準備中…';

  @override
  String get dataTransferDuplicateProgress => '重複する女優の選択を待っています…';

  @override
  String get dataTransferWriting => 'データと画像を書き込み中…';

  @override
  String get dataTransferExportSuccess => 'エクスポートが完了しました。';

  @override
  String dataTransferExportSuccessWithSkippedImages(int count) {
    return 'エクスポート完了。使用できない画像を $count 枚スキップしました。';
  }

  @override
  String get dataTransferImportSuccess => 'インポートが完了しました';

  @override
  String get dataTransferDuplicateTitle => '重複する女優が見つかりました';

  @override
  String get dataTransferDuplicateExplanation =>
      '画像と作品数を比較して、使用する女優の詳細情報を選択してください。既存の作品と関連付けは保持されます。';

  @override
  String get dataTransferKeepExisting => '現在の詳細を保持';

  @override
  String get dataTransferUseImported => 'インポートした詳細を使用';

  @override
  String get dataTransferContinue => '続行';

  @override
  String dataTransferWorkCount(int count) {
    return '作品数: $count';
  }

  @override
  String get dataTransferArchiveTooLarge => 'ZIP が対応サイズを超えています。';

  @override
  String get dataTransferUnsafeArchive => 'ZIP に安全でないファイルパスが含まれています。';

  @override
  String get dataTransferCorruptArchive => 'ZIP が壊れているか、画像のチェックサムに失敗しました。';

  @override
  String get dataTransferFileUnreadable => '選択したファイルを読み取れませんでした。';

  @override
  String get dataTransferActorNameConflict => 'インポートした女優名が別のデータと競合しています。';

  @override
  String get dataTransferBusy => '別のデータ転送が進行中です。';

  @override
  String get dataTransferFailed => 'データ転送に失敗しました。既存データは変更されていません。';

  @override
  String get settingsSystemAndAboutTitle => 'システムと情報';

  @override
  String get about => '概要';

  @override
  String get github => 'github';

  @override
  String get feedbackSuggestions => 'フィードバック';

  @override
  String get scrapeSources => '取得元サイト';

  @override
  String get scrapeSourceDetailsTitle => '女優詳細情報の取得元';

  @override
  String get scrapeSourceWorksTitle => '作品の取得元';

  @override
  String get scrapeCategoryFallbackLabel => '分類の補完';

  @override
  String get scrapeCategoryFallbackDescription =>
      'コレクション分類で絞り込み、分類情報が不足している場合は、未選択の取得元でも品番から補足確認することがあります。';

  @override
  String scrapeActressDetailsFallback(String source) {
    return '予備の取得元：$source';
  }

  @override
  String get scrapePortraitSupplementLabel => 'プロフィール画像の補完';

  @override
  String get scrapeSourcePriorityHint => '取得元を選択し、ドラッグして優先順位を変更';

  @override
  String get scrapeSourceAliasTitle => '女優別名の取得元';

  @override
  String get scrapeSourceJavBus => 'JavBus';

  @override
  String get scrapeSourceAvBase => 'AvBase';

  @override
  String get scrapeSourceAvWiki => 'AV-Wiki';

  @override
  String get scrapeSourceAll => 'すべての取得元（品番で統合・重複排除）';

  @override
  String get scrapeSourceSaveFailed => '取得元の設定を保存できませんでした。';

  @override
  String get scrapeSourceConnectionTitle => '取得元の接続状態';

  @override
  String get scrapeSourceRetest => '接続を再テスト';

  @override
  String get scrapeSourceTesting => 'テスト中…';

  @override
  String get scrapeSourceNotTested => '未テスト';

  @override
  String get scrapeSourceConnected => '接続成功';

  @override
  String get scrapeSourceConnectionFailed => '接続失敗';

  @override
  String get scrapeSourceVerificationRequired => '確認が必要';

  @override
  String get scrapeAliases => '別名を取得';

  @override
  String get scrapeAliasesDescription =>
      '別名の取得元で見つかった名前を、現在の名前を除いて女優の別名に保存します。';

  @override
  String get scrapePartial => '一部の取得元または作品を処理できませんでした。';

  @override
  String get scrapeZeroResults => '新しい作品は見つかりませんでした。';

  @override
  String get softwareUpdate => 'ソフトウェア更新';

  @override
  String get currentVersion => '現在のバージョン';

  @override
  String get latestVersion => '最新バージョン';

  @override
  String get autoCheckUpdates => '更新を自動的に確認';

  @override
  String get checkForUpdates => '更新を確認';

  @override
  String get checkingForUpdates => '更新を確認中…';

  @override
  String get downloadingUpdate => '更新をダウンロード中…';

  @override
  String get updateProgressIndicator => 'ダウンロードの進捗';

  @override
  String updateDownloadProgress(Object percent, Object received, Object total) {
    return '$percent% ($received / $total)';
  }

  @override
  String updateDownloadProgressUnknownTotal(Object received) {
    return 'ダウンロード済み $received';
  }

  @override
  String get verifyingUpdate => '更新を検証中…';

  @override
  String get installingUpdate => 'インストールを開始中…';

  @override
  String get updateAvailable => '新しいバージョンがあります';

  @override
  String get upToDate => 'AVACA は最新です。';

  @override
  String get updateNow => '今すぐ更新';

  @override
  String get updateLater => '後で';

  @override
  String get updateUnavailable => 'このデバイスに対応する更新ファイルがありません。';

  @override
  String get updateCheckFailed => '更新を確認できませんでした。後でもう一度お試しください。';

  @override
  String get updateFailed => '更新できませんでした';

  @override
  String get updateDownloadFailed => '更新のダウンロードに失敗しました。既存データは変更されていません。';

  @override
  String get updateIntegrityFailed => '更新ファイルの検証に失敗したため、更新を停止しました。';

  @override
  String get updateNotSupported => 'このデバイスでは自動更新に対応していません。';

  @override
  String get updateInstallPermissionRequired =>
      '先に AVACA に提供元不明のアプリのインストールを許可してください。';

  @override
  String get updatePortableFolderNotWritable =>
      'portable アプリフォルダーに書き込めないため、更新を停止しました。';

  @override
  String get updateInstallerFailed => '更新プログラムを開始できませんでした。現在のバージョンを保持しています。';

  @override
  String get updateDataPreserved => 'データと設定は保持されます。';

  @override
  String get prefixRouteRulesTitle => '作品画像 Prefix ルート規則';

  @override
  String get prefixRouteRulesSubtitle => '検証済みダウンロードから学習した画像 family を管理します。';

  @override
  String prefixRouteRuleCount(int count) {
    return '学習済み Prefix 規則 $count 件';
  }

  @override
  String get prefixRouteSearchHint => 'Prefix を検索';

  @override
  String get prefixRouteNoRules => '学習済みの Prefix ルート規則はありません。';

  @override
  String get prefixRouteNoSearchResults => '一致する Prefix 規則はありません。';

  @override
  String get prefixRouteBestFamily => '優先 family';

  @override
  String get prefixRouteNotAvailable => 'なし';

  @override
  String get prefixRouteCandidates => '既知の候補ルート';

  @override
  String prefixRouteSuccessCount(int count) {
    return '成功: $count 回';
  }

  @override
  String prefixRouteFailureCount(int count) {
    return '失敗: $count 回';
  }

  @override
  String prefixRouteLastSuccess(String time) {
    return '最終成功: $time';
  }

  @override
  String prefixRouteLastFailure(String time) {
    return '最終失敗: $time';
  }

  @override
  String get prefixRouteStatusVerified => '検証済み';

  @override
  String get prefixRouteStatusExceptions => '例外あり';

  @override
  String get prefixRouteStatusPending => '再検証待ち';

  @override
  String get prefixRouteStatusProbeFailed => '探測失敗';

  @override
  String get prefixRouteManualOverride => '手動指定 route';

  @override
  String get prefixRouteAutomatic => '自動';

  @override
  String get prefixRouteAutomaticDescription =>
      '学習済み候補を優先し、必要な場合だけ対応 family を探測します。';

  @override
  String get prefixRouteManualDescription => 'この family を最初に試します。学習統計は保持されます。';

  @override
  String get prefixRouteFamilyDmmStandard => 'DMM Standard';

  @override
  String get prefixRouteFamilyDmmLeadingOne => 'DMM Leading One';

  @override
  String get prefixRouteFamilyDmmH1711 => 'DMM H1711';

  @override
  String get prefixRouteFamilyDmmRebeccaH346 => 'DMM Rebecca H346';

  @override
  String get prefixRouteFamilyMgstagePrestige => 'MGStage Prestige';

  @override
  String get prefixRouteFamilyMgstagePrestigePremium =>
      'MGStage Prestige Premium';

  @override
  String get prefixRouteFamilyMgstageSeikyouiku => 'MGStage Seikyouiku';

  @override
  String get prefixRouteExport => '規則をエクスポート';

  @override
  String get prefixRouteImport => '規則をインポート';

  @override
  String get prefixRouteExportDialogTitle => 'Prefix 規則をエクスポート';

  @override
  String get prefixRouteExportRulesOnly => '規則のみ';

  @override
  String get prefixRouteExportRulesOnlyDescription =>
      '検証統計を含めず family だけを出力します。';

  @override
  String get prefixRouteExportWithStatistics => '規則と統計';

  @override
  String get prefixRouteExportWithStatisticsDescription => '成功、失敗、時刻を含めます。';

  @override
  String get prefixRouteExportSuccess => 'Prefix 規則をエクスポートしました。';

  @override
  String get prefixRouteImportDialogTitle => 'Prefix 規則をインポート';

  @override
  String prefixRouteImportPreview(int rules, int conflicts) {
    return '$rules 件の規則が見つかりました。手動指定の競合: $conflicts 件。';
  }

  @override
  String get prefixRouteImportMerge => '統合';

  @override
  String get prefixRouteImportReplace => '置換';

  @override
  String prefixRouteImportSuccess(int count) {
    return 'Prefix 規則を $count 件インポートしました。';
  }

  @override
  String get prefixRouteOperationFailed =>
      'Prefix ルート操作に失敗しました。既存の規則は変更されていません。';

  @override
  String get prefixRouteLoadFailed => 'Prefix ルート規則を読み込めませんでした。';

  @override
  String get prefixRouteClearAutomatic => '自動学習をクリア';

  @override
  String get prefixRouteClearAutomaticTitle => '自動学習をクリアしますか？';

  @override
  String get prefixRouteClearAutomaticMessage =>
      '学習候補と統計をクリアします。手動指定とダウンロード済み画像は保持されます。';

  @override
  String get prefixRouteClearAutomaticSuccess => 'Prefix の自動学習をクリアしました。';

  @override
  String get prefixRouteReset => 'この Prefix の学習をリセット';

  @override
  String get prefixRouteResetTitle => 'この Prefix の学習をリセットしますか？';

  @override
  String get prefixRouteResetMessage => '候補と統計をクリアします。手動指定がある場合は保持されます。';

  @override
  String get prefixRouteForget => 'この Prefix 規則を削除';

  @override
  String get prefixRouteForgetTitle => 'この Prefix 規則を削除しますか？';

  @override
  String get prefixRouteForgetMessage =>
      'この Prefix の学習データと手動指定を削除します。ダウンロード済み画像と作品データは変更されません。';

  @override
  String get workFieldProvenanceTitle => '項目ソース';

  @override
  String get workFieldProvenanceSource => 'ソース';

  @override
  String get workFieldProvenanceObservedAt => '観測時刻';

  @override
  String get workFieldProvenanceUnknown => '不明なソース';

  @override
  String get dataHealthTitle => 'データ健全性';

  @override
  String get dataHealthSubtitle =>
      '件数、不足している作品項目や画像、項目ソース、保留中の削除、取得元エラーを確認します。';

  @override
  String dataHealthSectionUnavailable(String section) {
    return 'このセクションを読み込めませんでした: $section';
  }

  @override
  String get dataHealthRefresh => '更新';

  @override
  String get dataHealthActresses => '女優';

  @override
  String get dataHealthWorks => '作品';

  @override
  String get dataHealthStored => '保存済み動画';

  @override
  String get dataHealthNotStored => '未保存';

  @override
  String get dataHealthMetadataIssues => '不足している作品項目';

  @override
  String get dataHealthMissingImages => '不足している画像参照';

  @override
  String get dataHealthMissingProvenance => '不足している項目ソース';

  @override
  String get dataHealthPendingDeletions => '保留中のファイル削除';

  @override
  String get dataHealthJobStates => 'スクレイプジョブ状態';

  @override
  String get dataHealthSourceErrors => '過去 7 日間のソースエラー';

  @override
  String get scrapeJobsTitle => 'スクレイプジョブ';

  @override
  String get scrapeJobsEmpty => 'スクレイプジョブはありません。';

  @override
  String scrapeJobsSelectedCount(int count) {
    return '$count 件を選択中';
  }

  @override
  String get scrapeJobsDelete => '削除';

  @override
  String get scrapeJobsDeleteTitle => '選択したスクレイプジョブを削除しますか？';

  @override
  String scrapeJobsDeleteMessage(int count) {
    return '$count 件の完了したスクレイプジョブの記録を削除しますか？作品、女優、設定は変更されません。';
  }

  @override
  String get scrapeJobsDeleteActive =>
      '実行中または待機中のジョブは削除できません。完了したジョブだけを選択してください。';

  @override
  String scrapeJobsDeleted(int count) {
    return '$count 件のスクレイプジョブを削除しました。';
  }

  @override
  String get scrapeJobsDeleteFailed => 'スクレイプジョブの記録を削除できませんでした';

  @override
  String get scrapeJobItemsDeleteTitle => '選択したチェックポイント作品を削除しますか？';

  @override
  String scrapeJobItemsDeleteMessage(int count) {
    return '$count 件のチェックポイント記録を削除しますか？このスクレイプジョブから外れるだけです（確認待ちはキューからも外れます）。収集済み作品や女優は削除されません。';
  }

  @override
  String get scrapeJobItemsDeleteActive =>
      'ジョブ実行中のためチェックポイント作品を削除できません。一時停止するか完了を待ってください。';

  @override
  String scrapeJobItemsDeleted(int count) {
    return '$count 件のチェックポイント記録を削除しました。';
  }

  @override
  String get scrapeJobItemsDeleteFailed => 'チェックポイント記録を削除できませんでした';

  @override
  String get scrapeJobItemsRetain => '保持';

  @override
  String scrapeJobItemsRetained(int count) {
    return '確認待ち $count 件を保持に移しました。';
  }

  @override
  String get scrapeJobItemsRetainActive =>
      'ジョブ実行中のため確認待ち作品を変更できません。一時停止するか完了を待ってください。';

  @override
  String get scrapeJobItemsRetainFailed => '保持への移動に失敗しました';

  @override
  String get scrapeJobActionFailed => 'スクレイプジョブを操作できませんでした。もう一度お試しください。';

  @override
  String get scrapeJobDetailTitle => 'スクレイプジョブ詳細';

  @override
  String get scrapeJobPause => '一時停止';

  @override
  String get scrapeJobResume => '再開';

  @override
  String get scrapeJobCancel => 'キャンセル';

  @override
  String get scrapeJobRecheckReview => '要確認の作品を再判定';

  @override
  String get scrapeCategoryMatch => '選択したカテゴリに該当';

  @override
  String get scrapeCategoryManualKeep => '手動で保持に移動';

  @override
  String get scrapeCategoryMissingEvidence => '分類の根拠が不足';

  @override
  String get scrapeCategoryReuseSuspected => '過去作品の再利用の可能性';

  @override
  String get scrapeCategoryEvidenceConflict => '分類の根拠が矛盾';

  @override
  String get scrapeCategorySourceUnavailable => '一部の分類ソースにアクセスできませんでした';

  @override
  String get scrapeCategoryRetrospectiveNotSelected => '選択外の総集編または旧作の再利用';

  @override
  String get scrapeCategoryNotSelected => '未選択の分類を含む';

  @override
  String get scrapeJobRetryFailed => '失敗した作品だけ再試行';

  @override
  String get scrapeJobEvents => 'イベント履歴';

  @override
  String get scrapeJobDiagnostics => '刮削診断';

  @override
  String get scrapeJobItems => '作品チェックポイント';

  @override
  String get scrapeJobNoEvents => 'イベントはまだありません。';

  @override
  String get scrapeJobNoItems => '作品チェックポイントはまだありません。';

  @override
  String get scrapeJobFilterAll => 'すべて';

  @override
  String get scrapeJobFilterReview => '要確認';

  @override
  String get scrapeJobFilterKeep => '保持';

  @override
  String get scrapeJobFilterExclude => '除外';

  @override
  String get scrapeJobFilterFailed => '失敗';

  @override
  String get scrapeJobNoFilteredItems => 'このフィルターに一致するチェックポイントはありません。';

  @override
  String get scrapeJobStateReview => '要確認';

  @override
  String get scrapeJobStateQueued => '待機中';

  @override
  String get scrapeJobStateRunning => '実行中';

  @override
  String get scrapeJobStatePaused => '一時停止';

  @override
  String get scrapeJobStateWaiting => '認証待ち';

  @override
  String get scrapeJobStateSucceeded => '成功';

  @override
  String get scrapeJobStatePartial => '一部完了';

  @override
  String get scrapeJobStateFailed => '失敗';

  @override
  String get scrapeJobStateCancelled => 'キャンセル済み';

  @override
  String get scrapeJobStateExcluded => '除外';

  @override
  String scrapeJobCollectionSummary(int raw, int unique, int duplicates) {
    return '取得 $raw、重複除外後 $unique、重複 $duplicates';
  }

  @override
  String scrapeJobDetailProgress(int current, int total) {
    return '詳細 $current/$total';
  }

  @override
  String scrapeJobTerminalProgress(
    int processed,
    int total,
    int saved,
    int excluded,
    int failed,
  ) {
    return '処理 $processed/$total、保存 $saved、除外 $excluded、失敗 $failed';
  }

  @override
  String scrapeJobCandidateSummary(int count, int duplicates) {
    return '候補作品 $count、コレクション重複 $duplicates';
  }

  @override
  String scrapeJobSupplementalEvidence(int current, int total) {
    return '補足証拠 $current/$total';
  }

  @override
  String scrapeJobOutcomeSummary(
    int processed,
    int total,
    int keep,
    int review,
    int excluded,
    int failed,
  ) {
    return '処理 $processed/$total、保持 $keep、要確認 $review、除外 $excluded、失敗 $failed';
  }

  @override
  String scrapeJobRulesVersion(String version) {
    return 'ルールバージョン：$version';
  }

  @override
  String get settingsDataHealthTitle => 'データ健全性';

  @override
  String get settingsScrapeJobsTitle => 'スクレイプジョブ';

  @override
  String get catalogFc2Lookup => 'FC2 品番検索';

  @override
  String get catalogFc2Number => 'FC2 品番を入力';

  @override
  String get catalogInvalidFc2Number => '有効な FC2 品番を入力してください。';

  @override
  String get catalogCastSelection => '出演者を選択してください。両サイトで同一人物のプロフィールを選べます。';

  @override
  String get catalogNoCast => '確認できる出演者の情報がありません。';

  @override
  String catalogSourceIncomplete(String sources) {
    return '検索が未完了：$sources';
  }

  @override
  String get catalogImportWorks => '出演作品をインポート';

  @override
  String get catalogChooseCard => '女優カードを選択';

  @override
  String get catalogSuggestedCard => '芸名、別名、または確認済みプロフィールに一致';

  @override
  String get catalogNewCard => '女優カードを作成';

  @override
  String get catalogBindingFailed => 'プロフィールを保存できません。カード名と既存の関連付けを確認してください。';

  @override
  String get catalogAddProfile => '別サイトの出演者リンクを追加';

  @override
  String get catalogProfileUrl => 'FC2DB または FC2CMADB の女優ページ URL';

  @override
  String get catalogUnidentified => '出演者未確認の作品';

  @override
  String get catalogSaveUnidentified => '未確認の作品として保存';

  @override
  String get catalogUnidentifiedSaved => '作品を保存しました。';

  @override
  String get catalogAssignWork => '女優カードに追加';

  @override
  String get catalogConfirmImport => 'インポートを確認';

  @override
  String get catalogRetrySources => '取得元を再試行';

  @override
  String get catalogSave => '保存';

  @override
  String get catalogFc2AgeRequired => 'FC2DB で年齢確認が必要です。';

  @override
  String catalogFc2ConnectionSample(String work, String cover) {
    return '作品：$work · カバー：$cover';
  }

  @override
  String catalogFc2ListStatus(String status) {
    return '作品一覧：$status';
  }

  @override
  String get catalogPerverzijaCredit => 'データ提供元 Perverzija DB';

  @override
  String get catalogFc2ListAvailable => '作品一覧を取得できました';

  @override
  String get catalogFc2SampleFailed => '確認した出演者ページを取得できませんでした';

  @override
  String get catalogFc2SamplePages => '確認した出演者ページ';

  @override
  String get catalogRetiredSourceJob =>
      'StashDB は廃止されました。出演者カードから取得をやり直してください。';

  @override
  String catalogFc2WorksDenied(int status) {
    return '作品一覧にアクセスできません（$status）';
  }

  @override
  String get webAccessDeniedInstructions =>
      'サイトがこのページへのアクセスを拒否しました。認証が表示された場合は完了してから再テストしてください。';

  @override
  String get webAccessStillDenied =>
      '作品一覧を取得できませんでした。サイトが引き続きアクセスを拒否している可能性があります。';

  @override
  String get webAccessRetest => 'アクセスを再テスト';

  @override
  String get webVerificationInstructions => 'サイトの認証を完了してから、AVACA で続行してください。';

  @override
  String get webVerificationContinue => '認証後に続行';

  @override
  String get webVerificationIncomplete => 'サイトでセッションが確認できません。認証を完了して再試行してください。';

  @override
  String get catalogJapaneseSources => '日本';

  @override
  String get catalogMissingPerformanceLabels => '取得する前に、女優カードで出演ラベルを設定してください。';

  @override
  String get catalogNoEnabledSources => 'この女優カードに利用できる取得元が有効になっていません。';

  @override
  String get webVerificationUnavailable => '内蔵ブラウザーを開けません。取得画面に戻ってください。';

  @override
  String get catalogSkipSource => 'スキップ';

  @override
  String get catalogFc2CheckingPage => '出演者ページを確認しています…';

  @override
  String get catalogFc2BrowserInstructions =>
      '作品一覧が表示されたら再テストし、バックグラウンドでこのセッションを利用できるか確認します。';

  @override
  String get catalogFc2BrowserOnly => '作品一覧は内蔵ブラウザでのみ閲覧できます';

  @override
  String catalogCoverCheck(String result) {
    return 'カバー：$result';
  }

  @override
  String catalogPortraitCheck(String result) {
    return '出演者の写真：$result';
  }

  @override
  String get catalogImageDownloadFailed => '画像のダウンロードに失敗しました';

  @override
  String get catalogCoverMissing => '提供元にカバーがありません';

  @override
  String get catalogFc2SignIn => 'FC2CMADB にログイン';

  @override
  String get catalogFc2ReturnToProfile => '出演者ページに戻る';

  @override
  String get copyActressName => '女優名をコピー';

  @override
  String get actressNameCopied => '名前をコピーしました';

  @override
  String get scrapeJobRetryImages => '不足している画像を再試行';

  @override
  String get scrapeJobSearchingActress => '女優を検索中';

  @override
  String scrapeJobSourcePages(String pages, int count) {
    return 'ページ $pages · 候補 $count 件';
  }

  @override
  String scrapeJobFoundCandidates(int count) {
    return '候補 $count 件を発見';
  }

  @override
  String get trackingCheckNewWorks => '新作をチェック';

  @override
  String trackingChecking(int percent, int done, int total) {
    return 'チェック中 $percent%（$done/$total）';
  }

  @override
  String trackingCheckingActress(
    int percent,
    int done,
    int total,
    String name,
  ) {
    return 'チェック中 $percent%（$done/$total）· $name';
  }

  @override
  String trackingResumePercent(int percent, int done, int total) {
    return 'チェックを再開 $percent%（$done/$total）';
  }

  @override
  String trackingRateLimitedPercent(int percent, int done, int total) {
    return 'レート制限中、後で再開 $percent%（$done/$total）';
  }

  @override
  String trackingFailedPercent(int percent, int done, int total) {
    return 'チェック中断、再開 $percent%（$done/$total）';
  }

  @override
  String trackingDoneNewWorks(int count) {
    return '新作 $count 本';
  }

  @override
  String get trackingInboxTitle => '新作';

  @override
  String get trackingInboxEmpty => '新作はまだありません';

  @override
  String get trackingStartCheck => 'チェック開始';

  @override
  String get trackingRecheck => '再チェック';

  @override
  String get trackingPause => '一時停止';

  @override
  String get trackingResume => '再開';

  @override
  String get trackingCancelCheck => 'チェックをキャンセル';

  @override
  String trackingFoundSoFar(int count) {
    return '新作 $count 本が見つかりました';
  }

  @override
  String get trackingSkippedTitle => 'スキップした女優';

  @override
  String get trackingSkipVerification => 'ソースの認証が必要です';

  @override
  String get trackingSkipNoSource => '利用できる作品ソースがありません';

  @override
  String get trackingSkipScrapeInProgress => 'スクレイピング作業が進行中です';

  @override
  String get trackingSkipActressRemoved => 'コレクションから削除済み';

  @override
  String get trackingSkipError => 'チェックに失敗しました';

  @override
  String get trackingNote =>
      'この軽量チェックでは、サイトが後から追加した旧作を見逃す場合があります。完全な結果が必要な場合は、女優ごとにフルスクレイピングしてください。';

  @override
  String get trackingMarkSeen => '既読にする';

  @override
  String get trackingMarkAllSeen => 'すべて既読にする';

  @override
  String get trackingDismiss => '無視';

  @override
  String get trackingClearSeen => '既読をクリア';

  @override
  String get trackingOpenInbox => '新作を見る';

  @override
  String get trackingNotificationTitle => '新作をチェック中';

  @override
  String get trackingIncludeActress => '新作チェック';

  @override
  String trackingExcludedCount(int count) {
    return '$count 人を除外（同期オフ）';
  }

  @override
  String trackingItemDiagnostic(
    int seconds,
    int discovered,
    int processed,
    int excluded,
  ) {
    return '$seconds秒 · 目録 $discovered · 処理 $processed（除外 $excluded）';
  }

  @override
  String get duplicateActressesTitle => '重複の可能性がある女優';

  @override
  String get duplicateActressesEmpty => '重複の可能性がある女優はいません';

  @override
  String get duplicateReasonSameName => '名前が同じ';

  @override
  String get duplicateReasonNameAlias => '名前と別名が同じ';

  @override
  String get duplicateReasonAlias => '別名が同じ';

  @override
  String duplicateReasonSharedWorks(int count) {
    return '共通作品 $count 本';
  }

  @override
  String actressWorksCount(int count) {
    return '$count 本';
  }

  @override
  String get mergeActresses => '統合';

  @override
  String get mergeActressMenu => '女優を統合';

  @override
  String get mergePickOther => '統合する女優を選択';

  @override
  String get mergeChooseSurvivor => 'どちらを残しますか？';

  @override
  String get mergeSummary =>
      '作品・タグ・別名を統合し、もう一方の名前は別名になります。評価と情報は残す方を優先し、空欄はもう一方で補います。メモは両方をつなげます。もう一方は削除され、元に戻せません。';

  @override
  String get mergeTrackingDiffers => '新作チェックのスイッチが異なります。残す方に合わせます。';

  @override
  String get mergeConfirm => '統合する';

  @override
  String mergeDone(String name) {
    return '$name に統合しました';
  }

  @override
  String get mergeFailed => '統合に失敗しました';

  @override
  String get mergeActiveJob => '取得ジョブ実行中です。終了してから統合してください';

  @override
  String worksSelectedCount(int count) {
    return '$count 件選択中';
  }

  @override
  String get batchStorage => '保存';

  @override
  String batchStorageTitle(int count) {
    return '保存記録を一括設定（$count 件）';
  }

  @override
  String get batchUnchanged => '変更なし';

  @override
  String get batchStorageHint => '変更した項目だけ適用されます。変更していない項目は各作品の現在の値を保持します。';

  @override
  String batchStorageDone(int count) {
    return '$count 件の保存記録を更新しました';
  }

  @override
  String get batchStorageFailed => '一括更新に失敗しました';

  @override
  String get batchFillMissing => '補完';

  @override
  String batchFillQueued(int count) {
    return '$count 件の補完をキューに入れました';
  }

  @override
  String get batchFillFailed => '補完をキューに入れられませんでした';

  @override
  String get databaseInfoTitle => 'データベース';

  @override
  String get databaseSchemaVersion => 'スキーマバージョン';

  @override
  String get databaseLastSnapshot => '最新のアップグレードスナップショット';

  @override
  String get databaseNoSnapshot => 'スナップショットはまだありません';

  @override
  String get databaseMigrationFailed => '前回のアップグレードに失敗し、スナップショットを復元しました';

  @override
  String get batchOptionOn => 'あり';

  @override
  String get batchOptionOff => 'なし';

  @override
  String get dataHealthIssueEmpty => '該当する項目はありません';

  @override
  String get dataHealthMissingReleaseDate => '発売日';

  @override
  String get dataHealthMissingCardImage => 'カード画像';

  @override
  String get dataHealthMissingDetailImage => '詳細画像';

  @override
  String dataHealthMissingFields(String fields) {
    return '不足：$fields';
  }

  @override
  String dataHealthFillSkipped(int count) {
    return '女優に紐付いていない $count 件をスキップしました';
  }

  @override
  String get scrapeJobWorkNotSaved => 'この作品はまだ保存されていないため、詳細を表示できません';
}

/// The translations for Japanese, as used in Japan (`ja_JP`).
class AppLocalizationsJaJp extends AppLocalizationsJa {
  AppLocalizationsJaJp() : super('ja_JP');

  @override
  String get addTitle => 'コレクションに追加';

  @override
  String get noPhoto => '写真なし';

  @override
  String get selectPhoto => '写真を選択';

  @override
  String get removePhoto => '写真を削除';

  @override
  String get actressNameRequired => '女優名（必須）';

  @override
  String get saveCard => 'カードを保存';

  @override
  String get avatarImportAndCrop => '画像を読み込んで切り抜く';

  @override
  String get avatarCropFromWork => '作品画像から切り抜く';

  @override
  String get avatarChooseWork => '作品を選択';

  @override
  String get avatarChooseWorkImage => '切り抜く作品画像を選択';

  @override
  String get avatarPortraitImage => '縦長画像';

  @override
  String get avatarLargeImage => '大きい画像';

  @override
  String get avatarNoWorksWithImages => 'この女優カードに使用できる作品画像はありません。';

  @override
  String get workActresses => '女優';

  @override
  String get workRuntime => '収録時間';

  @override
  String get fc2Seller => '販売者';

  @override
  String get changePhoto => '写真を変更';

  @override
  String get deletePhoto => '写真を削除';

  @override
  String get noAttributesSet => '属性未設定';

  @override
  String get bodyInfo => '詳細情報';

  @override
  String get heightCm => '身長';

  @override
  String get pickerYear => '年';

  @override
  String get pickerMonth => '月';

  @override
  String get pickerDay => '日';

  @override
  String get weightKg => '体重（kg）';

  @override
  String get cup => 'カップ';

  @override
  String get measurements => 'スリーサイズ';

  @override
  String get privateNotes => '非公開メモ';

  @override
  String get noNotes => 'メモなし';

  @override
  String get confirmDeleteTitle => '削除しますか？';

  @override
  String get deleteWarningWithPhoto => 'この操作は元に戻せません。写真ファイルも削除されます。';

  @override
  String get cancel => 'キャンセル';

  @override
  String get reload => '再読み込み';

  @override
  String get confirmDelete => '削除';

  @override
  String get edit => '編集';

  @override
  String get delete => '削除';

  @override
  String get appTitle => 'AVACA';

  @override
  String get search => '検索';

  @override
  String get filterAndSort => '絞り込み・並べ替え';

  @override
  String get filterSection => '絞り込み';

  @override
  String get sortSection => '並べ替え';

  @override
  String get sortCreatedDesc => '追加日（新しい順）';

  @override
  String get sortCreatedAsc => '追加日（古い順）';

  @override
  String get sortModifiedDesc => '更新日（新しい順）';

  @override
  String get sortModifiedAsc => '更新日（古い順）';

  @override
  String get sortAgeAsc => '年齢（低い順）';

  @override
  String get sortAgeDesc => '年齢（高い順）';

  @override
  String get sortRatingFace => '顔の評価（高い順）';

  @override
  String get sortRatingChest => '胸の評価（高い順）';

  @override
  String get sortRatingBody => '体型の評価（高い順）';

  @override
  String get sortRatingCharm => '画面での魅力（高い順）';

  @override
  String get sortRatingAverage => '総合平均（高い順）';

  @override
  String get birthDate => '生年月日';

  @override
  String get setBirthDate => '生年月日を設定';

  @override
  String get clear => 'クリア';

  @override
  String get done => '完了';

  @override
  String ageWithBirthDate(int age, String date) {
    return '$age歳  $date';
  }

  @override
  String get add => '追加';

  @override
  String get settings => '設定';

  @override
  String get themeAndAppearance => 'テーマと外観';

  @override
  String get interfaceSettings => 'インターフェース';

  @override
  String loadFailed(String error) {
    return '読み込みに失敗しました: $error';
  }

  @override
  String get noData => 'データなし';

  @override
  String get searchNameHint => '女優・品番・タイトルを検索…';

  @override
  String globalSearchActresses(int count) {
    return '女優（$count）';
  }

  @override
  String globalSearchWorks(int count) {
    return '作品（$count）';
  }

  @override
  String get searchNoResults => '一致する女優や作品がありません';

  @override
  String searchShowingFirst(int count) {
    return '最初の$count件のみ表示';
  }

  @override
  String get clearSearch => '検索をクリア';

  @override
  String get applySettings => '設定を適用';

  @override
  String get appearance => '外観';

  @override
  String get appearanceLockedForGlass => 'すりガラスは固定のダーク表示を使います。';

  @override
  String get followSystem => 'システム設定に従う';

  @override
  String get lightTheme => 'ライト';

  @override
  String get darkTheme => 'ダーク';

  @override
  String get customTheme => 'カスタム配色';

  @override
  String get visualTheme => 'テーマ';

  @override
  String get visualThemeStandard => '標準';

  @override
  String get visualThemeFrostedGlass => 'すりガラス';

  @override
  String get motionEffects => 'モーション効果';

  @override
  String get motionPreviewDisable => 'アニメーション効果をオフにする';

  @override
  String get motionPreviewEnable => 'アニメーション効果をオンにする';

  @override
  String get motionEffectsSystemReduced => 'システムで視差効果を減らす設定が有効です';

  @override
  String get actressLabelBorders => '女優カードのタグ色ライン';

  @override
  String actressLabelColorPickerTitle(String label) {
    return '「$label」タグの色を調整';
  }

  @override
  String get appearanceSaveFailed => '外観設定を保存できませんでした';

  @override
  String get pureBlackAmoled => 'ピュアブラック AMOLED';

  @override
  String get pureBlackOnlyDark => 'ダークモードでのみ有効';

  @override
  String get colorSurface => '背景';

  @override
  String get colorSurfaceContainer => 'カード背景';

  @override
  String get colorOnSurface => 'メインテキスト';

  @override
  String get colorOnSurfaceVariant => 'サブテキスト';

  @override
  String get colorPrimary => 'メインアクセント';

  @override
  String get colorOnPrimary => 'アクセント上のテキスト';

  @override
  String get colorOutline => '境界線 / 区切り線';

  @override
  String get colorSnackbarBackground => 'スナックバーの背景';

  @override
  String adjustColorTitle(String colorLabel) {
    return '$colorLabelを調整';
  }

  @override
  String get apply => '適用';

  @override
  String get imageReadFailedUnsupportedFormat =>
      '画像を読み込めませんでした。対応していない形式の可能性があります。';

  @override
  String get enterName => '名前を入力してください';

  @override
  String get collectionAdded => 'コレクションに追加しました';

  @override
  String get alreadyInCollection => 'すでにコレクションに登録されています';

  @override
  String get dataDeleted => 'データを完全に削除しました';

  @override
  String get deleteFailed => '削除に失敗しました';

  @override
  String get photoCroppedRememberSave => '写真を切り抜きました。忘れずに保存してください。';

  @override
  String get detailSaved => '詳細を保存しました';

  @override
  String get saveFailedDuplicateName => '保存に失敗しました。同じ名前がすでに存在する可能性があります。';

  @override
  String get dataNotFound => 'データが見つかりません';

  @override
  String get attrCensored => 'モザイクあり';

  @override
  String get attrUncensored => '無修正';

  @override
  String get attrWestern => '洋物';

  @override
  String get attrFc2 => 'FC2';

  @override
  String get attrDomestic => '国内';

  @override
  String get filterAll => 'すべて';

  @override
  String get imageCropLoadErrorTitle => '画像の読み込みエラー';

  @override
  String get close => '閉じる';

  @override
  String get imageDecodeFailed => '画像のデコードに失敗しました';

  @override
  String get cropZoom => '拡大・縮小';

  @override
  String get cropPanX => '水平方向に移動';

  @override
  String get cropPanY => '垂直方向に移動';

  @override
  String get confirmCrop => '切り抜く';

  @override
  String get language => '言語';

  @override
  String get worksPageSize => '作品ページのサイズ';

  @override
  String get worksPageSizeSmall => '小';

  @override
  String get worksPageSizeLarge => '大';

  @override
  String get traditionalChineseTaiwan => '繁体字中国語（台湾）';

  @override
  String get english => '英語';

  @override
  String get simplifiedChinese => '簡体字中国語';

  @override
  String get japanese => '日本語';

  @override
  String get works => '作品';

  @override
  String get relatedActresses => '関連出演者';

  @override
  String get workStorageTitle => '作品保存記録';

  @override
  String get workStorageOptions => '保存項目';

  @override
  String get workStorageCracked => 'クラック版';

  @override
  String get workStorageOriginal => '原本';

  @override
  String get workStorageSubtitles => '字幕';

  @override
  String get workStorageSaved => '保存済み';

  @override
  String get workStorageNotSaved => '未保存';

  @override
  String get workStorageQuality => '画質';

  @override
  String get workStorageFrameRate => 'フレームレート';

  @override
  String get workStorageSave => '保存';

  @override
  String get workStorageUpdated => '作品保存記録を更新しました';

  @override
  String get workStorageUpdateFailed => '作品保存記録の更新に失敗しました';

  @override
  String get workStorageFilterStored => '保存済み';

  @override
  String get workStorageFilterNotStored => '未保存';

  @override
  String get workStorageFilterAll => 'すべて';

  @override
  String get aliases => '別名';

  @override
  String get manageAliases => '別名を管理';

  @override
  String get aliasInputHint => '別名を入力';

  @override
  String get addAlias => '別名を追加';

  @override
  String get saveAliases => '別名を保存';

  @override
  String get noAliases => '別名はありません';

  @override
  String get rating => '評価';

  @override
  String get ratingDialogTitle => '女優の主観評価';

  @override
  String get ratingFace => '顔';

  @override
  String get ratingChest => '胸';

  @override
  String get ratingBody => '体型';

  @override
  String get ratingCharm => '画面での魅力';

  @override
  String get ratingAverage => '総合平均';

  @override
  String get saveRating => '評価を保存';

  @override
  String get ratingCharmDescription => 'AV の雰囲気と演技を評価';

  @override
  String get unrated => '未評価';

  @override
  String get ratingSaveFailed => '評価を保存できませんでした';

  @override
  String get deleteWorks => '作品を削除';

  @override
  String get deleteWorksTitle => '選択した作品を削除しますか？';

  @override
  String get deleteWorksWarning => '選択した作品を全体から削除し、他の女優からの作品リンクも削除します。';

  @override
  String worksDeleted(int count) {
    return '$count 件の作品を削除しました';
  }

  @override
  String get loadFailedGeneric => '読み込みに失敗しました';

  @override
  String actressWorksTitle(String actressName) {
    return '$actressNameの出演作品';
  }

  @override
  String get searchWorks => '作品を検索';

  @override
  String get workCodeSearchHint => '品番を入力して検索...';

  @override
  String get noMatchingWorks => '一致する作品がありません';

  @override
  String get scrapeWorks => '作品情報を取得';

  @override
  String get scrapeSettings => '取得設定';

  @override
  String get scrapeExistingData => '既存データの処理';

  @override
  String get scrapeUpdateAll => '既存データも更新';

  @override
  String get scrapeWorkCategories => '作品分類';

  @override
  String get scrapeCategoryWhitelist => 'コレクション分類フィルター';

  @override
  String get scrapeCategoryWhitelistDescription =>
      '確認済みの分類に未選択のものがあれば除外します。すべて未選択の場合は絞り込みを無効にします。分類不明の作品は要確認として保存します。';

  @override
  String get scrapeCategorySingle => '単体';

  @override
  String get scrapeCategoryMulti => '多人';

  @override
  String get scrapeCategoryPhoto => '写真';

  @override
  String get scrapeCategoryRetrospective => '回顧';

  @override
  String get scrapeCategoryVr => 'VR';

  @override
  String get syncActressDetails => 'プロフィール詳細を同期';

  @override
  String get replaceActressImage => '女優画像を差し替える';

  @override
  String get scrapeAvatarUnavailable => '利用可能な女優画像が見つかりませんでした。';

  @override
  String get scrapeAvatarFailed => '女優画像の差し替えに失敗したため、元の画像を保持しました。';

  @override
  String get fillMissingOnly => '再取得時は未入力の情報のみ補完';

  @override
  String get startScrape => '取得を開始';

  @override
  String get noWorks => '作品はまだありません';

  @override
  String get randomWork => 'ランダムな作品';

  @override
  String get randomWorkScope => 'ホーム画面のランダム作品';

  @override
  String get randomWorkScopeAll => 'すべての作品';

  @override
  String get randomWorkScopeSavedOnly => '保存済みの作品のみ';

  @override
  String get randomWorkNoSavedWorks => '保存済みの作品はまだありません';

  @override
  String get randomWorkScopeSaveFailed => 'ランダム作品の設定を保存できませんでした';

  @override
  String durationMinutes(int minutes) {
    return '$minutes分';
  }

  @override
  String get studio => 'メーカー';

  @override
  String get publisher => 'レーベル';

  @override
  String get series => 'シリーズ';

  @override
  String scrapeComplete(int saved, int excluded, int failed) {
    return '取得完了: 保存 $saved件、除外 $excluded件、失敗 $failed件';
  }

  @override
  String scrapeCancelled(int saved, int excluded, int failed) {
    return '取得をキャンセルしました: 保存 $saved件、除外 $excluded件、失敗 $failed件';
  }

  @override
  String get scrapeFailed => '取得に失敗しました。もう一度お試しください。';

  @override
  String get scrapePhaseCollecting => '作品一覧を取得中';

  @override
  String get scrapePhaseSyncingActress => '女優情報を同期中';

  @override
  String get scrapePhaseFetchingDetails => '作品詳細を取得中';

  @override
  String get scrapePhaseResolvingWorks => '重複除去した作品を整理中';

  @override
  String get scrapePhaseSavingWorks => '作品を保存して画像をダウンロード中';

  @override
  String get scrapePhaseCompleted => '取得完了';

  @override
  String get scrapeSyncingTitle => 'スクレイピング中';

  @override
  String get scrapeSyncCompleted => 'スクレイピング完了';

  @override
  String get scrapeSyncPartial => 'スクレイピング完了（一部失敗）';

  @override
  String get scrapeSyncFailed => 'スクレイピングに失敗しました';

  @override
  String get scrapeSyncStopped => 'スクレイピングを停止しました';

  @override
  String get scrapeDetailsSection => '詳細情報';

  @override
  String get scrapeWorksSection => '作品';

  @override
  String get scrapeDownloadSection => 'ダウンロード';

  @override
  String scrapeCurrentWork(String code) {
    return '処理中：$code';
  }

  @override
  String get scrapeImagesLabel => '作品画像';

  @override
  String get scrapeSavedCount => '保存';

  @override
  String get scrapeExcludedCount => '除外';

  @override
  String get scrapeFailedCount => '失敗';

  @override
  String get scrapeStatusWaiting => '待機中';

  @override
  String get scrapeStatusSyncing => 'スクレイピング中';

  @override
  String get scrapeStatusCompleted => '完了';

  @override
  String get scrapeStatusPartial => '一部完了';

  @override
  String get scrapeStatusFailed => '失敗';

  @override
  String get scrapeStatusCancelled => '停止済み';

  @override
  String get scrapeStatusNoNewWorks => '完了（新しい作品なし）';

  @override
  String get scrapeStatusUnavailable => '利用不可';

  @override
  String get scrapeStatusBlocked => 'ページがブロックされました';

  @override
  String get scrapeStatusRateLimited => 'レート制限';

  @override
  String get scrapeStatusTimedOut => 'タイムアウト';

  @override
  String get stopScrape => '停止';

  @override
  String scrapeProgressSummary(int saved, int excluded, int failed) {
    return '保存 $saved件、除外 $excluded件、失敗 $failed件';
  }

  @override
  String scrapeFailedWorksTitle(int count) {
    return '失敗した作品（$count件）';
  }

  @override
  String scrapeImageFailuresTitle(int count) {
    return '画像ダウンロード失敗（$count件）';
  }

  @override
  String get scrapeFailureDetailsUnavailable => '利用可能な作品詳細を取得できませんでした';

  @override
  String get scrapeFailureDetailCodeMismatch => '作品詳細の番号が作品と一致しません';

  @override
  String get scrapeFailureInvalidCode => '作品番号を正規化できませんでした';

  @override
  String get scrapeFailurePerformerCountUnavailable => '出演者数を取得できませんでした';

  @override
  String get scrapeFailureDatabaseSave => '作品データの保存に失敗しました';

  @override
  String get scrapeImageFailureCard => 'ジャケット画像';

  @override
  String get scrapeImageFailureDetail => '詳細画像';

  @override
  String get scrapeImageFailureBoth => 'ジャケットと詳細画像';

  @override
  String get javBusVerificationTitle => 'JavBus の確認';

  @override
  String get javBusVerificationInstructions =>
      'JavBus では地域別の年齢確認を手動で行う必要があります。同じ安全なセッションで取得を続けるには、すべての質問に回答してください。';

  @override
  String get javBusVerificationSubmit => '確認を送信';

  @override
  String get settingsDataTransferTitle => 'データの入出力';

  @override
  String get settingsDataManagementTitle => 'データ管理';

  @override
  String get settingsDataTransferSubtitle =>
      '女優、作品、詳細情報、画像を ZIP でバックアップまたは復元します。';

  @override
  String get dataTransferExportTitle => 'データをエクスポート';

  @override
  String get dataTransferExportSingleActressImages => '女優1人の作品画像';

  @override
  String get dataTransferExportCollection => 'コレクションの完全バックアップ';

  @override
  String get dataTransferExportAllActressImages => '全女優の作品画像';

  @override
  String get dataTransferNoWorkImages => '書き出せる保存済みの作品画像がありません。';

  @override
  String get dataTransferImportTitle => 'データをインポート';

  @override
  String get dataTransferPreparing => 'データを準備中…';

  @override
  String get dataTransferDuplicateProgress => '重複する女優の選択を待っています…';

  @override
  String get dataTransferWriting => 'データと画像を書き込み中…';

  @override
  String get dataTransferExportSuccess => 'エクスポートが完了しました。';

  @override
  String dataTransferExportSuccessWithSkippedImages(int count) {
    return 'エクスポート完了。使用できない画像を $count 枚スキップしました。';
  }

  @override
  String get dataTransferImportSuccess => 'インポートが完了しました';

  @override
  String get dataTransferDuplicateTitle => '重複する女優が見つかりました';

  @override
  String get dataTransferDuplicateExplanation =>
      '画像と作品数を比較して、使用する女優の詳細情報を選択してください。既存の作品と関連付けは保持されます。';

  @override
  String get dataTransferKeepExisting => '現在の詳細を保持';

  @override
  String get dataTransferUseImported => 'インポートした詳細を使用';

  @override
  String get dataTransferContinue => '続行';

  @override
  String dataTransferWorkCount(int count) {
    return '作品数: $count';
  }

  @override
  String get dataTransferArchiveTooLarge => 'ZIP が対応サイズを超えています。';

  @override
  String get dataTransferUnsafeArchive => 'ZIP に安全でないファイルパスが含まれています。';

  @override
  String get dataTransferCorruptArchive => 'ZIP が壊れているか、画像のチェックサムに失敗しました。';

  @override
  String get dataTransferFileUnreadable => '選択したファイルを読み取れませんでした。';

  @override
  String get dataTransferActorNameConflict => 'インポートした女優名が別のデータと競合しています。';

  @override
  String get dataTransferBusy => '別のデータ転送が進行中です。';

  @override
  String get dataTransferFailed => 'データ転送に失敗しました。既存データは変更されていません。';

  @override
  String get settingsSystemAndAboutTitle => 'システムと情報';

  @override
  String get about => '概要';

  @override
  String get github => 'github';

  @override
  String get feedbackSuggestions => 'フィードバック';

  @override
  String get scrapeSources => '取得元サイト';

  @override
  String get scrapeSourceDetailsTitle => '女優詳細情報の取得元';

  @override
  String get scrapeSourceWorksTitle => '作品の取得元';

  @override
  String get scrapeCategoryFallbackLabel => '分類の補完';

  @override
  String get scrapeCategoryFallbackDescription =>
      'コレクション分類で絞り込み、分類情報が不足している場合は、未選択の取得元でも品番から補足確認することがあります。';

  @override
  String scrapeActressDetailsFallback(String source) {
    return '予備の取得元：$source';
  }

  @override
  String get scrapePortraitSupplementLabel => 'プロフィール画像の補完';

  @override
  String get scrapeSourcePriorityHint => '取得元を選択し、ドラッグして優先順位を変更';

  @override
  String get scrapeSourceAliasTitle => '女優別名の取得元';

  @override
  String get scrapeSourceJavBus => 'JavBus';

  @override
  String get scrapeSourceAvBase => 'AvBase';

  @override
  String get scrapeSourceAvWiki => 'AV-Wiki';

  @override
  String get scrapeSourceAll => 'すべての取得元（品番で統合・重複排除）';

  @override
  String get scrapeSourceSaveFailed => '取得元の設定を保存できませんでした。';

  @override
  String get scrapeSourceConnectionTitle => '取得元の接続状態';

  @override
  String get scrapeSourceRetest => '接続を再テスト';

  @override
  String get scrapeSourceTesting => 'テスト中…';

  @override
  String get scrapeSourceNotTested => '未テスト';

  @override
  String get scrapeSourceConnected => '接続成功';

  @override
  String get scrapeSourceConnectionFailed => '接続失敗';

  @override
  String get scrapeSourceVerificationRequired => '確認が必要';

  @override
  String get scrapeAliases => '別名を取得';

  @override
  String get scrapeAliasesDescription =>
      '別名の取得元で見つかった名前を、現在の名前を除いて女優の別名に保存します。';

  @override
  String get scrapePartial => '一部の取得元または作品を処理できませんでした。';

  @override
  String get scrapeZeroResults => '新しい作品は見つかりませんでした。';

  @override
  String get softwareUpdate => 'ソフトウェア更新';

  @override
  String get currentVersion => '現在のバージョン';

  @override
  String get latestVersion => '最新バージョン';

  @override
  String get autoCheckUpdates => '更新を自動的に確認';

  @override
  String get checkForUpdates => '更新を確認';

  @override
  String get checkingForUpdates => '更新を確認中…';

  @override
  String get downloadingUpdate => '更新をダウンロード中…';

  @override
  String get updateProgressIndicator => 'ダウンロードの進捗';

  @override
  String updateDownloadProgress(Object percent, Object received, Object total) {
    return '$percent% ($received / $total)';
  }

  @override
  String updateDownloadProgressUnknownTotal(Object received) {
    return 'ダウンロード済み $received';
  }

  @override
  String get verifyingUpdate => '更新を検証中…';

  @override
  String get installingUpdate => 'インストールを開始中…';

  @override
  String get updateAvailable => '新しいバージョンがあります';

  @override
  String get upToDate => 'AVACA は最新です。';

  @override
  String get updateNow => '今すぐ更新';

  @override
  String get updateLater => '後で';

  @override
  String get updateUnavailable => 'このデバイスに対応する更新ファイルがありません。';

  @override
  String get updateCheckFailed => '更新を確認できませんでした。後でもう一度お試しください。';

  @override
  String get updateFailed => '更新できませんでした';

  @override
  String get updateDownloadFailed => '更新のダウンロードに失敗しました。既存データは変更されていません。';

  @override
  String get updateIntegrityFailed => '更新ファイルの検証に失敗したため、更新を停止しました。';

  @override
  String get updateNotSupported => 'このデバイスでは自動更新に対応していません。';

  @override
  String get updateInstallPermissionRequired =>
      '先に AVACA に提供元不明のアプリのインストールを許可してください。';

  @override
  String get updatePortableFolderNotWritable =>
      'portable アプリフォルダーに書き込めないため、更新を停止しました。';

  @override
  String get updateInstallerFailed => '更新プログラムを開始できませんでした。現在のバージョンを保持しています。';

  @override
  String get updateDataPreserved => 'データと設定は保持されます。';

  @override
  String get prefixRouteRulesTitle => '作品画像 Prefix ルート規則';

  @override
  String get prefixRouteRulesSubtitle => '検証済みダウンロードから学習した画像 family を管理します。';

  @override
  String prefixRouteRuleCount(int count) {
    return '学習済み Prefix 規則 $count 件';
  }

  @override
  String get prefixRouteSearchHint => 'Prefix を検索';

  @override
  String get prefixRouteNoRules => '学習済みの Prefix ルート規則はありません。';

  @override
  String get prefixRouteNoSearchResults => '一致する Prefix 規則はありません。';

  @override
  String get prefixRouteBestFamily => '優先 family';

  @override
  String get prefixRouteNotAvailable => 'なし';

  @override
  String get prefixRouteCandidates => '既知の候補ルート';

  @override
  String prefixRouteSuccessCount(int count) {
    return '成功: $count 回';
  }

  @override
  String prefixRouteFailureCount(int count) {
    return '失敗: $count 回';
  }

  @override
  String prefixRouteLastSuccess(String time) {
    return '最終成功: $time';
  }

  @override
  String prefixRouteLastFailure(String time) {
    return '最終失敗: $time';
  }

  @override
  String get prefixRouteStatusVerified => '検証済み';

  @override
  String get prefixRouteStatusExceptions => '例外あり';

  @override
  String get prefixRouteStatusPending => '再検証待ち';

  @override
  String get prefixRouteStatusProbeFailed => '探測失敗';

  @override
  String get prefixRouteManualOverride => '手動指定 route';

  @override
  String get prefixRouteAutomatic => '自動';

  @override
  String get prefixRouteAutomaticDescription =>
      '学習済み候補を優先し、必要な場合だけ対応 family を探測します。';

  @override
  String get prefixRouteManualDescription => 'この family を最初に試します。学習統計は保持されます。';

  @override
  String get prefixRouteFamilyDmmStandard => 'DMM Standard';

  @override
  String get prefixRouteFamilyDmmLeadingOne => 'DMM Leading One';

  @override
  String get prefixRouteFamilyDmmH1711 => 'DMM H1711';

  @override
  String get prefixRouteFamilyDmmRebeccaH346 => 'DMM Rebecca H346';

  @override
  String get prefixRouteFamilyMgstagePrestige => 'MGStage Prestige';

  @override
  String get prefixRouteFamilyMgstagePrestigePremium =>
      'MGStage Prestige Premium';

  @override
  String get prefixRouteFamilyMgstageSeikyouiku => 'MGStage Seikyouiku';

  @override
  String get prefixRouteExport => '規則をエクスポート';

  @override
  String get prefixRouteImport => '規則をインポート';

  @override
  String get prefixRouteExportDialogTitle => 'Prefix 規則をエクスポート';

  @override
  String get prefixRouteExportRulesOnly => '規則のみ';

  @override
  String get prefixRouteExportRulesOnlyDescription =>
      '検証統計を含めず family だけを出力します。';

  @override
  String get prefixRouteExportWithStatistics => '規則と統計';

  @override
  String get prefixRouteExportWithStatisticsDescription => '成功、失敗、時刻を含めます。';

  @override
  String get prefixRouteExportSuccess => 'Prefix 規則をエクスポートしました。';

  @override
  String get prefixRouteImportDialogTitle => 'Prefix 規則をインポート';

  @override
  String prefixRouteImportPreview(int rules, int conflicts) {
    return '$rules 件の規則が見つかりました。手動指定の競合: $conflicts 件。';
  }

  @override
  String get prefixRouteImportMerge => '統合';

  @override
  String get prefixRouteImportReplace => '置換';

  @override
  String prefixRouteImportSuccess(int count) {
    return 'Prefix 規則を $count 件インポートしました。';
  }

  @override
  String get prefixRouteOperationFailed =>
      'Prefix ルート操作に失敗しました。既存の規則は変更されていません。';

  @override
  String get prefixRouteLoadFailed => 'Prefix ルート規則を読み込めませんでした。';

  @override
  String get prefixRouteClearAutomatic => '自動学習をクリア';

  @override
  String get prefixRouteClearAutomaticTitle => '自動学習をクリアしますか？';

  @override
  String get prefixRouteClearAutomaticMessage =>
      '学習候補と統計をクリアします。手動指定とダウンロード済み画像は保持されます。';

  @override
  String get prefixRouteClearAutomaticSuccess => 'Prefix の自動学習をクリアしました。';

  @override
  String get prefixRouteReset => 'この Prefix の学習をリセット';

  @override
  String get prefixRouteResetTitle => 'この Prefix の学習をリセットしますか？';

  @override
  String get prefixRouteResetMessage => '候補と統計をクリアします。手動指定がある場合は保持されます。';

  @override
  String get prefixRouteForget => 'この Prefix 規則を削除';

  @override
  String get prefixRouteForgetTitle => 'この Prefix 規則を削除しますか？';

  @override
  String get prefixRouteForgetMessage =>
      'この Prefix の学習データと手動指定を削除します。ダウンロード済み画像と作品データは変更されません。';

  @override
  String get workFieldProvenanceTitle => '項目ソース';

  @override
  String get workFieldProvenanceSource => 'ソース';

  @override
  String get workFieldProvenanceObservedAt => '観測時刻';

  @override
  String get workFieldProvenanceUnknown => '不明なソース';

  @override
  String get dataHealthTitle => 'データ健全性';

  @override
  String get dataHealthSubtitle =>
      '件数、不足している作品項目や画像、項目ソース、保留中の削除、取得元エラーを確認します。';

  @override
  String dataHealthSectionUnavailable(String section) {
    return 'このセクションを読み込めませんでした: $section';
  }

  @override
  String get dataHealthRefresh => '更新';

  @override
  String get dataHealthActresses => '女優';

  @override
  String get dataHealthWorks => '作品';

  @override
  String get dataHealthStored => '保存済み動画';

  @override
  String get dataHealthNotStored => '未保存';

  @override
  String get dataHealthMetadataIssues => '不足している作品項目';

  @override
  String get dataHealthMissingImages => '不足している画像参照';

  @override
  String get dataHealthMissingProvenance => '不足している項目ソース';

  @override
  String get dataHealthPendingDeletions => '保留中のファイル削除';

  @override
  String get dataHealthJobStates => 'スクレイプジョブ状態';

  @override
  String get dataHealthSourceErrors => '過去 7 日間のソースエラー';

  @override
  String get scrapeJobsTitle => 'スクレイプジョブ';

  @override
  String get scrapeJobsEmpty => 'スクレイプジョブはありません。';

  @override
  String scrapeJobsSelectedCount(int count) {
    return '$count 件を選択中';
  }

  @override
  String get scrapeJobsDelete => '削除';

  @override
  String get scrapeJobsDeleteTitle => '選択したスクレイプジョブを削除しますか？';

  @override
  String scrapeJobsDeleteMessage(int count) {
    return '$count 件の完了したスクレイプジョブの記録を削除しますか？作品、女優、設定は変更されません。';
  }

  @override
  String get scrapeJobsDeleteActive =>
      '実行中または待機中のジョブは削除できません。完了したジョブだけを選択してください。';

  @override
  String scrapeJobsDeleted(int count) {
    return '$count 件のスクレイプジョブを削除しました。';
  }

  @override
  String get scrapeJobsDeleteFailed => 'スクレイプジョブの記録を削除できませんでした';

  @override
  String get scrapeJobItemsDeleteTitle => '選択したチェックポイント作品を削除しますか？';

  @override
  String scrapeJobItemsDeleteMessage(int count) {
    return '$count 件のチェックポイント記録を削除しますか？このスクレイプジョブから外れるだけです（確認待ちはキューからも外れます）。収集済み作品や女優は削除されません。';
  }

  @override
  String get scrapeJobItemsDeleteActive =>
      'ジョブ実行中のためチェックポイント作品を削除できません。一時停止するか完了を待ってください。';

  @override
  String scrapeJobItemsDeleted(int count) {
    return '$count 件のチェックポイント記録を削除しました。';
  }

  @override
  String get scrapeJobItemsDeleteFailed => 'チェックポイント記録を削除できませんでした';

  @override
  String get scrapeJobItemsRetain => '保持';

  @override
  String scrapeJobItemsRetained(int count) {
    return '確認待ち $count 件を保持に移しました。';
  }

  @override
  String get scrapeJobItemsRetainActive =>
      'ジョブ実行中のため確認待ち作品を変更できません。一時停止するか完了を待ってください。';

  @override
  String get scrapeJobItemsRetainFailed => '保持への移動に失敗しました';

  @override
  String get scrapeJobActionFailed => 'スクレイプジョブを操作できませんでした。もう一度お試しください。';

  @override
  String get scrapeJobDetailTitle => 'スクレイプジョブ詳細';

  @override
  String get scrapeJobPause => '一時停止';

  @override
  String get scrapeJobResume => '再開';

  @override
  String get scrapeJobCancel => 'キャンセル';

  @override
  String get scrapeJobRecheckReview => '要確認の作品を再判定';

  @override
  String get scrapeCategoryMatch => '選択したカテゴリに該当';

  @override
  String get scrapeCategoryManualKeep => '手動で保持に移動';

  @override
  String get scrapeCategoryMissingEvidence => '分類の根拠が不足';

  @override
  String get scrapeCategoryReuseSuspected => '過去作品の再利用の可能性';

  @override
  String get scrapeCategoryEvidenceConflict => '分類の根拠が矛盾';

  @override
  String get scrapeCategorySourceUnavailable => '一部の分類ソースにアクセスできませんでした';

  @override
  String get scrapeCategoryRetrospectiveNotSelected => '選択外の総集編または旧作の再利用';

  @override
  String get scrapeCategoryNotSelected => '未選択の分類を含む';

  @override
  String get scrapeJobRetryFailed => '失敗した作品だけ再試行';

  @override
  String get scrapeJobEvents => 'イベント履歴';

  @override
  String get scrapeJobDiagnostics => '刮削診断';

  @override
  String get scrapeJobItems => '作品チェックポイント';

  @override
  String get scrapeJobNoEvents => 'イベントはまだありません。';

  @override
  String get scrapeJobNoItems => '作品チェックポイントはまだありません。';

  @override
  String get scrapeJobFilterAll => 'すべて';

  @override
  String get scrapeJobFilterReview => '要確認';

  @override
  String get scrapeJobFilterKeep => '保持';

  @override
  String get scrapeJobFilterExclude => '除外';

  @override
  String get scrapeJobFilterFailed => '失敗';

  @override
  String get scrapeJobNoFilteredItems => 'このフィルターに一致するチェックポイントはありません。';

  @override
  String get scrapeJobStateReview => '要確認';

  @override
  String get scrapeJobStateQueued => '待機中';

  @override
  String get scrapeJobStateRunning => '実行中';

  @override
  String get scrapeJobStatePaused => '一時停止';

  @override
  String get scrapeJobStateWaiting => '認証待ち';

  @override
  String get scrapeJobStateSucceeded => '成功';

  @override
  String get scrapeJobStatePartial => '一部完了';

  @override
  String get scrapeJobStateFailed => '失敗';

  @override
  String get scrapeJobStateCancelled => 'キャンセル済み';

  @override
  String get scrapeJobStateExcluded => '除外';

  @override
  String scrapeJobCollectionSummary(int raw, int unique, int duplicates) {
    return '取得 $raw、重複除外後 $unique、重複 $duplicates';
  }

  @override
  String scrapeJobDetailProgress(int current, int total) {
    return '詳細 $current/$total';
  }

  @override
  String scrapeJobTerminalProgress(
    int processed,
    int total,
    int saved,
    int excluded,
    int failed,
  ) {
    return '処理 $processed/$total、保存 $saved、除外 $excluded、失敗 $failed';
  }

  @override
  String scrapeJobCandidateSummary(int count, int duplicates) {
    return '候補作品 $count、コレクション重複 $duplicates';
  }

  @override
  String scrapeJobSupplementalEvidence(int current, int total) {
    return '補足証拠 $current/$total';
  }

  @override
  String scrapeJobOutcomeSummary(
    int processed,
    int total,
    int keep,
    int review,
    int excluded,
    int failed,
  ) {
    return '処理 $processed/$total、保持 $keep、要確認 $review、除外 $excluded、失敗 $failed';
  }

  @override
  String scrapeJobRulesVersion(String version) {
    return 'ルールバージョン：$version';
  }

  @override
  String get settingsDataHealthTitle => 'データ健全性';

  @override
  String get settingsScrapeJobsTitle => 'スクレイプジョブ';

  @override
  String get catalogFc2Lookup => 'FC2 品番検索';

  @override
  String get catalogFc2Number => 'FC2 品番を入力';

  @override
  String get catalogInvalidFc2Number => '有効な FC2 品番を入力してください。';

  @override
  String get catalogCastSelection => '出演者を選択してください。両サイトで同一人物のプロフィールを選べます。';

  @override
  String get catalogNoCast => '確認できる出演者の情報がありません。';

  @override
  String catalogSourceIncomplete(String sources) {
    return '検索が未完了：$sources';
  }

  @override
  String get catalogImportWorks => '出演作品をインポート';

  @override
  String get catalogChooseCard => '女優カードを選択';

  @override
  String get catalogSuggestedCard => '芸名、別名、または確認済みプロフィールに一致';

  @override
  String get catalogNewCard => '女優カードを作成';

  @override
  String get catalogBindingFailed => 'プロフィールを保存できません。カード名と既存の関連付けを確認してください。';

  @override
  String get catalogAddProfile => '別サイトの出演者リンクを追加';

  @override
  String get catalogProfileUrl => 'FC2DB または FC2CMADB の女優ページ URL';

  @override
  String get catalogUnidentified => '出演者未確認の作品';

  @override
  String get catalogSaveUnidentified => '未確認の作品として保存';

  @override
  String get catalogUnidentifiedSaved => '作品を保存しました。';

  @override
  String get catalogAssignWork => '女優カードに追加';

  @override
  String get catalogConfirmImport => 'インポートを確認';

  @override
  String get catalogRetrySources => '取得元を再試行';

  @override
  String get catalogSave => '保存';

  @override
  String get catalogFc2AgeRequired => 'FC2DB で年齢確認が必要です。';

  @override
  String catalogFc2ConnectionSample(String work, String cover) {
    return '作品：$work · カバー：$cover';
  }

  @override
  String catalogFc2ListStatus(String status) {
    return '作品一覧：$status';
  }

  @override
  String get catalogPerverzijaCredit => 'データ提供元 Perverzija DB';

  @override
  String get catalogFc2ListAvailable => '作品一覧を取得できました';

  @override
  String get catalogFc2SampleFailed => '確認した出演者ページを取得できませんでした';

  @override
  String get catalogFc2SamplePages => '確認した出演者ページ';

  @override
  String get catalogRetiredSourceJob =>
      'StashDB は廃止されました。出演者カードから取得をやり直してください。';

  @override
  String catalogFc2WorksDenied(int status) {
    return '作品一覧にアクセスできません（$status）';
  }

  @override
  String get webAccessDeniedInstructions =>
      'サイトがこのページへのアクセスを拒否しました。認証が表示された場合は完了してから再テストしてください。';

  @override
  String get webAccessStillDenied =>
      '作品一覧を取得できませんでした。サイトが引き続きアクセスを拒否している可能性があります。';

  @override
  String get webAccessRetest => 'アクセスを再テスト';

  @override
  String get webVerificationInstructions => 'サイトの認証を完了してから、AVACA で続行してください。';

  @override
  String get webVerificationContinue => '認証後に続行';

  @override
  String get webVerificationIncomplete => 'サイトでセッションが確認できません。認証を完了して再試行してください。';

  @override
  String get catalogJapaneseSources => '日本';

  @override
  String get catalogMissingPerformanceLabels => '取得する前に、女優カードで出演ラベルを設定してください。';

  @override
  String get catalogNoEnabledSources => 'この女優カードに利用できる取得元が有効になっていません。';

  @override
  String get webVerificationUnavailable => '内蔵ブラウザーを開けません。取得画面に戻ってください。';

  @override
  String get catalogSkipSource => 'スキップ';

  @override
  String get catalogFc2CheckingPage => '出演者ページを確認しています…';

  @override
  String get catalogFc2BrowserInstructions =>
      '作品一覧が表示されたら再テストし、バックグラウンドでこのセッションを利用できるか確認します。';

  @override
  String get catalogFc2BrowserOnly => '作品一覧は内蔵ブラウザでのみ閲覧できます';

  @override
  String catalogCoverCheck(String result) {
    return 'カバー：$result';
  }

  @override
  String catalogPortraitCheck(String result) {
    return '出演者の写真：$result';
  }

  @override
  String get catalogImageDownloadFailed => '画像のダウンロードに失敗しました';

  @override
  String get catalogCoverMissing => '提供元にカバーがありません';

  @override
  String get catalogFc2SignIn => 'FC2CMADB にログイン';

  @override
  String get catalogFc2ReturnToProfile => '出演者ページに戻る';

  @override
  String get copyActressName => '女優名をコピー';

  @override
  String get actressNameCopied => '名前をコピーしました';

  @override
  String get scrapeJobRetryImages => '不足している画像を再試行';

  @override
  String get scrapeJobSearchingActress => '女優を検索中';

  @override
  String scrapeJobSourcePages(String pages, int count) {
    return 'ページ $pages · 候補 $count 件';
  }

  @override
  String scrapeJobFoundCandidates(int count) {
    return '候補 $count 件を発見';
  }

  @override
  String get trackingCheckNewWorks => '新作をチェック';

  @override
  String trackingChecking(int percent, int done, int total) {
    return 'チェック中 $percent%（$done/$total）';
  }

  @override
  String trackingCheckingActress(
    int percent,
    int done,
    int total,
    String name,
  ) {
    return 'チェック中 $percent%（$done/$total）· $name';
  }

  @override
  String trackingResumePercent(int percent, int done, int total) {
    return 'チェックを再開 $percent%（$done/$total）';
  }

  @override
  String trackingRateLimitedPercent(int percent, int done, int total) {
    return 'レート制限中、後で再開 $percent%（$done/$total）';
  }

  @override
  String trackingFailedPercent(int percent, int done, int total) {
    return 'チェック中断、再開 $percent%（$done/$total）';
  }

  @override
  String trackingDoneNewWorks(int count) {
    return '新作 $count 本';
  }

  @override
  String get trackingInboxTitle => '新作';

  @override
  String get trackingInboxEmpty => '新作はまだありません';

  @override
  String get trackingStartCheck => 'チェック開始';

  @override
  String get trackingRecheck => '再チェック';

  @override
  String get trackingPause => '一時停止';

  @override
  String get trackingResume => '再開';

  @override
  String get trackingCancelCheck => 'チェックをキャンセル';

  @override
  String trackingFoundSoFar(int count) {
    return '新作 $count 本が見つかりました';
  }

  @override
  String get trackingSkippedTitle => 'スキップした女優';

  @override
  String get trackingSkipVerification => 'ソースの認証が必要です';

  @override
  String get trackingSkipNoSource => '利用できる作品ソースがありません';

  @override
  String get trackingSkipScrapeInProgress => 'スクレイピング作業が進行中です';

  @override
  String get trackingSkipActressRemoved => 'コレクションから削除済み';

  @override
  String get trackingSkipError => 'チェックに失敗しました';

  @override
  String get trackingNote =>
      'この軽量チェックでは、サイトが後から追加した旧作を見逃す場合があります。完全な結果が必要な場合は、女優ごとにフルスクレイピングしてください。';

  @override
  String get trackingMarkSeen => '既読にする';

  @override
  String get trackingMarkAllSeen => 'すべて既読にする';

  @override
  String get trackingDismiss => '無視';

  @override
  String get trackingClearSeen => '既読をクリア';

  @override
  String get trackingOpenInbox => '新作を見る';

  @override
  String get trackingNotificationTitle => '新作をチェック中';

  @override
  String get trackingIncludeActress => '新作チェック';

  @override
  String trackingExcludedCount(int count) {
    return '$count 人を除外（同期オフ）';
  }

  @override
  String trackingItemDiagnostic(
    int seconds,
    int discovered,
    int processed,
    int excluded,
  ) {
    return '$seconds秒 · 目録 $discovered · 処理 $processed（除外 $excluded）';
  }

  @override
  String get duplicateActressesTitle => '重複の可能性がある女優';

  @override
  String get duplicateActressesEmpty => '重複の可能性がある女優はいません';

  @override
  String get duplicateReasonSameName => '名前が同じ';

  @override
  String get duplicateReasonNameAlias => '名前と別名が同じ';

  @override
  String get duplicateReasonAlias => '別名が同じ';

  @override
  String duplicateReasonSharedWorks(int count) {
    return '共通作品 $count 本';
  }

  @override
  String actressWorksCount(int count) {
    return '$count 本';
  }

  @override
  String get mergeActresses => '統合';

  @override
  String get mergeActressMenu => '女優を統合';

  @override
  String get mergePickOther => '統合する女優を選択';

  @override
  String get mergeChooseSurvivor => 'どちらを残しますか？';

  @override
  String get mergeSummary =>
      '作品・タグ・別名を統合し、もう一方の名前は別名になります。評価と情報は残す方を優先し、空欄はもう一方で補います。メモは両方をつなげます。もう一方は削除され、元に戻せません。';

  @override
  String get mergeTrackingDiffers => '新作チェックのスイッチが異なります。残す方に合わせます。';

  @override
  String get mergeConfirm => '統合する';

  @override
  String mergeDone(String name) {
    return '$name に統合しました';
  }

  @override
  String get mergeFailed => '統合に失敗しました';

  @override
  String get mergeActiveJob => '取得ジョブ実行中です。終了してから統合してください';

  @override
  String worksSelectedCount(int count) {
    return '$count 件選択中';
  }

  @override
  String get batchStorage => '保存';

  @override
  String batchStorageTitle(int count) {
    return '保存記録を一括設定（$count 件）';
  }

  @override
  String get batchUnchanged => '変更なし';

  @override
  String get batchStorageHint => '変更した項目だけ適用されます。変更していない項目は各作品の現在の値を保持します。';

  @override
  String batchStorageDone(int count) {
    return '$count 件の保存記録を更新しました';
  }

  @override
  String get batchStorageFailed => '一括更新に失敗しました';

  @override
  String get batchFillMissing => '補完';

  @override
  String batchFillQueued(int count) {
    return '$count 件の補完をキューに入れました';
  }

  @override
  String get batchFillFailed => '補完をキューに入れられませんでした';

  @override
  String get databaseInfoTitle => 'データベース';

  @override
  String get databaseSchemaVersion => 'スキーマバージョン';

  @override
  String get databaseLastSnapshot => '最新のアップグレードスナップショット';

  @override
  String get databaseNoSnapshot => 'スナップショットはまだありません';

  @override
  String get databaseMigrationFailed => '前回のアップグレードに失敗し、スナップショットを復元しました';

  @override
  String get batchOptionOn => 'あり';

  @override
  String get batchOptionOff => 'なし';

  @override
  String get dataHealthIssueEmpty => '該当する項目はありません';

  @override
  String get dataHealthMissingReleaseDate => '発売日';

  @override
  String get dataHealthMissingCardImage => 'カード画像';

  @override
  String get dataHealthMissingDetailImage => '詳細画像';

  @override
  String dataHealthMissingFields(String fields) {
    return '不足：$fields';
  }

  @override
  String dataHealthFillSkipped(int count) {
    return '女優に紐付いていない $count 件をスキップしました';
  }

  @override
  String get scrapeJobWorkNotSaved => 'この作品はまだ保存されていないため、詳細を表示できません';
}
