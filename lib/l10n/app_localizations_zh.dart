// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get addTitle => '新增收藏';

  @override
  String get noPhoto => '尚無照片';

  @override
  String get selectPhoto => '選擇照片';

  @override
  String get removePhoto => '移除照片';

  @override
  String get actressNameRequired => '女優姓名 (必填)';

  @override
  String get saveCard => '儲存卡片';

  @override
  String get avatarImportAndCrop => '匯入裁切';

  @override
  String get avatarCropFromWork => '從作品圖裁切';

  @override
  String get avatarChooseWork => '選擇作品';

  @override
  String get avatarChooseWorkImage => '選擇要裁切的作品圖';

  @override
  String get avatarPortraitImage => '直圖';

  @override
  String get avatarLargeImage => '大圖';

  @override
  String get avatarNoWorksWithImages => '這張女優卡片沒有可用的作品圖片。';

  @override
  String get workActresses => '女優';

  @override
  String get workRuntime => '收錄時間';

  @override
  String get fc2Seller => '販賣者';

  @override
  String get changePhoto => '更換照片';

  @override
  String get deletePhoto => '刪除照片';

  @override
  String get noAttributesSet => '尚未設定屬性';

  @override
  String get bodyInfo => '詳細資料';

  @override
  String get heightCm => '身高';

  @override
  String get pickerYear => '年';

  @override
  String get pickerMonth => '月';

  @override
  String get pickerDay => '日';

  @override
  String get weightKg => '體重 (kg)';

  @override
  String get cup => '罩杯';

  @override
  String get measurements => '三圍';

  @override
  String get privateNotes => '私人筆記';

  @override
  String get noNotes => '尚無筆記';

  @override
  String get confirmDeleteTitle => '確認刪除？';

  @override
  String get deleteWarningWithPhoto => '刪除後將無法復原，連同照片檔案也會被清除。';

  @override
  String get cancel => '取消';

  @override
  String get reload => '重新載入';

  @override
  String get confirmDelete => '確定刪除';

  @override
  String get edit => '編輯';

  @override
  String get delete => '刪除';

  @override
  String get appTitle => 'AVACA 收藏庫';

  @override
  String get search => '搜尋';

  @override
  String get filterAndSort => '篩選與排序';

  @override
  String get filterSection => '篩選';

  @override
  String get sortSection => '排序';

  @override
  String get sortCreatedDesc => '新增時間（新到舊）';

  @override
  String get sortCreatedAsc => '新增時間（舊到新）';

  @override
  String get sortModifiedDesc => '修改時間（新到舊）';

  @override
  String get sortModifiedAsc => '修改時間（舊到新）';

  @override
  String get sortAgeAsc => '年齡（低到高）';

  @override
  String get sortAgeDesc => '年齡（高到低）';

  @override
  String get sortRatingFace => '臉部評價（高到低）';

  @override
  String get sortRatingChest => '胸部評價（高到低）';

  @override
  String get sortRatingBody => '身材評價（高到低）';

  @override
  String get sortRatingCharm => '鏡頭魅力（高到低）';

  @override
  String get sortRatingAverage => '總平均評價（高到低）';

  @override
  String get birthDate => '生日';

  @override
  String get setBirthDate => '設定生日';

  @override
  String get clear => '清除';

  @override
  String get done => '完成';

  @override
  String ageWithBirthDate(int age, String date) {
    return '$age歲  $date';
  }

  @override
  String get add => '新增';

  @override
  String get settings => '設定';

  @override
  String get themeAndAppearance => '主題與外觀';

  @override
  String get interfaceSettings => '介面';

  @override
  String loadFailed(String error) {
    return '載入失敗：$error';
  }

  @override
  String get noData => '尚無資料';

  @override
  String get searchNameHint => '搜尋女優、番號、標題…';

  @override
  String globalSearchActresses(int count) {
    return '女優（$count）';
  }

  @override
  String globalSearchWorks(int count) {
    return '作品（$count）';
  }

  @override
  String get searchNoResults => '找不到符合的女優或作品';

  @override
  String searchShowingFirst(int count) {
    return '只顯示前 $count 筆';
  }

  @override
  String get clearSearch => '清除搜尋';

  @override
  String get applySettings => '套用設定';

  @override
  String get appearance => '外觀';

  @override
  String get appearanceLockedForGlass => '霧面玻璃使用固定深色外觀。';

  @override
  String get followSystem => '跟隨系統';

  @override
  String get lightTheme => '淺色';

  @override
  String get darkTheme => '深色';

  @override
  String get customTheme => '自訂配色';

  @override
  String get visualTheme => '主題';

  @override
  String get visualThemeStandard => '預設';

  @override
  String get visualThemeFrostedGlass => '霧面玻璃';

  @override
  String get motionEffects => '動態效果';

  @override
  String get motionPreviewDisable => '關閉動態效果';

  @override
  String get motionPreviewEnable => '開啟動態效果';

  @override
  String get motionEffectsSystemReduced => '系統已開啟減少動態效果';

  @override
  String get actressLabelBorders => '女優卡標籤色線';

  @override
  String actressLabelColorPickerTitle(String label) {
    return '調整$label標籤色';
  }

  @override
  String get appearanceSaveFailed => '無法儲存外觀設定';

  @override
  String get pureBlackAmoled => '純黑 AMOLED';

  @override
  String get pureBlackOnlyDark => '僅深色模式有效';

  @override
  String get colorSurface => '背景';

  @override
  String get colorSurfaceContainer => '卡片背景';

  @override
  String get colorOnSurface => '主要文字';

  @override
  String get colorOnSurfaceVariant => '次要文字';

  @override
  String get colorPrimary => '互動主色';

  @override
  String get colorOnPrimary => '主色文字';

  @override
  String get colorOutline => '邊框 / 分隔線';

  @override
  String get colorSnackbarBackground => '提示訊息背景';

  @override
  String adjustColorTitle(String colorLabel) {
    return '調整 $colorLabel';
  }

  @override
  String get apply => '套用';

  @override
  String get imageReadFailedUnsupportedFormat => '圖片讀取失敗，可能格式不支援';

  @override
  String get enterName => '請輸入姓名';

  @override
  String get collectionAdded => '收藏成功';

  @override
  String get alreadyInCollection => '已經在收藏庫中';

  @override
  String get dataDeleted => '資料已徹底刪除';

  @override
  String get deleteFailed => '刪除失敗';

  @override
  String get photoCroppedRememberSave => '照片裁切完成，請記得按下儲存！';

  @override
  String get detailSaved => '詳細資料已儲存';

  @override
  String get saveFailedDuplicateName => '儲存失敗，可能是姓名與他人重複';

  @override
  String get dataNotFound => '找不到資料';

  @override
  String get attrCensored => '有碼';

  @override
  String get attrUncensored => '無碼';

  @override
  String get attrWestern => '歐美';

  @override
  String get attrFc2 => 'FC2';

  @override
  String get attrDomestic => '國產';

  @override
  String get filterAll => '全部';

  @override
  String get imageCropLoadErrorTitle => '圖片讀取錯誤';

  @override
  String get close => '關閉';

  @override
  String get imageDecodeFailed => '圖片解碼失敗';

  @override
  String get cropZoom => '放大縮小';

  @override
  String get cropPanX => '左右平移';

  @override
  String get cropPanY => '上下平移';

  @override
  String get confirmCrop => '確定裁切';

  @override
  String get language => '語言';

  @override
  String get worksPageSize => '作品頁大小';

  @override
  String get worksPageSizeSmall => '小';

  @override
  String get worksPageSizeLarge => '大';

  @override
  String get traditionalChineseTaiwan => '繁體中文（台灣）';

  @override
  String get english => '英文';

  @override
  String get simplifiedChinese => '簡體中文';

  @override
  String get japanese => '日文';

  @override
  String get works => '作品';

  @override
  String get relatedActresses => '關聯演員';

  @override
  String get workStorageTitle => '作品儲存記錄';

  @override
  String get workStorageOptions => '儲存項目';

  @override
  String get workStorageCracked => '破解';

  @override
  String get workStorageOriginal => '原檔';

  @override
  String get workStorageSubtitles => '字幕';

  @override
  String get workStorageSaved => '已儲存';

  @override
  String get workStorageNotSaved => '未儲存';

  @override
  String get workStorageQuality => '畫質';

  @override
  String get workStorageFrameRate => '幀率';

  @override
  String get workStorageSave => '儲存';

  @override
  String get workStorageUpdated => '作品儲存記錄已更新';

  @override
  String get workStorageUpdateFailed => '作品儲存記錄更新失敗';

  @override
  String get workStorageFilterStored => '已儲存';

  @override
  String get workStorageFilterNotStored => '未儲存';

  @override
  String get workStorageFilterAll => '全部';

  @override
  String get aliases => '別名';

  @override
  String get manageAliases => '管理別名';

  @override
  String get aliasInputHint => '輸入其他名稱';

  @override
  String get addAlias => '新增別名';

  @override
  String get saveAliases => '儲存別名';

  @override
  String get noAliases => '尚無別名';

  @override
  String get rating => '評價';

  @override
  String get ratingDialogTitle => '女優主觀評價';

  @override
  String get ratingFace => '臉';

  @override
  String get ratingChest => '胸部';

  @override
  String get ratingBody => '身材';

  @override
  String get ratingCharm => '鏡頭魅力';

  @override
  String get ratingAverage => '總平均';

  @override
  String get saveRating => '儲存評價';

  @override
  String get ratingCharmDescription => '評估 AV 氣質與演出表現';

  @override
  String get unrated => '未評';

  @override
  String get ratingSaveFailed => '評價儲存失敗';

  @override
  String get deleteWorks => '刪除作品';

  @override
  String get deleteWorksTitle => '刪除選取的作品？';

  @override
  String get deleteWorksWarning => '選取的作品會從資料庫中全域移除，也會移除其他女優的作品連結。';

  @override
  String worksDeleted(int count) {
    return '已刪除 $count 部作品';
  }

  @override
  String get loadFailedGeneric => '載入失敗';

  @override
  String actressWorksTitle(String actressName) {
    return '$actressName演出的作品';
  }

  @override
  String get searchWorks => '搜尋作品';

  @override
  String get workCodeSearchHint => '輸入番號搜尋...';

  @override
  String get noMatchingWorks => '找不到符合的作品';

  @override
  String get scrapeWorks => '刮削作品';

  @override
  String get scrapeSettings => '刮削設定';

  @override
  String get scrapeExistingData => '已有資料處理方式';

  @override
  String get scrapeUpdateAll => '更新已有資料';

  @override
  String get scrapeWorkCategories => '作品分類';

  @override
  String get scrapeCategoryWhitelist => '收藏分類篩選';

  @override
  String get scrapeCategoryWhitelistDescription =>
      '任一已確認的類型未勾選就排除。全不勾選時停用篩選。無法判定的作品保留為待檢視。';

  @override
  String get scrapeCategorySingle => '單體';

  @override
  String get scrapeCategoryMulti => '多人';

  @override
  String get scrapeCategoryPhoto => '寫真';

  @override
  String get scrapeCategoryRetrospective => '回顧';

  @override
  String get scrapeCategoryVr => 'VR';

  @override
  String get syncActressDetails => '同步詳細資料';

  @override
  String get replaceActressImage => '更換女優頭像';

  @override
  String get scrapeAvatarUnavailable => '找不到可用的女優頭像。';

  @override
  String get scrapeAvatarFailed => '女優頭像替換失敗，已保留原頭像。';

  @override
  String get fillMissingOnly => '二次刮削只補齊缺少的資訊';

  @override
  String get startScrape => '開始刮削';

  @override
  String get noWorks => '尚無作品';

  @override
  String get randomWork => '隨機作品';

  @override
  String get randomWorkScope => '首頁隨機作品';

  @override
  String get randomWorkScopeAll => '全部作品';

  @override
  String get randomWorkScopeSavedOnly => '僅已收藏作品';

  @override
  String get randomWorkNoSavedWorks => '目前沒有已收藏的作品';

  @override
  String get randomWorkScopeSaveFailed => '無法儲存隨機作品設定';

  @override
  String durationMinutes(int minutes) {
    return '$minutes 分鐘';
  }

  @override
  String get studio => '製作商';

  @override
  String get publisher => '發行商';

  @override
  String get series => '系列';

  @override
  String scrapeComplete(int saved, int excluded, int failed) {
    return '刮削完成：儲存 $saved、排除 $excluded、失敗 $failed';
  }

  @override
  String scrapeCancelled(int saved, int excluded, int failed) {
    return '已取消刮削：儲存 $saved、排除 $excluded、失敗 $failed';
  }

  @override
  String get scrapeFailed => '刮削失敗，請稍後再試。';

  @override
  String get scrapePhaseCollecting => '正在取得作品清單';

  @override
  String get scrapePhaseSyncingActress => '正在同步女優資料';

  @override
  String get scrapePhaseFetchingDetails => '正在取得作品詳情';

  @override
  String get scrapePhaseResolvingWorks => '正在整理去重後作品';

  @override
  String get scrapePhaseSavingWorks => '正在儲存作品與下載圖片';

  @override
  String get scrapePhaseCompleted => '刮削完成';

  @override
  String get scrapeSyncingTitle => '刮削中';

  @override
  String get scrapeSyncCompleted => '刮削完成';

  @override
  String get scrapeSyncPartial => '刮削完成，但有部分項目失敗';

  @override
  String get scrapeSyncFailed => '刮削失敗';

  @override
  String get scrapeSyncStopped => '已停止刮削';

  @override
  String get scrapeDetailsSection => '詳細資料';

  @override
  String get scrapeWorksSection => '作品';

  @override
  String get scrapeDownloadSection => '下載';

  @override
  String scrapeCurrentWork(String code) {
    return '目前處理：$code';
  }

  @override
  String get scrapeImagesLabel => '作品圖片';

  @override
  String get scrapeSavedCount => '已儲存';

  @override
  String get scrapeExcludedCount => '排除';

  @override
  String get scrapeFailedCount => '失敗';

  @override
  String get scrapeStatusWaiting => '等待中';

  @override
  String get scrapeStatusSyncing => '刮削中';

  @override
  String get scrapeStatusCompleted => '完成';

  @override
  String get scrapeStatusPartial => '部分完成';

  @override
  String get scrapeStatusFailed => '失敗';

  @override
  String get scrapeStatusCancelled => '已停止';

  @override
  String get scrapeStatusNoNewWorks => '完成，無新增作品';

  @override
  String get scrapeStatusUnavailable => '無法使用';

  @override
  String get scrapeStatusBlocked => '頁面被阻擋';

  @override
  String get scrapeStatusRateLimited => '被限流';

  @override
  String get scrapeStatusTimedOut => '逾時';

  @override
  String get stopScrape => '停止';

  @override
  String scrapeProgressSummary(int saved, int excluded, int failed) {
    return '儲存 $saved、排除 $excluded、失敗 $failed';
  }

  @override
  String scrapeFailedWorksTitle(int count) {
    return '失敗作品（$count）';
  }

  @override
  String scrapeImageFailuresTitle(int count) {
    return '圖片下載失敗（$count）';
  }

  @override
  String get scrapeFailureDetailsUnavailable => '所有來源都無法取得作品詳情';

  @override
  String get scrapeFailureDetailCodeMismatch => '作品詳情番號與作品不一致';

  @override
  String get scrapeFailureInvalidCode => '番號無法正規化';

  @override
  String get scrapeFailurePerformerCountUnavailable => '無法取得演員人數';

  @override
  String get scrapeFailureDatabaseSave => '作品資料儲存失敗';

  @override
  String get scrapeImageFailureCard => '封面圖片';

  @override
  String get scrapeImageFailureDetail => '詳細圖片';

  @override
  String get scrapeImageFailureBoth => '封面與詳細圖片';

  @override
  String get javBusVerificationTitle => 'JavBus 驗證';

  @override
  String get javBusVerificationInstructions =>
      'JavBus 要求手動完成地區成年驗證。請回答所有題目，App 會在同一安全工作階段繼續刮削。';

  @override
  String get javBusVerificationSubmit => '送出驗證';

  @override
  String get settingsDataTransferTitle => '資料匯入與匯出';

  @override
  String get settingsDataManagementTitle => '資料管理';

  @override
  String get settingsDataTransferSubtitle => '以 ZIP 備份或還原演員、作品、詳細資料與圖片。';

  @override
  String get dataTransferExportTitle => '匯出資料';

  @override
  String get dataTransferExportSingleActressImages => '單女優圖';

  @override
  String get dataTransferExportCollection => '完整收藏資料';

  @override
  String get dataTransferExportAllActressImages => '全部女優圖';

  @override
  String get dataTransferNoWorkImages => '沒有可匯出的已儲存作品圖片。';

  @override
  String get dataTransferImportTitle => '匯入資料';

  @override
  String get dataTransferPreparing => '準備資料中…';

  @override
  String get dataTransferDuplicateProgress => '等待重複演員選擇…';

  @override
  String get dataTransferWriting => '寫入資料與圖片中…';

  @override
  String get dataTransferExportSuccess => '匯出完成。';

  @override
  String dataTransferExportSuccessWithSkippedImages(int count) {
    return '匯出完成，略過 $count 張無法使用的圖片。';
  }

  @override
  String get dataTransferImportSuccess => '匯入完成';

  @override
  String get dataTransferDuplicateTitle => '發現重複演員';

  @override
  String get dataTransferDuplicateExplanation =>
      '請比較頭像與作品數，選擇要採用哪一份演員詳細資料。既有作品與關聯會保留。';

  @override
  String get dataTransferKeepExisting => '保留目前資料';

  @override
  String get dataTransferUseImported => '使用匯入資料';

  @override
  String get dataTransferContinue => '繼續';

  @override
  String dataTransferWorkCount(int count) {
    return '作品數：$count';
  }

  @override
  String get dataTransferArchiveTooLarge => 'ZIP 檔案超過可支援的大小。';

  @override
  String get dataTransferUnsafeArchive => 'ZIP 含有不安全的檔案路徑。';

  @override
  String get dataTransferCorruptArchive => 'ZIP 檔案損毀或圖片校驗失敗。';

  @override
  String get dataTransferFileUnreadable => '無法讀取所選檔案。';

  @override
  String get dataTransferActorNameConflict => '匯入演員名稱與其他資料衝突。';

  @override
  String get dataTransferBusy => '已有另一個資料傳輸作業正在進行。';

  @override
  String get dataTransferFailed => '資料傳輸失敗，未變更既有資料。';

  @override
  String get settingsSystemAndAboutTitle => '系統與關於';

  @override
  String get about => '關於';

  @override
  String get github => 'github';

  @override
  String get feedbackSuggestions => '回饋建議';

  @override
  String get scrapeSources => '刮削來源網站';

  @override
  String get scrapeSourceDetailsTitle => '女優詳細資料來源';

  @override
  String get scrapeSourceWorksTitle => '作品來源';

  @override
  String get scrapeCategoryFallbackLabel => '分類備用';

  @override
  String get scrapeCategoryFallbackDescription =>
      '啟用收藏分類篩選且分類證據不足時，也可能按番號向未勾選的來源補查。';

  @override
  String scrapeActressDetailsFallback(String source) {
    return '備用來源：$source';
  }

  @override
  String get scrapePortraitSupplementLabel => '頭像輔助';

  @override
  String get scrapeSourcePriorityHint => '勾選來源並拖曳調整優先順序';

  @override
  String get scrapeSourceAliasTitle => '女優别名来源';

  @override
  String get scrapeSourceJavBus => 'JavBus';

  @override
  String get scrapeSourceAvBase => 'AvBase';

  @override
  String get scrapeSourceAvWiki => 'AV-Wiki';

  @override
  String get scrapeSourceAll => '所有來源（依番號整合並去重複）';

  @override
  String get scrapeSourceSaveFailed => '無法儲存刮削來源設定。';

  @override
  String get scrapeSourceConnectionTitle => '網站連線狀態';

  @override
  String get scrapeSourceRetest => '重新測試連線';

  @override
  String get scrapeSourceTesting => '測試中…';

  @override
  String get scrapeSourceNotTested => '尚未測試';

  @override
  String get scrapeSourceConnected => '連線成功';

  @override
  String get scrapeSourceConnectionFailed => '連線失敗';

  @override
  String get scrapeSourceVerificationRequired => '需要驗證';

  @override
  String get scrapeAliases => '刮削别名';

  @override
  String get scrapeAliasesDescription => '将别名来源找到的名称写入女优别名，不包含当前名称。';

  @override
  String get scrapePartial => '部分來源或作品無法處理。';

  @override
  String get scrapeZeroResults => '找不到新作品。';

  @override
  String get softwareUpdate => '軟體更新';

  @override
  String get currentVersion => '目前版本';

  @override
  String get latestVersion => '最新版本';

  @override
  String get autoCheckUpdates => '自動檢查更新';

  @override
  String get checkForUpdates => '檢查更新';

  @override
  String get checkingForUpdates => '正在檢查更新…';

  @override
  String get downloadingUpdate => '正在下載更新…';

  @override
  String get updateProgressIndicator => '下載進度';

  @override
  String updateDownloadProgress(Object percent, Object received, Object total) {
    return '$percent%（$received / $total）';
  }

  @override
  String updateDownloadProgressUnknownTotal(Object received) {
    return '已下載 $received';
  }

  @override
  String get verifyingUpdate => '正在驗證更新…';

  @override
  String get installingUpdate => '正在啟動安裝…';

  @override
  String get updateAvailable => '有新版本可用';

  @override
  String get upToDate => '目前已是最新版本。';

  @override
  String get updateNow => '立即更新';

  @override
  String get updateLater => '稍後';

  @override
  String get updateUnavailable => '此版本沒有此裝置的更新檔。';

  @override
  String get updateCheckFailed => '檢查更新失敗，請稍後再試。';

  @override
  String get updateFailed => '更新失敗';

  @override
  String get updateDownloadFailed => '更新下載失敗，原有資料未變更。';

  @override
  String get updateIntegrityFailed => '更新檔驗證失敗，已停止更新。';

  @override
  String get updateNotSupported => '此裝置不支援自動更新。';

  @override
  String get updateInstallPermissionRequired => '請先允許 AVACA 安裝未知來源的應用程式。';

  @override
  String get updatePortableFolderNotWritable => 'portable 程式資料夾無法寫入，已停止更新。';

  @override
  String get updateInstallerFailed => '更新程式無法啟動，原有版本仍保留。';

  @override
  String get updateDataPreserved => '使用者資料與設定會保留。';

  @override
  String get prefixRouteRulesTitle => '作品圖片 Prefix 路由規則';

  @override
  String get prefixRouteRulesSubtitle => '查看並管理由實際驗證下載結果學習的圖片 family。';

  @override
  String prefixRouteRuleCount(int count) {
    return '已學習 $count 條 Prefix 規則';
  }

  @override
  String get prefixRouteSearchHint => '搜尋 Prefix';

  @override
  String get prefixRouteNoRules => '尚未學習任何 Prefix 路由規則。';

  @override
  String get prefixRouteNoSearchResults => '沒有符合搜尋條件的 Prefix 規則。';

  @override
  String get prefixRouteBestFamily => '目前優先 family';

  @override
  String get prefixRouteNotAvailable => '無';

  @override
  String get prefixRouteCandidates => '已知候選路由';

  @override
  String prefixRouteSuccessCount(int count) {
    return '成功：$count 次';
  }

  @override
  String prefixRouteFailureCount(int count) {
    return '失敗：$count 次';
  }

  @override
  String prefixRouteLastSuccess(String time) {
    return '最後成功：$time';
  }

  @override
  String prefixRouteLastFailure(String time) {
    return '最後失敗：$time';
  }

  @override
  String get prefixRouteStatusVerified => '已驗證';

  @override
  String get prefixRouteStatusExceptions => '有例外';

  @override
  String get prefixRouteStatusPending => '待重新驗證';

  @override
  String get prefixRouteStatusProbeFailed => '探測失敗';

  @override
  String get prefixRouteManualOverride => '手動指定 route';

  @override
  String get prefixRouteAutomatic => '自動';

  @override
  String get prefixRouteAutomaticDescription => '優先使用已學習候選，必要時再探測目前支援的 family。';

  @override
  String get prefixRouteManualDescription => '會優先嘗試此 family；原有學習統計仍會保留。';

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
  String get prefixRouteExport => '匯出規則';

  @override
  String get prefixRouteImport => '匯入規則';

  @override
  String get prefixRouteExportDialogTitle => '匯出 Prefix 規則';

  @override
  String get prefixRouteExportRulesOnly => '僅規則';

  @override
  String get prefixRouteExportRulesOnlyDescription => '匯出 family，不包含驗證統計。';

  @override
  String get prefixRouteExportWithStatistics => '規則與統計';

  @override
  String get prefixRouteExportWithStatisticsDescription => '包含成功、失敗與時間資料。';

  @override
  String get prefixRouteExportSuccess => 'Prefix 規則已匯出。';

  @override
  String get prefixRouteImportDialogTitle => '匯入 Prefix 規則';

  @override
  String prefixRouteImportPreview(int rules, int conflicts) {
    return '找到 $rules 條規則。手動指定衝突：$conflicts。';
  }

  @override
  String get prefixRouteImportMerge => '合併';

  @override
  String get prefixRouteImportReplace => '取代';

  @override
  String prefixRouteImportSuccess(int count) {
    return '已匯入 $count 條 Prefix 規則。';
  }

  @override
  String get prefixRouteOperationFailed => 'Prefix 路由操作失敗，既有規則未變更。';

  @override
  String get prefixRouteLoadFailed => '無法載入 Prefix 路由規則。';

  @override
  String get prefixRouteClearAutomatic => '清除自動學習';

  @override
  String get prefixRouteClearAutomaticTitle => '清除自動學習？';

  @override
  String get prefixRouteClearAutomaticMessage => '將清除已學習候選與統計；手動指定與已下載圖片會保留。';

  @override
  String get prefixRouteClearAutomaticSuccess => '已清除 Prefix 自動學習資料。';

  @override
  String get prefixRouteReset => '重設此 Prefix 學習';

  @override
  String get prefixRouteResetTitle => '重設此 Prefix 的學習資料？';

  @override
  String get prefixRouteResetMessage => '將清除候選與統計；如果有手動指定 route，會保留。';

  @override
  String get prefixRouteForget => '移除此 Prefix 規則';

  @override
  String get prefixRouteForgetTitle => '移除此 Prefix 規則？';

  @override
  String get prefixRouteForgetMessage =>
      '將移除此 Prefix 的學習資料與手動指定；不會變更已下載圖片或作品資料。';

  @override
  String get workFieldProvenanceTitle => '欄位來源';

  @override
  String get workFieldProvenanceSource => '來源';

  @override
  String get workFieldProvenanceObservedAt => '觀測時間';

  @override
  String get workFieldProvenanceUnknown => '未知來源';

  @override
  String get dataHealthTitle => '資料健康度';

  @override
  String get dataHealthSubtitle => '检查数量、作品字段与图片缺漏、字段来源、待清理文件及刮削来源错误。';

  @override
  String dataHealthSectionUnavailable(String section) {
    return '此区段无法加载：$section';
  }

  @override
  String get dataHealthRefresh => '重新整理';

  @override
  String get dataHealthActresses => '女優';

  @override
  String get dataHealthWorks => '作品';

  @override
  String get dataHealthStored => '已收藏影片';

  @override
  String get dataHealthNotStored => '未收藏影片';

  @override
  String get dataHealthMetadataIssues => '缺少作品欄位';

  @override
  String get dataHealthMissingImages => '缺少圖片引用';

  @override
  String get dataHealthMissingProvenance => '缺少欄位來源';

  @override
  String get dataHealthPendingDeletions => '待清理檔案';

  @override
  String get dataHealthJobStates => '刮削工作狀態';

  @override
  String get dataHealthSourceErrors => '近 7 日來源錯誤';

  @override
  String get scrapeJobsTitle => '刮削工作';

  @override
  String get scrapeJobsEmpty => '目前沒有刮削工作。';

  @override
  String scrapeJobsSelectedCount(int count) {
    return '已选择 $count 项';
  }

  @override
  String get scrapeJobsDelete => '删除';

  @override
  String get scrapeJobsDeleteTitle => '删除选中的刮削工作？';

  @override
  String scrapeJobsDeleteMessage(int count) {
    return '删除 $count 条已结束的刮削记录？不会删除作品、女优或设置。';
  }

  @override
  String get scrapeJobsDeleteActive => '进行中的刮削工作不能删除，请只选择已结束的工作。';

  @override
  String scrapeJobsDeleted(int count) {
    return '已删除 $count 条刮削记录。';
  }

  @override
  String get scrapeJobsDeleteFailed => '刪除刮削紀錄失敗';

  @override
  String get scrapeJobItemsDeleteTitle => '刪除選取的檢查點作品？';

  @override
  String scrapeJobItemsDeleteMessage(int count) {
    return '刪除 $count 筆檢查點紀錄？只會從這個刮削工作移除（待檢視的也會離開檢視佇列），不會刪除已收藏的作品或女優。';
  }

  @override
  String get scrapeJobItemsDeleteActive => '工作還在進行中，不能刪除檢查點作品。請先暫停或等工作結束。';

  @override
  String scrapeJobItemsDeleted(int count) {
    return '已刪除 $count 筆檢查點紀錄。';
  }

  @override
  String get scrapeJobItemsDeleteFailed => '刪除檢查點紀錄失敗';

  @override
  String get scrapeJobItemsRetain => '保留';

  @override
  String scrapeJobItemsRetained(int count) {
    return '已將 $count 部待檢視作品放入保留。';
  }

  @override
  String get scrapeJobItemsRetainActive => '工作還在進行中，不能變更待檢視作品。請先暫停或等工作結束。';

  @override
  String get scrapeJobItemsRetainFailed => '放入保留失敗';

  @override
  String get scrapeJobActionFailed => '刮削工作操作失敗，請再試一次';

  @override
  String get scrapeJobDetailTitle => '刮削工作詳情';

  @override
  String get scrapeJobPause => '暫停';

  @override
  String get scrapeJobResume => '繼續';

  @override
  String get scrapeJobCancel => '取消';

  @override
  String get scrapeJobRecheckReview => '重新判定待檢視';

  @override
  String get scrapeCategoryMatch => '符合所選類型';

  @override
  String get scrapeCategoryManualKeep => '手動放入保留';

  @override
  String get scrapeCategoryMissingEvidence => '分類資料不足';

  @override
  String get scrapeCategoryReuseSuspected => '疑似重用舊作內容';

  @override
  String get scrapeCategoryEvidenceConflict => '分類證據互相矛盾';

  @override
  String get scrapeCategorySourceUnavailable => '部分分類來源無法查詢';

  @override
  String get scrapeCategoryRetrospectiveNotSelected => '屬於未選取的回顧或舊作重用類型';

  @override
  String get scrapeCategoryNotSelected => '含未選取的類型';

  @override
  String get scrapeJobRetryFailed => '只重試失敗作品';

  @override
  String get scrapeJobEvents => '事件紀錄';

  @override
  String get scrapeJobDiagnostics => '刮削診斷';

  @override
  String get scrapeJobItems => '作品檢查點';

  @override
  String get scrapeJobNoEvents => '尚無事件紀錄。';

  @override
  String get scrapeJobNoItems => '尚無作品檢查點。';

  @override
  String get scrapeJobFilterAll => '全部';

  @override
  String get scrapeJobFilterReview => '待檢視';

  @override
  String get scrapeJobFilterKeep => '保留';

  @override
  String get scrapeJobFilterExclude => '排除';

  @override
  String get scrapeJobFilterFailed => '失敗';

  @override
  String get scrapeJobNoFilteredItems => '沒有符合此篩選條件的檢查點。';

  @override
  String get scrapeJobStateReview => '待檢視';

  @override
  String get scrapeJobStateQueued => '排隊中';

  @override
  String get scrapeJobStateRunning => '執行中';

  @override
  String get scrapeJobStatePaused => '已暫停';

  @override
  String get scrapeJobStateWaiting => '等待驗證';

  @override
  String get scrapeJobStateSucceeded => '成功';

  @override
  String get scrapeJobStatePartial => '部分完成';

  @override
  String get scrapeJobStateFailed => '失敗';

  @override
  String get scrapeJobStateCancelled => '已取消';

  @override
  String get scrapeJobStateExcluded => '已排除';

  @override
  String scrapeJobCollectionSummary(int raw, int unique, int duplicates) {
    return '取得 $raw 筆，去重後 $unique 筆，重複 $duplicates 筆';
  }

  @override
  String scrapeJobDetailProgress(int current, int total) {
    return '作品詳細 $current/$total';
  }

  @override
  String scrapeJobTerminalProgress(
    int processed,
    int total,
    int saved,
    int excluded,
    int failed,
  ) {
    return '已處理 $processed/$total，保存 $saved，排除 $excluded，失敗 $failed';
  }

  @override
  String scrapeJobCandidateSummary(int count, int duplicates) {
    return '候选作品 $count，集合重复 $duplicates';
  }

  @override
  String scrapeJobSupplementalEvidence(int current, int total) {
    return '补充证据 $current/$total';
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
    return '已处理 $processed/$total，保留 $keep，待检查 $review，排除 $excluded，失败 $failed';
  }

  @override
  String scrapeJobRulesVersion(String version) {
    return '規則版本：$version';
  }

  @override
  String get settingsDataHealthTitle => '資料健康度';

  @override
  String get settingsScrapeJobsTitle => '刮削工作';

  @override
  String get catalogFc2Lookup => 'FC2 番号查询';

  @override
  String get catalogFc2Number => '输入 FC2 番号';

  @override
  String get catalogInvalidFc2Number => '请输入有效的 FC2 番号。';

  @override
  String get catalogCastSelection => '请选择一位出演者。可从两站各选一条属于同一人的资料。';

  @override
  String get catalogNoCast => '来源没有可确认的出演者。';

  @override
  String catalogSourceIncomplete(String sources) {
    return '查询未完成：$sources';
  }

  @override
  String get catalogImportWorks => '导入出演作品';

  @override
  String get catalogChooseCard => '选择女优卡片';

  @override
  String get catalogSuggestedCard => '符合艺名、别名或已确认的来源';

  @override
  String get catalogNewCard => '创建女优卡片';

  @override
  String get catalogBindingFailed => '无法保存艺人对应。请确认卡片名称，以及该来源是否已绑定。';

  @override
  String get catalogAddProfile => '添加另一站的艺人链接';

  @override
  String get catalogProfileUrl => 'FC2DB 或 FC2CMADB 女优页链接';

  @override
  String get catalogUnidentified => '未识别作品';

  @override
  String get catalogSaveUnidentified => '保存到未识别';

  @override
  String get catalogUnidentifiedSaved => '作品已保存。';

  @override
  String get catalogAssignWork => '归到女优卡';

  @override
  String get catalogConfirmImport => '确认导入';

  @override
  String get catalogRetrySources => '重试来源';

  @override
  String get catalogSave => '保存';

  @override
  String get catalogFc2AgeRequired => 'FC2DB 要求完成年龄确认。';

  @override
  String catalogFc2ConnectionSample(String work, String cover) {
    return '单片：$work · 封面：$cover';
  }

  @override
  String catalogFc2ListStatus(String status) {
    return '作品列表：$status';
  }

  @override
  String get catalogPerverzijaCredit => '数据来源 Perverzija DB';

  @override
  String get catalogFc2ListAvailable => '作品列表可读';

  @override
  String get catalogFc2SampleFailed => '抽查的女优页无法读取';

  @override
  String get catalogFc2SamplePages => '抽查的女优页';

  @override
  String get catalogRetiredSourceJob => 'StashDB 已移除，请从女优卡重新建立刮削任务。';

  @override
  String catalogFc2WorksDenied(int status) {
    return '作品列表被拒绝（$status）';
  }

  @override
  String get webAccessDeniedInstructions => '网站拒绝访问此页面。如果网站提供验证，请先完成，再重新测试。';

  @override
  String get webAccessStillDenied => '目前仍无法读取作品列表，网站可能仍拒绝访问。';

  @override
  String get webAccessRetest => '重新测试';

  @override
  String get webVerificationInstructions => '请在下方完成网站验证，再回到 AVACA 继续。';

  @override
  String get webVerificationContinue => '验证后继续';

  @override
  String get webVerificationIncomplete => '网站尚未接受此会话。请完成验证后重试。';

  @override
  String get catalogJapaneseSources => '日系';

  @override
  String get catalogMissingPerformanceLabels => '请先在女优卡片设置出演标签。';

  @override
  String get catalogNoEnabledSources => '这张女优卡没有适用的已启用作品来源。';

  @override
  String get webVerificationUnavailable => '此设备无法打开内置浏览器，请返回刮削流程。';

  @override
  String get catalogSkipSource => '略過';

  @override
  String get catalogFc2CheckingPage => '正在檢查女優頁…';

  @override
  String get catalogFc2BrowserInstructions => '作品清單載入後，請重新測試，確認背景刮削能否使用此工作階段。';

  @override
  String get catalogFc2BrowserOnly => '作品清單僅能在內建瀏覽器讀取';

  @override
  String catalogCoverCheck(String result) {
    return '封面：$result';
  }

  @override
  String catalogPortraitCheck(String result) {
    return '女優照：$result';
  }

  @override
  String get catalogImageDownloadFailed => '圖片下載失敗';

  @override
  String get catalogCoverMissing => '來源缺少封面';

  @override
  String get catalogFc2SignIn => '登入 FC2CMADB';

  @override
  String get catalogFc2ReturnToProfile => '回到女優頁';

  @override
  String get copyActressName => '複製女優姓名';

  @override
  String get actressNameCopied => '已複製姓名';

  @override
  String get scrapeJobRetryImages => '重試缺少的圖片';

  @override
  String get scrapeJobSearchingActress => '正在搜尋女優';

  @override
  String scrapeJobSourcePages(String pages, int count) {
    return '第 $pages 頁 · $count 個候選';
  }

  @override
  String scrapeJobFoundCandidates(int count) {
    return '已找到 $count 個候選';
  }

  @override
  String get trackingCheckNewWorks => '檢查新作';

  @override
  String trackingChecking(int percent, int done, int total) {
    return '檢查中 $percent%（$done/$total）';
  }

  @override
  String trackingCheckingActress(
    int percent,
    int done,
    int total,
    String name,
  ) {
    return '檢查中 $percent%（$done/$total）· $name';
  }

  @override
  String trackingResumePercent(int percent, int done, int total) {
    return '繼續檢查 $percent%（$done/$total）';
  }

  @override
  String trackingRateLimitedPercent(int percent, int done, int total) {
    return '來源限流，稍後繼續 $percent%（$done/$total）';
  }

  @override
  String trackingFailedPercent(int percent, int done, int total) {
    return '檢查中斷，繼續 $percent%（$done/$total）';
  }

  @override
  String trackingDoneNewWorks(int count) {
    return '新作 $count 部';
  }

  @override
  String get trackingInboxTitle => '新作';

  @override
  String get trackingInboxEmpty => '目前沒有新作';

  @override
  String get trackingStartCheck => '開始檢查';

  @override
  String get trackingRecheck => '重新檢查';

  @override
  String get trackingPause => '暫停';

  @override
  String get trackingResume => '繼續';

  @override
  String get trackingCancelCheck => '取消檢查';

  @override
  String trackingFoundSoFar(int count) {
    return '已找到 $count 部新作';
  }

  @override
  String get trackingSkippedTitle => '跳過的女優';

  @override
  String get trackingSkipVerification => '需要來源驗證';

  @override
  String get trackingSkipNoSource => '沒有可用的作品來源';

  @override
  String get trackingSkipScrapeInProgress => '有刮削工作進行中';

  @override
  String get trackingSkipActressRemoved => '已從收藏移除';

  @override
  String get trackingSkipError => '檢查失敗';

  @override
  String get trackingNote => '輕量檢查可能漏掉網站後來補上的舊作；需要完整結果時，仍可對單一女優完整刮削。';

  @override
  String get trackingMarkSeen => '標為已看';

  @override
  String get trackingMarkAllSeen => '全部標為已看';

  @override
  String get trackingDismiss => '忽略';

  @override
  String get trackingClearSeen => '清除已看';

  @override
  String get trackingOpenInbox => '查看新作';

  @override
  String get trackingNotificationTitle => '檢查新作中';

  @override
  String get trackingIncludeActress => '新作檢查';

  @override
  String trackingExcludedCount(int count) {
    return '已排除 $count 位（同步已關閉）';
  }

  @override
  String trackingItemDiagnostic(
    int seconds,
    int discovered,
    int processed,
    int excluded,
  ) {
    return '$seconds 秒 · 目錄 $discovered 部 · 處理 $processed 部（排除 $excluded）';
  }

  @override
  String get duplicateActressesTitle => '疑似重複女優';

  @override
  String get duplicateActressesEmpty => '沒有疑似重複的女優';

  @override
  String get duplicateReasonSameName => '名稱相同';

  @override
  String get duplicateReasonNameAlias => '名稱與別名相同';

  @override
  String get duplicateReasonAlias => '別名相同';

  @override
  String duplicateReasonSharedWorks(int count) {
    return '共同作品 $count 部';
  }

  @override
  String actressWorksCount(int count) {
    return '$count 部作品';
  }

  @override
  String get mergeActresses => '合併';

  @override
  String get mergeActressMenu => '合併女優';

  @override
  String get mergePickOther => '選擇要合併的女優';

  @override
  String get mergeChooseSurvivor => '保留哪一張？';

  @override
  String get mergeSummary =>
      '作品、標籤、別名會合併，另一張的名字會變成別名。評分與資料以保留方為準，空白處用另一張補；備註兩邊都有會接在一起。合併後另一張會被刪除，無法復原。';

  @override
  String get mergeTrackingDiffers => '兩張的新作檢查開關不同，合併後以保留方為準。';

  @override
  String get mergeConfirm => '確認合併';

  @override
  String mergeDone(String name) {
    return '已合併到 $name';
  }

  @override
  String get mergeFailed => '合併失敗';

  @override
  String get mergeActiveJob => '有刮削工作進行中，先等它結束再合併';

  @override
  String worksSelectedCount(int count) {
    return '已選 $count 部';
  }

  @override
  String get batchStorage => '儲存';

  @override
  String batchStorageTitle(int count) {
    return '批次設定儲存記錄（$count 部）';
  }

  @override
  String get batchUnchanged => '不變';

  @override
  String get batchStorageHint => '只套用你改過的欄位，沒改的保留每部原本的值。';

  @override
  String batchStorageDone(int count) {
    return '已更新 $count 部作品的儲存記錄';
  }

  @override
  String get batchStorageFailed => '批次更新失敗';

  @override
  String get batchFillMissing => '補抓';

  @override
  String batchFillQueued(int count) {
    return '已排入補抓 $count 部作品';
  }

  @override
  String get batchFillFailed => '補抓排入失敗';

  @override
  String get databaseInfoTitle => '資料庫';

  @override
  String get databaseSchemaVersion => '結構版本';

  @override
  String get databaseLastSnapshot => '最近升級快照';

  @override
  String get databaseNoSnapshot => '尚無快照';

  @override
  String get databaseMigrationFailed => '上次升級失敗，已還原快照';

  @override
  String get batchOptionOn => '有';

  @override
  String get batchOptionOff => '無';

  @override
  String get dataHealthIssueEmpty => '目前沒有符合的項目';

  @override
  String get dataHealthMissingReleaseDate => '發行日期';

  @override
  String get dataHealthMissingCardImage => '卡片圖片';

  @override
  String get dataHealthMissingDetailImage => '詳情圖片';

  @override
  String dataHealthMissingFields(String fields) {
    return '缺少：$fields';
  }

  @override
  String dataHealthFillSkipped(int count) {
    return '$count 部未連結女優，已略過';
  }

  @override
  String get scrapeJobWorkNotSaved => '這部作品尚未儲存，無法查看詳情';
}

