# Changelog

## 1.8.4 - 2026-12-31

- Western actress avatars fit the actress page: catalog portraits are
  tall upper/full-body shots (Perverzija samples are 400x518-600 with
  the face near the top), and the square avatar slot's centered cover
  crop cut off the head. Avatar slots (actress page, home card, search
  thumbnail, add-page preview, data-transfer avatars) now anchor the
  crop to the top, keeping the face. Square JP avatars have no
  overflow and are unchanged; work cover images keep centered crop.

## 1.8.3 - 2026-12-29

- Actress edit page polish: the height label no longer shows the
  (cm) parenthetical in any locale; the birth-date field opens the
  year/month/day three-column wheel picker (mouse wheel steps one
  item per notch on Windows, drag and tap-to-select still work) with
  a chevron affordance and proper inner padding; body-field labels
  share one column, inputs share left/right edges, category chips
  start on the field column, the aliases value and ellipsis align
  with the fields, sub-labels indent further from the card edge than
  section headings, and the change/delete photo buttons are equal
  size flush with the action buttons above.
- Scrape-job detail long-press selection bar gains a Keep （保留）
  action beside Delete: selected review items move to Keep with the
  same semantics as a category recheck deciding keep (state becomes
  succeeded, review reason cleared, review_count decremented,
  saved_count unchanged); mixed selections only affect review items,
  the button is disabled when no review item is selected, and
  running jobs block it like item deletion.

- Cover images no longer become scene stills: MGStage sample stills
  (`cap_e_*`) are rejected as cover-route evidence, previously learned
  sample-still routes are ignored, and paired jacket evidence (pf/pb,
  ps/pl) outranks single-cover evidence. Fill-missing rescrape
  re-downloads an existing 16:9 still sitting in a jacket slot.
- 300MIUM covers download again: added the MGStage Prestige Premium
  image family (`images/prestigepremium/`, MIUM prefix hint) and fixed
  paired-route rendering when the filename carries extra digits
  (`pb_e_300mium-…`). Definitive cover misses now report as
  source-missing-cover instead of a generic download failure.

## 1.8.2 - 2026-12-28

- Data-health drill-downs: the actress/work/stored/not-stored metrics
  and the missing-fields, missing-images, missing-provenance, and
  pending-deletion tiles open lists showing what each work is missing,
  tapping through to the actress or work detail, with counts refreshed
  on return. Missing-fields/images/provenance lists offer a fill-in
  action that queues targeted fill-missing scrape jobs grouped by
  linked actress (unlinked works are skipped and reported); pending
  deletions list paths only. Job-state and source-error entries open
  the scrape-jobs page. The missing-fields and missing-images tile
  counts now count distinct affected works (a work missing two fields
  or both images counts once), so tile counts equal list lengths.
- Scrape-job detail items (including review items) tap through to the
  saved work's detail; candidates that were never saved show a plain
  not-saved message. Returning preserves the filter chip and scroll.
- Scrape-jobs selection (long press or right-click) now shows a bottom
  selection bar with the selected count, an explicit labelled delete
  button, and cancel, alongside the existing app-bar delete and
  confirmation; active jobs remain undeletable.
- Scrape-job detail checkpoint items support long-press (or right-click)
  multi-select deletion with a bottom selection bar and confirmation.
  Deleting removes only this job's checkpoint records (review items
  leave the review queue) and decrements the job counters in the same
  transaction; collected works and actresses are never deleted.
  Queued/running/waiting jobs reject item deletion; paused and
  terminal jobs allow it. Selection is kept across filter-chip
  switches.

## 1.8.1 - 2026-12-28

