import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('zh', 'TW'),
    Locale('zh', 'CN'),
    Locale('ja', 'JP'),
    Locale('en'),
    Locale('ja'),
    Locale('zh'),
  ];

  /// No description provided for @addTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'新增收藏'**
  String get addTitle;

  /// No description provided for @noPhoto.
  ///
  /// In zh_TW, this message translates to:
  /// **'尚無照片'**
  String get noPhoto;

  /// No description provided for @selectPhoto.
  ///
  /// In zh_TW, this message translates to:
  /// **'選擇照片'**
  String get selectPhoto;

  /// No description provided for @removePhoto.
  ///
  /// In zh_TW, this message translates to:
  /// **'移除照片'**
  String get removePhoto;

  /// No description provided for @actressNameRequired.
  ///
  /// In zh_TW, this message translates to:
  /// **'女優姓名 (必填)'**
  String get actressNameRequired;

  /// No description provided for @saveCard.
  ///
  /// In zh_TW, this message translates to:
  /// **'儲存卡片'**
  String get saveCard;

  /// No description provided for @avatarImportAndCrop.
  ///
  /// In zh_TW, this message translates to:
  /// **'匯入裁切'**
  String get avatarImportAndCrop;

  /// No description provided for @avatarCropFromWork.
  ///
  /// In zh_TW, this message translates to:
  /// **'從作品圖裁切'**
  String get avatarCropFromWork;

  /// No description provided for @avatarChooseWork.
  ///
  /// In zh_TW, this message translates to:
  /// **'選擇作品'**
  String get avatarChooseWork;

  /// No description provided for @avatarChooseWorkImage.
  ///
  /// In zh_TW, this message translates to:
  /// **'選擇要裁切的作品圖'**
  String get avatarChooseWorkImage;

  /// No description provided for @avatarPortraitImage.
  ///
  /// In zh_TW, this message translates to:
  /// **'直圖'**
  String get avatarPortraitImage;

  /// No description provided for @avatarLargeImage.
  ///
  /// In zh_TW, this message translates to:
  /// **'大圖'**
  String get avatarLargeImage;

  /// No description provided for @avatarNoWorksWithImages.
  ///
  /// In zh_TW, this message translates to:
  /// **'這張女優卡片沒有可用的作品圖片。'**
  String get avatarNoWorksWithImages;

  /// No description provided for @workActresses.
  ///
  /// In zh_TW, this message translates to:
  /// **'女優'**
  String get workActresses;

  /// No description provided for @workRuntime.
  ///
  /// In zh_TW, this message translates to:
  /// **'收錄時間'**
  String get workRuntime;

  /// No description provided for @fc2Seller.
  ///
  /// In zh_TW, this message translates to:
  /// **'販賣者'**
  String get fc2Seller;

  /// No description provided for @changePhoto.
  ///
  /// In zh_TW, this message translates to:
  /// **'更換照片'**
  String get changePhoto;

  /// No description provided for @deletePhoto.
  ///
  /// In zh_TW, this message translates to:
  /// **'刪除照片'**
  String get deletePhoto;

  /// No description provided for @noAttributesSet.
  ///
  /// In zh_TW, this message translates to:
  /// **'尚未設定屬性'**
  String get noAttributesSet;

  /// No description provided for @bodyInfo.
  ///
  /// In zh_TW, this message translates to:
  /// **'詳細資料'**
  String get bodyInfo;

  /// No description provided for @heightCm.
  ///
  /// In zh_TW, this message translates to:
  /// **'身高'**
  String get heightCm;

  /// No description provided for @pickerYear.
  ///
  /// In zh_TW, this message translates to:
  /// **'年'**
  String get pickerYear;

  /// No description provided for @pickerMonth.
  ///
  /// In zh_TW, this message translates to:
  /// **'月'**
  String get pickerMonth;

  /// No description provided for @pickerDay.
  ///
  /// In zh_TW, this message translates to:
  /// **'日'**
  String get pickerDay;

  /// No description provided for @weightKg.
  ///
  /// In zh_TW, this message translates to:
  /// **'體重 (kg)'**
  String get weightKg;

  /// No description provided for @cup.
  ///
  /// In zh_TW, this message translates to:
  /// **'罩杯'**
  String get cup;

  /// No description provided for @measurements.
  ///
  /// In zh_TW, this message translates to:
  /// **'三圍'**
  String get measurements;

  /// No description provided for @privateNotes.
  ///
  /// In zh_TW, this message translates to:
  /// **'私人筆記'**
  String get privateNotes;

  /// No description provided for @noNotes.
  ///
  /// In zh_TW, this message translates to:
  /// **'尚無筆記'**
  String get noNotes;

  /// No description provided for @confirmDeleteTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'確認刪除？'**
  String get confirmDeleteTitle;

  /// No description provided for @deleteWarningWithPhoto.
  ///
  /// In zh_TW, this message translates to:
  /// **'刪除後將無法復原，連同照片檔案也會被清除。'**
  String get deleteWarningWithPhoto;

  /// No description provided for @cancel.
  ///
  /// In zh_TW, this message translates to:
  /// **'取消'**
  String get cancel;

  /// No description provided for @reload.
  ///
  /// In zh_TW, this message translates to:
  /// **'重新載入'**
  String get reload;

  /// No description provided for @confirmDelete.
  ///
  /// In zh_TW, this message translates to:
  /// **'確定刪除'**
  String get confirmDelete;

  /// No description provided for @edit.
  ///
  /// In zh_TW, this message translates to:
  /// **'編輯'**
  String get edit;

  /// No description provided for @delete.
  ///
  /// In zh_TW, this message translates to:
  /// **'刪除'**
  String get delete;

  /// No description provided for @appTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'AVACA'**
  String get appTitle;

  /// No description provided for @search.
  ///
  /// In zh_TW, this message translates to:
  /// **'搜尋'**
  String get search;

  /// No description provided for @filterAndSort.
  ///
  /// In zh_TW, this message translates to:
  /// **'篩選與排序'**
  String get filterAndSort;

  /// No description provided for @filterSection.
  ///
  /// In zh_TW, this message translates to:
  /// **'篩選'**
  String get filterSection;

  /// No description provided for @sortSection.
  ///
  /// In zh_TW, this message translates to:
  /// **'排序'**
  String get sortSection;

  /// No description provided for @sortCreatedDesc.
  ///
  /// In zh_TW, this message translates to:
  /// **'新增時間（新到舊）'**
  String get sortCreatedDesc;

  /// No description provided for @sortCreatedAsc.
  ///
  /// In zh_TW, this message translates to:
  /// **'新增時間（舊到新）'**
  String get sortCreatedAsc;

  /// No description provided for @sortModifiedDesc.
  ///
  /// In zh_TW, this message translates to:
  /// **'修改時間（新到舊）'**
  String get sortModifiedDesc;

  /// No description provided for @sortModifiedAsc.
  ///
  /// In zh_TW, this message translates to:
  /// **'修改時間（舊到新）'**
  String get sortModifiedAsc;

  /// No description provided for @sortAgeAsc.
  ///
  /// In zh_TW, this message translates to:
  /// **'年齡（低到高）'**
  String get sortAgeAsc;

  /// No description provided for @sortAgeDesc.
  ///
  /// In zh_TW, this message translates to:
  /// **'年齡（高到低）'**
  String get sortAgeDesc;

  /// No description provided for @sortRatingFace.
  ///
  /// In zh_TW, this message translates to:
  /// **'臉部評價（高到低）'**
  String get sortRatingFace;

  /// No description provided for @sortRatingChest.
  ///
  /// In zh_TW, this message translates to:
  /// **'胸部評價（高到低）'**
  String get sortRatingChest;

  /// No description provided for @sortRatingBody.
  ///
  /// In zh_TW, this message translates to:
  /// **'身材評價（高到低）'**
  String get sortRatingBody;

  /// No description provided for @sortRatingCharm.
  ///
  /// In zh_TW, this message translates to:
  /// **'鏡頭魅力（高到低）'**
  String get sortRatingCharm;

  /// No description provided for @sortRatingAverage.
  ///
  /// In zh_TW, this message translates to:
  /// **'總平均評價（高到低）'**
  String get sortRatingAverage;

  /// No description provided for @birthDate.
  ///
  /// In zh_TW, this message translates to:
  /// **'生日'**
  String get birthDate;

  /// No description provided for @setBirthDate.
  ///
  /// In zh_TW, this message translates to:
  /// **'設定生日'**
  String get setBirthDate;

  /// No description provided for @clear.
  ///
  /// In zh_TW, this message translates to:
  /// **'清除'**
  String get clear;

  /// No description provided for @done.
  ///
  /// In zh_TW, this message translates to:
  /// **'完成'**
  String get done;

  /// No description provided for @ageWithBirthDate.
  ///
  /// In zh_TW, this message translates to:
  /// **'{age}歲  {date}'**
  String ageWithBirthDate(int age, String date);

  /// No description provided for @add.
  ///
  /// In zh_TW, this message translates to:
  /// **'新增'**
  String get add;

  /// No description provided for @settings.
  ///
  /// In zh_TW, this message translates to:
  /// **'設定'**
  String get settings;

  /// No description provided for @themeAndAppearance.
  ///
  /// In zh_TW, this message translates to:
  /// **'主題與外觀'**
  String get themeAndAppearance;

  /// No description provided for @interfaceSettings.
  ///
  /// In zh_TW, this message translates to:
  /// **'介面'**
  String get interfaceSettings;

  /// No description provided for @loadFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'載入失敗：{error}'**
  String loadFailed(String error);

  /// No description provided for @noData.
  ///
  /// In zh_TW, this message translates to:
  /// **'尚無資料'**
  String get noData;

  /// No description provided for @searchNameHint.
  ///
  /// In zh_TW, this message translates to:
  /// **'搜尋女優、番號、標題…'**
  String get searchNameHint;

  /// No description provided for @globalSearchActresses.
  ///
  /// In zh_TW, this message translates to:
  /// **'女優（{count}）'**
  String globalSearchActresses(int count);

  /// No description provided for @globalSearchWorks.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品（{count}）'**
  String globalSearchWorks(int count);

  /// No description provided for @searchNoResults.
  ///
  /// In zh_TW, this message translates to:
  /// **'找不到符合的女優或作品'**
  String get searchNoResults;

  /// No description provided for @searchShowingFirst.
  ///
  /// In zh_TW, this message translates to:
  /// **'只顯示前 {count} 筆'**
  String searchShowingFirst(int count);

  /// No description provided for @clearSearch.
  ///
  /// In zh_TW, this message translates to:
  /// **'清除搜尋'**
  String get clearSearch;

  /// No description provided for @applySettings.
  ///
  /// In zh_TW, this message translates to:
  /// **'套用設定'**
  String get applySettings;

  /// No description provided for @appearance.
  ///
  /// In zh_TW, this message translates to:
  /// **'外觀'**
  String get appearance;

  /// No description provided for @appearanceLockedForGlass.
  ///
  /// In zh_TW, this message translates to:
  /// **'霧面玻璃使用固定深色外觀。'**
  String get appearanceLockedForGlass;

  /// No description provided for @followSystem.
  ///
  /// In zh_TW, this message translates to:
  /// **'跟隨系統'**
  String get followSystem;

  /// No description provided for @lightTheme.
  ///
  /// In zh_TW, this message translates to:
  /// **'淺色'**
  String get lightTheme;

  /// No description provided for @darkTheme.
  ///
  /// In zh_TW, this message translates to:
  /// **'深色'**
  String get darkTheme;

  /// No description provided for @customTheme.
  ///
  /// In zh_TW, this message translates to:
  /// **'自訂配色'**
  String get customTheme;

  /// No description provided for @visualTheme.
  ///
  /// In zh_TW, this message translates to:
  /// **'主題'**
  String get visualTheme;

  /// No description provided for @visualThemeStandard.
  ///
  /// In zh_TW, this message translates to:
  /// **'預設'**
  String get visualThemeStandard;

  /// No description provided for @visualThemeFrostedGlass.
  ///
  /// In zh_TW, this message translates to:
  /// **'霧面玻璃'**
  String get visualThemeFrostedGlass;

  /// No description provided for @motionEffects.
  ///
  /// In zh_TW, this message translates to:
  /// **'動態效果'**
  String get motionEffects;

  /// No description provided for @motionPreviewDisable.
  ///
  /// In zh_TW, this message translates to:
  /// **'關閉動態效果'**
  String get motionPreviewDisable;

  /// No description provided for @motionPreviewEnable.
  ///
  /// In zh_TW, this message translates to:
  /// **'開啟動態效果'**
  String get motionPreviewEnable;

  /// No description provided for @motionEffectsSystemReduced.
  ///
  /// In zh_TW, this message translates to:
  /// **'系統已開啟減少動態效果'**
  String get motionEffectsSystemReduced;

  /// No description provided for @actressLabelBorders.
  ///
  /// In zh_TW, this message translates to:
  /// **'女優卡標籤色線'**
  String get actressLabelBorders;

  /// No description provided for @actressLabelColorPickerTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'調整{label}標籤色'**
  String actressLabelColorPickerTitle(String label);

  /// No description provided for @appearanceSaveFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'無法儲存外觀設定'**
  String get appearanceSaveFailed;

  /// No description provided for @pureBlackAmoled.
  ///
  /// In zh_TW, this message translates to:
  /// **'純黑 AMOLED'**
  String get pureBlackAmoled;

  /// No description provided for @pureBlackOnlyDark.
  ///
  /// In zh_TW, this message translates to:
  /// **'僅深色模式有效'**
  String get pureBlackOnlyDark;

  /// No description provided for @colorSurface.
  ///
  /// In zh_TW, this message translates to:
  /// **'背景'**
  String get colorSurface;

  /// No description provided for @colorSurfaceContainer.
  ///
  /// In zh_TW, this message translates to:
  /// **'卡片背景'**
  String get colorSurfaceContainer;

  /// No description provided for @colorOnSurface.
  ///
  /// In zh_TW, this message translates to:
  /// **'主要文字'**
  String get colorOnSurface;

  /// No description provided for @colorOnSurfaceVariant.
  ///
  /// In zh_TW, this message translates to:
  /// **'次要文字'**
  String get colorOnSurfaceVariant;

  /// No description provided for @colorPrimary.
  ///
  /// In zh_TW, this message translates to:
  /// **'互動主色'**
  String get colorPrimary;

  /// No description provided for @colorOnPrimary.
  ///
  /// In zh_TW, this message translates to:
  /// **'主色文字'**
  String get colorOnPrimary;

  /// No description provided for @colorOutline.
  ///
  /// In zh_TW, this message translates to:
  /// **'邊框 / 分隔線'**
  String get colorOutline;

  /// No description provided for @colorSnackbarBackground.
  ///
  /// In zh_TW, this message translates to:
  /// **'提示訊息背景'**
  String get colorSnackbarBackground;

  /// No description provided for @adjustColorTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'調整 {colorLabel}'**
  String adjustColorTitle(String colorLabel);

  /// No description provided for @apply.
  ///
  /// In zh_TW, this message translates to:
  /// **'套用'**
  String get apply;

  /// No description provided for @imageReadFailedUnsupportedFormat.
  ///
  /// In zh_TW, this message translates to:
  /// **'圖片讀取失敗，可能格式不支援'**
  String get imageReadFailedUnsupportedFormat;

  /// No description provided for @enterName.
  ///
  /// In zh_TW, this message translates to:
  /// **'請輸入姓名'**
  String get enterName;

  /// No description provided for @collectionAdded.
  ///
  /// In zh_TW, this message translates to:
  /// **'收藏成功'**
  String get collectionAdded;

  /// No description provided for @alreadyInCollection.
  ///
  /// In zh_TW, this message translates to:
  /// **'已經在收藏庫中'**
  String get alreadyInCollection;

  /// No description provided for @dataDeleted.
  ///
  /// In zh_TW, this message translates to:
  /// **'資料已徹底刪除'**
  String get dataDeleted;

  /// No description provided for @deleteFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'刪除失敗'**
  String get deleteFailed;

  /// No description provided for @photoCroppedRememberSave.
  ///
  /// In zh_TW, this message translates to:
  /// **'照片裁切完成，請記得按下儲存！'**
  String get photoCroppedRememberSave;

  /// No description provided for @detailSaved.
  ///
  /// In zh_TW, this message translates to:
  /// **'詳細資料已儲存'**
  String get detailSaved;

  /// No description provided for @saveFailedDuplicateName.
  ///
  /// In zh_TW, this message translates to:
  /// **'儲存失敗，可能是姓名與他人重複'**
  String get saveFailedDuplicateName;

  /// No description provided for @dataNotFound.
  ///
  /// In zh_TW, this message translates to:
  /// **'找不到資料'**
  String get dataNotFound;

  /// No description provided for @attrCensored.
  ///
  /// In zh_TW, this message translates to:
  /// **'有碼'**
  String get attrCensored;

  /// No description provided for @attrUncensored.
  ///
  /// In zh_TW, this message translates to:
  /// **'無碼'**
  String get attrUncensored;

  /// No description provided for @attrWestern.
  ///
  /// In zh_TW, this message translates to:
  /// **'歐美'**
  String get attrWestern;

  /// No description provided for @attrFc2.
  ///
  /// In zh_TW, this message translates to:
  /// **'FC2'**
  String get attrFc2;

  /// No description provided for @attrDomestic.
  ///
  /// In zh_TW, this message translates to:
  /// **'國產'**
  String get attrDomestic;

  /// No description provided for @filterAll.
  ///
  /// In zh_TW, this message translates to:
  /// **'全部'**
  String get filterAll;

  /// No description provided for @imageCropLoadErrorTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'圖片讀取錯誤'**
  String get imageCropLoadErrorTitle;

  /// No description provided for @close.
  ///
  /// In zh_TW, this message translates to:
  /// **'關閉'**
  String get close;

  /// No description provided for @imageDecodeFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'圖片解碼失敗'**
  String get imageDecodeFailed;

  /// No description provided for @cropZoom.
  ///
  /// In zh_TW, this message translates to:
  /// **'放大縮小'**
  String get cropZoom;

  /// No description provided for @cropPanX.
  ///
  /// In zh_TW, this message translates to:
  /// **'左右平移'**
  String get cropPanX;

  /// No description provided for @cropPanY.
  ///
  /// In zh_TW, this message translates to:
  /// **'上下平移'**
  String get cropPanY;

  /// No description provided for @confirmCrop.
  ///
  /// In zh_TW, this message translates to:
  /// **'確定裁切'**
  String get confirmCrop;

  /// No description provided for @language.
  ///
  /// In zh_TW, this message translates to:
  /// **'語言'**
  String get language;

  /// No description provided for @worksPageSize.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品頁大小'**
  String get worksPageSize;

  /// No description provided for @worksPageSizeSmall.
  ///
  /// In zh_TW, this message translates to:
  /// **'小'**
  String get worksPageSizeSmall;

  /// No description provided for @worksPageSizeLarge.
  ///
  /// In zh_TW, this message translates to:
  /// **'大'**
  String get worksPageSizeLarge;

  /// No description provided for @traditionalChineseTaiwan.
  ///
  /// In zh_TW, this message translates to:
  /// **'繁體中文（台灣）'**
  String get traditionalChineseTaiwan;

  /// No description provided for @english.
  ///
  /// In zh_TW, this message translates to:
  /// **'英文'**
  String get english;

  /// No description provided for @simplifiedChinese.
  ///
  /// In zh_TW, this message translates to:
  /// **'簡體中文'**
  String get simplifiedChinese;

  /// No description provided for @japanese.
  ///
  /// In zh_TW, this message translates to:
  /// **'日文'**
  String get japanese;

  /// No description provided for @works.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品'**
  String get works;

  /// No description provided for @relatedActresses.
  ///
  /// In zh_TW, this message translates to:
  /// **'關聯演員'**
  String get relatedActresses;

  /// No description provided for @workStorageTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品儲存記錄'**
  String get workStorageTitle;

  /// No description provided for @workStorageOptions.
  ///
  /// In zh_TW, this message translates to:
  /// **'儲存項目'**
  String get workStorageOptions;

  /// No description provided for @workStorageCracked.
  ///
  /// In zh_TW, this message translates to:
  /// **'破解'**
  String get workStorageCracked;

  /// No description provided for @workStorageOriginal.
  ///
  /// In zh_TW, this message translates to:
  /// **'原檔'**
  String get workStorageOriginal;

  /// No description provided for @workStorageSubtitles.
  ///
  /// In zh_TW, this message translates to:
  /// **'字幕'**
  String get workStorageSubtitles;

  /// No description provided for @workStorageSaved.
  ///
  /// In zh_TW, this message translates to:
  /// **'已儲存'**
  String get workStorageSaved;

  /// No description provided for @workStorageNotSaved.
  ///
  /// In zh_TW, this message translates to:
  /// **'未儲存'**
  String get workStorageNotSaved;

  /// No description provided for @workStorageQuality.
  ///
  /// In zh_TW, this message translates to:
  /// **'畫質'**
  String get workStorageQuality;

  /// No description provided for @workStorageFrameRate.
  ///
  /// In zh_TW, this message translates to:
  /// **'幀率'**
  String get workStorageFrameRate;

  /// No description provided for @workStorageSave.
  ///
  /// In zh_TW, this message translates to:
  /// **'儲存'**
  String get workStorageSave;

  /// No description provided for @workStorageUpdated.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品儲存記錄已更新'**
  String get workStorageUpdated;

  /// No description provided for @workStorageUpdateFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品儲存記錄更新失敗'**
  String get workStorageUpdateFailed;

  /// No description provided for @workStorageFilterStored.
  ///
  /// In zh_TW, this message translates to:
  /// **'已儲存'**
  String get workStorageFilterStored;

  /// No description provided for @workStorageFilterNotStored.
  ///
  /// In zh_TW, this message translates to:
  /// **'未儲存'**
  String get workStorageFilterNotStored;

  /// No description provided for @workStorageFilterAll.
  ///
  /// In zh_TW, this message translates to:
  /// **'全部'**
  String get workStorageFilterAll;

  /// No description provided for @aliases.
  ///
  /// In zh_TW, this message translates to:
  /// **'別名'**
  String get aliases;

  /// No description provided for @manageAliases.
  ///
  /// In zh_TW, this message translates to:
  /// **'管理別名'**
  String get manageAliases;

  /// No description provided for @aliasInputHint.
  ///
  /// In zh_TW, this message translates to:
  /// **'輸入其他名稱'**
  String get aliasInputHint;

  /// No description provided for @addAlias.
  ///
  /// In zh_TW, this message translates to:
  /// **'新增別名'**
  String get addAlias;

  /// No description provided for @saveAliases.
  ///
  /// In zh_TW, this message translates to:
  /// **'儲存別名'**
  String get saveAliases;

  /// No description provided for @noAliases.
  ///
  /// In zh_TW, this message translates to:
  /// **'尚無別名'**
  String get noAliases;

  /// No description provided for @rating.
  ///
  /// In zh_TW, this message translates to:
  /// **'評價'**
  String get rating;

  /// No description provided for @ratingDialogTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'女優主觀評價'**
  String get ratingDialogTitle;

  /// No description provided for @ratingFace.
  ///
  /// In zh_TW, this message translates to:
  /// **'臉'**
  String get ratingFace;

  /// No description provided for @ratingChest.
  ///
  /// In zh_TW, this message translates to:
  /// **'胸部'**
  String get ratingChest;

  /// No description provided for @ratingBody.
  ///
  /// In zh_TW, this message translates to:
  /// **'身材'**
  String get ratingBody;

  /// No description provided for @ratingCharm.
  ///
  /// In zh_TW, this message translates to:
  /// **'鏡頭魅力'**
  String get ratingCharm;

  /// No description provided for @ratingAverage.
  ///
  /// In zh_TW, this message translates to:
  /// **'總平均'**
  String get ratingAverage;

  /// No description provided for @saveRating.
  ///
  /// In zh_TW, this message translates to:
  /// **'儲存評價'**
  String get saveRating;

  /// No description provided for @ratingCharmDescription.
  ///
  /// In zh_TW, this message translates to:
  /// **'評估 AV 氣質與演出表現'**
  String get ratingCharmDescription;

  /// No description provided for @unrated.
  ///
  /// In zh_TW, this message translates to:
  /// **'未評'**
  String get unrated;

  /// No description provided for @ratingSaveFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'評價儲存失敗'**
  String get ratingSaveFailed;

  /// No description provided for @deleteWorks.
  ///
  /// In zh_TW, this message translates to:
  /// **'刪除作品'**
  String get deleteWorks;

  /// No description provided for @deleteWorksTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'刪除選取的作品？'**
  String get deleteWorksTitle;

  /// No description provided for @deleteWorksWarning.
  ///
  /// In zh_TW, this message translates to:
  /// **'選取的作品會從資料庫中全域移除，也會移除其他女優的作品連結。'**
  String get deleteWorksWarning;

  /// No description provided for @worksDeleted.
  ///
  /// In zh_TW, this message translates to:
  /// **'已刪除 {count} 部作品'**
  String worksDeleted(int count);

  /// No description provided for @loadFailedGeneric.
  ///
  /// In zh_TW, this message translates to:
  /// **'載入失敗'**
  String get loadFailedGeneric;

  /// No description provided for @actressWorksTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'{actressName}演出的作品'**
  String actressWorksTitle(String actressName);

  /// No description provided for @searchWorks.
  ///
  /// In zh_TW, this message translates to:
  /// **'搜尋作品'**
  String get searchWorks;

  /// No description provided for @workCodeSearchHint.
  ///
  /// In zh_TW, this message translates to:
  /// **'輸入番號搜尋...'**
  String get workCodeSearchHint;

  /// No description provided for @noMatchingWorks.
  ///
  /// In zh_TW, this message translates to:
  /// **'找不到符合的作品'**
  String get noMatchingWorks;

  /// No description provided for @scrapeWorks.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削作品'**
  String get scrapeWorks;

  /// No description provided for @scrapeSettings.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削設定'**
  String get scrapeSettings;

  /// No description provided for @scrapeExistingData.
  ///
  /// In zh_TW, this message translates to:
  /// **'已有資料處理方式'**
  String get scrapeExistingData;

  /// No description provided for @scrapeUpdateAll.
  ///
  /// In zh_TW, this message translates to:
  /// **'更新已有資料'**
  String get scrapeUpdateAll;

  /// No description provided for @scrapeWorkCategories.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品分類'**
  String get scrapeWorkCategories;

  /// No description provided for @scrapeCategoryWhitelist.
  ///
  /// In zh_TW, this message translates to:
  /// **'收藏分類篩選'**
  String get scrapeCategoryWhitelist;

  /// No description provided for @scrapeCategoryWhitelistDescription.
  ///
  /// In zh_TW, this message translates to:
  /// **'任一已確認的類型未勾選就排除。全不勾選時停用篩選。無法判定的作品保留為待檢視。'**
  String get scrapeCategoryWhitelistDescription;

  /// No description provided for @scrapeCategorySingle.
  ///
  /// In zh_TW, this message translates to:
  /// **'單體'**
  String get scrapeCategorySingle;

  /// No description provided for @scrapeCategoryMulti.
  ///
  /// In zh_TW, this message translates to:
  /// **'多人'**
  String get scrapeCategoryMulti;

  /// No description provided for @scrapeCategoryPhoto.
  ///
  /// In zh_TW, this message translates to:
  /// **'寫真'**
  String get scrapeCategoryPhoto;

  /// No description provided for @scrapeCategoryRetrospective.
  ///
  /// In zh_TW, this message translates to:
  /// **'回顧'**
  String get scrapeCategoryRetrospective;

  /// No description provided for @scrapeCategoryVr.
  ///
  /// In zh_TW, this message translates to:
  /// **'VR'**
  String get scrapeCategoryVr;

  /// No description provided for @syncActressDetails.
  ///
  /// In zh_TW, this message translates to:
  /// **'同步詳細資料'**
  String get syncActressDetails;

  /// No description provided for @replaceActressImage.
  ///
  /// In zh_TW, this message translates to:
  /// **'更換女優頭像'**
  String get replaceActressImage;

  /// No description provided for @scrapeAvatarUnavailable.
  ///
  /// In zh_TW, this message translates to:
  /// **'找不到可用的女優頭像。'**
  String get scrapeAvatarUnavailable;

  /// No description provided for @scrapeAvatarFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'女優頭像替換失敗，已保留原頭像。'**
  String get scrapeAvatarFailed;

  /// No description provided for @fillMissingOnly.
  ///
  /// In zh_TW, this message translates to:
  /// **'二次刮削只補齊缺少的資訊'**
  String get fillMissingOnly;

  /// No description provided for @startScrape.
  ///
  /// In zh_TW, this message translates to:
  /// **'開始刮削'**
  String get startScrape;

  /// No description provided for @noWorks.
  ///
  /// In zh_TW, this message translates to:
  /// **'尚無作品'**
  String get noWorks;

  /// No description provided for @randomWork.
  ///
  /// In zh_TW, this message translates to:
  /// **'隨機作品'**
  String get randomWork;

  /// No description provided for @randomWorkScope.
  ///
  /// In zh_TW, this message translates to:
  /// **'首頁隨機作品'**
  String get randomWorkScope;

  /// No description provided for @randomWorkScopeAll.
  ///
  /// In zh_TW, this message translates to:
  /// **'全部作品'**
  String get randomWorkScopeAll;

  /// No description provided for @randomWorkScopeSavedOnly.
  ///
  /// In zh_TW, this message translates to:
  /// **'僅已收藏作品'**
  String get randomWorkScopeSavedOnly;

  /// No description provided for @randomWorkNoSavedWorks.
  ///
  /// In zh_TW, this message translates to:
  /// **'目前沒有已收藏的作品'**
  String get randomWorkNoSavedWorks;

  /// No description provided for @randomWorkScopeSaveFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'無法儲存隨機作品設定'**
  String get randomWorkScopeSaveFailed;

  /// No description provided for @durationMinutes.
  ///
  /// In zh_TW, this message translates to:
  /// **'{minutes} 分鐘'**
  String durationMinutes(int minutes);

  /// No description provided for @studio.
  ///
  /// In zh_TW, this message translates to:
  /// **'製作商'**
  String get studio;

  /// No description provided for @publisher.
  ///
  /// In zh_TW, this message translates to:
  /// **'發行商'**
  String get publisher;

  /// No description provided for @series.
  ///
  /// In zh_TW, this message translates to:
  /// **'系列'**
  String get series;

  /// No description provided for @scrapeComplete.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削完成：儲存 {saved}、排除 {excluded}、失敗 {failed}'**
  String scrapeComplete(int saved, int excluded, int failed);

  /// No description provided for @scrapeCancelled.
  ///
  /// In zh_TW, this message translates to:
  /// **'已取消刮削：儲存 {saved}、排除 {excluded}、失敗 {failed}'**
  String scrapeCancelled(int saved, int excluded, int failed);

  /// No description provided for @scrapeFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削失敗，請稍後再試。'**
  String get scrapeFailed;

  /// No description provided for @scrapePhaseCollecting.
  ///
  /// In zh_TW, this message translates to:
  /// **'正在取得作品清單'**
  String get scrapePhaseCollecting;

  /// No description provided for @scrapePhaseSyncingActress.
  ///
  /// In zh_TW, this message translates to:
  /// **'正在同步女優資料'**
  String get scrapePhaseSyncingActress;

  /// No description provided for @scrapePhaseFetchingDetails.
  ///
  /// In zh_TW, this message translates to:
  /// **'正在取得作品詳情'**
  String get scrapePhaseFetchingDetails;

  /// No description provided for @scrapePhaseResolvingWorks.
  ///
  /// In zh_TW, this message translates to:
  /// **'正在整理去重後作品'**
  String get scrapePhaseResolvingWorks;

  /// No description provided for @scrapePhaseSavingWorks.
  ///
  /// In zh_TW, this message translates to:
  /// **'正在儲存作品與下載圖片'**
  String get scrapePhaseSavingWorks;

  /// No description provided for @scrapePhaseCompleted.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削完成'**
  String get scrapePhaseCompleted;

  /// No description provided for @scrapeSyncingTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削中'**
  String get scrapeSyncingTitle;

  /// No description provided for @scrapeSyncCompleted.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削完成'**
  String get scrapeSyncCompleted;

  /// No description provided for @scrapeSyncPartial.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削完成，但有部分項目失敗'**
  String get scrapeSyncPartial;

  /// No description provided for @scrapeSyncFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削失敗'**
  String get scrapeSyncFailed;

  /// No description provided for @scrapeSyncStopped.
  ///
  /// In zh_TW, this message translates to:
  /// **'已停止刮削'**
  String get scrapeSyncStopped;

  /// No description provided for @scrapeDetailsSection.
  ///
  /// In zh_TW, this message translates to:
  /// **'詳細資料'**
  String get scrapeDetailsSection;

  /// No description provided for @scrapeWorksSection.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品'**
  String get scrapeWorksSection;

  /// No description provided for @scrapeDownloadSection.
  ///
  /// In zh_TW, this message translates to:
  /// **'下載'**
  String get scrapeDownloadSection;

  /// No description provided for @scrapeCurrentWork.
  ///
  /// In zh_TW, this message translates to:
  /// **'目前處理：{code}'**
  String scrapeCurrentWork(String code);

  /// No description provided for @scrapeImagesLabel.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品圖片'**
  String get scrapeImagesLabel;

  /// No description provided for @scrapeSavedCount.
  ///
  /// In zh_TW, this message translates to:
  /// **'已儲存'**
  String get scrapeSavedCount;

  /// No description provided for @scrapeExcludedCount.
  ///
  /// In zh_TW, this message translates to:
  /// **'排除'**
  String get scrapeExcludedCount;

  /// No description provided for @scrapeFailedCount.
  ///
  /// In zh_TW, this message translates to:
  /// **'失敗'**
  String get scrapeFailedCount;

  /// No description provided for @scrapeStatusWaiting.
  ///
  /// In zh_TW, this message translates to:
  /// **'等待中'**
  String get scrapeStatusWaiting;

  /// No description provided for @scrapeStatusSyncing.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削中'**
  String get scrapeStatusSyncing;

  /// No description provided for @scrapeStatusCompleted.
  ///
  /// In zh_TW, this message translates to:
  /// **'完成'**
  String get scrapeStatusCompleted;

  /// No description provided for @scrapeStatusPartial.
  ///
  /// In zh_TW, this message translates to:
  /// **'部分完成'**
  String get scrapeStatusPartial;

  /// No description provided for @scrapeStatusFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'失敗'**
  String get scrapeStatusFailed;

  /// No description provided for @scrapeStatusCancelled.
  ///
  /// In zh_TW, this message translates to:
  /// **'已停止'**
  String get scrapeStatusCancelled;

  /// No description provided for @scrapeStatusNoNewWorks.
  ///
  /// In zh_TW, this message translates to:
  /// **'完成，無新增作品'**
  String get scrapeStatusNoNewWorks;

  /// No description provided for @scrapeStatusUnavailable.
  ///
  /// In zh_TW, this message translates to:
  /// **'無法使用'**
  String get scrapeStatusUnavailable;

  /// No description provided for @scrapeStatusBlocked.
  ///
  /// In zh_TW, this message translates to:
  /// **'頁面被阻擋'**
  String get scrapeStatusBlocked;

  /// No description provided for @scrapeStatusRateLimited.
  ///
  /// In zh_TW, this message translates to:
  /// **'被限流'**
  String get scrapeStatusRateLimited;

  /// No description provided for @scrapeStatusTimedOut.
  ///
  /// In zh_TW, this message translates to:
  /// **'逾時'**
  String get scrapeStatusTimedOut;

  /// No description provided for @stopScrape.
  ///
  /// In zh_TW, this message translates to:
  /// **'停止'**
  String get stopScrape;

  /// No description provided for @scrapeProgressSummary.
  ///
  /// In zh_TW, this message translates to:
  /// **'儲存 {saved}、排除 {excluded}、失敗 {failed}'**
  String scrapeProgressSummary(int saved, int excluded, int failed);

  /// No description provided for @scrapeFailedWorksTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'失敗作品（{count}）'**
  String scrapeFailedWorksTitle(int count);

  /// No description provided for @scrapeImageFailuresTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'圖片下載失敗（{count}）'**
  String scrapeImageFailuresTitle(int count);

  /// No description provided for @scrapeFailureDetailsUnavailable.
  ///
  /// In zh_TW, this message translates to:
  /// **'所有來源都無法取得作品詳情'**
  String get scrapeFailureDetailsUnavailable;

  /// No description provided for @scrapeFailureDetailCodeMismatch.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品詳情番號與作品不一致'**
  String get scrapeFailureDetailCodeMismatch;

  /// No description provided for @scrapeFailureInvalidCode.
  ///
  /// In zh_TW, this message translates to:
  /// **'番號無法正規化'**
  String get scrapeFailureInvalidCode;

  /// No description provided for @scrapeFailurePerformerCountUnavailable.
  ///
  /// In zh_TW, this message translates to:
  /// **'無法取得演員人數'**
  String get scrapeFailurePerformerCountUnavailable;

  /// No description provided for @scrapeFailureDatabaseSave.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品資料儲存失敗'**
  String get scrapeFailureDatabaseSave;

  /// No description provided for @scrapeImageFailureCard.
  ///
  /// In zh_TW, this message translates to:
  /// **'封面圖片'**
  String get scrapeImageFailureCard;

  /// No description provided for @scrapeImageFailureDetail.
  ///
  /// In zh_TW, this message translates to:
  /// **'詳細圖片'**
  String get scrapeImageFailureDetail;

  /// No description provided for @scrapeImageFailureBoth.
  ///
  /// In zh_TW, this message translates to:
  /// **'封面與詳細圖片'**
  String get scrapeImageFailureBoth;

  /// No description provided for @javBusVerificationTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'JavBus 驗證'**
  String get javBusVerificationTitle;

  /// No description provided for @javBusVerificationInstructions.
  ///
  /// In zh_TW, this message translates to:
  /// **'JavBus 要求手動完成地區成年驗證。請回答所有題目，App 會在同一安全工作階段繼續刮削。'**
  String get javBusVerificationInstructions;

  /// No description provided for @javBusVerificationSubmit.
  ///
  /// In zh_TW, this message translates to:
  /// **'送出驗證'**
  String get javBusVerificationSubmit;

  /// No description provided for @settingsDataTransferTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'資料匯入與匯出'**
  String get settingsDataTransferTitle;

  /// No description provided for @settingsDataManagementTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'資料管理'**
  String get settingsDataManagementTitle;

  /// No description provided for @settingsDataTransferSubtitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'以 ZIP 備份或還原演員、作品、詳細資料與圖片。'**
  String get settingsDataTransferSubtitle;

  /// No description provided for @dataTransferExportTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'匯出資料'**
  String get dataTransferExportTitle;

  /// No description provided for @dataTransferExportSingleActressImages.
  ///
  /// In zh_TW, this message translates to:
  /// **'單女優圖'**
  String get dataTransferExportSingleActressImages;

  /// No description provided for @dataTransferExportCollection.
  ///
  /// In zh_TW, this message translates to:
  /// **'完整收藏資料'**
  String get dataTransferExportCollection;

  /// No description provided for @dataTransferExportAllActressImages.
  ///
  /// In zh_TW, this message translates to:
  /// **'全部女優圖'**
  String get dataTransferExportAllActressImages;

  /// No description provided for @dataTransferNoWorkImages.
  ///
  /// In zh_TW, this message translates to:
  /// **'沒有可匯出的已儲存作品圖片。'**
  String get dataTransferNoWorkImages;

  /// No description provided for @dataTransferImportTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'匯入資料'**
  String get dataTransferImportTitle;

  /// No description provided for @dataTransferPreparing.
  ///
  /// In zh_TW, this message translates to:
  /// **'準備資料中…'**
  String get dataTransferPreparing;

  /// No description provided for @dataTransferDuplicateProgress.
  ///
  /// In zh_TW, this message translates to:
  /// **'等待重複演員選擇…'**
  String get dataTransferDuplicateProgress;

  /// No description provided for @dataTransferWriting.
  ///
  /// In zh_TW, this message translates to:
  /// **'寫入資料與圖片中…'**
  String get dataTransferWriting;

  /// No description provided for @dataTransferExportSuccess.
  ///
  /// In zh_TW, this message translates to:
  /// **'匯出完成。'**
  String get dataTransferExportSuccess;

  /// No description provided for @dataTransferExportSuccessWithSkippedImages.
  ///
  /// In zh_TW, this message translates to:
  /// **'匯出完成，略過 {count} 張無法使用的圖片。'**
  String dataTransferExportSuccessWithSkippedImages(int count);

  /// No description provided for @dataTransferImportSuccess.
  ///
  /// In zh_TW, this message translates to:
  /// **'匯入完成'**
  String get dataTransferImportSuccess;

  /// No description provided for @dataTransferDuplicateTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'發現重複演員'**
  String get dataTransferDuplicateTitle;

  /// No description provided for @dataTransferDuplicateExplanation.
  ///
  /// In zh_TW, this message translates to:
  /// **'請比較頭像與作品數，選擇要採用哪一份演員詳細資料。既有作品與關聯會保留。'**
  String get dataTransferDuplicateExplanation;

  /// No description provided for @dataTransferKeepExisting.
  ///
  /// In zh_TW, this message translates to:
  /// **'保留目前資料'**
  String get dataTransferKeepExisting;

  /// No description provided for @dataTransferUseImported.
  ///
  /// In zh_TW, this message translates to:
  /// **'使用匯入資料'**
  String get dataTransferUseImported;

  /// No description provided for @dataTransferContinue.
  ///
  /// In zh_TW, this message translates to:
  /// **'繼續'**
  String get dataTransferContinue;

  /// No description provided for @dataTransferWorkCount.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品數：{count}'**
  String dataTransferWorkCount(int count);

  /// No description provided for @dataTransferArchiveTooLarge.
  ///
  /// In zh_TW, this message translates to:
  /// **'ZIP 檔案超過可支援的大小。'**
  String get dataTransferArchiveTooLarge;

  /// No description provided for @dataTransferUnsafeArchive.
  ///
  /// In zh_TW, this message translates to:
  /// **'ZIP 含有不安全的檔案路徑。'**
  String get dataTransferUnsafeArchive;

  /// No description provided for @dataTransferCorruptArchive.
  ///
  /// In zh_TW, this message translates to:
  /// **'ZIP 檔案損毀或圖片校驗失敗。'**
  String get dataTransferCorruptArchive;

  /// No description provided for @dataTransferFileUnreadable.
  ///
  /// In zh_TW, this message translates to:
  /// **'無法讀取所選檔案。'**
  String get dataTransferFileUnreadable;

  /// No description provided for @dataTransferActorNameConflict.
  ///
  /// In zh_TW, this message translates to:
  /// **'匯入演員名稱與其他資料衝突。'**
  String get dataTransferActorNameConflict;

  /// No description provided for @dataTransferBusy.
  ///
  /// In zh_TW, this message translates to:
  /// **'已有另一個資料傳輸作業正在進行。'**
  String get dataTransferBusy;

  /// No description provided for @dataTransferFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'資料傳輸失敗，未變更既有資料。'**
  String get dataTransferFailed;

  /// No description provided for @settingsSystemAndAboutTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'系統與關於'**
  String get settingsSystemAndAboutTitle;

  /// No description provided for @about.
  ///
  /// In zh_TW, this message translates to:
  /// **'關於'**
  String get about;

  /// No description provided for @github.
  ///
  /// In zh_TW, this message translates to:
  /// **'github'**
  String get github;

  /// No description provided for @feedbackSuggestions.
  ///
  /// In zh_TW, this message translates to:
  /// **'回饋建議'**
  String get feedbackSuggestions;

  /// No description provided for @scrapeSources.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削來源網站'**
  String get scrapeSources;

  /// No description provided for @scrapeSourceDetailsTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'女優詳細資料來源'**
  String get scrapeSourceDetailsTitle;

  /// No description provided for @scrapeSourceWorksTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品來源'**
  String get scrapeSourceWorksTitle;

  /// No description provided for @scrapeCategoryFallbackLabel.
  ///
  /// In zh_TW, this message translates to:
  /// **'分類備用'**
  String get scrapeCategoryFallbackLabel;

  /// No description provided for @scrapeCategoryFallbackDescription.
  ///
  /// In zh_TW, this message translates to:
  /// **'啟用收藏分類篩選且分類證據不足時，也可能按番號向未勾選的來源補查。'**
  String get scrapeCategoryFallbackDescription;

  /// No description provided for @scrapeActressDetailsFallback.
  ///
  /// In zh_TW, this message translates to:
  /// **'備用來源：{source}'**
  String scrapeActressDetailsFallback(String source);

  /// No description provided for @scrapePortraitSupplementLabel.
  ///
  /// In zh_TW, this message translates to:
  /// **'頭像輔助'**
  String get scrapePortraitSupplementLabel;

  /// No description provided for @scrapeSourcePriorityHint.
  ///
  /// In zh_TW, this message translates to:
  /// **'勾選來源並拖曳調整優先順序'**
  String get scrapeSourcePriorityHint;

  /// No description provided for @scrapeSourceAliasTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'女優別名來源'**
  String get scrapeSourceAliasTitle;

  /// No description provided for @scrapeSourceJavBus.
  ///
  /// In zh_TW, this message translates to:
  /// **'JavBus'**
  String get scrapeSourceJavBus;

  /// No description provided for @scrapeSourceAvBase.
  ///
  /// In zh_TW, this message translates to:
  /// **'AvBase'**
  String get scrapeSourceAvBase;

  /// No description provided for @scrapeSourceAvWiki.
  ///
  /// In zh_TW, this message translates to:
  /// **'AV-Wiki'**
  String get scrapeSourceAvWiki;

  /// No description provided for @scrapeSourceAll.
  ///
  /// In zh_TW, this message translates to:
  /// **'所有來源（依番號整合並去重複）'**
  String get scrapeSourceAll;

  /// No description provided for @scrapeSourceSaveFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'無法儲存刮削來源設定。'**
  String get scrapeSourceSaveFailed;

  /// No description provided for @scrapeSourceConnectionTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'網站連線狀態'**
  String get scrapeSourceConnectionTitle;

  /// No description provided for @scrapeSourceRetest.
  ///
  /// In zh_TW, this message translates to:
  /// **'重新測試連線'**
  String get scrapeSourceRetest;

  /// No description provided for @scrapeSourceTesting.
  ///
  /// In zh_TW, this message translates to:
  /// **'測試中…'**
  String get scrapeSourceTesting;

  /// No description provided for @scrapeSourceNotTested.
  ///
  /// In zh_TW, this message translates to:
  /// **'尚未測試'**
  String get scrapeSourceNotTested;

  /// No description provided for @scrapeSourceConnected.
  ///
  /// In zh_TW, this message translates to:
  /// **'連線成功'**
  String get scrapeSourceConnected;

  /// No description provided for @scrapeSourceConnectionFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'連線失敗'**
  String get scrapeSourceConnectionFailed;

  /// No description provided for @scrapeSourceVerificationRequired.
  ///
  /// In zh_TW, this message translates to:
  /// **'需要驗證'**
  String get scrapeSourceVerificationRequired;

  /// No description provided for @scrapeAliases.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削別名'**
  String get scrapeAliases;

  /// No description provided for @scrapeAliasesDescription.
  ///
  /// In zh_TW, this message translates to:
  /// **'將別名來源找到的名稱寫入女優別名，不包含目前名稱。'**
  String get scrapeAliasesDescription;

  /// No description provided for @scrapePartial.
  ///
  /// In zh_TW, this message translates to:
  /// **'部分來源或作品無法處理。'**
  String get scrapePartial;

  /// No description provided for @scrapeZeroResults.
  ///
  /// In zh_TW, this message translates to:
  /// **'找不到新作品。'**
  String get scrapeZeroResults;

  /// No description provided for @softwareUpdate.
  ///
  /// In zh_TW, this message translates to:
  /// **'軟體更新'**
  String get softwareUpdate;

  /// No description provided for @currentVersion.
  ///
  /// In zh_TW, this message translates to:
  /// **'目前版本'**
  String get currentVersion;

  /// No description provided for @latestVersion.
  ///
  /// In zh_TW, this message translates to:
  /// **'最新版本'**
  String get latestVersion;

  /// No description provided for @autoCheckUpdates.
  ///
  /// In zh_TW, this message translates to:
  /// **'自動檢查更新'**
  String get autoCheckUpdates;

  /// No description provided for @checkForUpdates.
  ///
  /// In zh_TW, this message translates to:
  /// **'檢查更新'**
  String get checkForUpdates;

  /// No description provided for @checkingForUpdates.
  ///
  /// In zh_TW, this message translates to:
  /// **'正在檢查更新…'**
  String get checkingForUpdates;

  /// No description provided for @downloadingUpdate.
  ///
  /// In zh_TW, this message translates to:
  /// **'正在下載更新…'**
  String get downloadingUpdate;

  /// No description provided for @updateProgressIndicator.
  ///
  /// In zh_TW, this message translates to:
  /// **'下載進度'**
  String get updateProgressIndicator;

  /// No description provided for @updateDownloadProgress.
  ///
  /// In zh_TW, this message translates to:
  /// **'{percent}%（{received} / {total}）'**
  String updateDownloadProgress(Object percent, Object received, Object total);

  /// No description provided for @updateDownloadProgressUnknownTotal.
  ///
  /// In zh_TW, this message translates to:
  /// **'已下載 {received}'**
  String updateDownloadProgressUnknownTotal(Object received);

  /// No description provided for @verifyingUpdate.
  ///
  /// In zh_TW, this message translates to:
  /// **'正在驗證更新…'**
  String get verifyingUpdate;

  /// No description provided for @installingUpdate.
  ///
  /// In zh_TW, this message translates to:
  /// **'正在啟動安裝…'**
  String get installingUpdate;

  /// No description provided for @updateAvailable.
  ///
  /// In zh_TW, this message translates to:
  /// **'有新版本可用'**
  String get updateAvailable;

  /// No description provided for @upToDate.
  ///
  /// In zh_TW, this message translates to:
  /// **'目前已是最新版本。'**
  String get upToDate;

  /// No description provided for @updateNow.
  ///
  /// In zh_TW, this message translates to:
  /// **'立即更新'**
  String get updateNow;

  /// No description provided for @updateLater.
  ///
  /// In zh_TW, this message translates to:
  /// **'稍後'**
  String get updateLater;

  /// No description provided for @updateUnavailable.
  ///
  /// In zh_TW, this message translates to:
  /// **'此版本沒有此裝置的更新檔。'**
  String get updateUnavailable;

  /// No description provided for @updateCheckFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'檢查更新失敗，請稍後再試。'**
  String get updateCheckFailed;

  /// No description provided for @updateFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'更新失敗'**
  String get updateFailed;

  /// No description provided for @updateDownloadFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'更新下載失敗，原有資料未變更。'**
  String get updateDownloadFailed;

  /// No description provided for @updateIntegrityFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'更新檔驗證失敗，已停止更新。'**
  String get updateIntegrityFailed;

  /// No description provided for @updateNotSupported.
  ///
  /// In zh_TW, this message translates to:
  /// **'此裝置不支援自動更新。'**
  String get updateNotSupported;

  /// No description provided for @updateInstallPermissionRequired.
  ///
  /// In zh_TW, this message translates to:
  /// **'請先允許 AVACA 安裝未知來源的應用程式。'**
  String get updateInstallPermissionRequired;

  /// No description provided for @updatePortableFolderNotWritable.
  ///
  /// In zh_TW, this message translates to:
  /// **'portable 程式資料夾無法寫入，已停止更新。'**
  String get updatePortableFolderNotWritable;

  /// No description provided for @updateInstallerFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'更新程式無法啟動，原有版本仍保留。'**
  String get updateInstallerFailed;

  /// No description provided for @updateDataPreserved.
  ///
  /// In zh_TW, this message translates to:
  /// **'使用者資料與設定會保留。'**
  String get updateDataPreserved;

  /// No description provided for @prefixRouteRulesTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品圖片 Prefix 路由規則'**
  String get prefixRouteRulesTitle;

  /// No description provided for @prefixRouteRulesSubtitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'查看並管理由實際驗證下載結果學習的圖片 family。'**
  String get prefixRouteRulesSubtitle;

  /// No description provided for @prefixRouteRuleCount.
  ///
  /// In zh_TW, this message translates to:
  /// **'已學習 {count} 條 Prefix 規則'**
  String prefixRouteRuleCount(int count);

  /// No description provided for @prefixRouteSearchHint.
  ///
  /// In zh_TW, this message translates to:
  /// **'搜尋 Prefix'**
  String get prefixRouteSearchHint;

  /// No description provided for @prefixRouteNoRules.
  ///
  /// In zh_TW, this message translates to:
  /// **'尚未學習任何 Prefix 路由規則。'**
  String get prefixRouteNoRules;

  /// No description provided for @prefixRouteNoSearchResults.
  ///
  /// In zh_TW, this message translates to:
  /// **'沒有符合搜尋條件的 Prefix 規則。'**
  String get prefixRouteNoSearchResults;

  /// No description provided for @prefixRouteBestFamily.
  ///
  /// In zh_TW, this message translates to:
  /// **'目前優先 family'**
  String get prefixRouteBestFamily;

  /// No description provided for @prefixRouteNotAvailable.
  ///
  /// In zh_TW, this message translates to:
  /// **'無'**
  String get prefixRouteNotAvailable;

  /// No description provided for @prefixRouteCandidates.
  ///
  /// In zh_TW, this message translates to:
  /// **'已知候選路由'**
  String get prefixRouteCandidates;

  /// No description provided for @prefixRouteSuccessCount.
  ///
  /// In zh_TW, this message translates to:
  /// **'成功：{count} 次'**
  String prefixRouteSuccessCount(int count);

  /// No description provided for @prefixRouteFailureCount.
  ///
  /// In zh_TW, this message translates to:
  /// **'失敗：{count} 次'**
  String prefixRouteFailureCount(int count);

  /// No description provided for @prefixRouteLastSuccess.
  ///
  /// In zh_TW, this message translates to:
  /// **'最後成功：{time}'**
  String prefixRouteLastSuccess(String time);

  /// No description provided for @prefixRouteLastFailure.
  ///
  /// In zh_TW, this message translates to:
  /// **'最後失敗：{time}'**
  String prefixRouteLastFailure(String time);

  /// No description provided for @prefixRouteStatusVerified.
  ///
  /// In zh_TW, this message translates to:
  /// **'已驗證'**
  String get prefixRouteStatusVerified;

  /// No description provided for @prefixRouteStatusExceptions.
  ///
  /// In zh_TW, this message translates to:
  /// **'有例外'**
  String get prefixRouteStatusExceptions;

  /// No description provided for @prefixRouteStatusPending.
  ///
  /// In zh_TW, this message translates to:
  /// **'待重新驗證'**
  String get prefixRouteStatusPending;

  /// No description provided for @prefixRouteStatusProbeFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'探測失敗'**
  String get prefixRouteStatusProbeFailed;

  /// No description provided for @prefixRouteManualOverride.
  ///
  /// In zh_TW, this message translates to:
  /// **'手動指定 route'**
  String get prefixRouteManualOverride;

  /// No description provided for @prefixRouteAutomatic.
  ///
  /// In zh_TW, this message translates to:
  /// **'自動'**
  String get prefixRouteAutomatic;

  /// No description provided for @prefixRouteAutomaticDescription.
  ///
  /// In zh_TW, this message translates to:
  /// **'優先使用已學習候選，必要時再探測目前支援的 family。'**
  String get prefixRouteAutomaticDescription;

  /// No description provided for @prefixRouteManualDescription.
  ///
  /// In zh_TW, this message translates to:
  /// **'會優先嘗試此 family；原有學習統計仍會保留。'**
  String get prefixRouteManualDescription;

  /// No description provided for @prefixRouteFamilyDmmStandard.
  ///
  /// In zh_TW, this message translates to:
  /// **'DMM Standard'**
  String get prefixRouteFamilyDmmStandard;

  /// No description provided for @prefixRouteFamilyDmmLeadingOne.
  ///
  /// In zh_TW, this message translates to:
  /// **'DMM Leading One'**
  String get prefixRouteFamilyDmmLeadingOne;

  /// No description provided for @prefixRouteFamilyDmmH1711.
  ///
  /// In zh_TW, this message translates to:
  /// **'DMM H1711'**
  String get prefixRouteFamilyDmmH1711;

  /// No description provided for @prefixRouteFamilyDmmRebeccaH346.
  ///
  /// In zh_TW, this message translates to:
  /// **'DMM Rebecca H346'**
  String get prefixRouteFamilyDmmRebeccaH346;

  /// No description provided for @prefixRouteFamilyMgstagePrestige.
  ///
  /// In zh_TW, this message translates to:
  /// **'MGStage Prestige'**
  String get prefixRouteFamilyMgstagePrestige;

  /// No description provided for @prefixRouteFamilyMgstagePrestigePremium.
  ///
  /// In zh_TW, this message translates to:
  /// **'MGStage Prestige Premium'**
  String get prefixRouteFamilyMgstagePrestigePremium;

  /// No description provided for @prefixRouteFamilyMgstageSeikyouiku.
  ///
  /// In zh_TW, this message translates to:
  /// **'MGStage Seikyouiku'**
  String get prefixRouteFamilyMgstageSeikyouiku;

  /// No description provided for @prefixRouteExport.
  ///
  /// In zh_TW, this message translates to:
  /// **'匯出規則'**
  String get prefixRouteExport;

  /// No description provided for @prefixRouteImport.
  ///
  /// In zh_TW, this message translates to:
  /// **'匯入規則'**
  String get prefixRouteImport;

  /// No description provided for @prefixRouteExportDialogTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'匯出 Prefix 規則'**
  String get prefixRouteExportDialogTitle;

  /// No description provided for @prefixRouteExportRulesOnly.
  ///
  /// In zh_TW, this message translates to:
  /// **'僅規則'**
  String get prefixRouteExportRulesOnly;

  /// No description provided for @prefixRouteExportRulesOnlyDescription.
  ///
  /// In zh_TW, this message translates to:
  /// **'匯出 family，不包含驗證統計。'**
  String get prefixRouteExportRulesOnlyDescription;

  /// No description provided for @prefixRouteExportWithStatistics.
  ///
  /// In zh_TW, this message translates to:
  /// **'規則與統計'**
  String get prefixRouteExportWithStatistics;

  /// No description provided for @prefixRouteExportWithStatisticsDescription.
  ///
  /// In zh_TW, this message translates to:
  /// **'包含成功、失敗與時間資料。'**
  String get prefixRouteExportWithStatisticsDescription;

  /// No description provided for @prefixRouteExportSuccess.
  ///
  /// In zh_TW, this message translates to:
  /// **'Prefix 規則已匯出。'**
  String get prefixRouteExportSuccess;

  /// No description provided for @prefixRouteImportDialogTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'匯入 Prefix 規則'**
  String get prefixRouteImportDialogTitle;

  /// No description provided for @prefixRouteImportPreview.
  ///
  /// In zh_TW, this message translates to:
  /// **'找到 {rules} 條規則。手動指定衝突：{conflicts}。'**
  String prefixRouteImportPreview(int rules, int conflicts);

  /// No description provided for @prefixRouteImportMerge.
  ///
  /// In zh_TW, this message translates to:
  /// **'合併'**
  String get prefixRouteImportMerge;

  /// No description provided for @prefixRouteImportReplace.
  ///
  /// In zh_TW, this message translates to:
  /// **'取代'**
  String get prefixRouteImportReplace;

  /// No description provided for @prefixRouteImportSuccess.
  ///
  /// In zh_TW, this message translates to:
  /// **'已匯入 {count} 條 Prefix 規則。'**
  String prefixRouteImportSuccess(int count);

  /// No description provided for @prefixRouteOperationFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'Prefix 路由操作失敗，既有規則未變更。'**
  String get prefixRouteOperationFailed;

  /// No description provided for @prefixRouteLoadFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'無法載入 Prefix 路由規則。'**
  String get prefixRouteLoadFailed;

  /// No description provided for @prefixRouteClearAutomatic.
  ///
  /// In zh_TW, this message translates to:
  /// **'清除自動學習'**
  String get prefixRouteClearAutomatic;

  /// No description provided for @prefixRouteClearAutomaticTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'清除自動學習？'**
  String get prefixRouteClearAutomaticTitle;

  /// No description provided for @prefixRouteClearAutomaticMessage.
  ///
  /// In zh_TW, this message translates to:
  /// **'將清除已學習候選與統計；手動指定與已下載圖片會保留。'**
  String get prefixRouteClearAutomaticMessage;

  /// No description provided for @prefixRouteClearAutomaticSuccess.
  ///
  /// In zh_TW, this message translates to:
  /// **'已清除 Prefix 自動學習資料。'**
  String get prefixRouteClearAutomaticSuccess;

  /// No description provided for @prefixRouteReset.
  ///
  /// In zh_TW, this message translates to:
  /// **'重設此 Prefix 學習'**
  String get prefixRouteReset;

  /// No description provided for @prefixRouteResetTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'重設此 Prefix 的學習資料？'**
  String get prefixRouteResetTitle;

  /// No description provided for @prefixRouteResetMessage.
  ///
  /// In zh_TW, this message translates to:
  /// **'將清除候選與統計；如果有手動指定 route，會保留。'**
  String get prefixRouteResetMessage;

  /// No description provided for @prefixRouteForget.
  ///
  /// In zh_TW, this message translates to:
  /// **'移除此 Prefix 規則'**
  String get prefixRouteForget;

  /// No description provided for @prefixRouteForgetTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'移除此 Prefix 規則？'**
  String get prefixRouteForgetTitle;

  /// No description provided for @prefixRouteForgetMessage.
  ///
  /// In zh_TW, this message translates to:
  /// **'將移除此 Prefix 的學習資料與手動指定；不會變更已下載圖片或作品資料。'**
  String get prefixRouteForgetMessage;

  /// No description provided for @workFieldProvenanceTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'欄位來源'**
  String get workFieldProvenanceTitle;

  /// No description provided for @workFieldProvenanceSource.
  ///
  /// In zh_TW, this message translates to:
  /// **'來源'**
  String get workFieldProvenanceSource;

  /// No description provided for @workFieldProvenanceObservedAt.
  ///
  /// In zh_TW, this message translates to:
  /// **'觀測時間'**
  String get workFieldProvenanceObservedAt;

  /// No description provided for @workFieldProvenanceUnknown.
  ///
  /// In zh_TW, this message translates to:
  /// **'未知來源'**
  String get workFieldProvenanceUnknown;

  /// No description provided for @dataHealthTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'資料健康度'**
  String get dataHealthTitle;

  /// No description provided for @dataHealthSubtitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'檢查數量、作品欄位與圖片缺漏、欄位來源、待清理檔案及刮削來源錯誤。'**
  String get dataHealthSubtitle;

  /// No description provided for @dataHealthSectionUnavailable.
  ///
  /// In zh_TW, this message translates to:
  /// **'此區段無法載入：{section}'**
  String dataHealthSectionUnavailable(String section);

  /// No description provided for @dataHealthRefresh.
  ///
  /// In zh_TW, this message translates to:
  /// **'重新整理'**
  String get dataHealthRefresh;

  /// No description provided for @dataHealthActresses.
  ///
  /// In zh_TW, this message translates to:
  /// **'女優'**
  String get dataHealthActresses;

  /// No description provided for @dataHealthWorks.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品'**
  String get dataHealthWorks;

  /// No description provided for @dataHealthStored.
  ///
  /// In zh_TW, this message translates to:
  /// **'已收藏影片'**
  String get dataHealthStored;

  /// No description provided for @dataHealthNotStored.
  ///
  /// In zh_TW, this message translates to:
  /// **'未收藏影片'**
  String get dataHealthNotStored;

  /// No description provided for @dataHealthMetadataIssues.
  ///
  /// In zh_TW, this message translates to:
  /// **'缺少作品欄位'**
  String get dataHealthMetadataIssues;

  /// No description provided for @dataHealthMissingImages.
  ///
  /// In zh_TW, this message translates to:
  /// **'缺少圖片引用'**
  String get dataHealthMissingImages;

  /// No description provided for @dataHealthMissingProvenance.
  ///
  /// In zh_TW, this message translates to:
  /// **'缺少欄位來源'**
  String get dataHealthMissingProvenance;

  /// No description provided for @dataHealthPendingDeletions.
  ///
  /// In zh_TW, this message translates to:
  /// **'待清理檔案'**
  String get dataHealthPendingDeletions;

  /// No description provided for @dataHealthJobStates.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削工作狀態'**
  String get dataHealthJobStates;

  /// No description provided for @dataHealthSourceErrors.
  ///
  /// In zh_TW, this message translates to:
  /// **'近 7 日來源錯誤'**
  String get dataHealthSourceErrors;

  /// No description provided for @scrapeJobsTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削工作'**
  String get scrapeJobsTitle;

  /// No description provided for @scrapeJobsEmpty.
  ///
  /// In zh_TW, this message translates to:
  /// **'目前沒有刮削工作。'**
  String get scrapeJobsEmpty;

  /// No description provided for @scrapeJobsSelectedCount.
  ///
  /// In zh_TW, this message translates to:
  /// **'已選取 {count} 項'**
  String scrapeJobsSelectedCount(int count);

  /// No description provided for @scrapeJobsDelete.
  ///
  /// In zh_TW, this message translates to:
  /// **'刪除'**
  String get scrapeJobsDelete;

  /// No description provided for @scrapeJobsDeleteTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'刪除選取的刮削工作？'**
  String get scrapeJobsDeleteTitle;

  /// No description provided for @scrapeJobsDeleteMessage.
  ///
  /// In zh_TW, this message translates to:
  /// **'刪除 {count} 筆已結束的刮削紀錄？不會刪除作品、女優或設定。'**
  String scrapeJobsDeleteMessage(int count);

  /// No description provided for @scrapeJobsDeleteActive.
  ///
  /// In zh_TW, this message translates to:
  /// **'進行中的刮削工作不能刪除，請只選取已結束的工作。'**
  String get scrapeJobsDeleteActive;

  /// No description provided for @scrapeJobsDeleted.
  ///
  /// In zh_TW, this message translates to:
  /// **'已刪除 {count} 筆刮削紀錄。'**
  String scrapeJobsDeleted(int count);

  /// No description provided for @scrapeJobsDeleteFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'刪除刮削紀錄失敗'**
  String get scrapeJobsDeleteFailed;

  /// No description provided for @scrapeJobItemsDeleteTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'刪除選取的檢查點作品？'**
  String get scrapeJobItemsDeleteTitle;

  /// No description provided for @scrapeJobItemsDeleteMessage.
  ///
  /// In zh_TW, this message translates to:
  /// **'刪除 {count} 筆檢查點紀錄？只會從這個刮削工作移除（待檢視的也會離開檢視佇列），不會刪除已收藏的作品或女優。'**
  String scrapeJobItemsDeleteMessage(int count);

  /// No description provided for @scrapeJobItemsDeleteActive.
  ///
  /// In zh_TW, this message translates to:
  /// **'工作還在進行中，不能刪除檢查點作品。請先暫停或等工作結束。'**
  String get scrapeJobItemsDeleteActive;

  /// No description provided for @scrapeJobItemsDeleted.
  ///
  /// In zh_TW, this message translates to:
  /// **'已刪除 {count} 筆檢查點紀錄。'**
  String scrapeJobItemsDeleted(int count);

  /// No description provided for @scrapeJobItemsDeleteFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'刪除檢查點紀錄失敗'**
  String get scrapeJobItemsDeleteFailed;

  /// No description provided for @scrapeJobItemsRetain.
  ///
  /// In zh_TW, this message translates to:
  /// **'保留'**
  String get scrapeJobItemsRetain;

  /// No description provided for @scrapeJobItemsRetained.
  ///
  /// In zh_TW, this message translates to:
  /// **'已將 {count} 部待檢視作品放入保留。'**
  String scrapeJobItemsRetained(int count);

  /// No description provided for @scrapeJobItemsRetainActive.
  ///
  /// In zh_TW, this message translates to:
  /// **'工作還在進行中，不能變更待檢視作品。請先暫停或等工作結束。'**
  String get scrapeJobItemsRetainActive;

  /// No description provided for @scrapeJobItemsRetainFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'放入保留失敗'**
  String get scrapeJobItemsRetainFailed;

  /// No description provided for @scrapeJobActionFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削工作操作失敗，請再試一次'**
  String get scrapeJobActionFailed;

  /// No description provided for @scrapeJobDetailTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削工作詳情'**
  String get scrapeJobDetailTitle;

  /// No description provided for @scrapeJobPause.
  ///
  /// In zh_TW, this message translates to:
  /// **'暫停'**
  String get scrapeJobPause;

  /// No description provided for @scrapeJobResume.
  ///
  /// In zh_TW, this message translates to:
  /// **'繼續'**
  String get scrapeJobResume;

  /// No description provided for @scrapeJobCancel.
  ///
  /// In zh_TW, this message translates to:
  /// **'取消'**
  String get scrapeJobCancel;

  /// No description provided for @scrapeJobRecheckReview.
  ///
  /// In zh_TW, this message translates to:
  /// **'重新判定待檢視'**
  String get scrapeJobRecheckReview;

  /// No description provided for @scrapeCategoryMatch.
  ///
  /// In zh_TW, this message translates to:
  /// **'符合所選類型'**
  String get scrapeCategoryMatch;

  /// No description provided for @scrapeCategoryManualKeep.
  ///
  /// In zh_TW, this message translates to:
  /// **'手動放入保留'**
  String get scrapeCategoryManualKeep;

  /// No description provided for @scrapeCategoryMissingEvidence.
  ///
  /// In zh_TW, this message translates to:
  /// **'分類資料不足'**
  String get scrapeCategoryMissingEvidence;

  /// No description provided for @scrapeCategoryReuseSuspected.
  ///
  /// In zh_TW, this message translates to:
  /// **'疑似重用舊作內容'**
  String get scrapeCategoryReuseSuspected;

  /// No description provided for @scrapeCategoryEvidenceConflict.
  ///
  /// In zh_TW, this message translates to:
  /// **'分類證據互相矛盾'**
  String get scrapeCategoryEvidenceConflict;

  /// No description provided for @scrapeCategorySourceUnavailable.
  ///
  /// In zh_TW, this message translates to:
  /// **'部分分類來源無法查詢'**
  String get scrapeCategorySourceUnavailable;

  /// No description provided for @scrapeCategoryRetrospectiveNotSelected.
  ///
  /// In zh_TW, this message translates to:
  /// **'屬於未選取的回顧或舊作重用類型'**
  String get scrapeCategoryRetrospectiveNotSelected;

  /// No description provided for @scrapeCategoryNotSelected.
  ///
  /// In zh_TW, this message translates to:
  /// **'含未選取的類型'**
  String get scrapeCategoryNotSelected;

  /// No description provided for @scrapeJobRetryFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'只重試失敗作品'**
  String get scrapeJobRetryFailed;

  /// No description provided for @scrapeJobEvents.
  ///
  /// In zh_TW, this message translates to:
  /// **'事件紀錄'**
  String get scrapeJobEvents;

  /// No description provided for @scrapeJobDiagnostics.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削診斷'**
  String get scrapeJobDiagnostics;

  /// No description provided for @scrapeJobItems.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品檢查點'**
  String get scrapeJobItems;

  /// No description provided for @scrapeJobNoEvents.
  ///
  /// In zh_TW, this message translates to:
  /// **'尚無事件紀錄。'**
  String get scrapeJobNoEvents;

  /// No description provided for @scrapeJobNoItems.
  ///
  /// In zh_TW, this message translates to:
  /// **'尚無作品檢查點。'**
  String get scrapeJobNoItems;

  /// No description provided for @scrapeJobFilterAll.
  ///
  /// In zh_TW, this message translates to:
  /// **'全部'**
  String get scrapeJobFilterAll;

  /// No description provided for @scrapeJobFilterReview.
  ///
  /// In zh_TW, this message translates to:
  /// **'待檢視'**
  String get scrapeJobFilterReview;

  /// No description provided for @scrapeJobFilterKeep.
  ///
  /// In zh_TW, this message translates to:
  /// **'保留'**
  String get scrapeJobFilterKeep;

  /// No description provided for @scrapeJobFilterExclude.
  ///
  /// In zh_TW, this message translates to:
  /// **'排除'**
  String get scrapeJobFilterExclude;

  /// No description provided for @scrapeJobFilterFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'失敗'**
  String get scrapeJobFilterFailed;

  /// No description provided for @scrapeJobNoFilteredItems.
  ///
  /// In zh_TW, this message translates to:
  /// **'沒有符合此篩選條件的檢查點。'**
  String get scrapeJobNoFilteredItems;

  /// No description provided for @scrapeJobStateReview.
  ///
  /// In zh_TW, this message translates to:
  /// **'待檢視'**
  String get scrapeJobStateReview;

  /// No description provided for @scrapeJobStateQueued.
  ///
  /// In zh_TW, this message translates to:
  /// **'排隊中'**
  String get scrapeJobStateQueued;

  /// No description provided for @scrapeJobStateRunning.
  ///
  /// In zh_TW, this message translates to:
  /// **'執行中'**
  String get scrapeJobStateRunning;

  /// No description provided for @scrapeJobStatePaused.
  ///
  /// In zh_TW, this message translates to:
  /// **'已暫停'**
  String get scrapeJobStatePaused;

  /// No description provided for @scrapeJobStateWaiting.
  ///
  /// In zh_TW, this message translates to:
  /// **'等待驗證'**
  String get scrapeJobStateWaiting;

  /// No description provided for @scrapeJobStateSucceeded.
  ///
  /// In zh_TW, this message translates to:
  /// **'成功'**
  String get scrapeJobStateSucceeded;

  /// No description provided for @scrapeJobStatePartial.
  ///
  /// In zh_TW, this message translates to:
  /// **'部分完成'**
  String get scrapeJobStatePartial;

  /// No description provided for @scrapeJobStateFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'失敗'**
  String get scrapeJobStateFailed;

  /// No description provided for @scrapeJobStateCancelled.
  ///
  /// In zh_TW, this message translates to:
  /// **'已取消'**
  String get scrapeJobStateCancelled;

  /// No description provided for @scrapeJobStateExcluded.
  ///
  /// In zh_TW, this message translates to:
  /// **'已排除'**
  String get scrapeJobStateExcluded;

  /// No description provided for @scrapeJobCollectionSummary.
  ///
  /// In zh_TW, this message translates to:
  /// **'取得 {raw} 筆，去重後 {unique} 筆，重複 {duplicates} 筆'**
  String scrapeJobCollectionSummary(int raw, int unique, int duplicates);

  /// No description provided for @scrapeJobDetailProgress.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品詳細 {current}/{total}'**
  String scrapeJobDetailProgress(int current, int total);

  /// No description provided for @scrapeJobTerminalProgress.
  ///
  /// In zh_TW, this message translates to:
  /// **'已處理 {processed}/{total}，保存 {saved}，排除 {excluded}，失敗 {failed}'**
  String scrapeJobTerminalProgress(
    int processed,
    int total,
    int saved,
    int excluded,
    int failed,
  );

  /// No description provided for @scrapeJobCandidateSummary.
  ///
  /// In zh_TW, this message translates to:
  /// **'候選作品 {count}，集合重複 {duplicates}'**
  String scrapeJobCandidateSummary(int count, int duplicates);

  /// No description provided for @scrapeJobSupplementalEvidence.
  ///
  /// In zh_TW, this message translates to:
  /// **'補充證據 {current}/{total}'**
  String scrapeJobSupplementalEvidence(int current, int total);

  /// No description provided for @scrapeJobOutcomeSummary.
  ///
  /// In zh_TW, this message translates to:
  /// **'已處理 {processed}/{total}，保留 {keep}，待檢視 {review}，排除 {excluded}，失敗 {failed}'**
  String scrapeJobOutcomeSummary(
    int processed,
    int total,
    int keep,
    int review,
    int excluded,
    int failed,
  );

  /// No description provided for @scrapeJobRulesVersion.
  ///
  /// In zh_TW, this message translates to:
  /// **'規則版本：{version}'**
  String scrapeJobRulesVersion(String version);

  /// No description provided for @settingsDataHealthTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'資料健康度'**
  String get settingsDataHealthTitle;

  /// No description provided for @settingsScrapeJobsTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'刮削工作'**
  String get settingsScrapeJobsTitle;

  /// No description provided for @catalogFc2Lookup.
  ///
  /// In zh_TW, this message translates to:
  /// **'FC2 番號查詢'**
  String get catalogFc2Lookup;

  /// No description provided for @catalogFc2Number.
  ///
  /// In zh_TW, this message translates to:
  /// **'輸入 FC2 番號'**
  String get catalogFc2Number;

  /// No description provided for @catalogInvalidFc2Number.
  ///
  /// In zh_TW, this message translates to:
  /// **'請輸入有效的 FC2 番號。'**
  String get catalogInvalidFc2Number;

  /// No description provided for @catalogCastSelection.
  ///
  /// In zh_TW, this message translates to:
  /// **'請選擇一位出演者。可從兩站各選一個屬於同一人的資料。'**
  String get catalogCastSelection;

  /// No description provided for @catalogNoCast.
  ///
  /// In zh_TW, this message translates to:
  /// **'來源沒有可確認的出演者。'**
  String get catalogNoCast;

  /// No description provided for @catalogSourceIncomplete.
  ///
  /// In zh_TW, this message translates to:
  /// **'查詢未完成：{sources}'**
  String catalogSourceIncomplete(String sources);

  /// No description provided for @catalogImportWorks.
  ///
  /// In zh_TW, this message translates to:
  /// **'匯入出演作品'**
  String get catalogImportWorks;

  /// No description provided for @catalogChooseCard.
  ///
  /// In zh_TW, this message translates to:
  /// **'選擇女優卡片'**
  String get catalogChooseCard;

  /// No description provided for @catalogSuggestedCard.
  ///
  /// In zh_TW, this message translates to:
  /// **'符合藝名、別名或已確認的來源'**
  String get catalogSuggestedCard;

  /// No description provided for @catalogNewCard.
  ///
  /// In zh_TW, this message translates to:
  /// **'建立女優卡片'**
  String get catalogNewCard;

  /// No description provided for @catalogBindingFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'無法儲存藝人對應。請確認卡片名稱，以及該來源是否已綁定。'**
  String get catalogBindingFailed;

  /// No description provided for @catalogAddProfile.
  ///
  /// In zh_TW, this message translates to:
  /// **'加入另一站的藝人連結'**
  String get catalogAddProfile;

  /// No description provided for @catalogProfileUrl.
  ///
  /// In zh_TW, this message translates to:
  /// **'FC2DB 或 FC2CMADB 女優頁連結'**
  String get catalogProfileUrl;

  /// No description provided for @catalogUnidentified.
  ///
  /// In zh_TW, this message translates to:
  /// **'未辨識作品'**
  String get catalogUnidentified;

  /// No description provided for @catalogSaveUnidentified.
  ///
  /// In zh_TW, this message translates to:
  /// **'存到未辨識'**
  String get catalogSaveUnidentified;

  /// No description provided for @catalogUnidentifiedSaved.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品已儲存。'**
  String get catalogUnidentifiedSaved;

  /// No description provided for @catalogAssignWork.
  ///
  /// In zh_TW, this message translates to:
  /// **'歸到女優卡'**
  String get catalogAssignWork;

  /// No description provided for @catalogConfirmImport.
  ///
  /// In zh_TW, this message translates to:
  /// **'確認匯入'**
  String get catalogConfirmImport;

  /// No description provided for @catalogRetrySources.
  ///
  /// In zh_TW, this message translates to:
  /// **'重試來源'**
  String get catalogRetrySources;

  /// No description provided for @catalogSave.
  ///
  /// In zh_TW, this message translates to:
  /// **'儲存'**
  String get catalogSave;

  /// No description provided for @catalogFc2AgeRequired.
  ///
  /// In zh_TW, this message translates to:
  /// **'FC2DB 要求完成年齡確認。'**
  String get catalogFc2AgeRequired;

  /// No description provided for @catalogFc2ConnectionSample.
  ///
  /// In zh_TW, this message translates to:
  /// **'單片：{work} · 封面：{cover}'**
  String catalogFc2ConnectionSample(String work, String cover);

  /// No description provided for @catalogFc2ListStatus.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品清單：{status}'**
  String catalogFc2ListStatus(String status);

  /// No description provided for @catalogPerverzijaCredit.
  ///
  /// In zh_TW, this message translates to:
  /// **'資料來源 Perverzija DB'**
  String get catalogPerverzijaCredit;

  /// No description provided for @catalogFc2ListAvailable.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品清單可讀'**
  String get catalogFc2ListAvailable;

  /// No description provided for @catalogFc2SampleFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'抽查的女優頁無法讀取'**
  String get catalogFc2SampleFailed;

  /// No description provided for @catalogFc2SamplePages.
  ///
  /// In zh_TW, this message translates to:
  /// **'抽查的女優頁'**
  String get catalogFc2SamplePages;

  /// No description provided for @catalogRetiredSourceJob.
  ///
  /// In zh_TW, this message translates to:
  /// **'StashDB 已移除，請從女優卡重新建立刮削工作。'**
  String get catalogRetiredSourceJob;

  /// No description provided for @catalogFc2WorksDenied.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品清單遭拒（{status}）'**
  String catalogFc2WorksDenied(int status);

  /// No description provided for @webAccessDeniedInstructions.
  ///
  /// In zh_TW, this message translates to:
  /// **'網站拒絕存取這一頁。如果網站提供驗證，請先完成，再重新測試。'**
  String get webAccessDeniedInstructions;

  /// No description provided for @webAccessStillDenied.
  ///
  /// In zh_TW, this message translates to:
  /// **'目前仍無法讀取作品清單，網站可能仍拒絕存取。'**
  String get webAccessStillDenied;

  /// No description provided for @webAccessRetest.
  ///
  /// In zh_TW, this message translates to:
  /// **'重新測試'**
  String get webAccessRetest;

  /// No description provided for @webVerificationInstructions.
  ///
  /// In zh_TW, this message translates to:
  /// **'請在下方完成網站驗證，再回到 AVACA 繼續。'**
  String get webVerificationInstructions;

  /// No description provided for @webVerificationContinue.
  ///
  /// In zh_TW, this message translates to:
  /// **'驗證後繼續'**
  String get webVerificationContinue;

  /// No description provided for @webVerificationIncomplete.
  ///
  /// In zh_TW, this message translates to:
  /// **'網站尚未接受這個工作階段。請完成驗證後重試。'**
  String get webVerificationIncomplete;

  /// No description provided for @catalogJapaneseSources.
  ///
  /// In zh_TW, this message translates to:
  /// **'日系'**
  String get catalogJapaneseSources;

  /// No description provided for @catalogMissingPerformanceLabels.
  ///
  /// In zh_TW, this message translates to:
  /// **'請先在女優卡片設定出演標籤。'**
  String get catalogMissingPerformanceLabels;

  /// No description provided for @catalogNoEnabledSources.
  ///
  /// In zh_TW, this message translates to:
  /// **'這張女優卡沒有適用的已啟用作品來源。'**
  String get catalogNoEnabledSources;

  /// No description provided for @webVerificationUnavailable.
  ///
  /// In zh_TW, this message translates to:
  /// **'此裝置無法開啟內建瀏覽器，請返回刮削流程。'**
  String get webVerificationUnavailable;

  /// No description provided for @catalogSkipSource.
  ///
  /// In zh_TW, this message translates to:
  /// **'略過'**
  String get catalogSkipSource;

  /// No description provided for @catalogFc2CheckingPage.
  ///
  /// In zh_TW, this message translates to:
  /// **'正在檢查女優頁…'**
  String get catalogFc2CheckingPage;

  /// No description provided for @catalogFc2BrowserInstructions.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品清單載入後，請重新測試，確認背景刮削能否使用此工作階段。'**
  String get catalogFc2BrowserInstructions;

  /// No description provided for @catalogFc2BrowserOnly.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品清單僅能在內建瀏覽器讀取'**
  String get catalogFc2BrowserOnly;

  /// No description provided for @catalogCoverCheck.
  ///
  /// In zh_TW, this message translates to:
  /// **'封面：{result}'**
  String catalogCoverCheck(String result);

  /// No description provided for @catalogPortraitCheck.
  ///
  /// In zh_TW, this message translates to:
  /// **'女優照：{result}'**
  String catalogPortraitCheck(String result);

  /// No description provided for @catalogImageDownloadFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'圖片下載失敗'**
  String get catalogImageDownloadFailed;

  /// No description provided for @catalogCoverMissing.
  ///
  /// In zh_TW, this message translates to:
  /// **'來源缺少封面'**
  String get catalogCoverMissing;

  /// No description provided for @catalogFc2SignIn.
  ///
  /// In zh_TW, this message translates to:
  /// **'登入 FC2CMADB'**
  String get catalogFc2SignIn;

  /// No description provided for @catalogFc2ReturnToProfile.
  ///
  /// In zh_TW, this message translates to:
  /// **'回到女優頁'**
  String get catalogFc2ReturnToProfile;

  /// No description provided for @copyActressName.
  ///
  /// In zh_TW, this message translates to:
  /// **'複製女優姓名'**
  String get copyActressName;

  /// No description provided for @actressNameCopied.
  ///
  /// In zh_TW, this message translates to:
  /// **'已複製姓名'**
  String get actressNameCopied;

  /// No description provided for @scrapeJobRetryImages.
  ///
  /// In zh_TW, this message translates to:
  /// **'重試缺少的圖片'**
  String get scrapeJobRetryImages;

  /// No description provided for @scrapeJobSearchingActress.
  ///
  /// In zh_TW, this message translates to:
  /// **'正在搜尋女優'**
  String get scrapeJobSearchingActress;

  /// No description provided for @scrapeJobSourcePages.
  ///
  /// In zh_TW, this message translates to:
  /// **'第 {pages} 頁 · {count} 個候選'**
  String scrapeJobSourcePages(String pages, int count);

  /// No description provided for @scrapeJobFoundCandidates.
  ///
  /// In zh_TW, this message translates to:
  /// **'已找到 {count} 個候選'**
  String scrapeJobFoundCandidates(int count);

  /// No description provided for @trackingCheckNewWorks.
  ///
  /// In zh_TW, this message translates to:
  /// **'檢查新作'**
  String get trackingCheckNewWorks;

  /// No description provided for @trackingChecking.
  ///
  /// In zh_TW, this message translates to:
  /// **'檢查中 {percent}%（{done}/{total}）'**
  String trackingChecking(int percent, int done, int total);

  /// No description provided for @trackingCheckingActress.
  ///
  /// In zh_TW, this message translates to:
  /// **'檢查中 {percent}%（{done}/{total}）· {name}'**
  String trackingCheckingActress(int percent, int done, int total, String name);

  /// No description provided for @trackingResumePercent.
  ///
  /// In zh_TW, this message translates to:
  /// **'繼續檢查 {percent}%（{done}/{total}）'**
  String trackingResumePercent(int percent, int done, int total);

  /// No description provided for @trackingRateLimitedPercent.
  ///
  /// In zh_TW, this message translates to:
  /// **'來源限流，稍後繼續 {percent}%（{done}/{total}）'**
  String trackingRateLimitedPercent(int percent, int done, int total);

  /// No description provided for @trackingFailedPercent.
  ///
  /// In zh_TW, this message translates to:
  /// **'檢查中斷，繼續 {percent}%（{done}/{total}）'**
  String trackingFailedPercent(int percent, int done, int total);

  /// No description provided for @trackingDoneNewWorks.
  ///
  /// In zh_TW, this message translates to:
  /// **'新作 {count} 部'**
  String trackingDoneNewWorks(int count);

  /// No description provided for @trackingInboxTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'新作'**
  String get trackingInboxTitle;

  /// No description provided for @trackingInboxEmpty.
  ///
  /// In zh_TW, this message translates to:
  /// **'目前沒有新作'**
  String get trackingInboxEmpty;

  /// No description provided for @trackingStartCheck.
  ///
  /// In zh_TW, this message translates to:
  /// **'開始檢查'**
  String get trackingStartCheck;

  /// No description provided for @trackingRecheck.
  ///
  /// In zh_TW, this message translates to:
  /// **'重新檢查'**
  String get trackingRecheck;

  /// No description provided for @trackingPause.
  ///
  /// In zh_TW, this message translates to:
  /// **'暫停'**
  String get trackingPause;

  /// No description provided for @trackingResume.
  ///
  /// In zh_TW, this message translates to:
  /// **'繼續'**
  String get trackingResume;

  /// No description provided for @trackingCancelCheck.
  ///
  /// In zh_TW, this message translates to:
  /// **'取消檢查'**
  String get trackingCancelCheck;

  /// No description provided for @trackingFoundSoFar.
  ///
  /// In zh_TW, this message translates to:
  /// **'已找到 {count} 部新作'**
  String trackingFoundSoFar(int count);

  /// No description provided for @trackingSkippedTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'跳過的女優'**
  String get trackingSkippedTitle;

  /// No description provided for @trackingSkipVerification.
  ///
  /// In zh_TW, this message translates to:
  /// **'需要來源驗證'**
  String get trackingSkipVerification;

  /// No description provided for @trackingSkipNoSource.
  ///
  /// In zh_TW, this message translates to:
  /// **'沒有可用的作品來源'**
  String get trackingSkipNoSource;

  /// No description provided for @trackingSkipScrapeInProgress.
  ///
  /// In zh_TW, this message translates to:
  /// **'有刮削工作進行中'**
  String get trackingSkipScrapeInProgress;

  /// No description provided for @trackingSkipActressRemoved.
  ///
  /// In zh_TW, this message translates to:
  /// **'已從收藏移除'**
  String get trackingSkipActressRemoved;

  /// No description provided for @trackingSkipError.
  ///
  /// In zh_TW, this message translates to:
  /// **'檢查失敗'**
  String get trackingSkipError;

  /// No description provided for @trackingNote.
  ///
  /// In zh_TW, this message translates to:
  /// **'輕量檢查可能漏掉網站後來補上的舊作；需要完整結果時，仍可對單一女優完整刮削。'**
  String get trackingNote;

  /// No description provided for @trackingMarkSeen.
  ///
  /// In zh_TW, this message translates to:
  /// **'標為已看'**
  String get trackingMarkSeen;

  /// No description provided for @trackingMarkAllSeen.
  ///
  /// In zh_TW, this message translates to:
  /// **'全部標為已看'**
  String get trackingMarkAllSeen;

  /// No description provided for @trackingDismiss.
  ///
  /// In zh_TW, this message translates to:
  /// **'忽略'**
  String get trackingDismiss;

  /// No description provided for @trackingClearSeen.
  ///
  /// In zh_TW, this message translates to:
  /// **'清除已看'**
  String get trackingClearSeen;

  /// No description provided for @trackingOpenInbox.
  ///
  /// In zh_TW, this message translates to:
  /// **'查看新作'**
  String get trackingOpenInbox;

  /// No description provided for @trackingNotificationTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'檢查新作中'**
  String get trackingNotificationTitle;

  /// No description provided for @trackingIncludeActress.
  ///
  /// In zh_TW, this message translates to:
  /// **'新作檢查'**
  String get trackingIncludeActress;

  /// No description provided for @trackingExcludedCount.
  ///
  /// In zh_TW, this message translates to:
  /// **'已排除 {count} 位（同步已關閉）'**
  String trackingExcludedCount(int count);

  /// No description provided for @trackingItemDiagnostic.
  ///
  /// In zh_TW, this message translates to:
  /// **'{seconds} 秒 · 目錄 {discovered} 部 · 處理 {processed} 部（排除 {excluded}）'**
  String trackingItemDiagnostic(
    int seconds,
    int discovered,
    int processed,
    int excluded,
  );

  /// No description provided for @duplicateActressesTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'疑似重複女優'**
  String get duplicateActressesTitle;

  /// No description provided for @duplicateActressesEmpty.
  ///
  /// In zh_TW, this message translates to:
  /// **'沒有疑似重複的女優'**
  String get duplicateActressesEmpty;

  /// No description provided for @duplicateReasonSameName.
  ///
  /// In zh_TW, this message translates to:
  /// **'名稱相同'**
  String get duplicateReasonSameName;

  /// No description provided for @duplicateReasonNameAlias.
  ///
  /// In zh_TW, this message translates to:
  /// **'名稱與別名相同'**
  String get duplicateReasonNameAlias;

  /// No description provided for @duplicateReasonAlias.
  ///
  /// In zh_TW, this message translates to:
  /// **'別名相同'**
  String get duplicateReasonAlias;

  /// No description provided for @duplicateReasonSharedWorks.
  ///
  /// In zh_TW, this message translates to:
  /// **'共同作品 {count} 部'**
  String duplicateReasonSharedWorks(int count);

  /// No description provided for @actressWorksCount.
  ///
  /// In zh_TW, this message translates to:
  /// **'{count} 部作品'**
  String actressWorksCount(int count);

  /// No description provided for @mergeActresses.
  ///
  /// In zh_TW, this message translates to:
  /// **'合併'**
  String get mergeActresses;

  /// No description provided for @mergeActressMenu.
  ///
  /// In zh_TW, this message translates to:
  /// **'合併女優'**
  String get mergeActressMenu;

  /// No description provided for @mergePickOther.
  ///
  /// In zh_TW, this message translates to:
  /// **'選擇要合併的女優'**
  String get mergePickOther;

  /// No description provided for @mergeChooseSurvivor.
  ///
  /// In zh_TW, this message translates to:
  /// **'保留哪一張？'**
  String get mergeChooseSurvivor;

  /// No description provided for @mergeSummary.
  ///
  /// In zh_TW, this message translates to:
  /// **'作品、標籤、別名會合併，另一張的名字會變成別名。評分與資料以保留方為準，空白處用另一張補；備註兩邊都有會接在一起。合併後另一張會被刪除，無法復原。'**
  String get mergeSummary;

  /// No description provided for @mergeTrackingDiffers.
  ///
  /// In zh_TW, this message translates to:
  /// **'兩張的新作檢查開關不同，合併後以保留方為準。'**
  String get mergeTrackingDiffers;

  /// No description provided for @mergeConfirm.
  ///
  /// In zh_TW, this message translates to:
  /// **'確認合併'**
  String get mergeConfirm;

  /// No description provided for @mergeDone.
  ///
  /// In zh_TW, this message translates to:
  /// **'已合併到 {name}'**
  String mergeDone(String name);

  /// No description provided for @mergeFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'合併失敗'**
  String get mergeFailed;

  /// No description provided for @mergeActiveJob.
  ///
  /// In zh_TW, this message translates to:
  /// **'有刮削工作進行中，先等它結束再合併'**
  String get mergeActiveJob;

  /// No description provided for @worksSelectedCount.
  ///
  /// In zh_TW, this message translates to:
  /// **'已選 {count} 部'**
  String worksSelectedCount(int count);

  /// No description provided for @batchStorage.
  ///
  /// In zh_TW, this message translates to:
  /// **'儲存'**
  String get batchStorage;

  /// No description provided for @batchStorageTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'批次設定儲存記錄（{count} 部）'**
  String batchStorageTitle(int count);

  /// No description provided for @batchUnchanged.
  ///
  /// In zh_TW, this message translates to:
  /// **'不變'**
  String get batchUnchanged;

  /// No description provided for @batchStorageHint.
  ///
  /// In zh_TW, this message translates to:
  /// **'只套用你改過的欄位，沒改的保留每部原本的值。'**
  String get batchStorageHint;

  /// No description provided for @batchStorageDone.
  ///
  /// In zh_TW, this message translates to:
  /// **'已更新 {count} 部作品的儲存記錄'**
  String batchStorageDone(int count);

  /// No description provided for @batchStorageFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'批次更新失敗'**
  String get batchStorageFailed;

  /// No description provided for @batchFillMissing.
  ///
  /// In zh_TW, this message translates to:
  /// **'補抓'**
  String get batchFillMissing;

  /// No description provided for @batchFillQueued.
  ///
  /// In zh_TW, this message translates to:
  /// **'已排入補抓 {count} 部作品'**
  String batchFillQueued(int count);

  /// No description provided for @batchFillFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'補抓排入失敗'**
  String get batchFillFailed;

  /// No description provided for @databaseInfoTitle.
  ///
  /// In zh_TW, this message translates to:
  /// **'資料庫'**
  String get databaseInfoTitle;

  /// No description provided for @databaseSchemaVersion.
  ///
  /// In zh_TW, this message translates to:
  /// **'結構版本'**
  String get databaseSchemaVersion;

  /// No description provided for @databaseLastSnapshot.
  ///
  /// In zh_TW, this message translates to:
  /// **'最近升級快照'**
  String get databaseLastSnapshot;

  /// No description provided for @databaseNoSnapshot.
  ///
  /// In zh_TW, this message translates to:
  /// **'尚無快照'**
  String get databaseNoSnapshot;

  /// No description provided for @databaseMigrationFailed.
  ///
  /// In zh_TW, this message translates to:
  /// **'上次升級失敗，已還原快照'**
  String get databaseMigrationFailed;

  /// No description provided for @batchOptionOn.
  ///
  /// In zh_TW, this message translates to:
  /// **'有'**
  String get batchOptionOn;

  /// No description provided for @batchOptionOff.
  ///
  /// In zh_TW, this message translates to:
  /// **'無'**
  String get batchOptionOff;

  /// No description provided for @dataHealthIssueEmpty.
  ///
  /// In zh_TW, this message translates to:
  /// **'目前沒有符合的項目'**
  String get dataHealthIssueEmpty;

  /// No description provided for @dataHealthMissingReleaseDate.
  ///
  /// In zh_TW, this message translates to:
  /// **'發行日期'**
  String get dataHealthMissingReleaseDate;

  /// No description provided for @dataHealthMissingCardImage.
  ///
  /// In zh_TW, this message translates to:
  /// **'卡片圖片'**
  String get dataHealthMissingCardImage;

  /// No description provided for @dataHealthMissingDetailImage.
  ///
  /// In zh_TW, this message translates to:
  /// **'詳情圖片'**
  String get dataHealthMissingDetailImage;

  /// No description provided for @dataHealthMissingFields.
  ///
  /// In zh_TW, this message translates to:
  /// **'缺少：{fields}'**
  String dataHealthMissingFields(String fields);

  /// No description provided for @dataHealthFillSkipped.
  ///
  /// In zh_TW, this message translates to:
  /// **'{count} 部未連結女優，已略過'**
  String dataHealthFillSkipped(int count);

  /// No description provided for @scrapeJobWorkNotSaved.
  ///
  /// In zh_TW, this message translates to:
  /// **'這部作品尚未儲存，無法查看詳情'**
  String get scrapeJobWorkNotSaved;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ja', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+country codes are specified.
  switch (locale.languageCode) {
    case 'ja':
      {
        switch (locale.countryCode) {
          case 'JP':
            return AppLocalizationsJaJp();
        }
        break;
      }
    case 'zh':
      {
        switch (locale.countryCode) {
          case 'CN':
            return AppLocalizationsZhCn();
          case 'TW':
            return AppLocalizationsZhTw();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ja':
      return AppLocalizationsJa();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