/// The translations for Chinese, as used in China (`zh_CN`).
class AppLocalizationsZhCn extends AppLocalizationsZh {
  AppLocalizationsZhCn() : super('zh_CN');

  @override
  String get addTitle => '新增收藏';

  @override
  String get noPhoto => '尚无照片';

  @override
  String get selectPhoto => '选择照片';

  @override
  String get removePhoto => '移除照片';

  @override
  String get actressNameRequired => '女优姓名 (必填)';

  @override
  String get saveCard => '保存卡片';

  @override
  String get avatarImportAndCrop => '导入裁切';

  @override
  String get avatarCropFromWork => '从作品图裁切';

  @override
  String get avatarChooseWork => '选择作品';

  @override
  String get avatarChooseWorkImage => '选择要裁切的作品图';

  @override
  String get avatarPortraitImage => '竖图';

  @override
  String get avatarLargeImage => '大图';

  @override
  String get avatarNoWorksWithImages => '这张女优卡片没有可用的作品图片。';

  @override
  String get workActresses => '女优';

  @override
  String get workRuntime => '收录时间';

  @override
  String get fc2Seller => '销售者';

  @override
  String get changePhoto => '更换照片';

  @override
  String get deletePhoto => '删除照片';

  @override
  String get noAttributesSet => '尚未设置属性';

