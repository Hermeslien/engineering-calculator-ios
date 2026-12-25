# 工程計算機

以 SwiftUI 寫成的 iPhone 工程計算機，支援直式、橫式與深色模式。App 不連網，也不蒐集資料。

## 功能

- **計算**：輸入整條算式，可點選移動游標，結果即時預覽。含三角與反三角、雙曲、對數、次方根、階乘、排列組合、gcd、mod、記憶、物理常數（CODATA 2022）和最近 60 筆歷史。角度可選 DEG、RAD、GRA；結果可顯示為小數、分數、科學、工程或度分秒。
- **進位**：BIN、OCT、DEC、HEX 同步顯示；8、16、32、64 位元，有號或無號；AND、OR、XOR、NOT、位移。
- **換算**：13 類單位，包含坪、甲、台斤、台兩、kgf/cm²、冷凍噸。
- **方程式**：一元二次、一元三次（含複數根）、二元與三元一次聯立。

## 下載

到 [Releases](https://github.com/Hermeslien/engineering-calculator-ios/releases/latest) 選擇檔案：

**`EngCalc-Simulator.zip`**（Mac 的 iPhone 模擬器，需要 Xcode，不需要 Apple 帳號）

1. 解壓縮，得到 `EngCalc.app`。
2. 開啟 Simulator，啟動一台 iOS 17 以上的 iPhone。
3. 把 `EngCalc.app` 拖進模擬器視窗。

**`EngCalc-unsigned.ipa`**（iPhone，iOS 17 以上）

這個檔案尚未簽章，不能直接安裝，須先用自己的 Apple 帳號簽章，例如透過 Sideloadly 或 AltStore。這些是第三方工具，會要求登入 Apple 帳號，建議不要使用主要帳號。以免費帳號簽章的 App 每 7 天要重新簽章。

## 網頁版

`web/index.html` 是單一檔案的網頁版，計算功能與 App 相同，不需安裝或編譯。下載後用瀏覽器開啟即可。字型由 Google Fonts 載入，離線時改用系統字型。

## Agent 版

`web/agent.html` 讓你用中文描述工程問題，由 Claude 拆解步驟並呼叫工具，數字則由與網頁版相同的引擎計算。

- **工具**：`calculate`（算式）、`convert_unit`（換算）、`solve_equation`（方程式）、`integer_base`（進位與位元運算）。
- **符號鍵盤**：內建數字符號與單位按鍵，可切換到手機的文字鍵盤。
- **直接計算**：純算式按 = 立刻算出，不使用模型。三角函數以度計算。
- **接續計算**：每個結果都有代號（r1、r2…），後續步驟以代號引用，保留完整精度。
- **自行修正**：工具出錯時，錯誤訊息會傳回給模型，由它修正後重試。
- **可核對**：每次工具呼叫的輸入與結果都列在答案上方。

此頁須發佈為 Claude artifact 並宣告 `sample` 能力，使用開啟者自己的 Claude 用量，不需要 API 金鑰。問題內容會送給 Claude。直接用瀏覽器開啟檔案時沒有模型可用，只能計算純算式。

引擎從 `web/index.html` 複製而來，修改時兩份要同步。測試會檢查是否一致：

```sh
node --test web/agent.test.mjs
```

## 從原始碼執行

需要 Xcode 16 以上，App 支援 iOS 17 以上。

1. 用 Xcode 開啟 `EngCalc.xcodeproj`。
2. 選一個 iPhone 模擬器，按 Run。
3. 要裝到實體 iPhone，先在 target 的 Signing & Capabilities 選擇自己的 Team。若 Bundle Identifier `com.hermeslien.engcalc` 已被使用，請換一個。

只測試運算核心：

```sh
swift test --package-path CalcCore
```

## 架構

| 路徑 | 內容 |
| --- | --- |
| `CalcCore/` | 不依賴 UI 的 Swift 套件：算式剖析、格式化、進位、單位、方程式與測試 |
| `EngCalc/` | SwiftUI 介面與 App 狀態 |
| `web/` | 網頁版與 Agent 版 |
| `.github/workflows/ci.yml` | 推送時執行測試並編譯 App |
| `.github/workflows/release.yml` | 在 Actions → Release → Run workflow 輸入版本號，即編譯並發佈下載檔 |

## 運算規則

- 省略乘號的乘法先算：`1÷2π` 等於 `1÷(2π)`。
- 連續次方由右往左算：`2^3^2` 等於 512。
- `−2^2` 等於 −4。
- 三角函數在 90° 倍數時傳回精確值，`tan 90°` 顯示無定義。
