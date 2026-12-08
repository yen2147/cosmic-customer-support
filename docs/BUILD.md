# 建置與發佈 Build & Release

需求：Godot 4.7.x 與對應的 export templates（`godot --headless --path . ...`）。
所有預設都在 `export_presets.cfg`。輸出到 `build/`（不納入版本控制）。

## Web（主要 Demo）

```bash
sh tools/deploy_web.sh        # 測試 → 匯出 → 推到 gh-pages 分支
```

- 不使用執行緒（`variant/thread_support=false`），因此**不需要** COOP/COEP 標頭，可以直接放在 GitHub Pages。
- 首次載入約 9 MB（gzip 後；wasm 原始 39 MB 是 Godot 引擎本體）。
- 存檔存在瀏覽器的 IndexedDB（`user://`）。清除網站資料會清除存檔。
- iOS Safari 需要使用者先點擊一次才會播放聲音（瀏覽器政策）。

## Android

```bash
godot --headless --path . --export-debug "Android" build/android/CosmicCustomerSupport.apk
```

- 目前用 **debug keystore** 簽章（可以安裝測試，不能上架）。
- 套件名稱 `com.cosmicsupport.realitynotresponding`，arm64-v8a + armeabi-v7a，minSdk 依 Godot 4.7 預設。
- **上架 Google Play 需要使用者提供**（請勿把這些檔案提交到 git）：
  1. Release keystore（`keytool -genkeypair -v -keystore release.keystore -alias cosmic -keyalg RSA -keysize 2048 -validity 10000`）。
  2. 在 Godot 編輯器 → 編輯器設定 → Export → Android 填入 release keystore 路徑、別名、密碼；或使用環境變數
     `GODOT_ANDROID_KEYSTORE_RELEASE_PATH` / `_USER` / `_PASSWORD`。
  3. AAB：`godot --install-android-build-template` 後，用預設 "Android AAB (Play Store)" 匯出。
  4. Google Play Console 開發者帳號（需付費註冊）。

## iOS

- `export_presets.cfg` 已設定只產生 Xcode 專案（`export_project_only=true`）。
- **目前無法在此環境匯出**：Godot 要求填入 Apple Developer **Team ID**，而且這台機器只有 Command Line Tools，沒有完整的 Xcode。
- 需要使用者提供或準備：
  1. 完整版 Xcode（Mac App Store）。
  2. Apple Developer Program 帳號（付費），以及 Team ID（10 碼）。
  3. 填入 `application/app_store_team_id` 後執行：
     `godot --headless --path . --export-debug "iOS" build/ios/CosmicCustomerSupport.xcodeproj`
  4. 用 Xcode 開啟，選擇簽章 Team，在實機或模擬器執行；上架用 Archive → App Store Connect。
- **尚未進行任何 iOS 實機或模擬器測試。** Web 版在 iPhone Safari 上的行為也還需要真機驗證（見 PLATFORM_TESTS.md）。

## Windows

```bash
godot --headless --path . --export-release "Windows Desktop" build/windows/CosmicCustomerSupport.exe
```

- 單一 exe（pck 內嵌），x86_64。
- 未做程式碼簽章，Windows SmartScreen 會警告「未知的發行者」。
- 正式發佈需要使用者提供程式碼簽章憑證（OV/EV），以及 `signtool` 或 Godot 的 codesign 設定。
- **尚未在 Windows 上執行測試**（開發機是 macOS，沒有 Wine）。

## macOS

```bash
godot --headless --path . --export-release "macOS" build/macos/CosmicCustomerSupport.zip
```

- Universal（Intel + Apple Silicon），ad-hoc 簽章。可以在本機執行；在其他 Mac 上會被 Gatekeeper 阻擋（需右鍵 → 打開）。
- 正式發佈需要使用者提供：
  - Apple Developer ID Application 憑證。
  - 用於公證（notarization）的 Apple ID 加 App 專用密碼或 API Key。
  - 填入 `codesign/identity` 與 `notarization/*` 後匯出。
- **請勿把憑證、密碼、API Key 提交到 git。** Godot 會把敏感匯出設定存在 `.godot/export_credentials.cfg`，已被 `.gitignore` 排除。

## 版本號

`project.godot` 的 `config/version`、`src/autoload/game.gd` 的 `VERSION`、`export_presets.cfg` 各平台的版本欄位要一起更新。
同時更新 [CHANGELOG.md](../CHANGELOG.md)。