  @override
  String get bodyInfo => '详细资料';

  @override
  String get heightCm => '身高';

  @override
  String get pickerYear => '年';

  @override
  String get pickerMonth => '月';

  @override
  String get pickerDay => '日';

  @override
  String get weightKg => '体重 (kg)';

  @override
  String get cup => '罩杯';

  @override
  String get measurements => '三围';

  @override
  String get privateNotes => '私人笔记';

  @override
  String get noNotes => '尚无笔记';

  @override
  String get confirmDeleteTitle => '确认删除？';

  @override
  String get deleteWarningWithPhoto => '删除后将无法恢复，连同照片文件也会被清除。';

  @override
  String get cancel => '取消';

  @override
  String get reload => '重新加载';

  @override
  String get confirmDelete => '确定删除';

  @override
  String get edit => '编辑';

  @override
  String get delete => '删除';

  @override
  String get appTitle => 'AVACA';

  @override
  String get search => '搜索';

  @override
  String get filterAndSort => '筛选与排序';

  @override
  String get filterSection => '筛选';

  @override
  String get sortSection => '排序';

  @override
  String get sortCreatedDesc => '新增时间（新到旧）';

  @override
  String get sortCreatedAsc => '新增时间（旧到新）';

  @override
  String get sortModifiedDesc => '修改时间（新到旧）';

  @override
  String get sortModifiedAsc => '修改时间（旧到新）';

  @override
  String get sortAgeAsc => '年龄（低到高）';

  @override
  String get sortAgeDesc => '年龄（高到低）';

  @override
  String get sortRatingFace => '脸部评价（高到低）';

  @override
  String get sortRatingChest => '胸部评价（高到低）';

  @override
  String get sortRatingBody => '身材评价（高到低）';

  @override
  String get sortRatingCharm => '镜头魅力（高到低）';

  @override
  String get sortRatingAverage => '总平均评价（高到低）';

  @override
  String get birthDate => '生日';

  @override
  String get setBirthDate => '设置生日';

  @override
  String get clear => '清除';

  @override
  String get done => '完成';

  @override
  String ageWithBirthDate(int age, String date) {
    return '$age岁  $date';
  }

  @override
  String get add => '新增';

  @override
  String get settings => '设置';

  @override
  String get themeAndAppearance => '主题与外观';

  @override
  String get interfaceSettings => '界面';

  @override
  String loadFailed(String error) {
    return '加载失败：$error';
  }

  @override
  String get noData => '尚无资料';

  @override
  String get searchNameHint => '搜索女优、番号、标题…';

  @override
  String globalSearchActresses(int count) {
    return '女优（$count）';
  }

  @override
  String globalSearchWorks(int count) {
    return '作品（$count）';
  }

  @override
  String get searchNoResults => '找不到匹配的女优或作品';

  @override
  String searchShowingFirst(int count) {
    return '只显示前 $count 条';
  }

  @override
  String get clearSearch => '清除搜索';

  @override
  String get applySettings => '应用设置';

  @override
  String get appearance => '外观';

  @override
  String get appearanceLockedForGlass => '磨砂玻璃使用固定深色外观。';

  @override
  String get followSystem => '跟随系统';

  @override
  String get lightTheme => '浅色';

  @override
  String get darkTheme => '深色';

  @override
  String get customTheme => '自定义配色';

  @override
  String get visualTheme => '主题';

  @override
  String get visualThemeStandard => '默认';

  @override
  String get visualThemeFrostedGlass => '磨砂玻璃';

  @override
  String get motionEffects => '动态效果';

  @override
  String get motionPreviewDisable => '关闭动态效果';

  @override
  String get motionPreviewEnable => '开启动态效果';

  @override
  String get motionEffectsSystemReduced => '系统已开启减少动态效果';

  @override
  String get actressLabelBorders => '女优卡标签色线';

  @override
  String actressLabelColorPickerTitle(String label) {
    return '调整$label标签色';
  }

  @override
  String get appearanceSaveFailed => '无法保存外观设置';

  @override
  String get pureBlackAmoled => '纯黑 AMOLED';

  @override
  String get pureBlackOnlyDark => '仅深色模式有效';