- Multi-select batch operations for works: the selection bar now offers
  batch storage editing (cracked/original/subtitles, quality, frame
  rate — only fields the user changes are applied, untouched fields
  keep each work's own value, applied in one transaction) and batch
  fill-missing re-scrape scoped to the selected work codes through the
  existing scrape-job queue (targeted jobs queue separately from a
  full catalog scrape of the same actress), alongside the existing
  batch delete.
- Database-upgrade protection: schema version is now explicit
  (`user_version`, target 2) with an ordered migration-step registry;
  the previous additive ensures are the v1 -> v2 baseline step. Before
  opening a database that needs migration, a verified `VACUUM INTO`
  snapshot is written to `db_snapshots/` beside the database (newest
  three kept, none taken when no migration is pending). If migration
  fails, the snapshot is restored and the app reopens at the old
  version with ensures suppressed, recording the failure; the next
  launch retries. The data-health page shows schema version and the
  latest snapshot time in a folded section.

## 1.8.0 - 2026-12-28

- Make the works, rating and new-work-check controls beside the
  actress-page avatar equal height, together exactly matching the
  avatar height, flush at the top and bottom at any width.
- Split the largest source files by responsibility without behavior
  changes: `database.dart` (2,482 lines) into model/actress/work/
  deletion part files composed as mixins, `detail_view.dart` (2,169)
  into profile/info section, dialog and birth-date-picker part
  files, and `works_view.dart` (2,144) into work-card and
  scrape-dialog part files.

## 1.7.18 - 2026-12-28

- Add actress merge with duplicate detection: the data-health page lists
  card pairs that may be the same person (same name, name/alias or alias
  matches, heavily overlapping works) and merges them after the user
  picks the surviving card. Works, tags and aliases are unioned (the
  removed name becomes an alias), ratings and bio fields keep the
  survivor's values and fill blanks, memos are concatenated, and inbox
  entries, ignores, seen-work records, tracking batch items, catalog
  profiles and finished scrape jobs move to the survivor in one
  transaction. Manual merge is also available from the actress page
  menu. Merges are refused while a scrape job is active.
- Shorten the actress-page new-work check switch label to 「新作檢查」
  and drop its hint line.
- Add a CI workflow running `flutter analyze` and the full test suite
  (including golden tests) on pushes to main and pull requests.

## 1.7.17 - 2026-12-28

- Fix the home add menu being squeezed into a narrow vertical strip: the
  40dp icon-slot size was applied to the popup menu itself instead of the
  button, wrapping menu item text vertically.
- Sweep the app for the same squeeze class: the actress-page sync switch
  and attribute chips, the work-detail storage action, inbox diagnostic
  and skipped rows, read-only detail fields, the add form, and the
  data-health grid now wrap, grow, or ellipsize instead of shrinking text
  or overflowing at narrow widths and large text scales.
- Ellipsize long app-bar titles (home, actress, works, work detail)
  instead of clipping them.

## 1.7.16 - 2026-12-28

- Add a per-actress "include in new-work check" switch on the actress page,
  on by default; retired performers can be switched off and are skipped by
  the batch check.
- Speed up the new-work check: works decisively excluded by category
  settings are remembered, so repeat checks stop paging early instead of
  re-scanning the whole catalog and re-fetching detail and category
  evidence for every excluded candidate; two actresses are now checked at
  once without raising per-host request rates.
- Show per-actress diagnostics in the check result: duration, catalog
  works discovered, and candidates actually processed.

## 1.7.15 - 2026-12-27

- Search the whole collection from home: actresses by name, alias, or tag,
  and works by code, title, series, studio, publisher, or performer.
- Add a manual new-work check from the sync icon beside search: it runs in
  the background with the percentage shown in the icon, uses lightweight
  catalog comparison, and collects newly found works into an inbox with
  seen and ignore actions.
- Show bullet release notes in the in-app update dialog, and require bullet
  release notes before a release can be packaged.

## 1.7.14 - 2026-12-12

- Open settings choices below their field in a narrower drawer that keeps neighboring rows accessible.
- Align nested corners across cards, settings, and dialogs in both standard and frosted glass themes.

## 1.7.12 - 2026-12-07

- Choose whether tapping the home screen title draws from all works or only
  saved works under Settings → Interface.

## 1.7.11 - 2026-12-05

- Show a searchable grid of portrait cards when choosing an actress for a
  single-actress image export.
- Include the original portrait in the actress folder of a single-actress ZIP,
  even when there are no saved work images.
- Remove decorative icons from settings subpages and align their labels and
  controls.

## 1.7.10 - 2026-12-05

- Apply the active Japanese category filter to existing works in missing-only
  scrapes. Record exclusions in the job while preserving the collection.
- Route FC2 covers by product ID and look up missing images directly during
  repair, even when a Japanese catalog supplied the original work metadata.

## 1.7.9 - 2026-12-05

- Require every confirmed Japanese work category to be selected before saving.
  For example, a single-performer VR work requires both Single and VR.
- Check other available sources before keeping a provisional match when the
  filter has unchecked categories. Keep unclassified works for review.
- Clarify the category filter and exclusion messages. Leaving all categories
  unchecked turns the filter off.

## 1.7.8 - 2026-12-05

- Corroborate single and shared cast across catalog sources using the same
  verified FANZA product and matching catalog metadata.
- Recognize verified photo series with sparse genre tags and check the
  credited performer against the current collection.
- Distinguish later collections that contain a work from older works included
  in it. Preserve VR classification on the original work.
- Distinguish manga adaptations from reissues of a previously released video.

## 1.7.7 - 2026-12-05

- Split export into a single actress's work images, a complete collection
  backup, and all actresses' work images. Image ZIPs group original files
  by actress and append `ps` for covers and `pl` for large images.
- Made both motion previews selectable. The left preview cuts directly from
  the list to the detail view, and the right preview slides and fades.
- Aligned trailing controls across settings, removed redundant help icons,
  and moved relevant instructions next to the controls they describe.
- Copy an actress's name by tapping it on the detail page.
- Show the scrape job summary and source progress earlier. Start preparing
  work details as the primary catalog returns pages.
- Use verified FANZA product IDs to find matching cover pairs, including
  works with suffixes and ambiguous SS codes. Recognize Japanese
  image-video labels as photo works. Retry missing images on saved works
  while preserving their collection decisions.

## 1.7.6 - 2026-12-05

- Process work details, category evidence, and cover downloads concurrently
  within an actress scrape. Ready works are saved individually, with per-site
  request limits and checkpoints for resuming a paused job.
- Decode previews to the physical size of their frames. Run crop previews in
  a background isolate and export crops from the full-resolution original.
- Split settings, database, and scraping code into focused modules and retire
  obsolete tests and generated failure screenshots.

## 1.7.5 - 2026-12-05

- Brightened the default gallery label colors. The first segment follows the
  upper-left corner, and the remaining segments join along the top edge.
- Increased the standard segment length from 14 to 21 logical pixels and
  matched the segment order to the card's editing page.

## 1.7.4 - 2026-12-05

- Added customizable label colors along the top-left edge of home gallery cards.
  The colors use the existing gallery query and are enabled by default.
- Updated the random work dialog to show the large image over a muted cover
  background, with the work code and name below it.
- Corrected Japanese work filtering so scene-size tags do not conflict with
  a work's single-performer category. Checkpoint filters now indicate selection
  through color alone.

## 1.7.3 - 2026-12-05

- Improved Japanese work classification with corroborated cast and production
  evidence. Confirmed compilations take precedence over cast size.
- Look up unresolved codes directly and check AVBase and AV-Wiki concurrently.
- Added a job action to recheck review items while preserving existing library
  entries.

## 1.7.2 - 2026-12-04

- Standardized settings spacing and opened source websites and collection rules
  in dedicated pages with collapsed Japanese, FC2, and Western sections.
- Restored right-aligned connection results and removed manual FC2CMADB profile
  URL entry from connection settings.
- Added independent portrait replacement rules and compact single-row Japanese
  category filters.

## 1.7.1 - 2026-12-04

- Reorganized scrape settings with common preferences at the top, work sources
  collapsed by default, and connection diagnostics below source settings.
- Added subtle labels for sources that can fill missing actress information or
  supplement work classification during a scrape.
- Collection category filters now show selection through inverted colors.

## 1.7.0 - 2026-12-04

- FC2 scraping now collects sellers, credited performers, and available
  runtimes. Portrait scraping prefers FC2CMADB and falls back to FC2DB.
- Japanese work scraping can fill missing runtimes from another enabled source
  after verifying the work number.
- Work details show credited performers and link to other matching local cards.
- Avatar editing supports importing an image or previewing and cropping a
  portrait cover or large image from a work on the current performer card.

## 1.6.4 - 2026-12-02

- Grouped Japanese, FC2, and Western work sources and use performer card
  labels to select them for one background scrape.
- Moved FC2 number lookup and unidentified works into the home Add menu.
- Open site verification in the in-app browser and automatically reuse accepted
  sessions.

## 1.6.3 - 2026-12-02

- Added FC2 product lookup and performer catalogs from FC2DB and FC2CMADB.
- Added StashDB performer and work scraping, source connection checks, and an
  unidentified FC2 collection with backup support.
- Added website verification prompts and locally saved verified sessions.

## 1.6.2 - 2026-11-25

- Expanded Frosted Glass to cards, search fields, controls, menus, dialogs,
  and other surfaces, with stronger blur and brighter edges.
- Gave Frosted Glass a fixed dark appearance. The Appearance options are
  disabled with an explanation while it is active, and the Default theme
  restores your saved appearance settings.
- Simplified software update dialogs. Download progress shows the percentage,
  file sizes, and a progress bar under a single status heading.

## 1.6.1 - 2026-11-25

- Frosted Glass blurs content behind toolbars and settings panels while using
  the active palette for the page background.
- Settings → Theme & Appearance has separate expandable sections for theme
  and appearance. Both theme previews show the same empty collection grid.
- The Motion Effects switch plays a short transition preview when on and
  shows before-and-after stills when off or when the system reduces motion.

## 1.6.0 - 2026-11-25

- Added selectable Default and Frosted Glass themes with side-by-side previews
  in Settings → Appearance.
- Renamed Custom Theme to Custom Palette and made both visual themes work with
  the existing display modes and AMOLED black setting.
- Added a Motion Effects switch and an interactive expand-and-collapse preview.
  Interface transitions respect the system's reduced-motion setting.

## 1.5.1 - 2026-11-25

- Unified in-app feedback for saving, importing, deleting, and other actions
  into compact, rounded messages at the bottom of the screen.
- Made messages follow the selected theme and wrap on narrow screens. New
  messages replace the current one and dismiss after three seconds.
- Shortened result messages and localized errors for scrape-job actions.

## 1.5.0 - 2026-11-22

- Tap the AVACA title on the home screen to draw a random work from the entire
  local collection and see its thumbnail, code, and title.
- Removed the divider lines above and below the rating section in the home
  filter and sort sheet.

## 1.4.8 - 2026-11-13

- Replaced actress rating dropdowns with discrete horizontal sliders while
  preserving unrated values and explicit save/cancel behavior.
- Grouped rating sorts into a collapsed home-sheet section and kept the active
  rating criterion visible when collapsed.
- Made Scrape jobs a direct Settings destination and aligned the collapsed
  System and About card headers.

## 1.4.7 - 2026-11-13

- Added private 1–10 actress ratings for face, chest, figure, and on-screen
  appeal, with an average that ignores unrated categories.
- Added home-gallery ranking by each rating and the average, including rank
  and score badges on actress cards.
- Moved alias management into the actress detail card while preserving alias
  use for work search and scraping.
- Included ratings in portable data exports and imports, with older archives
  remaining compatible.

## 1.4.5 - 2026-10-27

- Removed the unavailable Minnano scraper, connection check, image routes, and
  source-specific UI and tests.
- Made AV-Wiki the default actress-details and alias source, with AVBase kept
  as the selectable alternative; JavBus remains available for works and
  category evidence.
- Migrated legacy actress-source settings and queued scrape records to AV-Wiki
  without discarding existing data.
- Made fill-missing-only re-scrapes skip complete existing works before detail
  requests and count them as retained results.

## 1.4.4 - 2026-10-27

- Hardened Minnano requests with browser headers, session cookies, polite
  pacing, retry handling, and explicit blocked/rate-limited diagnostics.
- Added exact-code AVBase, AV-Wiki, and JavBus evidence lookups for unresolved
  category filters without collecting a second full actress catalog.
- Kept optional evidence failures reviewable without interrupting the scrape,
  while preserving partial diagnostics for configured source failures.

## 1.4.3 - 2026-10-27

- Added multi-select scrape categories for single, multiple, photo, retrospective,
  and VR works, using source-declared metadata instead of title, code, or cast
  count inference.
- Kept works with unresolved category evidence and marked them for review,
  while excluding only known non-selected categories.
- Added optional AV-Wiki catalog evidence to category matching and preserved
  legacy scrape settings as read-only compatibility data.

## 1.4.2 - 2026-10-27

- Repositioned all static help indicators to the right side of their labels,
  with consistent spacing before switches and expansion controls.
- Added layout regression coverage for the shared help-title row and scrape
  settings controls.

## 1.4.1 - 2026-10-26

- Changed work storage records to support selecting multiple storage types:
  cracked, original, and subtitles.
- Made quality and frame rate optional metadata instead of a separate saved
  switch, and added 4K quality selection.
- Migrated existing work storage state to the new model by resetting legacy
  saved flags so the new selections start unselected.

## 1.4.0 - 2026-10-25

- Added Android foreground-service support so scrape jobs continue while the app
  is minimized or the screen is locked.
- Added an ongoing localized progress notification with phase-aware progress,
  automatic cleanup on completion, and a notification link to the job detail.
- Added an attention notification for source verification so a user can reopen
  the app, complete verification, and resume the job.

## 1.3.2 - 2026-10-24

- Reorganized Settings into five focused categories so data, scraping, update,
  and about actions stay together.
- Standardized same-page controls to a shared 48px height and replaced static
  explanatory copy with compact help indicators that support tap and hover.
- Unified popup and dropdown surfaces with the app shape tokens, shortened the
  website connection test copy, and added localized regression coverage.

## 1.3.1 - 2026-10-24

- Unified rounded corners for cards, inputs, dialogs, bottom sheets, and
  framed controls across responsive pages so inner controls align with their
  containing surface.
- Added shared shape tokens, UI development guidance, and regression coverage
  to keep future pages on the same visual contract.

## 1.3.0 - 2026-10-23

- Added visible update download percentage, byte counts, and live progress in
  both the Settings page and update dialog.
- Reworked update archive extraction and data transfer to use bounded streaming
  paths, preserving checksum, archive safety, and database formats.
- Centralized dependency lifecycles with Riverpod and bounded image/cache
  resources to reduce memory use and concurrent download pressure.

## 1.2.1 - 2026-10-23

- Returned the Add action to the original manual actress-input flow.
- Removed the actress discovery/榜單 experiment and its additional source
  integrations, keeping the existing collection and scraping workflows.

## 1.2.0 - 2026-10-23

- Reworked actress discovery into a source-native 女優榜 with source tabs,
  native actress categories, pagination, keyword search, and multi-select
  collection across Minnano AV, JavBus, AvBase, AV-Wiki, and JAVDB.
- Removed artificial ranking numbers and publisher filtering from the actress
  collection flow while matching the existing AVACA card and surface styling.
- Added Minnano S1 discovery fallback and safe JAVDB availability handling for
  Cloudflare or other blocked responses.

## 1.1.0 - 2026-10-23

- Added an actress discovery page backed by the Minnano AV actress ranking,
  with keyword search, publisher filtering, ranking refresh, and multi-select
  import.
- Added duplicate-aware actress importing that uses the configured actress
  detail source and can queue work scraping for the selected actresses.
- Added localized discovery UI and source capability status in Settings.

## 1.0.0 - 2026-10-21

- Restored AVACA to the final local collection product baseline from 0.9.18.
- Removed the player, remote Server, pairing, and native playback product
  flows from the application and release surface.
- Simplified releases to one Android ARM64 APK and one Windows portable ZIP,
  each with a SHA-256 sidecar and a versioned GitHub Release asset name.

## 0.9.18 - 2026-08-27

- Extended advanced scrape rules to support complete work codes and safe
  structured work-code prefixes, with explicit boundary checks that avoid
  unrelated code matches.
- Updated English, Traditional Chinese, Simplified Chinese, Japanese, and
  Japanese-region Settings copy to explain code/prefix allow and deny rules.
- Refreshed Settings compact and expanded goldens and added policy/evaluator
  regressions covering every work matched by an allowed or denied prefix.

## 0.9.17 - 2026-08-27

- Finalized provenance-driven reuse classification with neutral mixed-family
  handling for KIBD/PPBD and concrete BEST/lineage evidence for derived works.
- Added production-path actress stress coverage across 15 major makers,
  including large frozen catalog sets for 新井リマ and 沢北みなみ.
- Added canonical identity count invariants, corrected terminal-action
  reporting, and deterministic JavBus verification pause/retry/cancel coverage.

## 0.9.16 - 2026-08-27

- Added AV-Wiki as an optional works catalog with exact search, pagination,
  metadata parsing, platform identity evidence, health checks, and safe
  transport failure handling.
- Reworked the works pipeline to union all enabled catalogs before selecting
  details, resolve typed cross-source identities, deduplicate canonical saves,
  and preserve source-scoped evidence and progress.
- Cleaned up reuse classification so concrete provenance drives decisions,
  uncertainty stays reviewable, and legacy prefix, managed-family, performer
  count, and generic edition heuristics no longer decide new works.
- Added the V4 classifier corpus, AV-Wiki fixtures, identity/provenance
  regressions, catalog-union coverage, and localized source/settings updates.

## 0.9.6 - 2026-08-23

- Added persistent scrape jobs with resumable progress, cancellation, retry
  targets, per-source tracking, event history, and snapshot-based execution
  rules.
- Added scrape-job history/detail screens, data-health diagnostics, and
  localized settings/navigation for the new workflows.
- Added database persistence and transfer coverage for scrape jobs, source
  progress, field provenance, data-health checks, and versioned scrape rules.
- Hardened scrape-session coordination, event sanitization, cancellation, and
  progress aggregation with regression coverage for concurrent and partial
  runs.

## 0.9.5 - 2026-08-23

- Added per-work storage records for saved status, video quality, and frame
  rate, including database migration and ZIP export/import persistence.
- Added saved/not-saved work filters and a Work Detail editor for maintaining
  storage records.
- Refined Detail and Work Detail responsive editing layouts, related-actress
  actions, localized labels, and navigation refresh behavior while preserving
  unsaved edits.
- Added regression coverage for storage persistence, transfer compatibility,
  work filtering, responsive layouts, and the updated Detail/Works flows.

## 0.9.4 - 2026-08-21

- Normalized V, T, and VT edition suffixes across JavBus and multi-source
  scraping so special editions collapse to the ordinary work identity and the
  ordinary detail page is fetched.
- Added deterministic leading-one DMM family hints for START and STARS work
  images, including numeric-prefix work codes.
- Broadened approved DMM evidence parsing for `pics.dmm.co.jp`, `pics`, and
  `pics_dig` route forms while canonicalizing learned downloads safely.

## 0.9.3 - 2026-08-21

- Fixed AvBase and combined JavBus/AvBase scrape progress so each source
  advances its detail counter instead of remaining at zero.
- Filtered AvBase navigation links from talent-page work collection so only
  actual work cards enter the scrape pipeline.
- Added regression coverage for source-local progress and AvBase work-link
  parsing.

## 0.9.2 - 2026-08-21

- Added AvBase as a guarded actress-details and works source, including
  pagination, metadata parsing, DMM avatar/image evidence, and deterministic
  merging with JavBus results.
- Extended learned work-image routing with evidence-derived descriptors,
  persisted candidate health, safe validation, and route-aware downloads.
- Refined source selection, scrape progress, responsive Settings and Works
  layouts, localization, and regression coverage for the new scrape and image
  flows.

## 0.9.1 - 2026-08-20

- Added learned Prefix-based work-image routing with automatic probing,
  per-Prefix persistence, manual family overrides, and safe import/export
  management from Settings.
- Hardened image probing and failure classification across supported DMM and
  MGStage families, including bounded concurrent downloads and validation that
  prevents invalid or placeholder images from being learned.
- Refined scrape progress, responsive dialogs, and localized scraping status
  text, with expanded coverage for routing, scraping, Settings, and Works UI.

## 0.9.0 - 2026-08-16

- Added related-performer metadata for works, including source links and
  local actress/alias resolution for navigation to local actress pages.
- Extended JavBus performer parsing and work persistence/merge handling while
  preserving source scope and avoiding duplicate performer records.
- Reworked Works scrape progress and result dialogs to separate actress
  details, work-source progress, and image-download outcomes with explicit
  partial-failure and completion states.
- Refined responsive Works and Work Detail layouts, related-actress
  navigation, Traditional Chinese/English/Japanese localization, and test
  coverage.

## 0.8.7 - 2026-08-15

- Made work-image routing metadata-only, added the Seikyouiku MGStage route,
  and expanded approved MGStage endpoint validation.
- Fixed scrape search-error handling when a later alias succeeds and reported
  streaming image/save progress with accurate totals and outcomes.
- Refined Detail and Works responsive layouts, including tappable private notes,
  full-row work/alias actions, and immediate alias persistence.
- Persisted scrape-prefix changes while editing settings and aligned the dialog
  controls with the current rounded visual style.

## 0.8.6 - 2026-08-15

- Changed the default JavBus detail-request interval to 600 milliseconds while
  keeping image downloads bounded and parallel with the next detail request.
- Made Minnano AV the default actress-details source and JavBus the works source;
  removed title-based and cross-source work merging rules.
- Routed approved DMM and MGStage work-image URLs from maker/publisher metadata
  and bounded page evidence without using JavBus covers or prefix-based guesses.

## 0.8.5 - 2026-08-14

- Updated scrape progress to show source names during collection and detail
  scraping, then show the work code only while downloading images.
- Started Minnano AV and JavBus work pipelines concurrently while keeping
  detail requests sequential within each source.
- Reworked work deduplication around exact titles, explicit `[特典版]` handling,
  scraped detail codes, and a Rebecca-specific shortest-code rule so
  `REBD-975` wins over `H_346REBD00975` without merging unrelated numeric codes.
- Added coverage for source overlap, title and code deduplication, progress
  phases, and image downloads receiving the resolved work code.

## 0.8.4 - 2026-08-14

- Generalized work-code canonicalization so numeric-leading aliases and differently formatted prefixes resolve to the same canonical `LETTERS-NUMBER` code without merging different numeric cores.
- Fixed Minnano AV actress scraping for direct profile pages such as 河北彩花 by resolving safe canonical actress links and preserving exact-name parsing.
- Replaced the portable Windows script updater with a native `avaca_update.exe` helper, verified archive extraction, path traversal protection, rollback, and startup validation while preserving the user's AVACA data directory.
- Added focused coverage for canonical work-code deduplication, Minnano direct profiles, and Windows update archive validation.

## 0.8.3 - 2026-08-13

- Parallelized all-source work scraping so Minnano AV and JavBus search in
  parallel, then merge results by canonical work code.
- Normalized equivalent work-code spellings such as `1start00408` and
  `start-408` to the same work while preserving deterministic Minnano AV ->
  JavBus field priority.
- Improved scrape cancellation, source failure reporting, image handling, and
  completion/result dialogs with explicit confirmation before dismissal.
- Added coverage for cross-source deduplication, cancellation cleanup, image
  source policy, verification dialogs, and responsive UI behavior.

## 0.8.2 - 2026-08-13

- Added Minnano AV (`https://www.minnano-av.com/`) as a scraping source for
  actress details and works.
- Added independent source selection: Minnano AV or JavBus for details, and a
  single source or canonical-code deduplicated aggregation for works.
- Hardened Unicode work-code normalization, source failure reporting, image
  host restrictions, cancellation, and cross-source detail-code validation.
- Verified the new settings flow on Android phone/tablet targets and retained
  the existing JavBus scraping behavior.

## 0.8.1 - 2026-08-13

- Raised the Android release build-number to 2026 so 0.8.1 can update
  manually built 0.7.10 packages that used build-number 2025.
- Improved scrape-source settings, DMM image fallback handling, and adaptive
  app-bar back-button behavior across detail pages.
- Kept versioned GitHub Release assets, SHA-256 verification, and portable
  Windows update packaging for the 0.8.1 release.

## 0.8.0 - 2026-08-13

- Added Settings > Other > Software update with current/latest version
  details, automatic checks, manual checks, and an update-now dialog.
- Added stable GitHub Release downloads with exact versioned asset names and
  SHA-256 verification for Android ARM64 and Windows x64 portable builds.
- Added Android system package installation and a Windows portable updater
  that replaces only the application bundle while preserving user data.
- Added post-update cache cleanup, rollback safeguards, Works code search, and
  responsive UI coverage for the updated settings and works flows.
- Added release checks for asset naming, checksums, and Android version
  metadata, with Android versionCode values starting at 30 and increasing per
  release.

## 0.7.10 - 2026-08-12

- Added tag-driven GitHub release packaging for versioned ARMv8-A Android APK
  and Windows x64 portable archives.
- Added a portable-folder updater command that replaces only the application
  bundle while preserving the existing %LOCALAPPDATA%\AVACA database and
  managed images.
- Standardized release asset names to include the application version, such
  as "avaca-0.7.10-arm64-v8a.apk" and "avaca-0.7.10.zip".

## 0.7.7 - 2026-08-10

- Added ZIP data export and import for actresses, works, details, and all
  managed images, with portable archive references and safe staging.
- Added duplicate-actress import resolution with work counts, avatar previews,
  and an in-app choice flow for keeping existing or imported details.
- Added the third Settings category for data transfer with localized,
  responsive controls consistent with the rest of the app.

## 0.7.5 - 2026-08-10

- Rebalanced responsive Detail and Edit layouts across compact and wide screens.
- Unified adaptive spacing and card geometry across Works, Work Detail,
  Settings, and Add while restoring the Home gallery's original card flow.
- Added CJK-aware adaptive UI Golden coverage and fixed the phone-landscape
  filter sheet overflow.
- Configured Android release signing and guarded plugin registration for
  current release builds.

## 0.7.3 - 2026-08-04

- Refined scrape settings into compact switch and count rows with consistent
  spacing, a collapsible excluded-prefix editor, and constrained-screen
  scrolling.
- Updated application text buttons to use the secondary text color while
  preserving emphasized button contrast colors.

## 0.7.2 - 2026-08-03

- Unified detail-page Edit and Delete actions under a localized overflow menu;
  edit mode now keeps only Save in the app bar, and Back cancels unsaved edits
  while restoring the persisted detail and photo state.
- Added theme-aware, content-sized Snackbar styling with configurable light,
  dark, and custom-palette backgrounds, and applied the shared presentation to
  detail and Works feedback.
- Hardened custom-theme preference loading against malformed JSON, unknown
  keys, and invalid color values.
- Aligned bundled-font tests with the current `w400` minimum application font
  weight.

## 0.7.0 - 2026-08-03

- Added actress alias management with multiple aliases per actress and
  case-insensitive alias normalization.
- Scraping now checks the canonical actress name and every saved alias,
  retries shared sources after transient failures, and deduplicates works by
  source and normalized work code.
- Added long-press multi-selection on the Works page and global work deletion
  with transactional actress-link removal and managed-image cleanup that
  preserves shared files.

## 0.6.10 - 2026-08-03

- Added JavBus scraping for actress profiles and works, including localized
  scrape controls, a configurable multi-actress threshold, and exact-name
  merging across duplicate actress pages.
- Added duplicate work-code filtering and normalization for trailing `-V`,
  `-T`, and `-VT` suffixes so variants such as STARS codes resolve correctly.
- Added safe work-image fallback attempts in the approved order: original,
  leading `1`, leading `1` with trailing `v`, and trailing `h2`, while
  rejecting placeholder images and unsafe URLs.
- Added actress avatar session/Referer handling, work detail image display,
  cleanup and database migration improvements, birthday persistence, and
  related UI/localization updates.
- Preserved the existing typography adjustments, including the manually
  selected `w400` minimum font weight.

## 0.5.7 - 2026-07-29

- Added compact, immediately applied filtering with created, modified, and
  actress-age sorting.
- Added birthday persistence, age display, and a three-wheel birthday picker
  to the detailed profile editor.
- Refined detail-page spacing, controls, tags, photo actions, and responsive
  layouts to match the rest of the app.
- Prevented the keyboard from unexpectedly reopening after physical back
  navigation.

## 0.5.2 - 2026-07-29

- Reworked settings into categorized, expandable pages with independent custom
  colors, dark-only AMOLED controls, and localized touch feedback.
- Improved responsive gallery spacing, profile layout, and Works navigation.
- Added bundled Traditional Chinese typography and broader widget coverage.
