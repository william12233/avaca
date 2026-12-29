// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get addTitle => 'Add Collection';

  @override
  String get noPhoto => 'No Photo';

  @override
  String get selectPhoto => 'Select Photo';

  @override
  String get removePhoto => 'Remove Photo';

  @override
  String get actressNameRequired => 'Actress Name (Required)';

  @override
  String get saveCard => 'Save Card';

  @override
  String get avatarImportAndCrop => 'Import and crop';

  @override
  String get avatarCropFromWork => 'Crop from a work image';

  @override
  String get avatarChooseWork => 'Choose a work';

  @override
  String get avatarChooseWorkImage => 'Choose an image to crop';

  @override
  String get avatarPortraitImage => 'Portrait cover';

  @override
  String get avatarLargeImage => 'Large image';

  @override
  String get avatarNoWorksWithImages =>
      'This performer has no works with available images.';

  @override
  String get workActresses => 'Performers';

  @override
  String get workRuntime => 'Runtime';

  @override
  String get fc2Seller => 'Seller';

  @override
  String get changePhoto => 'Change Photo';

  @override
  String get deletePhoto => 'Delete Photo';

  @override
  String get noAttributesSet => 'No Attributes Set';

  @override
  String get bodyInfo => 'Details';

  @override
  String get heightCm => 'Height';

  @override
  String get pickerYear => 'Year';

  @override
  String get pickerMonth => 'Month';

  @override
  String get pickerDay => 'Day';

  @override
  String get weightKg => 'Weight (kg)';

  @override
  String get cup => 'Cup';

  @override
  String get measurements => 'Measurements';

  @override
  String get privateNotes => 'Private Notes';

  @override
  String get noNotes => 'No Notes';

  @override
  String get confirmDeleteTitle => 'Confirm Delete?';

  @override
  String get deleteWarningWithPhoto =>
      'This cannot be undone. The photo file will also be deleted.';

  @override
  String get cancel => 'Cancel';

  @override
  String get reload => 'Reload';

  @override
  String get confirmDelete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get delete => 'Delete';

  @override
  String get appTitle => 'AVACA';

  @override
  String get search => 'Search';

  @override
  String get filterAndSort => 'Filter & Sort';

  @override
  String get filterSection => 'Filter';

  @override
  String get sortSection => 'Sort';

  @override
  String get sortCreatedDesc => 'Added (Newest)';

  @override
  String get sortCreatedAsc => 'Added (Oldest)';

  @override
  String get sortModifiedDesc => 'Modified (Newest)';

  @override
  String get sortModifiedAsc => 'Modified (Oldest)';

  @override
  String get sortAgeAsc => 'Age (Low to High)';

  @override
  String get sortAgeDesc => 'Age (High to Low)';

  @override
  String get sortRatingFace => 'Face rating (High to Low)';

  @override
  String get sortRatingChest => 'Chest rating (High to Low)';

  @override
  String get sortRatingBody => 'Figure rating (High to Low)';

  @override
  String get sortRatingCharm => 'On-screen appeal (High to Low)';

  @override
  String get sortRatingAverage => 'Average rating (High to Low)';

  @override
  String get birthDate => 'Birthday';

  @override
  String get setBirthDate => 'Set birthday';

  @override
  String get clear => 'Clear';

  @override
  String get done => 'Done';

  @override
  String ageWithBirthDate(int age, String date) {
    return 'Age $age  $date';
  }

  @override
  String get add => 'Add';

  @override
  String get settings => 'Settings';

  @override
  String get themeAndAppearance => 'Theme & Appearance';

  @override
  String get interfaceSettings => 'Interface';

  @override
  String loadFailed(String error) {
    return 'Failed to load: $error';
  }

  @override
  String get noData => 'No Data';

  @override
  String get searchNameHint => 'Search actresses, codes, titles…';

  @override
  String globalSearchActresses(int count) {
    return 'Actresses ($count)';
  }

  @override
  String globalSearchWorks(int count) {
    return 'Works ($count)';
  }

  @override
  String get searchNoResults => 'No matching actresses or works';

  @override
  String searchShowingFirst(int count) {
    return 'Showing first $count';
  }

  @override
  String get clearSearch => 'Clear search';

  @override
  String get applySettings => 'Apply Settings';

  @override
  String get appearance => 'Appearance';

  @override
  String get appearanceLockedForGlass =>
      'Frosted Glass uses a fixed dark appearance.';

  @override
  String get followSystem => 'Follow System';

  @override
  String get lightTheme => 'Light';

  @override
  String get darkTheme => 'Dark';

  @override
  String get customTheme => 'Custom Palette';

  @override
  String get visualTheme => 'Theme';

  @override
  String get visualThemeStandard => 'Default';

  @override
  String get visualThemeFrostedGlass => 'Frosted Glass';

  @override
  String get motionEffects => 'Motion Effects';

  @override
  String get motionPreviewDisable => 'Turn off motion effects';

  @override
  String get motionPreviewEnable => 'Turn on motion effects';

  @override
  String get motionEffectsSystemReduced =>
      'Your system is set to reduce motion';

  @override
  String get actressLabelBorders => 'Actress card label colors';

  @override
  String actressLabelColorPickerTitle(String label) {
    return 'Adjust $label label color';
  }

  @override
  String get appearanceSaveFailed => 'Could not save appearance settings';

  @override
  String get pureBlackAmoled => 'Pure Black AMOLED';

  @override
  String get pureBlackOnlyDark => 'Only works in dark mode';

  @override
  String get colorSurface => 'Background';

  @override
  String get colorSurfaceContainer => 'Card Background';

  @override
  String get colorOnSurface => 'Primary Text';

  @override
  String get colorOnSurfaceVariant => 'Secondary Text';

  @override
  String get colorPrimary => 'Primary Accent';

  @override
  String get colorOnPrimary => 'Text on Primary';

  @override
  String get colorOutline => 'Border / Divider';

  @override
  String get colorSnackbarBackground => 'Snackbar Background';

  @override
  String adjustColorTitle(String colorLabel) {
    return 'Adjust $colorLabel';
  }

  @override
  String get apply => 'Apply';

  @override
  String get imageReadFailedUnsupportedFormat =>
      'Failed to read image. The format may not be supported.';

  @override
  String get enterName => 'Please enter a name';

  @override
  String get collectionAdded => 'Added to collection';

  @override
  String get alreadyInCollection => 'Already in collection';

  @override
  String get dataDeleted => 'Data deleted permanently';

  @override
  String get deleteFailed => 'Delete failed';

  @override
  String get photoCroppedRememberSave => 'Photo cropped. Remember to save!';

  @override
  String get detailSaved => 'Details saved';

  @override
  String get saveFailedDuplicateName =>
      'Save failed. The name may already exist.';

  @override
  String get dataNotFound => 'Data not found';

  @override
  String get attrCensored => 'Censored';

  @override
  String get attrUncensored => 'Uncensored';

  @override
  String get attrWestern => 'Western';

  @override
  String get attrFc2 => 'FC2';

  @override
  String get attrDomestic => 'Domestic';

  @override
  String get filterAll => 'All';

  @override
  String get imageCropLoadErrorTitle => 'Image load error';

  @override
  String get close => 'Close';

  @override
  String get imageDecodeFailed => 'Failed to decode image';

  @override
  String get cropZoom => 'Zoom';

  @override
  String get cropPanX => 'Horizontal pan';

  @override
  String get cropPanY => 'Vertical pan';

  @override
  String get confirmCrop => 'Crop';

  @override
  String get language => 'Language';

  @override
  String get worksPageSize => 'Works page size';

  @override
  String get worksPageSizeSmall => 'Small';

  @override
  String get worksPageSizeLarge => 'Large';

  @override
  String get traditionalChineseTaiwan => 'Traditional Chinese (Taiwan)';

  @override
  String get english => 'English';

  @override
  String get simplifiedChinese => 'Simplified Chinese';

  @override
  String get japanese => 'Japanese';

  @override
  String get works => 'Works';

  @override
  String get relatedActresses => 'Related actresses';

  @override
  String get workStorageTitle => 'Work storage record';

  @override
  String get workStorageOptions => 'Storage types';

  @override
  String get workStorageCracked => 'Cracked';

  @override
  String get workStorageOriginal => 'Original';

  @override
  String get workStorageSubtitles => 'Subtitles';

  @override
  String get workStorageSaved => 'Saved';

  @override
  String get workStorageNotSaved => 'Not saved';

  @override
  String get workStorageQuality => 'Quality';

  @override
  String get workStorageFrameRate => 'Frame rate';

  @override
  String get workStorageSave => 'Save';

  @override
  String get workStorageUpdated => 'Work storage record updated';

  @override
  String get workStorageUpdateFailed => 'Failed to update work storage record';

  @override
  String get workStorageFilterStored => 'Saved';

  @override
  String get workStorageFilterNotStored => 'Not saved';

  @override
  String get workStorageFilterAll => 'All';

  @override
  String get aliases => 'Aliases';

  @override
  String get manageAliases => 'Manage aliases';

  @override
  String get aliasInputHint => 'Enter an alternate name';

  @override
  String get addAlias => 'Add alias';

  @override
  String get saveAliases => 'Save aliases';

  @override
  String get noAliases => 'No aliases';

  @override
  String get rating => 'Rating';

  @override
  String get ratingDialogTitle => 'Personal actress ratings';

  @override
  String get ratingFace => 'Face';

  @override
  String get ratingChest => 'Chest';

  @override
  String get ratingBody => 'Figure';

  @override
  String get ratingCharm => 'On-screen appeal';

  @override
  String get ratingAverage => 'Average';

  @override
  String get saveRating => 'Save ratings';

  @override
  String get ratingCharmDescription => 'Rate AV presence and performance';

  @override
  String get unrated => 'Unrated';

  @override
  String get ratingSaveFailed => 'Failed to save ratings';

  @override
  String get deleteWorks => 'Delete works';

  @override
  String get deleteWorksTitle => 'Delete selected works?';

  @override
  String get deleteWorksWarning =>
      'The selected works will be removed globally, including links from other actresses.';

  @override
  String worksDeleted(int count) {
    return 'Deleted $count works';
  }

  @override
  String get loadFailedGeneric => 'Failed to load';

  @override
  String actressWorksTitle(String actressName) {
    return 'Works featuring $actressName';
  }

  @override
  String get searchWorks => 'Search works';

  @override
  String get workCodeSearchHint => 'Enter a work code to search...';

  @override
  String get noMatchingWorks => 'No matching works';

  @override
  String get scrapeWorks => 'Scrape works';

  @override
  String get scrapeSettings => 'Scrape settings';

  @override
  String get scrapeExistingData => 'Existing data policy';

  @override
  String get scrapeUpdateAll => 'Update existing data';

  @override
  String get scrapeWorkCategories => 'Work categories';

  @override
  String get scrapeCategoryWhitelist => 'Collection category filter';

  @override
  String get scrapeCategoryWhitelistDescription =>
      'Exclude a work if any confirmed category is unchecked. Leaving all categories unchecked turns the filter off. Unclassified works are kept for review.';

  @override
  String get scrapeCategorySingle => 'Single';

  @override
  String get scrapeCategoryMulti => 'Multiple';

  @override
  String get scrapeCategoryPhoto => 'Photo';

  @override
  String get scrapeCategoryRetrospective => 'Retrospective';

  @override
  String get scrapeCategoryVr => 'VR';

  @override
  String get syncActressDetails => 'Sync profile details';

  @override
  String get replaceActressImage => 'Replace actress image';

  @override
  String get scrapeAvatarUnavailable => 'No usable actress image was found.';

  @override
  String get scrapeAvatarFailed =>
      'Actress image replacement failed; the previous image was kept.';

  @override
  String get fillMissingOnly => 'Only fill missing information on rescrape';

  @override
  String get startScrape => 'Start scraping';

  @override
  String get noWorks => 'No works yet';

  @override
  String get randomWork => 'Random Work';

  @override
  String get randomWorkScope => 'Home screen random work';

  @override
  String get randomWorkScopeAll => 'All works';

  @override
  String get randomWorkScopeSavedOnly => 'Saved works only';

  @override
  String get randomWorkNoSavedWorks => 'No saved works yet';

  @override
  String get randomWorkScopeSaveFailed =>
      'Could not save the random work setting';

  @override
  String durationMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get studio => 'Studio';

  @override
  String get publisher => 'Publisher';

  @override
  String get series => 'Series';

  @override
  String scrapeComplete(int saved, int excluded, int failed) {
    return 'Scrape complete: saved $saved, excluded $excluded, failed $failed';
  }

  @override
  String scrapeCancelled(int saved, int excluded, int failed) {
    return 'Scrape cancelled: saved $saved, excluded $excluded, failed $failed';
  }

  @override
  String get scrapeFailed => 'Scrape failed. Please try again.';

  @override
  String get scrapePhaseCollecting => 'Getting the work list';

  @override
  String get scrapePhaseSyncingActress => 'Syncing actress details';

  @override
  String get scrapePhaseFetchingDetails => 'Getting work details';

  @override
  String get scrapePhaseResolvingWorks => 'Merging deduplicated works';

  @override
  String get scrapePhaseSavingWorks => 'Saving works and downloading images';

  @override
  String get scrapePhaseCompleted => 'Scrape complete';

  @override
  String get scrapeSyncingTitle => 'Scraping';

  @override
  String get scrapeSyncCompleted => 'Scrape complete';

  @override
  String get scrapeSyncPartial => 'Scrape complete with some failures';

  @override
  String get scrapeSyncFailed => 'Scrape failed';

  @override
  String get scrapeSyncStopped => 'Scrape stopped';

  @override
  String get scrapeDetailsSection => 'Details';

  @override
  String get scrapeWorksSection => 'Works';

  @override
  String get scrapeDownloadSection => 'Downloads';

  @override
  String scrapeCurrentWork(String code) {
    return 'Currently processing: $code';
  }

  @override
  String get scrapeImagesLabel => 'Work images';

  @override
  String get scrapeSavedCount => 'Saved';

  @override
  String get scrapeExcludedCount => 'Excluded';

  @override
  String get scrapeFailedCount => 'Failed';

  @override
  String get scrapeStatusWaiting => 'Waiting';

  @override
  String get scrapeStatusSyncing => 'Scraping';

  @override
  String get scrapeStatusCompleted => 'Complete';

  @override
  String get scrapeStatusPartial => 'Partial';

  @override
  String get scrapeStatusFailed => 'Failed';

  @override
  String get scrapeStatusCancelled => 'Stopped';

  @override
  String get scrapeStatusNoNewWorks => 'Complete, no new works';

  @override
  String get scrapeStatusUnavailable => 'Unavailable';

  @override
  String get scrapeStatusBlocked => 'Page blocked';

  @override
  String get scrapeStatusRateLimited => 'Rate limited';

  @override
  String get scrapeStatusTimedOut => 'Timed out';

  @override
  String get stopScrape => 'Stop';

  @override
  String scrapeProgressSummary(int saved, int excluded, int failed) {
    return 'Saved $saved, excluded $excluded, failed $failed';
  }

  @override
  String scrapeFailedWorksTitle(int count) {
    return 'Failed works ($count)';
  }

  @override
  String scrapeImageFailuresTitle(int count) {
    return 'Image download failures ($count)';
  }

  @override
  String get scrapeFailureDetailsUnavailable =>
      'No source returned usable work details';

  @override
  String get scrapeFailureDetailCodeMismatch =>
      'Work detail code did not match the work';

  @override
  String get scrapeFailureInvalidCode =>
      'The work code could not be normalized';

  @override
  String get scrapeFailurePerformerCountUnavailable =>
      'Performer count was unavailable';

  @override
  String get scrapeFailureDatabaseSave => 'Work data could not be saved';

  @override
  String get scrapeImageFailureCard => 'cover image';

  @override
  String get scrapeImageFailureDetail => 'detail image';

  @override
  String get scrapeImageFailureBoth => 'cover and detail images';

  @override
  String get javBusVerificationTitle => 'JavBus verification';

  @override
  String get javBusVerificationInstructions =>
      'JavBus requires a manual regional age check. Answer every question to continue scraping in the same secure session.';

  @override
  String get javBusVerificationSubmit => 'Submit verification';

  @override
  String get settingsDataTransferTitle => 'Data transfer';

  @override
  String get settingsDataManagementTitle => 'Data management';

  @override
  String get settingsDataTransferSubtitle =>
      'Back up or restore actors, works, details, and images as a ZIP.';

  @override
  String get dataTransferExportTitle => 'Export data';

  @override
  String get dataTransferExportSingleActressImages =>
      'Single actress work images';

  @override
  String get dataTransferExportCollection => 'Complete collection backup';

  @override
  String get dataTransferExportAllActressImages => 'All actress work images';

  @override
  String get dataTransferNoWorkImages =>
      'There are no saved work images to export.';

  @override
  String get dataTransferImportTitle => 'Import data';

  @override
  String get dataTransferPreparing => 'Preparing data…';

  @override
  String get dataTransferDuplicateProgress =>
      'Waiting for duplicate-actor choices…';

  @override
  String get dataTransferWriting => 'Writing data and images…';

  @override
  String get dataTransferExportSuccess => 'Export complete.';

  @override
  String dataTransferExportSuccessWithSkippedImages(int count) {
    return 'Export complete; skipped $count unusable images.';
  }

  @override
  String get dataTransferImportSuccess => 'Import complete';

  @override
  String get dataTransferDuplicateTitle => 'Duplicate actor found';

  @override
  String get dataTransferDuplicateExplanation =>
      'Compare the avatars and work counts, then choose which actor details to use. Existing works and relations are kept.';

  @override
  String get dataTransferKeepExisting => 'Keep current details';

  @override
  String get dataTransferUseImported => 'Use imported details';

  @override
  String get dataTransferContinue => 'Continue';

  @override
  String dataTransferWorkCount(int count) {
    return 'Works: $count';
  }

  @override
  String get dataTransferArchiveTooLarge =>
      'The ZIP exceeds the supported size.';

  @override
  String get dataTransferUnsafeArchive =>
      'The ZIP contains an unsafe file path.';

  @override
  String get dataTransferCorruptArchive =>
      'The ZIP is corrupt or an image checksum failed.';

  @override
  String get dataTransferFileUnreadable =>
      'The selected file could not be read.';

  @override
  String get dataTransferActorNameConflict =>
      'The imported actor name conflicts with another record.';

  @override
  String get dataTransferBusy =>
      'Another data transfer is already in progress.';

  @override
  String get dataTransferFailed =>
      'Data transfer failed. Existing data was not changed.';

  @override
  String get settingsSystemAndAboutTitle => 'System & About';

  @override
  String get about => 'About';

  @override
  String get github => 'github';

  @override
  String get feedbackSuggestions => 'Feedback';

  @override
  String get scrapeSources => 'Scrape source websites';

  @override
  String get scrapeSourceDetailsTitle => 'Actress details source';

  @override
  String get scrapeSourceWorksTitle => 'Works source';

  @override
  String get scrapeCategoryFallbackLabel => 'Category fallback';

  @override
  String get scrapeCategoryFallbackDescription =>
      'When the category filter is on and the category is unclear, unselected sources may be checked by work code.';

  @override
  String scrapeActressDetailsFallback(String source) {
    return 'Fallback: $source';
  }

  @override
  String get scrapePortraitSupplementLabel => 'Portrait supplement';

  @override
  String get scrapeSourcePriorityHint =>
      'Select sources and drag to set priority';

  @override
  String get scrapeSourceAliasTitle => 'Actress aliases source';

  @override
  String get scrapeSourceJavBus => 'JavBus';

  @override
  String get scrapeSourceAvBase => 'AvBase';

  @override
  String get scrapeSourceAvWiki => 'AV-Wiki';

  @override
  String get scrapeSourceAll => 'All sources (merge and deduplicate by code)';

  @override
  String get scrapeSourceSaveFailed => 'Could not save scrape source settings.';

  @override
  String get scrapeSourceConnectionTitle => 'Scrape source connections';

  @override
  String get scrapeSourceRetest => 'Retest connections';

  @override
  String get scrapeSourceTesting => 'Testing…';

  @override
  String get scrapeSourceNotTested => 'Not tested';

  @override
  String get scrapeSourceConnected => 'Connected';

  @override
  String get scrapeSourceConnectionFailed => 'Connection failed';

  @override
  String get scrapeSourceVerificationRequired => 'Verification required';

  @override
  String get scrapeAliases => 'Scrape aliases';

  @override
  String get scrapeAliasesDescription =>
      'Save names found by the alias source as actress aliases, excluding the current name.';

  @override
  String get scrapePartial => 'Some sources or records could not be processed.';

  @override
  String get scrapeZeroResults => 'No new works were found.';

  @override
  String get softwareUpdate => 'Software update';

  @override
  String get currentVersion => 'Current version';

  @override
  String get latestVersion => 'Latest version';

  @override
  String get autoCheckUpdates => 'Check for updates automatically';

  @override
  String get checkForUpdates => 'Check for updates';

  @override
  String get checkingForUpdates => 'Checking for updates…';

  @override
  String get downloadingUpdate => 'Downloading update…';

  @override
  String get updateProgressIndicator => 'Download progress';

  @override
  String updateDownloadProgress(Object percent, Object received, Object total) {
    return '$percent% ($received / $total)';
  }

  @override
  String updateDownloadProgressUnknownTotal(Object received) {
    return 'Downloaded $received';
  }

  @override
  String get verifyingUpdate => 'Verifying update…';

  @override
  String get installingUpdate => 'Starting installation…';

  @override
  String get updateAvailable => 'Update available';

  @override
  String get upToDate => 'AVACA is up to date.';

  @override
  String get updateNow => 'Update now';

  @override
  String get updateLater => 'Later';

  @override
  String get updateUnavailable =>
      'No update file is available for this device.';

  @override
  String get updateCheckFailed =>
      'Could not check for updates. Try again later.';

  @override
  String get updateFailed => 'Update failed';

  @override
  String get updateDownloadFailed =>
      'The update download failed. Existing data was not changed.';

  @override
  String get updateIntegrityFailed =>
      'The update file failed verification. The update was stopped.';

  @override
  String get updateNotSupported =>
      'Automatic updates are not supported on this device.';

  @override
  String get updateInstallPermissionRequired =>
      'Allow AVACA to install apps from this source first.';

  @override
  String get updatePortableFolderNotWritable =>
      'The portable app folder is not writable. The update was stopped.';

  @override
  String get updateInstallerFailed =>
      'The updater could not start. The current version was kept.';

  @override
  String get updateDataPreserved => 'Your data and settings will be preserved.';

  @override
  String get prefixRouteRulesTitle => 'Prefix route rules';

  @override
  String get prefixRouteRulesSubtitle =>
      'View and manage image families learned from validated downloads.';

  @override
  String prefixRouteRuleCount(int count) {
    return '$count learned Prefix rules';
  }

  @override
  String get prefixRouteSearchHint => 'Search Prefix';

  @override
  String get prefixRouteNoRules =>
      'No Prefix route rules have been learned yet.';

  @override
  String get prefixRouteNoSearchResults => 'No Prefix rules match this search.';

  @override
  String get prefixRouteBestFamily => 'Priority family';

  @override
  String get prefixRouteNotAvailable => 'Not available';

  @override
  String get prefixRouteCandidates => 'Known candidates';

  @override
  String prefixRouteSuccessCount(int count) {
    return 'Successes: $count';
  }

  @override
  String prefixRouteFailureCount(int count) {
    return 'Failures: $count';
  }

  @override
  String prefixRouteLastSuccess(String time) {
    return 'Last success: $time';
  }

  @override
  String prefixRouteLastFailure(String time) {
    return 'Last failure: $time';
  }

  @override
  String get prefixRouteStatusVerified => 'Verified';

  @override
  String get prefixRouteStatusExceptions => 'Has exceptions';

  @override
  String get prefixRouteStatusPending => 'Pending validation';

  @override
  String get prefixRouteStatusProbeFailed => 'Probe failed';

  @override
  String get prefixRouteManualOverride => 'Manual override';

  @override
  String get prefixRouteAutomatic => 'Automatic';

  @override
  String get prefixRouteAutomaticDescription =>
      'Use learned candidates first, then probe the supported families when needed.';

  @override
  String get prefixRouteManualDescription =>
      'This family is tried first. Learned statistics remain available.';

  @override
  String get prefixRouteFamilyDmmStandard => 'DMM standard';

  @override
  String get prefixRouteFamilyDmmLeadingOne => 'DMM leading one';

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
  String get prefixRouteExport => 'Export rules';

  @override
  String get prefixRouteImport => 'Import rules';

  @override
  String get prefixRouteExportDialogTitle => 'Export Prefix rules';

  @override
  String get prefixRouteExportRulesOnly => 'Rules only';

  @override
  String get prefixRouteExportRulesOnlyDescription =>
      'Export families without validation statistics.';

  @override
  String get prefixRouteExportWithStatistics => 'Rules and statistics';

  @override
  String get prefixRouteExportWithStatisticsDescription =>
      'Include success, failure, and timestamp data.';

  @override
  String get prefixRouteExportSuccess => 'Prefix rules exported.';

  @override
  String get prefixRouteImportDialogTitle => 'Import Prefix rules';

  @override
  String prefixRouteImportPreview(int rules, int conflicts) {
    return 'Found $rules rules. Manual override conflicts: $conflicts.';
  }

  @override
  String get prefixRouteImportMerge => 'Merge';

  @override
  String get prefixRouteImportReplace => 'Replace';

  @override
  String prefixRouteImportSuccess(int count) {
    return 'Imported $count Prefix rules.';
  }

  @override
  String get prefixRouteOperationFailed =>
      'The Prefix route operation failed. Existing rules were not changed.';

  @override
  String get prefixRouteLoadFailed => 'Prefix route rules could not be loaded.';

  @override
  String get prefixRouteClearAutomatic => 'Clear automatic learning';

  @override
  String get prefixRouteClearAutomaticTitle => 'Clear automatic learning?';

  @override
  String get prefixRouteClearAutomaticMessage =>
      'Learned candidates and statistics will be cleared. Manual overrides and downloaded images will be kept.';

  @override
  String get prefixRouteClearAutomaticSuccess =>
      'Automatic Prefix learning was cleared.';

  @override
  String get prefixRouteReset => 'Reset learning';

  @override
  String get prefixRouteResetTitle => 'Reset this Prefix learning?';

  @override
  String get prefixRouteResetMessage =>
      'Learned candidates and statistics will be cleared. A manual override, if present, will be kept.';

  @override
  String get prefixRouteForget => 'Remove this Prefix rule';

  @override
  String get prefixRouteForgetTitle => 'Remove this Prefix rule?';

  @override
  String get prefixRouteForgetMessage =>
      'The learned data and manual override for this Prefix will be removed. Downloaded images and work data will not be changed.';

  @override
  String get workFieldProvenanceTitle => 'Field provenance';

  @override
  String get workFieldProvenanceSource => 'Source';

  @override
  String get workFieldProvenanceObservedAt => 'Observed';

  @override
  String get workFieldProvenanceUnknown => 'Unknown source';

  @override
  String get dataHealthTitle => 'Data health';

  @override
  String get dataHealthSubtitle =>
      'Check counts, missing metadata/images, provenance, pending cleanup, and scrape-source errors.';

  @override
  String dataHealthSectionUnavailable(String section) {
    return 'This section could not be loaded: $section';
  }

  @override
  String get dataHealthRefresh => 'Refresh';

  @override
  String get dataHealthActresses => 'Actresses';

  @override
  String get dataHealthWorks => 'Works';

  @override
  String get dataHealthStored => 'Stored videos';

  @override
  String get dataHealthNotStored => 'Not stored';

  @override
  String get dataHealthMetadataIssues => 'Missing work fields';

  @override
  String get dataHealthMissingImages => 'Missing image references';

  @override
  String get dataHealthMissingProvenance => 'Missing field provenance';

  @override
  String get dataHealthPendingDeletions => 'Pending file cleanup';

  @override
  String get dataHealthJobStates => 'Scrape job states';

  @override
  String get dataHealthSourceErrors => 'Source errors in the last 7 days';

  @override
  String get scrapeJobsTitle => 'Scrape jobs';

  @override
  String get scrapeJobsEmpty => 'There are no scrape jobs yet.';

  @override
  String scrapeJobsSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String get scrapeJobsDelete => 'Delete';

  @override
  String get scrapeJobsDeleteTitle => 'Delete selected scrape jobs?';

  @override
  String scrapeJobsDeleteMessage(int count) {
    return 'Delete $count completed scrape-job records? Works, actresses, and settings will not be changed.';
  }

  @override
  String get scrapeJobsDeleteActive =>
      'Running or queued jobs cannot be deleted. Select completed jobs only.';

  @override
  String scrapeJobsDeleted(int count) {
    return 'Deleted $count scrape-job records.';
  }

  @override
  String get scrapeJobsDeleteFailed => 'Could not delete scrape-job records';

  @override
  String get scrapeJobItemsDeleteTitle => 'Delete selected checkpoint works?';

  @override
  String scrapeJobItemsDeleteMessage(int count) {
    return 'Delete $count checkpoint records? They are only removed from this scrape job (review items also leave the review queue); collected works and actresses are not deleted.';
  }

  @override
  String get scrapeJobItemsDeleteActive =>
      'The job is still running, so checkpoint works cannot be deleted. Pause it or wait for it to finish.';

  @override
  String scrapeJobItemsDeleted(int count) {
    return 'Deleted $count checkpoint records.';
  }

  @override
  String get scrapeJobItemsDeleteFailed =>
      'Could not delete checkpoint records';

  @override
  String get scrapeJobItemsRetain => 'Keep';

  @override
  String scrapeJobItemsRetained(int count) {
    return 'Moved $count review works to Keep.';
  }

  @override
  String get scrapeJobItemsRetainActive =>
      'The job is still running, so review works cannot be changed. Pause it or wait for it to finish.';

  @override
  String get scrapeJobItemsRetainFailed =>
      'Could not move review works to Keep';

  @override
  String get scrapeJobActionFailed =>
      'Could not update the scrape job. Try again.';

  @override
  String get scrapeJobDetailTitle => 'Scrape job details';

  @override
  String get scrapeJobPause => 'Pause';

  @override
  String get scrapeJobResume => 'Resume';

  @override
  String get scrapeJobCancel => 'Cancel';

  @override
  String get scrapeJobRecheckReview => 'Recheck works for review';

  @override
  String get scrapeCategoryMatch => 'Matches the selected category';

  @override
  String get scrapeCategoryManualKeep => 'Manually moved to Keep';

  @override
  String get scrapeCategoryMissingEvidence => 'Insufficient category evidence';

  @override
  String get scrapeCategoryReuseSuspected =>
      'Possible reuse of earlier material';

  @override
  String get scrapeCategoryEvidenceConflict => 'Conflicting category evidence';

  @override
  String get scrapeCategorySourceUnavailable =>
      'A category source was unavailable';

  @override
  String get scrapeCategoryRetrospectiveNotSelected =>
      'Retrospective or reused work outside the selected categories';

  @override
  String get scrapeCategoryNotSelected => 'Has an unchecked category';

  @override
  String get scrapeJobRetryFailed => 'Retry failed works only';

  @override
  String get scrapeJobEvents => 'Event journal';

  @override
  String get scrapeJobDiagnostics => 'Scrape diagnostics';

  @override
  String get scrapeJobItems => 'Work checkpoints';

  @override
  String get scrapeJobNoEvents => 'No events have been recorded.';

  @override
  String get scrapeJobNoItems => 'No work checkpoints have been recorded.';

  @override
  String get scrapeJobFilterAll => 'All';

  @override
  String get scrapeJobFilterReview => 'Review';

  @override
  String get scrapeJobFilterKeep => 'Keep';

  @override
  String get scrapeJobFilterExclude => 'Exclude';

  @override
  String get scrapeJobFilterFailed => 'Failed';

  @override
  String get scrapeJobNoFilteredItems => 'No checkpoints match this filter.';

  @override
  String get scrapeJobStateReview => 'Review';

  @override
  String get scrapeJobStateQueued => 'Queued';

  @override
  String get scrapeJobStateRunning => 'Running';

  @override
  String get scrapeJobStatePaused => 'Paused';

  @override
  String get scrapeJobStateWaiting => 'Waiting for verification';

  @override
  String get scrapeJobStateSucceeded => 'Succeeded';

  @override
  String get scrapeJobStatePartial => 'Partially complete';

  @override
  String get scrapeJobStateFailed => 'Failed';

  @override
  String get scrapeJobStateCancelled => 'Cancelled';

  @override
  String get scrapeJobStateExcluded => 'Excluded';

  @override
  String scrapeJobCollectionSummary(int raw, int unique, int duplicates) {
    return 'Found $raw; unique $unique; duplicates $duplicates';
  }

  @override
  String scrapeJobDetailProgress(int current, int total) {
    return 'Details $current/$total';
  }

  @override
  String scrapeJobTerminalProgress(
    int processed,
    int total,
    int saved,
    int excluded,
    int failed,
  ) {
    return 'Processed $processed/$total; saved $saved; excluded $excluded; failed $failed';
  }

  @override
  String scrapeJobCandidateSummary(int count, int duplicates) {
    return 'Candidates $count; collection duplicates $duplicates';
  }

  @override
  String scrapeJobSupplementalEvidence(int current, int total) {
    return 'Supplemental evidence $current/$total';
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
    return 'Processed $processed/$total; kept $keep; review $review; excluded $excluded; failed $failed';
  }

  @override
  String scrapeJobRulesVersion(String version) {
    return 'Rules version: $version';
  }

  @override
  String get settingsDataHealthTitle => 'Data health';

  @override
  String get settingsScrapeJobsTitle => 'Scrape jobs';

  @override
  String get catalogFc2Lookup => 'Look up FC2 number';

  @override
  String get catalogFc2Number => 'FC2 product number';

  @override
  String get catalogInvalidFc2Number => 'Enter a valid FC2 product number.';

  @override
  String get catalogCastSelection =>
      'Choose a performer. Select one profile per site for the same person.';

  @override
  String get catalogNoCast => 'No confirmed performer was found.';

  @override
  String catalogSourceIncomplete(String sources) {
    return 'Lookup incomplete: $sources';
  }

  @override
  String get catalogImportWorks => 'Import credited works';

  @override
  String get catalogChooseCard => 'Choose a performer card';

  @override
  String get catalogSuggestedCard =>
      'Matches a name, alias, or confirmed profile';

  @override
  String get catalogNewCard => 'Create performer card';

  @override
  String get catalogBindingFailed =>
      'Could not save the profile. Check the card name and any existing source link.';

  @override
  String get catalogAddProfile => 'Add a profile from another source';

  @override
  String get catalogProfileUrl => 'FC2DB or FC2CMADB performer page URL';

  @override
  String get catalogUnidentified => 'Unidentified works';

  @override
  String get catalogSaveUnidentified => 'Save as unidentified';

  @override
  String get catalogUnidentifiedSaved => 'Work saved.';

  @override
  String get catalogAssignWork => 'Assign to performer card';

  @override
  String get catalogConfirmImport => 'Confirm import';

  @override
  String get catalogRetrySources => 'Retry sources';

  @override
  String get catalogSave => 'Save';

  @override
  String get catalogFc2AgeRequired => 'FC2DB requires age confirmation.';

  @override
  String catalogFc2ConnectionSample(String work, String cover) {
    return 'Single work: $work · Cover: $cover';
  }

  @override
  String catalogFc2ListStatus(String status) {
    return 'Works list: $status';
  }

  @override
  String get catalogPerverzijaCredit => 'Data from Perverzija DB';

  @override
  String get catalogFc2ListAvailable => 'Works list readable';

  @override
  String get catalogFc2SampleFailed =>
      'Sampled performer pages could not be read';

  @override
  String get catalogFc2SamplePages => 'Sampled performer pages';

  @override
  String get catalogRetiredSourceJob =>
      'StashDB was removed. Start a new scrape from the performer card.';

  @override
  String catalogFc2WorksDenied(int status) {
    return 'Works list denied ($status)';
  }

  @override
  String get webAccessDeniedInstructions =>
      'The website denied access to this page. Complete any verification it offers, then retest access.';

  @override
  String get webAccessStillDenied =>
      'The works list is still unavailable. The website may still be denying access.';

  @override
  String get webAccessRetest => 'Retest access';

  @override
  String get webVerificationInstructions =>
      'Complete the website’s verification, then continue in AVACA.';

  @override
  String get webVerificationContinue => 'Continue after verification';

  @override
  String get webVerificationIncomplete =>
      'The website hasn’t accepted this session yet. Finish verification and try again.';

  @override
  String get catalogJapaneseSources => 'Japanese';

  @override
  String get catalogMissingPerformanceLabels =>
      'Set a performance label on the performer card before scraping.';

  @override
  String get catalogNoEnabledSources =>
      'No enabled work source matches this performer card.';

  @override
  String get webVerificationUnavailable =>
      'This device could not open the in-app browser. Return to scraping.';

  @override
  String get catalogSkipSource => 'Skip';

  @override
  String get catalogFc2CheckingPage => 'Checking performer page…';

  @override
  String get catalogFc2BrowserInstructions =>
      'When the works list loads, retest to check whether background scraping can use this session.';

  @override
  String get catalogFc2BrowserOnly => 'Works list readable in the browser only';

  @override
  String catalogCoverCheck(String result) {
    return 'Cover: $result';
  }

  @override
  String catalogPortraitCheck(String result) {
    return 'Portrait: $result';
  }

  @override
  String get catalogImageDownloadFailed => 'Image download failed';

  @override
  String get catalogCoverMissing => 'Source has no cover';

  @override
  String get catalogFc2SignIn => 'Sign in to FC2CMADB';

  @override
  String get catalogFc2ReturnToProfile => 'Return to performer page';

  @override
  String get copyActressName => 'Copy actress name';

  @override
  String get actressNameCopied => 'Name copied';

  @override
  String get scrapeJobRetryImages => 'Retry missing images';

  @override
  String get scrapeJobSearchingActress => 'Searching for the actress';

  @override
  String scrapeJobSourcePages(String pages, int count) {
    return 'Page $pages · $count candidates';
  }

  @override
  String scrapeJobFoundCandidates(int count) {
    return '$count candidates found';
  }

  @override
  String get trackingCheckNewWorks => 'Check for new works';

  @override
  String trackingChecking(int percent, int done, int total) {
    return 'Checking $percent% ($done/$total)';
  }

  @override
  String trackingCheckingActress(
    int percent,
    int done,
    int total,
    String name,
  ) {
    return 'Checking $percent% ($done/$total) · $name';
  }

  @override
  String trackingResumePercent(int percent, int done, int total) {
    return 'Resume check $percent% ($done/$total)';
  }

  @override
  String trackingRateLimitedPercent(int percent, int done, int total) {
    return 'Rate limited, resume later $percent% ($done/$total)';
  }

  @override
  String trackingFailedPercent(int percent, int done, int total) {
    return 'Check interrupted, resume $percent% ($done/$total)';
  }

  @override
  String trackingDoneNewWorks(int count) {
    return '$count new works';
  }

  @override
  String get trackingInboxTitle => 'New works';

  @override
  String get trackingInboxEmpty => 'No new works yet';

  @override
  String get trackingStartCheck => 'Start check';

  @override
  String get trackingRecheck => 'Check again';

  @override
  String get trackingPause => 'Pause';

  @override
  String get trackingResume => 'Resume';

  @override
  String get trackingCancelCheck => 'Cancel check';

  @override
  String trackingFoundSoFar(int count) {
    return '$count new works found so far';
  }

  @override
  String get trackingSkippedTitle => 'Skipped performers';

  @override
  String get trackingSkipVerification => 'Source verification required';

  @override
  String get trackingSkipNoSource => 'No usable work source';

  @override
  String get trackingSkipScrapeInProgress => 'A scrape job is in progress';

  @override
  String get trackingSkipActressRemoved => 'Removed from the collection';

  @override
  String get trackingSkipError => 'Check failed';

  @override
  String get trackingNote =>
      'This lightweight check can miss older works a site adds later; run a full scrape for one performer when you need complete results.';

  @override
  String get trackingMarkSeen => 'Mark as seen';

  @override
  String get trackingMarkAllSeen => 'Mark all as seen';

  @override
  String get trackingDismiss => 'Ignore';

  @override
  String get trackingClearSeen => 'Clear seen';

  @override
  String get trackingOpenInbox => 'View new works';

  @override
  String get trackingNotificationTitle => 'Checking for new works';

  @override
  String get trackingIncludeActress => 'New-work check';

  @override
  String trackingExcludedCount(int count) {
    return '$count excluded (sync off)';
  }

  @override
  String trackingItemDiagnostic(
    int seconds,
    int discovered,
    int processed,
    int excluded,
  ) {
    return '${seconds}s · catalog $discovered · processed $processed (excluded $excluded)';
  }

  @override
  String get duplicateActressesTitle => 'Possible duplicate actresses';

  @override
  String get duplicateActressesEmpty => 'No possible duplicate actresses';

  @override
  String get duplicateReasonSameName => 'Same name';

  @override
  String get duplicateReasonNameAlias => 'Name matches alias';

  @override
  String get duplicateReasonAlias => 'Same alias';

  @override
  String duplicateReasonSharedWorks(int count) {
    return '$count shared works';
  }

  @override
  String actressWorksCount(int count) {
    return '$count works';
  }

  @override
  String get mergeActresses => 'Merge';

  @override
  String get mergeActressMenu => 'Merge actress';

  @override
  String get mergePickOther => 'Choose actress to merge';

  @override
  String get mergeChooseSurvivor => 'Which card to keep?';

  @override
  String get mergeSummary =>
      'Works, tags and aliases are combined, and the other name becomes an alias. Ratings and details keep the kept card, filling blanks from the other; notes from both are joined. The other card is deleted and this cannot be undone.';

  @override
  String get mergeTrackingDiffers =>
      'The new-work check switches differ; the kept card wins.';

  @override
  String get mergeConfirm => 'Merge';

  @override
  String mergeDone(String name) {
    return 'Merged into $name';
  }

  @override
  String get mergeFailed => 'Merge failed';

  @override
  String get mergeActiveJob =>
      'A scrape job is running; wait for it to finish first';

  @override
  String worksSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String get batchStorage => 'Storage';

  @override
  String batchStorageTitle(int count) {
    return 'Batch storage record ($count works)';
  }

  @override
  String get batchUnchanged => 'Keep';

  @override
  String get batchStorageHint =>
      'Only fields you change are applied; untouched fields keep each work\'s current value.';

  @override
  String batchStorageDone(int count) {
    return 'Storage record updated for $count works';
  }

  @override
  String get batchStorageFailed => 'Batch update failed';

  @override
  String get batchFillMissing => 'Fill in';

  @override
  String batchFillQueued(int count) {
    return 'Queued fill-in for $count works';
  }

  @override
  String get batchFillFailed => 'Could not queue fill-in';

  @override
  String get databaseInfoTitle => 'Database';

  @override
  String get databaseSchemaVersion => 'Schema version';

  @override
  String get databaseLastSnapshot => 'Latest upgrade snapshot';

  @override
  String get databaseNoSnapshot => 'No snapshot yet';

  @override
  String get databaseMigrationFailed =>
      'Last upgrade failed; snapshot restored';

  @override
  String get batchOptionOn => 'On';

  @override
  String get batchOptionOff => 'Off';

  @override
  String get dataHealthIssueEmpty => 'Nothing here right now';

  @override
  String get dataHealthMissingReleaseDate => 'Release date';

  @override
  String get dataHealthMissingCardImage => 'Card image';

  @override
  String get dataHealthMissingDetailImage => 'Detail image';

  @override
  String dataHealthMissingFields(String fields) {
    return 'Missing: $fields';
  }

  @override
  String dataHealthFillSkipped(int count) {
    return 'Skipped $count works with no linked actress';
  }

  @override
  String get scrapeJobWorkNotSaved =>
      'This work has not been saved yet, so there are no details to show';
}