  @override
  String get colorSurface => '背景';

  @override
  String get colorSurfaceContainer => '卡片背景';

  @override
  String get colorOnSurface => '主要文字';

  @override
  String get colorOnSurfaceVariant => '次要文字';

  @override
  String get colorPrimary => '交互主色';

  @override
  String get colorOnPrimary => '主色文字';

  @override
  String get colorOutline => '边框 / 分隔线';

  @override
  String get colorSnackbarBackground => '提示条背景';

  @override
  String adjustColorTitle(String colorLabel) {
    return '调整 $colorLabel';
  }

  @override
  String get apply => '应用';

  @override
  String get imageReadFailedUnsupportedFormat => '图片读取失败，可能格式不支持';

  @override
  String get enterName => '请输入姓名';

  @override
  String get collectionAdded => '收藏成功';

  @override
  String get alreadyInCollection => '已经在收藏库中';

  @override
  String get dataDeleted => '资料已彻底删除';

  @override
  String get deleteFailed => '删除失败';

  @override
  String get photoCroppedRememberSave => '照片裁切完成，请记得按下保存！';

  @override
  String get detailSaved => '详细资料已保存';

  @override
  String get saveFailedDuplicateName => '保存失败，可能是姓名与他人重复';

  @override
  String get dataNotFound => '找不到资料';

  @override
  String get attrCensored => '有码';

  @override
  String get attrUncensored => '无码';

  @override
  String get attrWestern => '欧美';

  @override
  String get attrFc2 => 'FC2';

  @override
  String get attrDomestic => '国产';

  @override
  String get filterAll => '全部';

  @override
  String get imageCropLoadErrorTitle => '图片读取错误';

  @override
  String get close => '关闭';

  @override
  String get imageDecodeFailed => '图片解码失败';

  @override
  String get cropZoom => '放大缩小';

  @override
  String get cropPanX => '左右平移';

  @override
  String get cropPanY => '上下平移';

  @override
  String get confirmCrop => '确定裁切';

  @override
  String get language => '语言';

  @override
  String get worksPageSize => '作品页大小';

  @override
  String get worksPageSizeSmall => '小';

  @override
  String get worksPageSizeLarge => '大';

  @override
  String get traditionalChineseTaiwan => '繁体中文（台湾）';

  @override
  String get english => '英文';

  @override
  String get simplifiedChinese => '简体中文';

  @override
  String get japanese => '日语';

  @override
  String get works => '作品';

  @override
  String get relatedActresses => '关联演员';

  @override
  String get workStorageTitle => '作品存储记录';

  @override
  String get workStorageOptions => '存储项目';

  @override
  String get workStorageCracked => '破解';

  @override
  String get workStorageOriginal => '原档';

  @override
  String get workStorageSubtitles => '字幕';

  @override
  String get workStorageSaved => '已保存';

  @override
  String get workStorageNotSaved => '未保存';

  @override
  String get workStorageQuality => '画质';

  @override
  String get workStorageFrameRate => '帧率';

  @override
  String get workStorageSave => '保存';

  @override
  String get workStorageUpdated => '作品存储记录已更新';

  @override
  String get workStorageUpdateFailed => '作品存储记录更新失败';

  @override
  String get workStorageFilterStored => '已保存';

  @override
  String get workStorageFilterNotStored => '未保存';

  @override
  String get workStorageFilterAll => '全部';

  @override
  String get aliases => '别名';

  @override
  String get manageAliases => '管理别名';

  @override
  String get aliasInputHint => '输入其他名称';

  @override
  String get addAlias => '新增别名';

  @override
  String get saveAliases => '保存别名';

  @override
  String get noAliases => '暂无别名';

  @override
  String get rating => '评价';

  @override
  String get ratingDialogTitle => '女优主观评价';

  @override
  String get ratingFace => '脸';

  @override
  String get ratingChest => '胸部';

  @override
  String get ratingBody => '身材';

  @override
  String get ratingCharm => '镜头魅力';

  @override
  String get ratingAverage => '总平均';

  @override
  String get saveRating => '保存评价';

  @override
  String get ratingCharmDescription => '评价 AV 气质与演出表现';

  @override
  String get unrated => '未评';

  @override
  String get ratingSaveFailed => '评价保存失败';

  @override
  String get deleteWorks => '删除作品';

  @override
  String get deleteWorksTitle => '删除选中的作品？';

  @override
  String get deleteWorksWarning => '选中的作品会从数据库中全局移除，也会移除其他女优的作品关联。';

  @override
  String worksDeleted(int count) {
    return '已删除 $count 部作品';
  }

  @override
  String get loadFailedGeneric => '加载失败';

  @override
  String actressWorksTitle(String actressName) {
    return '$actressName出演的作品';
  }

  @override
  String get searchWorks => '搜索作品';

  @override
  String get workCodeSearchHint => '输入番号搜索...';

  @override
  String get noMatchingWorks => '找不到匹配的作品';

  @override
  String get scrapeWorks => '刮削作品';

  @override
  String get scrapeSettings => '刮削设置';

  @override
  String get scrapeExistingData => '已有资料处理方式';

  @override
  String get scrapeUpdateAll => '更新已有资料';

  @override
  String get scrapeWorkCategories => '作品分类';

  @override
  String get scrapeCategoryWhitelist => '收藏分类筛选';

  @override
  String get scrapeCategoryWhitelistDescription =>
      '任一已确认的类型未勾选就排除。全不勾选时停用筛选。无法判定的作品保留为待复核。';

  @override
  String get scrapeCategorySingle => '单体';

  @override
  String get scrapeCategoryMulti => '多人';

  @override
  String get scrapeCategoryPhoto => '写真';

  @override
  String get scrapeCategoryRetrospective => '回顾';

  @override
  String get scrapeCategoryVr => 'VR';

  @override
  String get syncActressDetails => '同步详细资料';

  @override
  String get replaceActressImage => '更换女优头像';

  @override
  String get scrapeAvatarUnavailable => '找不到可用的女优头像。';

  @override
  String get scrapeAvatarFailed => '女优头像替换失败，已保留原头像。';

  @override
  String get fillMissingOnly => '二次刮削只补齐缺少的信息';

  @override
  String get startScrape => '开始刮削';

  @override
  String get noWorks => '暂无作品';

  @override
  String get randomWork => '随机作品';

  @override
  String get randomWorkScope => '首页随机作品';

  @override
  String get randomWorkScopeAll => '全部作品';

  @override
  String get randomWorkScopeSavedOnly => '仅已收藏作品';

  @override
  String get randomWorkNoSavedWorks => '目前没有已收藏的作品';

  @override
  String get randomWorkScopeSaveFailed => '无法保存随机作品设置';

