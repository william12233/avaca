# AVACA UI 開發規範

這份文件是 AVACA UI 的圓角與框線單一規則。目標是讓外框和內部控制項在所有頁面、尺寸與彈窗中保持一致。

## 真正的來源

請不要在頁面裡自行建立一套圓角數值。使用以下兩個來源：

- [`lib/core/shapes.dart`](../lib/core/shapes.dart)：全域元件與非響應式頁面的形狀 token。
- [`lib/core/layout.dart`](../lib/core/layout.dart)：依可用寬度變化的版面 token。

全域 Material 預設也已在 [`lib/core/config.dart`](../lib/core/config.dart) 套用這些規則。

## 圓角規則

| 使用情境 | 應使用的 token | 目前值 |
| --- | --- | ---: |
| 一般卡片、頁面區塊、非響應式外框 | `AppShapeTokens.defaultCardRadius` | 12 |
| 一般輸入框 | `AppShapeTokens.inputRadius` | 12 |
| 下拉選單、PopupMenu | `AppShapeTokens.popupMenuRadius` | 12 |
| Dialog、BottomSheet 外框 | `AppShapeTokens.dialogRadius` | 28 |
| 會依 compact／expanded 改變大小的卡片或面板 | `tokens.cardRadius`（由 `AppLayoutPolicy.resolve` 取得） | 12／16 |

## 內外框對齊

貼著同一個外框轉角的內層元件，使用 `AppShapeTokens.insetRadius(外半徑, 實際內縮)`。例如 16 dp 外框內縮 8 dp，內框就是 8 dp。從繪製的外緣量到內緣，將佔用佈局空間的框線算進內縮。內縮超過外半徑時，對應的內角是直角。

圖片、裁切、選取輪廓與點按回饋如果共用同一條邊，沿用同一輪廓。對話框裡獨立排列的輸入欄位使用輸入框 token。膠囊、圓形頭像與獨立縮圖沿用自身的形狀。

## 設定頁控制項規則

- 同一個設定頁的選項列、輸入框、下拉選單與操作按鈕，使用 `AppLayoutTokens.controlHeight`，目前固定為 48px。
- 多行文字、動態狀態、進度、錯誤與資料摘要可以讓列高自然增加。
- 設定的單選下拉使用 `AppDropdownField`。抽屜在欄位下方留 8 dp，左右各縮 8 dp，展開時把後續設定往下推。選取項以勾選圖示標示。
- 靜態補充說明不要放在 `subtitle` 常駐顯示，改用 [`AppHelpTooltip`](../lib/components/app_help_tooltip.dart) 放在選項文字右側，與 trailing 開關或箭頭保持 8px 間距。手機單擊問號顯示，桌面滑鼠移入顯示。
- 設定分類以「主題與外觀」、「介面」、「刮削設定」、「資料管理」、「系統與關於」分組；新增選項先放入對應分類，不在主頁堆疊細節。

## 新增 UI 時的檢查

1. 先判斷元件的外層視覺框架，取得對應的 shape token。
2. 從實際內縮推導內角，讓同一輪廓的普通、焦點、選取與裁切狀態共用圓角。
3. 搜尋新增程式碼，確認沒有未命名的 `BorderRadius.circular(數字)` 或 `radius: 數字`。
4. 若是例外，使用具語意的常數、註解原因，並以 widget test 或 golden test 固定行為。
5. 至少執行 `flutter analyze` 與受影響的 widget tests。
