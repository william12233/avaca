# AVACA

AVACA 是一款把女優資料、作品、封面和私人筆記保存在裝置上的收藏管理 App。你可以手動建立收藏，也能讓 AVACA 在背景從多個來源整理作品、補齊資料與圖片。

[下載 Android ARM64 或 Windows x64 免安裝版](https://github.com/william12233/avaca/releases/latest)

以下畫面使用虛構收藏、示意插圖與刮削結果。

## 收藏首頁與隨機作品

在首頁按姓名搜尋，或依標籤篩選、按新增時間、年齡或評價排序。卡片邊角的色標可用來辨識分類。**點首頁左上角的 AVACA 標題**，就會從本機作品收藏抽出一部，顯示作品圖、番號與片名。

<p>
  <img src="docs/screenshots/collection.png" width="31%" alt="收藏首頁，顯示女優卡片與分類色標" />
  <img src="docs/screenshots/collection-filter.png" width="31%" alt="收藏首頁的篩選與排序選單" />
  <img src="docs/screenshots/random-work.png" width="31%" alt="點首頁標題後顯示的隨機作品、圖片、番號與片名" />
</p>

## 新增收藏與女優詳情

從首頁的「＋」新增女優卡片，自訂姓名和頭像。女優詳情可編輯資料、標籤、別名、評價與私人筆記，也能從已收藏的作品圖裁切頭像。點女優姓名可複製，點「作品」可進入該女優的作品清單。

<p>
  <img src="docs/screenshots/add-collection.png" width="40%" alt="新增收藏頁面，提供選擇照片、輸入姓名和儲存卡片" />
  <img src="docs/screenshots/actress-detail.png" width="40%" alt="女優詳情頁面，顯示作品入口、評價、別名與私人筆記" />
</p>

## 作品清單與作品詳情

作品清單以封面、片名、番號與發行日期呈現，可按番號搜尋、篩選已儲存或未儲存的作品，也能長按多選。點封面可查看大圖、片長、製作商、發行商和系列，有對應收藏的演出者也能直接點進女優卡片。

點作品詳情右上角的儲存狀態，可記錄破解、原檔、字幕、畫質與幀率，方便回到清單時篩選。

<p>
  <img src="docs/screenshots/works.png" width="31%" alt="作品清單，顯示封面、片名、番號與發行日期" />
  <img src="docs/screenshots/work-detail.png" width="31%" alt="作品詳情，顯示大圖、發行資料與演出者" />
  <img src="docs/screenshots/work-storage.png" width="31%" alt="作品儲存記錄，顯示儲存項目、畫質與幀率" />
</p>

## 多來源刮削與分類篩選

從作品清單右上角選「刮削作品」即可開始。AVACA 依女優卡片的標籤使用已啟用的來源。日系有 **3 個**網站，FC2 有 **2 個**，歐美有 **1 個**作品目錄和 **1 個**頭像輔助來源。

- **先去重，再補資料。** 多站搜到的候選會依番號和版本線索比對。同一作品只建立一筆，其他來源可補上缺漏的詳情、片長或圖片。
- **按番號補查分類證據。** AVACA 會交叉核對演出名單、作品標籤及版本關係。已啟用分類篩選時，證據不足的作品也可能向未勾選的日系來源補查。
- **依所選分類收錄。** 到「設定 → 刮削設定 → 收藏分類篩選 → 日系」可勾選單體、多人、寫真、回顧與 VR。已確認的類型都要勾選才會保留，例如「單體＋VR」需要同時勾選兩項。全不勾選會停用篩選。證據不足的作品會保留並標為「待檢視」，可以再重新判定。
- **從刮削工作追蹤結果。** 詳情會顯示候選、重複筆數、補查進度和各作品的判定原因。可以暫停並從檢查點繼續，也可依工作結果只重試失敗作品或缺少的圖片。二次刮削可選擇只補缺少的資料，沿用既有收藏。

<p>
  <img src="docs/screenshots/works-menu.png" width="30%" alt="作品清單選單，可啟動刮削或開啟刮削工作" />
  <img src="docs/screenshots/scrape-jobs.png" width="30%" alt="刮削工作清單，顯示部分完成、成功和暫停等狀態" />
  <img src="docs/screenshots/scrape-job-detail.png" width="30%" alt="刮削工作詳情，顯示去重、補查、作品檢查點與重新判定操作" />
</p>

## FC2 番號查詢與演出者比對

首頁的「＋」也能開啟「FC2 番號查詢」和「未辨識作品」。輸入番號可查作品與演出者。一時無法確認演出者的作品可先放入未辨識清單，之後再指定女優卡片。歐美刮削可用姓名或別名搜尋，確認對應的演出者資料。

<p>
  <img src="docs/screenshots/fc2-lookup.png" width="31%" alt="FC2 番號查詢結果，有片長、販賣者及存到未辨識的入口" />
  <img src="docs/screenshots/unidentified-works.png" width="31%" alt="未辨識作品清單，可以將作品指派給女優卡片" />
  <img src="docs/screenshots/performer-lookup.png" width="31%" alt="歐美演出者比對，以姓名或別名搜尋候選資料" />
</p>

## 設定

設定首頁可進入主題與外觀、介面、刮削、資料管理及系統資訊。資料管理支援 ZIP 備份與還原，也能單獨匯出一位女優或所有女優的作品圖片。

<img src="docs/screenshots/settings.png" width="38%" alt="設定首頁，顯示主題與外觀、介面、刮削設定、資料管理及系統與關於" />

## 致謝

- 感謝提供日系、FC2、歐美作品與頭像資料的來源。
- 感謝提供跨平台框架、本機資料庫與繁體中文字型的開源專案。[Flutter](https://flutter.dev/) · [SQLite](https://sqlite.org/) · [Noto Sans CJK](https://github.com/notofonts/noto-cjk)
- 發佈流程參考自 [Wynime](https://github.com/william12233/Wynime)。
- 感謝協助撰寫本頁與擷取截圖的 [OpenAI Codex](https://openai.com/codex/)。