  @override
  String durationMinutes(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String get studio => '制作商';

  @override
  String get publisher => '发行商';

  @override
  String get series => '系列';

  @override
  String scrapeComplete(int saved, int excluded, int failed) {
    return '刮削完成：保存 $saved、排除 $excluded、失败 $failed';
  }

  @override
  String scrapeCancelled(int saved, int excluded, int failed) {
    return '已取消刮削：保存 $saved、排除 $excluded、失败 $failed';
  }

  @override
  String get scrapeFailed => '刮削失败，请稍后再试。';

  @override
  String get scrapePhaseCollecting => '正在获取作品列表';

  @override
  String get scrapePhaseSyncingActress => '正在同步女优资料';

  @override
  String get scrapePhaseFetchingDetails => '正在获取作品详情';

  @override
  String get scrapePhaseResolvingWorks => '正在整理去重后的作品';

  @override
  String get scrapePhaseSavingWorks => '正在保存作品并下载图片';

  @override
  String get scrapePhaseCompleted => '刮削完成';

  @override
  String get scrapeSyncingTitle => '刮削中';

  @override
  String get scrapeSyncCompleted => '刮削完成';

  @override
  String get scrapeSyncPartial => '刮削完成，但有部分项目失败';

  @override
  String get scrapeSyncFailed => '刮削失败';

  @override
  String get scrapeSyncStopped => '已停止刮削';

  @override
  String get scrapeDetailsSection => '详细资料';

  @override
  String get scrapeWorksSection => '作品';

  @override
  String get scrapeDownloadSection => '下载';

  @override
  String scrapeCurrentWork(String code) {
    return '目前处理：$code';
  }

  @override
  String get scrapeImagesLabel => '作品图片';

  @override
  String get scrapeSavedCount => '已保存';

  @override
  String get scrapeExcludedCount => '排除';

  @override
  String get scrapeFailedCount => '失败';

  @override
  String get scrapeStatusWaiting => '等待中';

  @override
  String get scrapeStatusSyncing => '刮削中';

  @override
  String get scrapeStatusCompleted => '完成';

  @override
  String get scrapeStatusPartial => '部分完成';

  @override
  String get scrapeStatusFailed => '失败';

  @override
  String get scrapeStatusCancelled => '已停止';

  @override
  String get scrapeStatusNoNewWorks => '完成，无新增作品';

  @override
  String get scrapeStatusUnavailable => '无法使用';

  @override
  String get scrapeStatusBlocked => '页面被阻挡';

  @override
  String get scrapeStatusRateLimited => '被限流';

  @override
  String get scrapeStatusTimedOut => '超时';

  @override
  String get stopScrape => '停止';

  @override
  String scrapeProgressSummary(int saved, int excluded, int failed) {
    return '保存 $saved、排除 $excluded、失败 $failed';
  }

  @override
  String scrapeFailedWorksTitle(int count) {
    return '失败作品（$count）';
  }

  @override
  String scrapeImageFailuresTitle(int count) {
    return '图片下载失败（$count）';
  }

  @override
  String get scrapeFailureDetailsUnavailable => '所有来源都无法获取作品详情';

  @override
  String get scrapeFailureDetailCodeMismatch => '作品详情番号与作品不一致';

  @override
  String get scrapeFailureInvalidCode => '番号无法正規化';

  @override
  String get scrapeFailurePerformerCountUnavailable => '无法获取演员人数';

  @override
  String get scrapeFailureDatabaseSave => '作品数据保存失败';

  @override
  String get scrapeImageFailureCard => '封面图片';

  @override
  String get scrapeImageFailureDetail => '详细图片';

  @override
  String get scrapeImageFailureBoth => '封面与详细图片';

  @override
  String get javBusVerificationTitle => 'JavBus 验证';

  @override
  String get javBusVerificationInstructions =>
      'JavBus 要求手动完成地区成年验证。请回答所有题目，App 会在同一安全会话继续刮削。';

  @override
  String get javBusVerificationSubmit => '提交验证';

  @override
  String get settingsDataTransferTitle => '数据导入与导出';

  @override
  String get settingsDataManagementTitle => '数据管理';

  @override
  String get settingsDataTransferSubtitle => '使用 ZIP 备份或还原女优、作品、详细资料和图片。';

  @override
  String get dataTransferExportTitle => '导出数据';

  @override
  String get dataTransferExportSingleActressImages => '单女优图';

  @override
  String get dataTransferExportCollection => '完整收藏资料';

  @override
  String get dataTransferExportAllActressImages => '全部女优图';

  @override
  String get dataTransferNoWorkImages => '没有可导出的已保存作品图片。';

  @override
  String get dataTransferImportTitle => '导入数据';

  @override
  String get dataTransferPreparing => '正在准备数据…';

  @override
  String get dataTransferDuplicateProgress => '等待重复女优选择…';

  @override
  String get dataTransferWriting => '正在写入数据和图片…';

  @override
  String get dataTransferExportSuccess => '导出完成。';

  @override
  String dataTransferExportSuccessWithSkippedImages(int count) {
    return '导出完成，跳过 $count 张无法使用的图片。';
  }

  @override
  String get dataTransferImportSuccess => '导入完成';

  @override
  String get dataTransferDuplicateTitle => '发现重复女优';

  @override
  String get dataTransferDuplicateExplanation =>
      '请比较头像和作品数，选择要采用哪一份女优详细资料。现有作品和关联会保留。';

  @override
  String get dataTransferKeepExisting => '保留当前资料';

  @override
  String get dataTransferUseImported => '使用导入资料';

  @override
  String get dataTransferContinue => '继续';

  @override
  String dataTransferWorkCount(int count) {
    return '作品数：$count';
  }

  @override
  String get dataTransferArchiveTooLarge => 'ZIP 文件超过支持的大小。';

  @override
  String get dataTransferUnsafeArchive => 'ZIP 含有不安全的文件路径。';

  @override
  String get dataTransferCorruptArchive => 'ZIP 文件损坏或图片校验失败。';

  @override
  String get dataTransferFileUnreadable => '无法读取所选文件。';

  @override
  String get dataTransferActorNameConflict => '导入女优名称与其他资料冲突。';

  @override
  String get dataTransferBusy => '已有另一个数据传输作业正在进行。';

  @override
  String get dataTransferFailed => '数据传输失败，现有资料未变更。';

  @override
  String get settingsSystemAndAboutTitle => '系统与关于';

  @override
  String get about => '关于';

  @override
  String get github => 'github';

  @override
  String get feedbackSuggestions => '反馈建议';

  @override
  String get scrapeSources => '刮削来源网站';

  @override
  String get scrapeSourceDetailsTitle => '女优详细资料来源';

  @override
  String get scrapeSourceWorksTitle => '作品来源';

  @override
  String get scrapeCategoryFallbackLabel => '分类备用';

  @override
  String get scrapeCategoryFallbackDescription =>
      '启用收藏分类筛选且分类证据不足时，也可能按番号向未勾选的来源补查。';

  @override
  String scrapeActressDetailsFallback(String source) {
    return '备用来源：$source';
  }

  @override
  String get scrapePortraitSupplementLabel => '头像辅助';

  @override
  String get scrapeSourcePriorityHint => '勾选来源并拖动调整优先顺序';

  @override
  String get scrapeSourceAliasTitle => '女优别名来源';

  @override
  String get scrapeSourceJavBus => 'JavBus';

  @override
  String get scrapeSourceAvBase => 'AvBase';

  @override
  String get scrapeSourceAvWiki => 'AV-Wiki';

  @override
  String get scrapeSourceAll => '所有来源（按番号整合并去重）';

  @override
  String get scrapeSourceSaveFailed => '无法保存刮削来源设置。';

  @override
  String get scrapeSourceConnectionTitle => '网站连接状态';

  @override
  String get scrapeSourceRetest => '重新测试连接';

  @override
  String get scrapeSourceTesting => '测试中…';

  @override
  String get scrapeSourceNotTested => '尚未测试';

  @override
  String get scrapeSourceConnected => '连接成功';

  @override
  String get scrapeSourceConnectionFailed => '连接失败';

  @override
  String get scrapeSourceVerificationRequired => '需要验证';

  @override
  String get scrapeAliases => '刮削别名';

  @override
  String get scrapeAliasesDescription => '将别名来源找到的名称写入女优别名，不包含当前名称。';

  @override
  String get scrapePartial => '部分来源或作品无法处理。';

  @override
  String get scrapeZeroResults => '找不到新作品。';

  @override
  String get softwareUpdate => '软件更新';

  @override
  String get currentVersion => '当前版本';

  @override
  String get latestVersion => '最新版本';

  @override
  String get autoCheckUpdates => '自动检查更新';

  @override
  String get checkForUpdates => '检查更新';

  @override
  String get checkingForUpdates => '正在检查更新…';

  @override
  String get downloadingUpdate => '正在下载更新…';

  @override
  String get updateProgressIndicator => '下载进度';

  @override
  String updateDownloadProgress(Object percent, Object received, Object total) {
    return '$percent%（$received / $total）';
  }

  @override
  String updateDownloadProgressUnknownTotal(Object received) {
    return '已下载 $received';
  }

  @override
  String get verifyingUpdate => '正在验证更新…';

  @override
  String get installingUpdate => '正在启动安装…';

  @override
  String get updateAvailable => '有新版本可用';

  @override
  String get upToDate => '当前已经是最新版本。';

  @override
  String get updateNow => '立即更新';

  @override
  String get updateLater => '稍后';

  @override
  String get updateUnavailable => '此版本没有适用于此设备的更新文件。';

  @override
  String get updateCheckFailed => '检查更新失败，请稍后再试。';

  @override
  String get updateFailed => '更新失败';

  @override
  String get updateDownloadFailed => '更新下载失败，现有资料未变更。';

  @override
  String get updateIntegrityFailed => '更新文件验证失败，已停止更新。';

  @override
  String get updateNotSupported => '此设备不支持自动更新。';

  @override
  String get updateInstallPermissionRequired => '请先允许 AVACA 安装未知来源的应用。';

  @override
  String get updatePortableFolderNotWritable => 'portable 程序文件夹无法写入，已停止更新。';

  @override
  String get updateInstallerFailed => '更新程序无法启动，原有版本仍会保留。';

  @override
  String get updateDataPreserved => '用户资料与设置会保留。';

  @override
  String get prefixRouteRulesTitle => '作品图片 Prefix 路由规则';

  @override
  String get prefixRouteRulesSubtitle => '查看并管理由实际验证下载结果学习的图片 family。';

  @override
  String prefixRouteRuleCount(int count) {
    return '已学习 $count 条 Prefix 规则';
  }

  @override
  String get prefixRouteSearchHint => '搜索 Prefix';

  @override
  String get prefixRouteNoRules => '尚未学习任何 Prefix 路由规则。';

  @override
  String get prefixRouteNoSearchResults => '没有符合搜索条件的 Prefix 规则。';

  @override
  String get prefixRouteBestFamily => '当前优先 family';

  @override
  String get prefixRouteNotAvailable => '无';

  @override
  String get prefixRouteCandidates => '已知候选路由';

  @override
  String prefixRouteSuccessCount(int count) {
    return '成功：$count 次';
  }

  @override
  String prefixRouteFailureCount(int count) {
    return '失败：$count 次';
  }

  @override
  String prefixRouteLastSuccess(String time) {
    return '最后成功：$time';
  }

  @override
  String prefixRouteLastFailure(String time) {
    return '最后失败：$time';
  }

  @override
  String get prefixRouteStatusVerified => '已验证';

  @override
  String get prefixRouteStatusExceptions => '有例外';

  @override
  String get prefixRouteStatusPending => '待重新验证';

  @override
  String get prefixRouteStatusProbeFailed => '探测失败';

  @override
  String get prefixRouteManualOverride => '手动指定 route';

  @override
  String get prefixRouteAutomatic => '自动';

  @override
  String get prefixRouteAutomaticDescription => '优先使用已学习候选，必要时再探测当前支持的 family。';

  @override
  String get prefixRouteManualDescription => '会优先尝试此 family；原有学习统计仍会保留。';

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
  String get prefixRouteExport => '导出规则';

  @override
  String get prefixRouteImport => '导入规则';

  @override
  String get prefixRouteExportDialogTitle => '导出 Prefix 规则';

  @override
  String get prefixRouteExportRulesOnly => '仅规则';

  @override
  String get prefixRouteExportRulesOnlyDescription => '导出 family，不包含验证统计。';

  @override
  String get prefixRouteExportWithStatistics => '规则与统计';

  @override
  String get prefixRouteExportWithStatisticsDescription => '包含成功、失败与时间资料。';

  @override
  String get prefixRouteExportSuccess => 'Prefix 规则已导出。';

  @override
  String get prefixRouteImportDialogTitle => '导入 Prefix 规则';

  @override
  String prefixRouteImportPreview(int rules, int conflicts) {
    return '找到 $rules 条规则。手动指定冲突：$conflicts。';
  }

  @override
  String get prefixRouteImportMerge => '合并';

  @override
  String get prefixRouteImportReplace => '替换';

  @override
  String prefixRouteImportSuccess(int count) {
    return '已导入 $count 条 Prefix 规则。';
  }

  @override
  String get prefixRouteOperationFailed => 'Prefix 路由操作失败，现有规则未变更。';

  @override
  String get prefixRouteLoadFailed => '无法加载 Prefix 路由规则。';

  @override
  String get prefixRouteClearAutomatic => '清除自动学习';

  @override
  String get prefixRouteClearAutomaticTitle => '清除自动学习？';

  @override
  String get prefixRouteClearAutomaticMessage => '将清除已学习候选与统计；手动指定与已下载图片会保留。';

  @override
  String get prefixRouteClearAutomaticSuccess => '已清除 Prefix 自动学习资料。';

  @override
  String get prefixRouteReset => '重设此 Prefix 学习';

  @override
  String get prefixRouteResetTitle => '重设此 Prefix 的学习资料？';

  @override
  String get prefixRouteResetMessage => '将清除候选与统计；如果有手动指定 route，会保留。';

  @override
  String get prefixRouteForget => '移除此 Prefix 规则';

  @override
  String get prefixRouteForgetTitle => '移除此 Prefix 规则？';

  @override
  String get prefixRouteForgetMessage =>
      '将移除此 Prefix 的学习资料与手动指定；不会变更已下载图片或作品资料。';

  @override
  String get workFieldProvenanceTitle => '字段来源';

  @override
  String get workFieldProvenanceSource => '来源';

  @override
  String get workFieldProvenanceObservedAt => '观测时间';

  @override
  String get workFieldProvenanceUnknown => '未知来源';

  @override
  String get dataHealthTitle => '数据健康度';

  @override
  String get dataHealthSubtitle => '检查数量、作品字段与图片缺漏、字段来源、待清理文件及刮削来源错误。';

  @override
  String dataHealthSectionUnavailable(String section) {
    return '此区段无法加载：$section';
  }

  @override
  String get dataHealthRefresh => '刷新';

  @override
  String get dataHealthActresses => '女优';

  @override
  String get dataHealthWorks => '作品';

  @override
  String get dataHealthStored => '已收藏影片';

  @override
  String get dataHealthNotStored => '未收藏影片';

  @override
  String get dataHealthMetadataIssues => '缺少作品字段';

  @override
  String get dataHealthMissingImages => '缺少图片引用';

  @override
  String get dataHealthMissingProvenance => '缺少字段来源';

  @override
  String get dataHealthPendingDeletions => '待清理文件';

  @override
  String get dataHealthJobStates => '刮削任务状态';

  @override
  String get dataHealthSourceErrors => '近 7 日来源错误';

  @override
  String get scrapeJobsTitle => '刮削任务';

  @override
  String get scrapeJobsEmpty => '目前没有刮削任务。';

  @override
  String scrapeJobsSelectedCount(int count) {
    return '已选择 $count 项';
  }

  @override
  String get scrapeJobsDelete => '删除';

  @override
  String get scrapeJobsDeleteTitle => '删除选中的刮削任务？';

  @override
  String scrapeJobsDeleteMessage(int count) {
    return '删除 $count 条已结束的刮削记录？不会删除作品、女优或设置。';
  }

  @override
  String get scrapeJobsDeleteActive => '进行中的刮削任务不能删除，请只选择已结束的任务。';

  @override
  String scrapeJobsDeleted(int count) {
    return '已删除 $count 条刮削记录。';
  }

  @override
  String get scrapeJobsDeleteFailed => '删除刮削记录失败';

  @override
  String get scrapeJobItemsDeleteTitle => '删除选中的检查点作品？';

  @override
  String scrapeJobItemsDeleteMessage(int count) {
    return '删除 $count 条检查点记录？只会从这个刮削任务移除（待检视的也会离开检视队列），不会删除已收藏的作品或女优。';
  }

  @override
  String get scrapeJobItemsDeleteActive => '任务还在进行中，不能删除检查点作品。请先暂停或等任务结束。';

  @override
  String scrapeJobItemsDeleted(int count) {
    return '已删除 $count 条检查点记录。';
  }

  @override
  String get scrapeJobItemsDeleteFailed => '删除检查点记录失败';

  @override
  String get scrapeJobItemsRetain => '保留';

  @override
  String scrapeJobItemsRetained(int count) {
    return '已将 $count 部待检视作品放入保留。';
  }

  @override
  String get scrapeJobItemsRetainActive => '工作还在进行中，不能变更待检视作品。请先暂停或等工作结束。';

  @override
  String get scrapeJobItemsRetainFailed => '放入保留失败';

  @override
  String get scrapeJobActionFailed => '刮削任务操作失败，请重试';

  @override
  String get scrapeJobDetailTitle => '刮削任务详情';

  @override
  String get scrapeJobPause => '暂停';

  @override
  String get scrapeJobResume => '继续';

  @override
  String get scrapeJobCancel => '取消';

  @override
  String get scrapeJobRecheckReview => '重新判定待检查';

  @override
  String get scrapeCategoryMatch => '符合所选类型';

  @override
  String get scrapeCategoryManualKeep => '手动放入保留';

  @override
  String get scrapeCategoryMissingEvidence => '分类资料不足';

  @override
  String get scrapeCategoryReuseSuspected => '疑似重用旧作内容';

  @override
  String get scrapeCategoryEvidenceConflict => '分类证据互相矛盾';

  @override
  String get scrapeCategorySourceUnavailable => '部分分类来源无法查询';

  @override
  String get scrapeCategoryRetrospectiveNotSelected => '属于未选取的回顾或旧作重用类型';

  @override
  String get scrapeCategoryNotSelected => '含未选择的类型';

  @override
  String get scrapeJobRetryFailed => '只重试失败作品';

  @override
  String get scrapeJobEvents => '事件记录';

  @override
  String get scrapeJobDiagnostics => '刮削诊断';

  @override
  String get scrapeJobItems => '作品检查点';

  @override
  String get scrapeJobNoEvents => '尚无事件记录。';

  @override
  String get scrapeJobNoItems => '尚无作品检查点。';

  @override
  String get scrapeJobFilterAll => '全部';

  @override
  String get scrapeJobFilterReview => '待检查';

  @override
  String get scrapeJobFilterKeep => '保留';

  @override
  String get scrapeJobFilterExclude => '排除';

  @override
  String get scrapeJobFilterFailed => '失败';

  @override
  String get scrapeJobNoFilteredItems => '没有符合此筛选条件的检查点。';

  @override
  String get scrapeJobStateReview => '待审核';

  @override
  String get scrapeJobStateQueued => '排队中';

  @override
  String get scrapeJobStateRunning => '执行中';

  @override
  String get scrapeJobStatePaused => '已暂停';

  @override
  String get scrapeJobStateWaiting => '等待验证';

  @override
  String get scrapeJobStateSucceeded => '成功';

  @override
  String get scrapeJobStatePartial => '部分完成';

  @override
  String get scrapeJobStateFailed => '失败';

  @override
  String get scrapeJobStateCancelled => '已取消';

  @override
  String get scrapeJobStateExcluded => '已排除';

  @override
  String scrapeJobCollectionSummary(int raw, int unique, int duplicates) {
    return '取得 $raw 条，去重后 $unique 条，重复 $duplicates 条';
  }

  @override
  String scrapeJobDetailProgress(int current, int total) {
    return '作品详情 $current/$total';
  }

  @override
  String scrapeJobTerminalProgress(
    int processed,
    int total,
    int saved,
    int excluded,
    int failed,
  ) {
    return '已处理 $processed/$total，保存 $saved，排除 $excluded，失败 $failed';
  }

  @override
  String scrapeJobCandidateSummary(int count, int duplicates) {
    return '候选作品 $count，集合重复 $duplicates';
  }

  @override
  String scrapeJobSupplementalEvidence(int current, int total) {
    return '补充证据 $current/$total';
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
    return '已处理 $processed/$total，保留 $keep，待检查 $review，排除 $excluded，失败 $failed';
  }

  @override
  String scrapeJobRulesVersion(String version) {
    return '规则版本：$version';
  }

  @override
  String get settingsDataHealthTitle => '数据健康度';

  @override
  String get settingsScrapeJobsTitle => '刮削任务';

  @override
  String get catalogFc2Lookup => 'FC2 番号查询';

  @override
  String get catalogFc2Number => '输入 FC2 番号';

  @override
  String get catalogInvalidFc2Number => '请输入有效的 FC2 番号。';

  @override
  String get catalogCastSelection => '请选择一位出演者。可从两站各选一条属于同一人的资料。';

  @override
  String get catalogNoCast => '来源没有可确认的出演者。';

  @override
  String catalogSourceIncomplete(String sources) {
    return '查询未完成：$sources';
  }

  @override
  String get catalogImportWorks => '导入出演作品';

  @override
  String get catalogChooseCard => '选择女优卡片';

  @override
  String get catalogSuggestedCard => '符合艺名、别名或已确认的来源';

  @override
  String get catalogNewCard => '创建女优卡片';

  @override
  String get catalogBindingFailed => '无法保存艺人对应。请确认卡片名称，以及该来源是否已绑定。';

  @override
  String get catalogAddProfile => '添加另一站的艺人链接';

  @override
  String get catalogProfileUrl => 'FC2DB 或 FC2CMADB 女优页链接';

  @override
  String get catalogUnidentified => '未识别作品';

  @override
  String get catalogSaveUnidentified => '保存到未识别';

  @override
  String get catalogUnidentifiedSaved => '作品已保存。';

  @override
  String get catalogAssignWork => '归到女优卡';

  @override
  String get catalogConfirmImport => '确认导入';

  @override
  String get catalogRetrySources => '重试来源';

  @override
  String get catalogSave => '保存';

  @override
  String get catalogFc2AgeRequired => 'FC2DB 要求完成年龄确认。';

  @override
  String catalogFc2ConnectionSample(String work, String cover) {
    return '单片：$work · 封面：$cover';
  }

  @override
  String catalogFc2ListStatus(String status) {
    return '作品列表：$status';
  }

  @override
  String get catalogPerverzijaCredit => '数据来源 Perverzija DB';

  @override
  String get catalogFc2ListAvailable => '作品列表可读';

  @override
  String get catalogFc2SampleFailed => '抽查的女优页无法读取';

  @override
  String get catalogFc2SamplePages => '抽查的女优页';

  @override
  String get catalogRetiredSourceJob => 'StashDB 已移除，请从女优卡重新建立刮削任务。';

  @override
  String catalogFc2WorksDenied(int status) {
    return '作品列表被拒绝（$status）';
  }

  @override
  String get webAccessDeniedInstructions => '网站拒绝访问此页面。如果网站提供验证，请先完成，再重新测试。';

  @override
  String get webAccessStillDenied => '目前仍无法读取作品列表，网站可能仍拒绝访问。';

  @override
  String get webAccessRetest => '重新测试';

  @override
  String get webVerificationInstructions => '请在下方完成网站验证，再回到 AVACA 继续。';

  @override
  String get webVerificationContinue => '验证后继续';

  @override
  String get webVerificationIncomplete => '网站尚未接受此会话。请完成验证后重试。';

  @override
  String get catalogJapaneseSources => '日系';

  @override
  String get catalogMissingPerformanceLabels => '请先在女优卡片设置出演标签。';

  @override
  String get catalogNoEnabledSources => '这张女优卡没有适用的已启用作品来源。';

  @override
  String get webVerificationUnavailable => '此设备无法打开内置浏览器，请返回刮削流程。';

  @override
  String get catalogSkipSource => '跳过';

  @override
  String get catalogFc2CheckingPage => '正在检查女优页面…';

  @override
  String get catalogFc2BrowserInstructions => '作品列表加载后，请重新测试，确认后台刮削能否使用此会话。';

  @override
  String get catalogFc2BrowserOnly => '作品列表仅能在内置浏览器读取';

  @override
  String catalogCoverCheck(String result) {
    return '封面：$result';
  }

  @override
  String catalogPortraitCheck(String result) {
    return '女优照片：$result';
  }

  @override
  String get catalogImageDownloadFailed => '图片下载失败';

  @override
  String get catalogCoverMissing => '来源缺少封面';

  @override
  String get catalogFc2SignIn => '登录 FC2CMADB';

  @override
  String get catalogFc2ReturnToProfile => '返回女优页面';

  @override
  String get copyActressName => '复制女优姓名';

  @override
  String get actressNameCopied => '已复制姓名';

  @override
  String get scrapeJobRetryImages => '重试缺少的图片';

  @override
  String get scrapeJobSearchingActress => '正在搜索女优';

  @override
  String scrapeJobSourcePages(String pages, int count) {
    return '第 $pages 页 · $count 个候选';
  }

  @override
  String scrapeJobFoundCandidates(int count) {
    return '已找到 $count 个候选';
  }

  @override
  String get trackingCheckNewWorks => '检查新作';

  @override
  String trackingChecking(int percent, int done, int total) {
    return '检查中 $percent%（$done/$total）';
  }

  @override
  String trackingCheckingActress(
    int percent,
    int done,
    int total,
    String name,
  ) {
    return '检查中 $percent%（$done/$total）· $name';
  }

  @override
  String trackingResumePercent(int percent, int done, int total) {
    return '继续检查 $percent%（$done/$total）';
  }

  @override
  String trackingRateLimitedPercent(int percent, int done, int total) {
    return '来源限流，稍后继续 $percent%（$done/$total）';
  }

  @override
  String trackingFailedPercent(int percent, int done, int total) {
    return '检查中断，继续 $percent%（$done/$total）';
  }

  @override
  String trackingDoneNewWorks(int count) {
    return '新作 $count 部';
  }

  @override
  String get trackingInboxTitle => '新作';

  @override
  String get trackingInboxEmpty => '目前没有新作';

  @override
  String get trackingStartCheck => '开始检查';

  @override
  String get trackingRecheck => '重新检查';

  @override
  String get trackingPause => '暂停';

  @override
  String get trackingResume => '继续';

  @override
  String get trackingCancelCheck => '取消检查';

  @override
  String trackingFoundSoFar(int count) {
    return '已找到 $count 部新作';
  }

  @override
  String get trackingSkippedTitle => '跳过的女优';

  @override
  String get trackingSkipVerification => '需要来源验证';

  @override
  String get trackingSkipNoSource => '没有可用的作品来源';

  @override
  String get trackingSkipScrapeInProgress => '有刮削工作进行中';

  @override
  String get trackingSkipActressRemoved => '已从收藏移除';

  @override
  String get trackingSkipError => '检查失败';

  @override
  String get trackingNote => '轻量检查可能漏掉网站后来补上的旧作；需要完整结果时，仍可对单一女优完整刮削。';

  @override
  String get trackingMarkSeen => '标为已看';

  @override
  String get trackingMarkAllSeen => '全部标为已看';

  @override
  String get trackingDismiss => '忽略';

  @override
  String get trackingClearSeen => '清除已看';

  @override
  String get trackingOpenInbox => '查看新作';

  @override
  String get trackingNotificationTitle => '检查新作中';

  @override
  String get trackingIncludeActress => '新作检查';

  @override
  String trackingExcludedCount(int count) {
    return '已排除 $count 位（同步已关闭）';
  }

  @override
  String trackingItemDiagnostic(
    int seconds,
    int discovered,
    int processed,
    int excluded,
  ) {
    return '$seconds 秒 · 目录 $discovered 部 · 处理 $processed 部（排除 $excluded）';
  }

  @override
  String get duplicateActressesTitle => '疑似重复女优';

  @override
  String get duplicateActressesEmpty => '没有疑似重复的女优';

  @override
  String get duplicateReasonSameName => '名称相同';

  @override
  String get duplicateReasonNameAlias => '名称与别名相同';

  @override
  String get duplicateReasonAlias => '别名相同';

  @override
  String duplicateReasonSharedWorks(int count) {
    return '共同作品 $count 部';
  }

  @override
  String actressWorksCount(int count) {
    return '$count 部作品';
  }

  @override
  String get mergeActresses => '合并';

  @override
  String get mergeActressMenu => '合并女优';

  @override
  String get mergePickOther => '选择要合并的女优';

  @override
  String get mergeChooseSurvivor => '保留哪一张？';

  @override
  String get mergeSummary =>
      '作品、标签、别名会合并，另一张的名字会变成别名。评分与资料以保留方为准，空白处用另一张补；备注两边都有会接在一起。合并后另一张会被删除，无法复原。';

  @override
  String get mergeTrackingDiffers => '两张的新作检查开关不同，合并后以保留方为准。';

  @override
  String get mergeConfirm => '确认合并';

  @override
  String mergeDone(String name) {
    return '已合并到 $name';
  }

  @override
  String get mergeFailed => '合并失败';

  @override
  String get mergeActiveJob => '有刮削工作进行中，先等它结束再合并';

  @override
  String worksSelectedCount(int count) {
    return '已选 $count 部';
  }

  @override
  String get batchStorage => '储存';

  @override
  String batchStorageTitle(int count) {
    return '批次设定储存记录（$count 部）';
  }

  @override
  String get batchUnchanged => '不变';

  @override
  String get batchStorageHint => '只套用你改过的字段，没改的保留每部原本的值。';

  @override
  String batchStorageDone(int count) {
    return '已更新 $count 部作品的储存记录';
  }

  @override
  String get batchStorageFailed => '批次更新失败';

  @override
  String get batchFillMissing => '补抓';

  @override
  String batchFillQueued(int count) {
    return '已排入补抓 $count 部作品';
  }

  @override
  String get batchFillFailed => '补抓排入失败';

  @override
  String get databaseInfoTitle => '数据库';

  @override
  String get databaseSchemaVersion => '结构版本';

  @override
  String get databaseLastSnapshot => '最近升级快照';

  @override
  String get databaseNoSnapshot => '尚无快照';

  @override
  String get databaseMigrationFailed => '上次升级失败，已还原快照';

  @override
  String get batchOptionOn => '有';

  @override
  String get batchOptionOff => '无';

  @override
  String get dataHealthIssueEmpty => '目前没有符合的项目';

  @override
  String get dataHealthMissingReleaseDate => '发行日期';

  @override
  String get dataHealthMissingCardImage => '卡片图片';

  @override
  String get dataHealthMissingDetailImage => '详情图片';

  @override
  String dataHealthMissingFields(String fields) {
    return '缺少：$fields';
  }

  @override
  String dataHealthFillSkipped(int count) {
    return '$count 部未关联女优，已略过';
  }

  @override
  String get scrapeJobWorkNotSaved => '这部作品尚未保存，无法查看详情';
}

/// The translations for Chinese, as used in Taiwan (`zh_TW`).
class AppLocalizationsZhTw extends AppLocalizationsZh {
  AppLocalizationsZhTw() : super('zh_TW');

  @override
  String get addTitle => '新增收藏';

  @override
  String get noPhoto => '尚無照片';

  @override
  String get selectPhoto => '選擇照片';

  @override
  String get removePhoto => '移除照片';

  @override
  String get actressNameRequired => '女優姓名 (必填)';

  @override
  String get saveCard => '儲存卡片';

  @override
  String get avatarImportAndCrop => '匯入裁切';

  @override
  String get avatarCropFromWork => '從作品圖裁切';

  @override
  String get avatarChooseWork => '選擇作品';

  @override
  String get avatarChooseWorkImage => '選擇要裁切的作品圖';

  @override
  String get avatarPortraitImage => '直圖';

  @override
  String get avatarLargeImage => '大圖';

  @override
  String get avatarNoWorksWithImages => '這張女優卡片沒有可用的作品圖片。';

  @override
  String get workActresses => '女優';

  @override
  String get workRuntime => '收錄時間';

  @override
  String get fc2Seller => '販賣者';

  @override
  String get changePhoto => '更換照片';

  @override
  String get deletePhoto => '刪除照片';

  @override
  String get noAttributesSet => '尚未設定屬性';

  @override
  String get bodyInfo => '詳細資料';

  @override
  String get heightCm => '身高';

  @override
  String get pickerYear => '年';

  @override
  String get pickerMonth => '月';

  @override
  String get pickerDay => '日';

  @override
  String get weightKg => '體重 (kg)';

  @override
  String get cup => '罩杯';

  @override
  String get measurements => '三圍';

  @override
  String get privateNotes => '私人筆記';

  @override
  String get noNotes => '尚無筆記';

  @override
  String get confirmDeleteTitle => '確認刪除？';

  @override
  String get deleteWarningWithPhoto => '刪除後將無法復原，連同照片檔案也會被清除。';

  @override
  String get cancel => '取消';

  @override
  String get reload => '重新載入';

  @override
  String get confirmDelete => '確定刪除';

  @override
  String get edit => '編輯';

  @override
  String get delete => '刪除';

  @override
  String get appTitle => 'AVACA';

  @override
  String get search => '搜尋';

  @override
  String get filterAndSort => '篩選與排序';

  @override
  String get filterSection => '篩選';

  @override
  String get sortSection => '排序';

  @override
  String get sortCreatedDesc => '新增時間（新到舊）';

  @override
  String get sortCreatedAsc => '新增時間（舊到新）';

  @override
  String get sortModifiedDesc => '修改時間（新到舊）';

  @override
  String get sortModifiedAsc => '修改時間（舊到新）';

  @override
  String get sortAgeAsc => '年齡（低到高）';

  @override
  String get sortAgeDesc => '年齡（高到低）';

  @override
  String get sortRatingFace => '臉部評價（高到低）';

  @override
  String get sortRatingChest => '胸部評價（高到低）';

  @override
  String get sortRatingBody => '身材評價（高到低）';

  @override
  String get sortRatingCharm => '鏡頭魅力（高到低）';

  @override
  String get sortRatingAverage => '總平均評價（高到低）';

  @override
  String get birthDate => '生日';

  @override
  String get setBirthDate => '設定生日';

  @override
  String get clear => '清除';

  @override
  String get done => '完成';

  @override
  String ageWithBirthDate(int age, String date) {
    return '$age歲  $date';
  }

  @override
  String get add => '新增';

  @override
  String get settings => '設定';

  @override
  String get themeAndAppearance => '主題與外觀';

  @override
  String get interfaceSettings => '介面';

  @override
  String loadFailed(String error) {
    return '載入失敗：$error';
  }

  @override
  String get noData => '尚無資料';

  @override
  String get searchNameHint => '搜尋女優、番號、標題…';

  @override
  String globalSearchActresses(int count) {
    return '女優（$count）';
  }

  @override
  String globalSearchWorks(int count) {
    return '作品（$count）';
  }

  @override
  String get searchNoResults => '找不到符合的女優或作品';

  @override
  String searchShowingFirst(int count) {
    return '只顯示前 $count 筆';
  }

  @override
  String get clearSearch => '清除搜尋';

  @override
  String get applySettings => '套用設定';

  @override
  String get appearance => '外觀';

  @override
  String get appearanceLockedForGlass => '霧面玻璃使用固定深色外觀。';

  @override
  String get followSystem => '跟隨系統';

  @override
  String get lightTheme => '淺色';

  @override
  String get darkTheme => '深色';

  @override
  String get customTheme => '自訂配色';

  @override
  String get visualTheme => '主題';

  @override
  String get visualThemeStandard => '預設';

  @override
  String get visualThemeFrostedGlass => '霧面玻璃';

  @override
  String get motionEffects => '動態效果';

  @override
  String get motionPreviewDisable => '關閉動態效果';

  @override
  String get motionPreviewEnable => '開啟動態效果';

  @override
  String get motionEffectsSystemReduced => '系統已開啟減少動態效果';

  @override
  String get actressLabelBorders => '女優卡標籤色線';

  @override
  String actressLabelColorPickerTitle(String label) {
    return '調整$label標籤色';
  }

  @override
  String get appearanceSaveFailed => '無法儲存外觀設定';

  @override
  String get pureBlackAmoled => '純黑 AMOLED';

  @override
  String get pureBlackOnlyDark => '僅深色模式有效';

  @override
  String get colorSurface => '背景';

  @override
  String get colorSurfaceContainer => '卡片背景';

  @override
  String get colorOnSurface => '主要文字';

  @override
  String get colorOnSurfaceVariant => '次要文字';

  @override
  String get colorPrimary => '互動主色';

  @override
  String get colorOnPrimary => '主色文字';

  @override
  String get colorOutline => '邊框 / 分隔線';

  @override
  String get colorSnackbarBackground => '提示訊息背景';

  @override
  String adjustColorTitle(String colorLabel) {
    return '調整 $colorLabel';
  }

  @override
  String get apply => '套用';

  @override
  String get imageReadFailedUnsupportedFormat => '圖片讀取失敗，可能格式不支援';

  @override
  String get enterName => '請輸入姓名';

  @override
  String get collectionAdded => '收藏成功';

  @override
  String get alreadyInCollection => '已經在收藏庫中';

  @override
  String get dataDeleted => '資料已徹底刪除';

  @override
  String get deleteFailed => '刪除失敗';

  @override
  String get photoCroppedRememberSave => '照片裁切完成，請記得按下儲存！';

  @override
  String get detailSaved => '詳細資料已儲存';

  @override
  String get saveFailedDuplicateName => '儲存失敗，可能是姓名與他人重複';

  @override
  String get dataNotFound => '找不到資料';

  @override
  String get attrCensored => '有碼';

  @override
  String get attrUncensored => '無碼';

  @override
  String get attrWestern => '歐美';

  @override
  String get attrFc2 => 'FC2';

  @override
  String get attrDomestic => '國產';

  @override
  String get filterAll => '全部';

  @override
  String get imageCropLoadErrorTitle => '圖片讀取錯誤';

  @override
  String get close => '關閉';

  @override
  String get imageDecodeFailed => '圖片解碼失敗';

  @override
  String get cropZoom => '放大縮小';

  @override
  String get cropPanX => '左右平移';

  @override
  String get cropPanY => '上下平移';

  @override
  String get confirmCrop => '確定裁切';

  @override
  String get language => '語言';

  @override
  String get worksPageSize => '作品頁大小';

  @override
  String get worksPageSizeSmall => '小';

  @override
  String get worksPageSizeLarge => '大';

  @override
  String get traditionalChineseTaiwan => '繁體中文（台灣）';

  @override
  String get english => '英文';

  @override
  String get simplifiedChinese => '簡體中文';

  @override
  String get japanese => '日文';

  @override
  String get works => '作品';

  @override
  String get relatedActresses => '關聯演員';

  @override
  String get workStorageTitle => '作品儲存記錄';

  @override
  String get workStorageOptions => '儲存項目';

  @override
  String get workStorageCracked => '破解';

  @override
  String get workStorageOriginal => '原檔';

  @override
  String get workStorageSubtitles => '字幕';

  @override
  String get workStorageSaved => '已儲存';

  @override
  String get workStorageNotSaved => '未儲存';

  @override
  String get workStorageQuality => '畫質';

  @override
  String get workStorageFrameRate => '幀率';

  @override
  String get workStorageSave => '儲存';

  @override
  String get workStorageUpdated => '作品儲存記錄已更新';

  @override
  String get workStorageUpdateFailed => '作品儲存記錄更新失敗';

  @override
  String get workStorageFilterStored => '已儲存';

  @override
  String get workStorageFilterNotStored => '未儲存';

  @override
  String get workStorageFilterAll => '全部';

  @override
  String get aliases => '別名';

  @override
  String get manageAliases => '管理別名';

  @override
  String get aliasInputHint => '輸入其他名稱';

  @override
  String get addAlias => '新增別名';

  @override
  String get saveAliases => '儲存別名';

  @override
  String get noAliases => '尚無別名';

  @override
  String get rating => '評價';

  @override
  String get ratingDialogTitle => '女優主觀評價';

  @override
  String get ratingFace => '臉';

  @override
  String get ratingChest => '胸部';

  @override
  String get ratingBody => '身材';

  @override
  String get ratingCharm => '鏡頭魅力';

  @override
  String get ratingAverage => '總平均';

  @override
  String get saveRating => '儲存評價';

  @override
  String get ratingCharmDescription => '評估 AV 氣質與演出表現';

  @override
  String get unrated => '未評';

  @override
  String get ratingSaveFailed => '評價儲存失敗';

  @override
  String get deleteWorks => '刪除作品';

  @override
  String get deleteWorksTitle => '刪除選取的作品？';

  @override
  String get deleteWorksWarning => '選取的作品會從資料庫中全域移除，也會移除其他女優的作品連結。';

  @override
  String worksDeleted(int count) {
    return '已刪除 $count 部作品';
  }

  @override
  String get loadFailedGeneric => '載入失敗';

  @override
  String actressWorksTitle(String actressName) {
    return '$actressName演出的作品';
  }

  @override
  String get searchWorks => '搜尋作品';

  @override
  String get workCodeSearchHint => '輸入番號搜尋...';

  @override
  String get noMatchingWorks => '找不到符合的作品';

  @override
  String get scrapeWorks => '刮削作品';

  @override
  String get scrapeSettings => '刮削設定';

  @override
  String get scrapeExistingData => '已有資料處理方式';

  @override
  String get scrapeUpdateAll => '更新已有資料';

  @override
  String get scrapeWorkCategories => '作品分類';

  @override
  String get scrapeCategoryWhitelist => '收藏分類篩選';

  @override
  String get scrapeCategoryWhitelistDescription =>
      '任一已確認的類型未勾選就排除。全不勾選時停用篩選。無法判定的作品保留為待檢視。';

  @override
  String get scrapeCategorySingle => '單體';

  @override
  String get scrapeCategoryMulti => '多人';

  @override
  String get scrapeCategoryPhoto => '寫真';

  @override
  String get scrapeCategoryRetrospective => '回顧';

  @override
  String get scrapeCategoryVr => 'VR';

  @override
  String get syncActressDetails => '同步詳細資料';

  @override
  String get replaceActressImage => '更換女優頭像';

  @override
  String get scrapeAvatarUnavailable => '找不到可用的女優頭像。';

  @override
  String get scrapeAvatarFailed => '女優頭像替換失敗，已保留原頭像。';

  @override
  String get fillMissingOnly => '二次刮削只補齊缺少的資訊';

  @override
  String get startScrape => '開始刮削';

  @override
  String get noWorks => '尚無作品';

  @override
  String get randomWork => '隨機作品';

  @override
  String get randomWorkScope => '首頁隨機作品';

  @override
  String get randomWorkScopeAll => '全部作品';

  @override
  String get randomWorkScopeSavedOnly => '僅已收藏作品';

  @override
  String get randomWorkNoSavedWorks => '目前沒有已收藏的作品';

  @override
  String get randomWorkScopeSaveFailed => '無法儲存隨機作品設定';

  @override
  String durationMinutes(int minutes) {
    return '$minutes 分鐘';
  }

  @override
  String get studio => '製作商';

  @override
  String get publisher => '發行商';

  @override
  String get series => '系列';

  @override
  String scrapeComplete(int saved, int excluded, int failed) {
    return '刮削完成：儲存 $saved、排除 $excluded、失敗 $failed';
  }

  @override
  String scrapeCancelled(int saved, int excluded, int failed) {
    return '已取消刮削：儲存 $saved、排除 $excluded、失敗 $failed';
  }

  @override
  String get scrapeFailed => '刮削失敗，請稍後再試。';

  @override
  String get scrapePhaseCollecting => '正在取得作品清單';

  @override
  String get scrapePhaseSyncingActress => '正在同步女優資料';

  @override
  String get scrapePhaseFetchingDetails => '正在取得作品詳情';

  @override
  String get scrapePhaseResolvingWorks => '正在整理去重後作品';

  @override
  String get scrapePhaseSavingWorks => '正在儲存作品與下載圖片';

  @override
  String get scrapePhaseCompleted => '刮削完成';

  @override
  String get scrapeSyncingTitle => '刮削中';

  @override
  String get scrapeSyncCompleted => '刮削完成';

  @override
  String get scrapeSyncPartial => '刮削完成，但有部分項目失敗';

  @override
  String get scrapeSyncFailed => '刮削失敗';

  @override
  String get scrapeSyncStopped => '已停止刮削';

  @override
  String get scrapeDetailsSection => '詳細資料';

  @override
  String get scrapeWorksSection => '作品';

  @override
  String get scrapeDownloadSection => '下載';

  @override
  String scrapeCurrentWork(String code) {
    return '目前處理：$code';
  }

  @override
  String get scrapeImagesLabel => '作品圖片';

  @override
  String get scrapeSavedCount => '已儲存';

  @override
  String get scrapeExcludedCount => '排除';

  @override
  String get scrapeFailedCount => '失敗';

  @override
  String get scrapeStatusWaiting => '等待中';

  @override
  String get scrapeStatusSyncing => '刮削中';

  @override
  String get scrapeStatusCompleted => '完成';

  @override
  String get scrapeStatusPartial => '部分完成';

  @override
  String get scrapeStatusFailed => '失敗';

  @override
  String get scrapeStatusCancelled => '已停止';

  @override
  String get scrapeStatusNoNewWorks => '完成，無新增作品';

  @override
  String get scrapeStatusUnavailable => '無法使用';

  @override
  String get scrapeStatusBlocked => '頁面被阻擋';

  @override
  String get scrapeStatusRateLimited => '被限流';

  @override
  String get scrapeStatusTimedOut => '逾時';

  @override
  String get stopScrape => '停止';

  @override
  String scrapeProgressSummary(int saved, int excluded, int failed) {
    return '儲存 $saved、排除 $excluded、失敗 $failed';
  }

  @override
  String scrapeFailedWorksTitle(int count) {
    return '失敗作品（$count）';
  }

  @override
  String scrapeImageFailuresTitle(int count) {
    return '圖片下載失敗（$count）';
  }

  @override
  String get scrapeFailureDetailsUnavailable => '所有來源都無法取得作品詳情';

  @override
  String get scrapeFailureDetailCodeMismatch => '作品詳情番號與作品不一致';

  @override
  String get scrapeFailureInvalidCode => '番號無法正規化';

  @override
  String get scrapeFailurePerformerCountUnavailable => '無法取得演員人數';

  @override
  String get scrapeFailureDatabaseSave => '作品資料儲存失敗';

  @override
  String get scrapeImageFailureCard => '封面圖片';

  @override
  String get scrapeImageFailureDetail => '詳細圖片';

  @override
  String get scrapeImageFailureBoth => '封面與詳細圖片';

  @override
  String get javBusVerificationTitle => 'JavBus 驗證';

  @override
  String get javBusVerificationInstructions =>
      'JavBus 要求手動完成地區成年驗證。請回答所有題目，App 會在同一安全工作階段繼續刮削。';

  @override
  String get javBusVerificationSubmit => '送出驗證';

  @override
  String get settingsDataTransferTitle => '資料匯入與匯出';

  @override
  String get settingsDataManagementTitle => '資料管理';

  @override
  String get settingsDataTransferSubtitle => '以 ZIP 備份或還原演員、作品、詳細資料與圖片。';

  @override
  String get dataTransferExportTitle => '匯出資料';

  @override
  String get dataTransferExportSingleActressImages => '單女優圖';

  @override
  String get dataTransferExportCollection => '完整收藏資料';

  @override
  String get dataTransferExportAllActressImages => '全部女優圖';

  @override
  String get dataTransferNoWorkImages => '沒有可匯出的已儲存作品圖片。';

  @override
  String get dataTransferImportTitle => '匯入資料';

  @override
  String get dataTransferPreparing => '準備資料中…';

  @override
  String get dataTransferDuplicateProgress => '等待重複演員選擇…';

  @override
  String get dataTransferWriting => '寫入資料與圖片中…';

  @override
  String get dataTransferExportSuccess => '匯出完成。';

  @override
  String dataTransferExportSuccessWithSkippedImages(int count) {
    return '匯出完成，略過 $count 張無法使用的圖片。';
  }

  @override
  String get dataTransferImportSuccess => '匯入完成';

  @override
  String get dataTransferDuplicateTitle => '發現重複演員';

  @override
  String get dataTransferDuplicateExplanation =>
      '請比較頭像與作品數，選擇要採用哪一份演員詳細資料。既有作品與關聯會保留。';

  @override
  String get dataTransferKeepExisting => '保留目前資料';

  @override
  String get dataTransferUseImported => '使用匯入資料';

  @override
  String get dataTransferContinue => '繼續';

  @override
  String dataTransferWorkCount(int count) {
    return '作品數：$count';
  }

  @override
  String get dataTransferArchiveTooLarge => 'ZIP 檔案超過可支援的大小。';

  @override
  String get dataTransferUnsafeArchive => 'ZIP 含有不安全的檔案路徑。';

  @override
  String get dataTransferCorruptArchive => 'ZIP 檔案損毀或圖片校驗失敗。';

  @override
  String get dataTransferFileUnreadable => '無法讀取所選檔案。';

  @override
  String get dataTransferActorNameConflict => '匯入演員名稱與其他資料衝突。';

  @override
  String get dataTransferBusy => '已有另一個資料傳輸作業正在進行。';

  @override
  String get dataTransferFailed => '資料傳輸失敗，未變更既有資料。';

  @override
  String get settingsSystemAndAboutTitle => '系統與關於';

  @override
  String get about => '關於';

  @override
  String get github => 'github';

  @override
  String get feedbackSuggestions => '回饋建議';

  @override
  String get scrapeSources => '刮削來源網站';

  @override
  String get scrapeSourceDetailsTitle => '女優詳細資料來源';

  @override
  String get scrapeSourceWorksTitle => '作品來源';

  @override
  String get scrapeCategoryFallbackLabel => '分類備用';

  @override
  String get scrapeCategoryFallbackDescription =>
      '啟用收藏分類篩選且分類證據不足時，也可能按番號向未勾選的來源補查。';

  @override
  String scrapeActressDetailsFallback(String source) {
    return '備用來源：$source';
  }

  @override
  String get scrapePortraitSupplementLabel => '頭像輔助';

  @override
  String get scrapeSourcePriorityHint => '勾選來源並拖曳調整優先順序';

  @override
  String get scrapeSourceAliasTitle => '女優別名來源';

  @override
  String get scrapeSourceJavBus => 'JavBus';

  @override
  String get scrapeSourceAvBase => 'AvBase';

  @override
  String get scrapeSourceAvWiki => 'AV-Wiki';

  @override
  String get scrapeSourceAll => '所有來源（依番號整合並去重複）';

  @override
  String get scrapeSourceSaveFailed => '無法儲存刮削來源設定。';

  @override
  String get scrapeSourceConnectionTitle => '網站連線狀態';

  @override
  String get scrapeSourceRetest => '重新測試連線';

  @override
  String get scrapeSourceTesting => '測試中…';

  @override
  String get scrapeSourceNotTested => '尚未測試';

  @override
  String get scrapeSourceConnected => '連線成功';

  @override
  String get scrapeSourceConnectionFailed => '連線失敗';

  @override
  String get scrapeSourceVerificationRequired => '需要驗證';

  @override
  String get scrapeAliases => '刮削別名';

  @override
  String get scrapeAliasesDescription => '將別名來源找到的名稱寫入女優別名，不包含目前名稱。';

  @override
  String get scrapePartial => '部分來源或作品無法處理。';

  @override
  String get scrapeZeroResults => '找不到新作品。';

  @override
  String get softwareUpdate => '軟體更新';

  @override
  String get currentVersion => '目前版本';

  @override
  String get latestVersion => '最新版本';

  @override
  String get autoCheckUpdates => '自動檢查更新';

  @override
  String get checkForUpdates => '檢查更新';

  @override
  String get checkingForUpdates => '正在檢查更新…';

  @override
  String get downloadingUpdate => '正在下載更新…';

  @override
  String get updateProgressIndicator => '下載進度';

  @override
  String updateDownloadProgress(Object percent, Object received, Object total) {
    return '$percent%（$received / $total）';
  }

  @override
  String updateDownloadProgressUnknownTotal(Object received) {
    return '已下載 $received';
  }

  @override
  String get verifyingUpdate => '正在驗證更新…';

  @override
  String get installingUpdate => '正在啟動安裝…';

  @override
  String get updateAvailable => '有新版本可用';

  @override
  String get upToDate => '目前已是最新版本。';

  @override
  String get updateNow => '立即更新';

  @override
  String get updateLater => '稍後';

  @override
  String get updateUnavailable => '此版本沒有此裝置的更新檔。';

  @override
  String get updateCheckFailed => '檢查更新失敗，請稍後再試。';

  @override
  String get updateFailed => '更新失敗';

  @override
  String get updateDownloadFailed => '更新下載失敗，原有資料未變更。';

  @override
  String get updateIntegrityFailed => '更新檔驗證失敗，已停止更新。';

  @override
  String get updateNotSupported => '此裝置不支援自動更新。';

  @override
  String get updateInstallPermissionRequired => '請先允許 AVACA 安裝未知來源的應用程式。';

  @override
  String get updatePortableFolderNotWritable => 'portable 程式資料夾無法寫入，已停止更新。';

  @override
  String get updateInstallerFailed => '更新程式無法啟動，原有版本仍保留。';

  @override
  String get updateDataPreserved => '使用者資料與設定會保留。';

  @override
  String get prefixRouteRulesTitle => '作品圖片 Prefix 路由規則';

  @override
  String get prefixRouteRulesSubtitle => '查看並管理由實際驗證下載結果學習的圖片 family。';

  @override
  String prefixRouteRuleCount(int count) {
    return '已學習 $count 條 Prefix 規則';
  }

  @override
  String get prefixRouteSearchHint => '搜尋 Prefix';

  @override
  String get prefixRouteNoRules => '尚未學習任何 Prefix 路由規則。';

  @override
  String get prefixRouteNoSearchResults => '沒有符合搜尋條件的 Prefix 規則。';

  @override
  String get prefixRouteBestFamily => '目前優先 family';

  @override
  String get prefixRouteNotAvailable => '無';

  @override
  String get prefixRouteCandidates => '已知候選路由';

  @override
  String prefixRouteSuccessCount(int count) {
    return '成功：$count 次';
  }

  @override
  String prefixRouteFailureCount(int count) {
    return '失敗：$count 次';
  }

  @override
  String prefixRouteLastSuccess(String time) {
    return '最後成功：$time';
  }

  @override
  String prefixRouteLastFailure(String time) {
    return '最後失敗：$time';
  }

  @override
  String get prefixRouteStatusVerified => '已驗證';

  @override
  String get prefixRouteStatusExceptions => '有例外';

  @override
  String get prefixRouteStatusPending => '待重新驗證';

  @override
  String get prefixRouteStatusProbeFailed => '探測失敗';

  @override
  String get prefixRouteManualOverride => '手動指定 route';

  @override
  String get prefixRouteAutomatic => '自動';

  @override
  String get prefixRouteAutomaticDescription => '優先使用已學習候選，必要時再探測目前支援的 family。';

  @override
  String get prefixRouteManualDescription => '會優先嘗試此 family；原有學習統計仍會保留。';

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
  String get prefixRouteExport => '匯出規則';

  @override
  String get prefixRouteImport => '匯入規則';

  @override
  String get prefixRouteExportDialogTitle => '匯出 Prefix 規則';

  @override
  String get prefixRouteExportRulesOnly => '僅規則';

  @override
  String get prefixRouteExportRulesOnlyDescription => '匯出 family，不包含驗證統計。';

  @override
  String get prefixRouteExportWithStatistics => '規則與統計';

  @override
  String get prefixRouteExportWithStatisticsDescription => '包含成功、失敗與時間資料。';

  @override
  String get prefixRouteExportSuccess => 'Prefix 規則已匯出。';

  @override
  String get prefixRouteImportDialogTitle => '匯入 Prefix 規則';

  @override
  String prefixRouteImportPreview(int rules, int conflicts) {
    return '找到 $rules 條規則。手動指定衝突：$conflicts。';
  }

  @override
  String get prefixRouteImportMerge => '合併';

  @override
  String get prefixRouteImportReplace => '取代';

  @override
  String prefixRouteImportSuccess(int count) {
    return '已匯入 $count 條 Prefix 規則。';
  }

  @override
  String get prefixRouteOperationFailed => 'Prefix 路由操作失敗，既有規則未變更。';

  @override
  String get prefixRouteLoadFailed => '無法載入 Prefix 路由規則。';

  @override
  String get prefixRouteClearAutomatic => '清除自動學習';

  @override
  String get prefixRouteClearAutomaticTitle => '清除自動學習？';

  @override
  String get prefixRouteClearAutomaticMessage => '將清除已學習候選與統計；手動指定與已下載圖片會保留。';

  @override
  String get prefixRouteClearAutomaticSuccess => '已清除 Prefix 自動學習資料。';

  @override
  String get prefixRouteReset => '重設此 Prefix 學習';

  @override
  String get prefixRouteResetTitle => '重設此 Prefix 的學習資料？';

  @override
  String get prefixRouteResetMessage => '將清除候選與統計；如果有手動指定 route，會保留。';

  @override
  String get prefixRouteForget => '移除此 Prefix 規則';

  @override
  String get prefixRouteForgetTitle => '移除此 Prefix 規則？';

  @override
  String get prefixRouteForgetMessage =>
      '將移除此 Prefix 的學習資料與手動指定；不會變更已下載圖片或作品資料。';

  @override
  String get workFieldProvenanceTitle => '欄位來源';

  @override
  String get workFieldProvenanceSource => '來源';

  @override
  String get workFieldProvenanceObservedAt => '觀測時間';

  @override
  String get workFieldProvenanceUnknown => '未知來源';

  @override
  String get dataHealthTitle => '資料健康度';

  @override
  String get dataHealthSubtitle => '檢查數量、作品欄位與圖片缺漏、欄位來源、待清理檔案及刮削來源錯誤。';

  @override
  String dataHealthSectionUnavailable(String section) {
    return '此區段無法載入：$section';
  }

  @override
  String get dataHealthRefresh => '重新整理';

  @override
  String get dataHealthActresses => '女優';

  @override
  String get dataHealthWorks => '作品';

  @override
  String get dataHealthStored => '已收藏影片';

  @override
  String get dataHealthNotStored => '未收藏影片';

  @override
  String get dataHealthMetadataIssues => '缺少作品欄位';

  @override
  String get dataHealthMissingImages => '缺少圖片引用';

  @override
  String get dataHealthMissingProvenance => '缺少欄位來源';

  @override
  String get dataHealthPendingDeletions => '待清理檔案';

  @override
  String get dataHealthJobStates => '刮削工作狀態';

  @override
  String get dataHealthSourceErrors => '近 7 日來源錯誤';

  @override
  String get scrapeJobsTitle => '刮削工作';

  @override
  String get scrapeJobsEmpty => '目前沒有刮削工作。';

  @override
  String scrapeJobsSelectedCount(int count) {
    return '已選取 $count 項';
  }

  @override
  String get scrapeJobsDelete => '刪除';

  @override
  String get scrapeJobsDeleteTitle => '刪除選取的刮削工作？';

  @override
  String scrapeJobsDeleteMessage(int count) {
    return '刪除 $count 筆已結束的刮削紀錄？不會刪除作品、女優或設定。';
  }

  @override
  String get scrapeJobsDeleteActive => '進行中的刮削工作不能刪除，請只選取已結束的工作。';

  @override
  String scrapeJobsDeleted(int count) {
    return '已刪除 $count 筆刮削紀錄。';
  }

  @override
  String get scrapeJobsDeleteFailed => '刪除刮削紀錄失敗';

  @override
  String get scrapeJobItemsDeleteTitle => '刪除選取的檢查點作品？';

  @override
  String scrapeJobItemsDeleteMessage(int count) {
    return '刪除 $count 筆檢查點紀錄？只會從這個刮削工作移除（待檢視的也會離開檢視佇列），不會刪除已收藏的作品或女優。';
  }

  @override
  String get scrapeJobItemsDeleteActive => '工作還在進行中，不能刪除檢查點作品。請先暫停或等工作結束。';

  @override
  String scrapeJobItemsDeleted(int count) {
    return '已刪除 $count 筆檢查點紀錄。';
  }

  @override
  String get scrapeJobItemsDeleteFailed => '刪除檢查點紀錄失敗';

  @override
  String get scrapeJobItemsRetain => '保留';

  @override
  String scrapeJobItemsRetained(int count) {
    return '已將 $count 部待檢視作品放入保留。';
  }

  @override
  String get scrapeJobItemsRetainActive => '工作還在進行中，不能變更待檢視作品。請先暫停或等工作結束。';

  @override
  String get scrapeJobItemsRetainFailed => '放入保留失敗';

  @override
  String get scrapeJobActionFailed => '刮削工作操作失敗，請再試一次';

  @override
  String get scrapeJobDetailTitle => '刮削工作詳情';

  @override
  String get scrapeJobPause => '暫停';

  @override
  String get scrapeJobResume => '繼續';

  @override
  String get scrapeJobCancel => '取消';

  @override
  String get scrapeJobRecheckReview => '重新判定待檢視';

  @override
  String get scrapeCategoryMatch => '符合所選類型';

  @override
  String get scrapeCategoryManualKeep => '手動放入保留';

  @override
  String get scrapeCategoryMissingEvidence => '分類資料不足';

  @override
  String get scrapeCategoryReuseSuspected => '疑似重用舊作內容';

  @override
  String get scrapeCategoryEvidenceConflict => '分類證據互相矛盾';

  @override
  String get scrapeCategorySourceUnavailable => '部分分類來源無法查詢';

  @override
  String get scrapeCategoryRetrospectiveNotSelected => '屬於未選取的回顧或舊作重用類型';

  @override
  String get scrapeCategoryNotSelected => '含未選取的類型';

  @override
  String get scrapeJobRetryFailed => '只重試失敗作品';

  @override
  String get scrapeJobEvents => '事件紀錄';

  @override
  String get scrapeJobDiagnostics => '刮削診斷';

  @override
  String get scrapeJobItems => '作品檢查點';

  @override
  String get scrapeJobNoEvents => '尚無事件紀錄。';

  @override
  String get scrapeJobNoItems => '尚無作品檢查點。';

  @override
  String get scrapeJobFilterAll => '全部';

  @override
  String get scrapeJobFilterReview => '待檢視';

  @override
  String get scrapeJobFilterKeep => '保留';

  @override
  String get scrapeJobFilterExclude => '排除';

  @override
  String get scrapeJobFilterFailed => '失敗';

  @override
  String get scrapeJobNoFilteredItems => '沒有符合此篩選條件的檢查點。';

  @override
  String get scrapeJobStateReview => '待檢視';

  @override
  String get scrapeJobStateQueued => '排隊中';

  @override
  String get scrapeJobStateRunning => '執行中';

  @override
  String get scrapeJobStatePaused => '已暫停';

  @override
  String get scrapeJobStateWaiting => '等待驗證';

  @override
  String get scrapeJobStateSucceeded => '成功';

  @override
  String get scrapeJobStatePartial => '部分完成';

  @override
  String get scrapeJobStateFailed => '失敗';

  @override
  String get scrapeJobStateCancelled => '已取消';

  @override
  String get scrapeJobStateExcluded => '已排除';

  @override
  String scrapeJobCollectionSummary(int raw, int unique, int duplicates) {
    return '取得 $raw 筆，去重後 $unique 筆，重複 $duplicates 筆';
  }

  @override
  String scrapeJobDetailProgress(int current, int total) {
    return '作品詳細 $current/$total';
  }

  @override
  String scrapeJobTerminalProgress(
    int processed,
    int total,
    int saved,
    int excluded,
    int failed,
  ) {
    return '已處理 $processed/$total，保存 $saved，排除 $excluded，失敗 $failed';
  }

  @override
  String scrapeJobCandidateSummary(int count, int duplicates) {
    return '候選作品 $count，集合重複 $duplicates';
  }

  @override
  String scrapeJobSupplementalEvidence(int current, int total) {
    return '補充證據 $current/$total';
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
    return '已處理 $processed/$total，保留 $keep，待檢視 $review，排除 $excluded，失敗 $failed';
  }

  @override
  String scrapeJobRulesVersion(String version) {
    return '規則版本：$version';
  }

  @override
  String get settingsDataHealthTitle => '資料健康度';

  @override
  String get settingsScrapeJobsTitle => '刮削工作';

  @override
  String get catalogFc2Lookup => 'FC2 番號查詢';

  @override
  String get catalogFc2Number => '輸入 FC2 番號';

  @override
  String get catalogInvalidFc2Number => '請輸入有效的 FC2 番號。';

  @override
  String get catalogCastSelection => '請選擇一位出演者。可從兩站各選一個屬於同一人的資料。';

  @override
  String get catalogNoCast => '來源沒有可確認的出演者。';

  @override
  String catalogSourceIncomplete(String sources) {
    return '查詢未完成：$sources';
  }

  @override
  String get catalogImportWorks => '匯入出演作品';

  @override
  String get catalogChooseCard => '選擇女優卡片';

  @override
  String get catalogSuggestedCard => '符合藝名、別名或已確認的來源';

  @override
  String get catalogNewCard => '建立女優卡片';

  @override
  String get catalogBindingFailed => '無法儲存藝人對應。請確認卡片名稱，以及該來源是否已綁定。';

  @override
  String get catalogAddProfile => '加入另一站的藝人連結';

  @override
  String get catalogProfileUrl => 'FC2DB 或 FC2CMADB 女優頁連結';

  @override
  String get catalogUnidentified => '未辨識作品';

  @override
  String get catalogSaveUnidentified => '存到未辨識';

  @override
  String get catalogUnidentifiedSaved => '作品已儲存。';

  @override
  String get catalogAssignWork => '歸到女優卡';

  @override
  String get catalogConfirmImport => '確認匯入';

  @override
  String get catalogRetrySources => '重試來源';

  @override
  String get catalogSave => '儲存';

  @override
  String get catalogFc2AgeRequired => 'FC2DB 要求完成年齡確認。';

  @override
  String catalogFc2ConnectionSample(String work, String cover) {
    return '單片：$work · 封面：$cover';
  }

  @override
  String catalogFc2ListStatus(String status) {
    return '作品清單：$status';
  }

  @override
  String get catalogPerverzijaCredit => '資料來源 Perverzija DB';

  @override
  String get catalogFc2ListAvailable => '作品清單可讀';

  @override
  String get catalogFc2SampleFailed => '抽查的女優頁無法讀取';

  @override
  String get catalogFc2SamplePages => '抽查的女優頁';

  @override
  String get catalogRetiredSourceJob => 'StashDB 已移除，請從女優卡重新建立刮削工作。';

  @override
  String catalogFc2WorksDenied(int status) {
    return '作品清單遭拒（$status）';
  }

  @override
  String get webAccessDeniedInstructions => '網站拒絕存取這一頁。如果網站提供驗證，請先完成，再重新測試。';

  @override
  String get webAccessStillDenied => '目前仍無法讀取作品清單，網站可能仍拒絕存取。';

  @override
  String get webAccessRetest => '重新測試';

  @override
  String get webVerificationInstructions => '請在下方完成網站驗證，再回到 AVACA 繼續。';

  @override
  String get webVerificationContinue => '驗證後繼續';

  @override
  String get webVerificationIncomplete => '網站尚未接受這個工作階段。請完成驗證後重試。';

  @override
  String get catalogJapaneseSources => '日系';

  @override
  String get catalogMissingPerformanceLabels => '請先在女優卡片設定出演標籤。';

  @override
  String get catalogNoEnabledSources => '這張女優卡沒有適用的已啟用作品來源。';

  @override
  String get webVerificationUnavailable => '此裝置無法開啟內建瀏覽器，請返回刮削流程。';

  @override
  String get catalogSkipSource => '略過';

  @override
  String get catalogFc2CheckingPage => '正在檢查女優頁…';

  @override
  String get catalogFc2BrowserInstructions => '作品清單載入後，請重新測試，確認背景刮削能否使用此工作階段。';

  @override
  String get catalogFc2BrowserOnly => '作品清單僅能在內建瀏覽器讀取';

  @override
  String catalogCoverCheck(String result) {
    return '封面：$result';
  }

  @override
  String catalogPortraitCheck(String result) {
    return '女優照：$result';
  }

  @override
  String get catalogImageDownloadFailed => '圖片下載失敗';

  @override
  String get catalogCoverMissing => '來源缺少封面';

  @override
  String get catalogFc2SignIn => '登入 FC2CMADB';

  @override
  String get catalogFc2ReturnToProfile => '回到女優頁';

  @override
  String get copyActressName => '複製女優姓名';

  @override
  String get actressNameCopied => '已複製姓名';

  @override
  String get scrapeJobRetryImages => '重試缺少的圖片';

  @override
  String get scrapeJobSearchingActress => '正在搜尋女優';

  @override
  String scrapeJobSourcePages(String pages, int count) {
    return '第 $pages 頁 · $count 個候選';
  }

  @override
  String scrapeJobFoundCandidates(int count) {
    return '已找到 $count 個候選';
  }

  @override
  String get trackingCheckNewWorks => '檢查新作';

  @override
  String trackingChecking(int percent, int done, int total) {
    return '檢查中 $percent%（$done/$total）';
  }

  @override
  String trackingCheckingActress(
    int percent,
    int done,
    int total,
    String name,
  ) {
    return '檢查中 $percent%（$done/$total）· $name';
  }

  @override
  String trackingResumePercent(int percent, int done, int total) {
    return '繼續檢查 $percent%（$done/$total）';
  }

  @override
  String trackingRateLimitedPercent(int percent, int done, int total) {
    return '來源限流，稍後繼續 $percent%（$done/$total）';
  }

  @override
  String trackingFailedPercent(int percent, int done, int total) {
    return '檢查中斷，繼續 $percent%（$done/$total）';
  }

  @override
  String trackingDoneNewWorks(int count) {
    return '新作 $count 部';
  }

  @override
  String get trackingInboxTitle => '新作';

  @override
  String get trackingInboxEmpty => '目前沒有新作';

  @override
  String get trackingStartCheck => '開始檢查';

  @override
  String get trackingRecheck => '重新檢查';

  @override
  String get trackingPause => '暫停';

  @override
  String get trackingResume => '繼續';

  @override
  String get trackingCancelCheck => '取消檢查';

  @override
  String trackingFoundSoFar(int count) {
    return '已找到 $count 部新作';
  }

  @override
  String get trackingSkippedTitle => '跳過的女優';

  @override
  String get trackingSkipVerification => '需要來源驗證';

  @override
  String get trackingSkipNoSource => '沒有可用的作品來源';

  @override
  String get trackingSkipScrapeInProgress => '有刮削工作進行中';

  @override
  String get trackingSkipActressRemoved => '已從收藏移除';

  @override
  String get trackingSkipError => '檢查失敗';

  @override
  String get trackingNote => '輕量檢查可能漏掉網站後來補上的舊作；需要完整結果時，仍可對單一女優完整刮削。';

  @override
  String get trackingMarkSeen => '標為已看';

  @override
  String get trackingMarkAllSeen => '全部標為已看';

  @override
  String get trackingDismiss => '忽略';

  @override
  String get trackingClearSeen => '清除已看';

  @override
  String get trackingOpenInbox => '查看新作';

  @override
  String get trackingNotificationTitle => '檢查新作中';

  @override
  String get trackingIncludeActress => '新作檢查';

  @override
  String trackingExcludedCount(int count) {
    return '已排除 $count 位（同步已關閉）';
  }

  @override
  String trackingItemDiagnostic(
    int seconds,
    int discovered,
    int processed,
    int excluded,
  ) {
    return '$seconds 秒 · 目錄 $discovered 部 · 處理 $processed 部（排除 $excluded）';
  }

  @override
  String get duplicateActressesTitle => '疑似重複女優';

  @override
  String get duplicateActressesEmpty => '沒有疑似重複的女優';

  @override
  String get duplicateReasonSameName => '名稱相同';

  @override
  String get duplicateReasonNameAlias => '名稱與別名相同';

  @override
  String get duplicateReasonAlias => '別名相同';

  @override
  String duplicateReasonSharedWorks(int count) {
    return '共同作品 $count 部';
  }

  @override
  String actressWorksCount(int count) {
    return '$count 部作品';
  }

  @override
  String get mergeActresses => '合併';

  @override
  String get mergeActressMenu => '合併女優';

  @override
  String get mergePickOther => '選擇要合併的女優';

  @override
  String get mergeChooseSurvivor => '保留哪一張？';

  @override
  String get mergeSummary =>
      '作品、標籤、別名會合併，另一張的名字會變成別名。評分與資料以保留方為準，空白處用另一張補；備註兩邊都有會接在一起。合併後另一張會被刪除，無法復原。';

  @override
  String get mergeTrackingDiffers => '兩張的新作檢查開關不同，合併後以保留方為準。';

  @override
  String get mergeConfirm => '確認合併';

  @override
  String mergeDone(String name) {
    return '已合併到 $name';
  }

  @override
  String get mergeFailed => '合併失敗';

  @override
  String get mergeActiveJob => '有刮削工作進行中，先等它結束再合併';

  @override
  String worksSelectedCount(int count) {
    return '已選 $count 部';
  }

  @override
  String get batchStorage => '儲存';

  @override
  String batchStorageTitle(int count) {
    return '批次設定儲存記錄（$count 部）';
  }

  @override
  String get batchUnchanged => '不變';

  @override
  String get batchStorageHint => '只套用你改過的欄位，沒改的保留每部原本的值。';

  @override
  String batchStorageDone(int count) {
    return '已更新 $count 部作品的儲存記錄';
  }

  @override
  String get batchStorageFailed => '批次更新失敗';

  @override
  String get batchFillMissing => '補抓';

  @override
  String batchFillQueued(int count) {
    return '已排入補抓 $count 部作品';
  }

  @override
  String get batchFillFailed => '補抓排入失敗';

  @override
  String get databaseInfoTitle => '資料庫';

  @override
  String get databaseSchemaVersion => '結構版本';

  @override
  String get databaseLastSnapshot => '最近升級快照';

  @override
  String get databaseNoSnapshot => '尚無快照';

  @override
  String get databaseMigrationFailed => '上次升級失敗，已還原快照';

  @override
  String get batchOptionOn => '有';

  @override
  String get batchOptionOff => '無';

  @override
  String get dataHealthIssueEmpty => '目前沒有符合的項目';

  @override
  String get dataHealthMissingReleaseDate => '發行日期';

  @override
  String get dataHealthMissingCardImage => '卡片圖片';

  @override
  String get dataHealthMissingDetailImage => '詳情圖片';

  @override
  String dataHealthMissingFields(String fields) {
    return '缺少：$fields';
  }

  @override
  String dataHealthFillSkipped(int count) {
    return '$count 部未連結女優，已略過';
  }

  @override
  String get scrapeJobWorkNotSaved => '這部作品尚未儲存，無法查看詳情';
}
