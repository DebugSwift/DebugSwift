<h1 align="center">DebugSwift</h1>

<p align="center">
  <img src="https://img.shields.io/badge/Platforms-iOS%2013.0+-blue.svg"/>
  <img src="https://img.shields.io/github/v/release/DebugSwift/DebugSwift?style=flat&label=Swift%20Package%20Index&color=red"/>    
  <img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2FDebugSwift%2FDebugSwift%2Fbadge%3Ftype%3Dswift-versions"/>
  <img src="https://img.shields.io/github/license/DebugSwift/DebugSwift?style=flat"/>
  </p>
  <p align="center">
  <a href="https://trendshift.io/repositories/12656" target="_blank"><img src="https://trendshift.io/api/badge/repositories/12656" alt="DebugSwift%2FDebugSwift | Trendshift" style="width: 250px; height: 55px;" width="250" height="55"/></a>
</p>

<table>
  <tr>
    <td colspan="2" align="center">
      <img width="100%" alt="DebugSwift Overview" src="https://github.com/user-attachments/assets/0b821075-eb96-4b6c-a4d0-3e3bb01bd1ba" />
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img width="100%" alt="Screenshot 1" src="https://github.com/user-attachments/assets/9b2c4805-b324-4487-805e-e990a50daf48" />
    </td>
    <td width="50%" align="center">
      <img width="100%" alt="Screenshot 2" src="https://github.com/user-attachments/assets/33b256ca-c327-4486-a47a-cdda5ebba89b" />
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img width="100%" alt="Screenshot 3" src="https://github.com/user-attachments/assets/e8544f48-96fb-47a9-b521-907086fbcce2" />
    </td>
    <td width="50%" align="center">
      <img width="100%" alt="Screenshot 4" src="https://github.com/user-attachments/assets/9e7c5e1b-a6e1-4de8-a3cc-f7581b3da2af" />
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img width="100%" alt="Screenshot 5" src="https://github.com/user-attachments/assets/0ff7c26b-a584-44b9-8986-bfe7aa96145b" />
    </td>
    <td width="50%" align="center">
      <img width="100%" alt="Screenshot 6" src="https://github.com/user-attachments/assets/6367198e-261c-42f3-8b6b-b08ca4df31f5" />
    </td>
  </tr>
  <tr>
    <td colspan="2" align="center">
      <img width="100%" alt="Screenshot 7" src="https://github.com/user-attachments/assets/9b19dc1b-c249-4044-9b68-718989b9bc63" />
    </td>
  </tr>
</table>

---

## 📋 Table of Contents

- [🚀 Features](#features)
- [🛠 Installation & Setup](#installation--setup)
- [🔧 Troubleshooting](#troubleshooting)
- [📝 Examples](#examples)
- [🔧 Configuration](#configuration)
- [🤖 AI Policy](#ai-policy)

## Requirements

- **iOS 13.0+**
- **Swift 6.0+**
- **Xcode 16.0+**

## Features

### 🌐 Network Inspector

- **HTTP Monitoring:** Capture all requests/responses with detailed logs and filtering
- **WKWebView Monitoring:** Capture `WKWebView` requests and responses
- **WebSocket Inspector:** Zero-config automatic monitoring of WebSocket connections and frames
- **GraphQL Inspector:** Inspect GraphQL operations, variables, and responses
- **HAR & cURL Export:** Export requests or sessions as HAR and cURL
- **Request Limiting:** Set thresholds to monitor and control API usage
- **Smart Content:** Automatic JSON formatting with syntax highlighting
- **Encryption Support:** Automatic decryption of encrypted API responses with AES-256/128 and custom decryptors
- **Response Modifier:** Mock or modify any API responses in real time. Adjust the response body and status based on URL or patterns, enable or disable rules individually, import/export configurations via CSV, body editor, and generate rules from live network traffic.
- **Network Injection:** Inject request delays, network/HTTP errors, and offline mocks

### ⚡ Performance

- **Real-time Metrics:** Monitor CPU, memory, and FPS in real-time
- **Memory Leak Detection:** Automatic detection of leaked ViewControllers and Views
- **Thread Checker:** Detect main thread violations with detailed stack traces
- **Performance Widget:** Overlay displaying live performance stats
- **Frame Drop Timeline:** Track FPS and frame-drop events
- **Hangs / ANR Detection:** Detect main-thread stalls with backtraces
- **Backtrace Capture:** Capture and inspect call stacks on demand
- **Super Call Checker:** Detect `UIViewController` lifecycle overrides missing `super` calls
- **Battery & Disk Monitoring:** Monitor battery usage, disk I/O, and storage
- **Memory Warning Simulation:** Simulate memory pressure on demand

### 📱 App Tools

- **Crash Reports:** Detailed crash analysis with screenshots, stack traces, and on-device symbolication
- **Console Logs:** Real-time console output monitoring and filtering, including `OSLog` (iOS 15+)
- **Device Info:** App version, build, device details, and more
- **Loaded Libraries:** Inspect dynamic libraries loaded by the app
- **Deep Links:** Test custom URL schemes and universal links
- **Simulated Location:** Override device coordinates
- **APNS Tokens:** Easy access and copying of push notification tokens
- **Custom Actions:** Add your own debugging actions and info
- **Event Timeline:** Unified stream of debug events, including your own analytics events
- **Share Diagnostics:** Preview and share a diagnostics ZIP report with optional screenshot

### 🎨 Interface Tools

- **Grid Overlay:** Visual alignment grid with customizable colors and opacity
- **View Hierarchy:** 3D interactive view hierarchy inspector
- **Touch Indicators:** Visual feedback for touch interactions
- **Animation Control:** Slow down animations for easier debugging
- **View Borders:** Highlight view boundaries with colorization
- **Dark Mode Toggle:** Toggle Dark Mode at runtime
- **UI Measurements:** Measure on-screen spacing in points
- **Color Palette Extractor:** Extract live UI colors and detect brand drift
- **Documentation Recorder:** Record app interactions with annotated screenshots — taps shown as numbered circles, scrolls as arrows. Save, copy as grid, or share recordings

### 📁 Resources

- **File Browser:** Navigate app sandbox and shared app group containers
- **UserDefaults:** View, modify, diff, and undo app preferences at runtime
- **Keychain:** Inspect keychain entries
- **HTTP Cookies:** Inspect stored HTTP cookies
- **Database Browser:** SQLite, Realm, and `.store` database inspection
- **Core Data Browser:** Browse Core Data entities and records
- **Push Notifications:** Simulate push notifications with templates and test scenarios
- **SwiftData Browser (iOS 17+):** Inspect registered SwiftData containers, browse models, inspect properties/relationships, edit values, and export JSON
- **Secure Storage Audit:** Audit insecure storage practices

### 🧪 Beta Features

Opt-in via [`enableBetaFeatures`](#beta-features) in `setup()`:

- **SwiftUI Render Tracking (`.swiftUIRenderTracking`):** Automatically detect and visualize SwiftUI view re-renders with dedicated settings screen
- **Network Session History (`.networkSessionPersistence`):** Persist sessions in SQLite with HAR export and mock import
- **Network Breakpoints (`.networkBreakpoints`):** Pause and edit live HTTP requests and responses (status code, headers, JSON body) with wildcard URL rules, a traffic-list toggle shortcut, and a minimizable countdown mini bar.
- **Agent Debug Log (`.agentDebugLog`):** Export debug logs as NDJSON for AI agents

## Installation & Setup

### 🍃 Swift Package Manager (Recommended)

Add to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/DebugSwift/DebugSwift.git", from: "1.0.0")
]
```

Or add through Xcode: `File` > `Add Package Dependencies` > Enter URL:
```
https://github.com/DebugSwift/DebugSwift
```

> ⚠️ **Keep DebugSwift out of Release builds:** With Swift Package Manager, `#if DEBUG` alone prevents DebugSwift from running at runtime, but Xcode still links the package into the Release binary if it is attached to the Release target.

- **Xcode:** Use separate App Store (`MyApp`) and Debug (`MyApp_Debug`) targets/schemes, and link `DebugSwift` only to the Debug target.
- **XcodeGen:** Share settings via `targetTemplates` and attach `DebugSwift` only to the debug target:

```yaml
targets:
  MyApp:
    templates: [MyAppBase]
  MyApp_Debug:
    templates: [MyAppBase]
    dependencies:
      - package: DebugSwift
```

### 🎯 CocoaPods

#### Option 1: Source Distribution (Standard)
Add to your `Podfile` (scoped to `Debug` so it is excluded from Release builds):

```ruby
pod 'DebugSwift', :configurations => ['Debug']
```

> ⚠️ **Note:** CocoaPods Trunk hosts releases up to **0.4.0** only. Newer 1.x releases are **not** published to Trunk, so the line above will install 0.4.0, whose API differs from the one documented in this README (1.x). To install the latest release via CocoaPods, reference the Git tag:

```ruby
pod 'DebugSwift', :git => 'https://github.com/DebugSwift/DebugSwift.git', :tag => '1.21.0', :configurations => ['Debug']
```

#### Option 2: Prebuilt Binary Distribution (Faster Builds) ⚡
Each release also ships a prebuilt static-library bundle. The asset is named **`DebugSwift-StaticLibraries.zip`** (note: the file is *not* available as `DebugSwift.xcframework.zip`):

```ruby
# ⚠️ Do NOT use this as a pod :http URL — the zip contains bare static
# libraries (.a) plus .swiftmodule bundles without headers, so CocoaPods
# cannot consume it directly. Download it manually instead:
# https://github.com/DebugSwift/DebugSwift/releases/download/1.21.0/DebugSwift-StaticLibraries.zip
```

Manual integration steps:
1. Download and unzip the bundle.
2. Link the appropriate `libDebugSwift-<device|simulator>.a` per SDK and add the matching `.swiftmodule` directory to **Swift Import Paths** (`SWIFT_INCLUDE_PATHS`), or repackage both slices into a standard `DebugSwift.xcframework` yourself.
3. Be aware that prebuilt `.swiftmodule` bundles are compiler-version dependent: they may fail to load ("module was compiled with an incompatible version") when built with a different Xcode toolchain than the one used for the release. If that happens, fall back to Option 1 with a Git tag (source build), or SPM.

### 🏗️ Bazel

DebugSwift includes a root [`BUILD.bazel`](BUILD.bazel) defining the `//DebugSwift` `swift_library` target. Reference this repository with `http_archive` / `git_repository` and add `@debug_swift//:DebugSwift` to your target's `deps`.

### 🍎 Apple Silicon Support

DebugSwift **fully supports Apple Silicon Macs** with native arm64 simulator builds! No more architecture exclusions or compatibility issues.

**Supported Architectures:**
- 📱 **iOS Device**: arm64
- 🖥️ **iOS Simulator**: arm64 (Apple Silicon) + x86_64 (Intel)

**Migration Note:** If you were using architecture exclusions like `'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'arm64'`, you can now **remove them** as they are no longer needed.

### Basic Setup

Gate imports, properties, and setup with `#if DEBUG && canImport(DebugSwift)` so Release targets compile cleanly without linking DebugSwift:

```swift
#if DEBUG && canImport(DebugSwift)
import DebugSwift
#endif

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    #if DEBUG && canImport(DebugSwift)
    private let debugSwift = DebugSwift()
    #endif
    
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        #if DEBUG && canImport(DebugSwift)
        debugSwift.setup()
        // debugSwift.setup(disable: [.leaksDetector])
        debugSwift.show()
        #endif
        
        return true
    }
}
```

### Shake to Toggle (Optional)

```swift
#if DEBUG && canImport(DebugSwift)
extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        super.motionEnded(motion, with: event)
        
        if motion == .motionShake {
            if let appDelegate = UIApplication.shared.delegate as? AppDelegate {
                appDelegate.debugSwift.toggle()
            }
        }
    }
}
#endif
```

### Open Debugger Programmatically

You can get the debug menu as a standalone `UIViewController` and present it however you like — push, present modally, embed in your own navigation. No floating ball required.

```swift
#if DEBUG && canImport(DebugSwift)
// 1. Setup (without floating ball)
DebugSwift().setup()
// Don't call .show() — no floating ball will appear

// 2. Get the debug view controller and present it yourself
let debugVC = DebugSwift.debugViewController()

// Push into your navigation stack
navigationController?.pushViewController(debugVC, animated: true)

// Or present modally
let nav = UINavigationController(rootViewController: debugVC)
present(nav, animated: true)
#endif
```

#### SwiftUI

Wrap in a `UINavigationController` so the close button and dark nav bar match the FloatingView experience:

```swift
#if DEBUG && canImport(DebugSwift)
struct DebugViewControllerRepresentable: UIViewControllerRepresentable {
    let onDismiss: () -> Void

    func makeUIViewController(context: Context) -> UINavigationController {
        let debugVC = DebugSwift.debugViewController()

        let closeButton = UIBarButtonItem(
            image: UIImage(systemName: "xmark"),
            style: .plain, target: context.coordinator,
            action: #selector(Coordinator.close)
        )
        closeButton.tintColor = .white
        debugVC.navigationItem.rightBarButtonItem = closeButton

        let nav = UINavigationController(rootViewController: debugVC)
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundColor = .black
        nav.navigationBar.standardAppearance = appearance
        nav.navigationBar.scrollEdgeAppearance = appearance
        nav.navigationBar.compactAppearance = appearance
        nav.overrideUserInterfaceStyle = .dark
        return nav
    }

    func updateUIViewController(_ uiViewController: UINavigationController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onDismiss: onDismiss) }

    class Coordinator: NSObject {
        let onDismiss: () -> Void
        init(onDismiss: @escaping () -> Void) { self.onDismiss = onDismiss }
        @objc func close() { onDismiss() }
    }
}

// Usage — fullScreenCover matches the FloatingView full-screen appearance
@State private var showDebugger = false

Button("Open Debugger") {
    DebugSwift.debugViewControllerWillPresent()
    showDebugger = true
}
// Use onDismiss: on fullScreenCover — not inside the representable — so the
// floating ball is restored even when the sheet is dismissed via Escape/swipe.
.fullScreenCover(isPresented: $showDebugger, onDismiss: {
    DebugSwift.debugViewControllerDidDismiss()
}) {
    DebugViewControllerRepresentable(onDismiss: { showDebugger = false })
        .ignoresSafeArea()
}
#endif
```

### Verify Release Builds

Before shipping to the App Store, check your `.xcarchive` (expect 0 matches) or add the `find` + `otool` checks as a Run Script Build Phase on your Release target:

```bash
find "MyApp.xcarchive/Products/Applications/MyApp.app" -iname "*DebugSwift*"
otool -ov "MyApp.xcarchive/Products/Applications/MyApp.app/MyApp" | grep -i "DebugSwift"
nm "MyApp.xcarchive/dSYMs/MyApp.app.dSYM/Contents/Resources/DWARF/MyApp" | grep -i "10DebugSwift"
```

## 🔧 Troubleshooting

### Apple Silicon Build Issues

If you encounter build errors like `error unsupported Swift architecture` or `DebugSwift.framework only contains x86_64 slice for simulator` on Apple Silicon Macs:

#### Solution 1: Update to Latest Version
Ensure you're using the latest version of DebugSwift which includes full Apple Silicon support:

```ruby
# CocoaPods (Trunk only hosts up to 0.4.0 — reference the Git tag for 1.x):
pod 'DebugSwift', :git => 'https://github.com/DebugSwift/DebugSwift.git', :tag => '1.21.0'

# Swift Package Manager — update to the latest tag:
.package(url: "https://github.com/DebugSwift/DebugSwift.git", from: "1.0.0")
```

#### Solution 2: Use Prebuilt Binary Distribution (Faster Builds)
For faster builds and guaranteed architecture compatibility, download the release asset **`DebugSwift-StaticLibraries.zip`** and integrate it manually — see [Option 2](#option-2-prebuilt-binary-distribution-faster-builds-) under Installation & Setup. Note that prebuilt `.swiftmodule` bundles may be rejected by newer Swift toolchains; in that case use the Git-tag source build above instead:

```ruby
# The old :http URL no longer exists (404):
# https://github.com/DebugSwift/DebugSwift/releases/latest/download/DebugSwift.xcframework.zip
```

#### Solution 3: Remove Architecture Exclusions
If you have custom architecture exclusions in your project, remove them:

```ruby
# Remove this from your Podfile or target configuration:
# config.build_settings['EXCLUDED_ARCHS[sdk=iphonesimulator*]'] = 'arm64'
```

#### Solution 4: Clean Build
Clean your build folder and derived data:

```bash
# Xcode
Product → Clean Build Folder (⌘⇧K)

# Command line
rm -rf ~/Library/Developer/Xcode/DerivedData
```

### Build Performance

- **XCFramework Distribution**: Up to 50% faster build times
- **Source Distribution**: Full source access and debugging capabilities

Choose XCFramework for production builds, source for active development.

## Examples

### Enhanced Hierarchy Tree for Deeper Application Insights (Beta)
Harness the Power of Visual Information within the iOS Hierarchy Tree to Uncover Intricate Layouts and Element Relationships in Your Application.

#### How to Use
Simply press and hold the circle button to reveal the Snapshot and Hierarchy for a comprehensive overview.

#### Results:
![image8](https://github.com/DebugSwift/DebugSwift/assets/31082311/fdc117a2-e9f9-4246-9e9e-fcae818b7ea1)

#### Explore Additional Details

Enhance your understanding by pressing and holding on a specific view to reveal information such as:
- Class
- Subviews
- Background Color
- Specific attributes based on the type (e.g., UILabel: Text, Font, and TextColor).

#### Results:
![image10](https://github.com/DebugSwift/DebugSwift/assets/31082311/7e9c3a8b-3d26-4b7c-b671-1894cb32e562)

### App Custom ViewControllers in Tab Bar

```swift
DebugSwift.App.shared.customControllers = {
    let controller1 = UITableViewController()
    controller1.title = "Custom TableVC 1"

    let controller2 = UITableViewController()
    controller2.title = "Custom TableVC 2"
    return [controller1, controller2]
}
```

### Custom Debug Actions

```swift
// Add custom debugging actions
DebugSwift.App.shared.customAction = {
    [
        .init(title: "Development Tools", actions: [
            .init(title: "Clear User Data") {
                UserDefaults.standard.removeObject(forKey: "userData")
            },
            .init(title: "Reset App State") {
                // Your reset logic here
            }
        ])
    ]
}
```

#### Results:
![image6](https://github.com/DebugSwift/DebugSwift/assets/31082311/f9c23835-e17e-49a8-b971-4b9880403b15)

### App Custom Data

```swift
DebugSwift.App.shared.customInfo = {
    [
        .init(
            title: "Info 1",
            infos: [
                .init(title: "title 1", subtitle: "title 2")
            ]
        )
    ]
}
```

#### Results:
![image5](https://github.com/DebugSwift/DebugSwift/assets/31082311/2a38e758-1418-4f14-805f-432d124ad071)

### APNS Token Integration

```swift
// In your AppDelegate
func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
    DebugSwift.APNSToken.didRegister(deviceToken: deviceToken)
    // Your existing token handling code
}

func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
    DebugSwift.APNSToken.didFailToRegister(error: error)
    // Your existing error handling code
}
```

### Share Diagnostics

Open **App → Share Diagnostics** (top-right share button), select sections, preview the report, and export via the system share sheet.

- **Contents & Limits:** Uses existing in-process buffers (up to 500 entries per stream, 128 KiB per section, and 5 recent crash summaries). Saved network sessions (up to 500 requests), SwiftData record counts, and a host-window screenshot are optional.
- **Privacy & Redaction:** Respects disabled capture sources and hidden tabs (`OSLog` must be enabled to include system logs). Request summaries omit paths, query strings, headers, and bodies, and no raw database or agent log files are attached (use Network HAR export for full request details).
- **Safety:** Only share data from authorized test devices and review free text for secrets before sharing, as filtering cannot guarantee their absence. The temporary ZIP archive is removed when the share sheet is dismissed.

## Configuration

### Network Filtering

```swift
// Ignore specific URLs (supports exact URLs and `*` wildcards)
DebugSwift.Network.shared.ignoredURLs = ["https://analytics.com", "https://*.tracker.com"]

// Monitor only specific URLs
DebugSwift.Network.shared.onlyURLs = ["https://api.myapp.com/v1/*"]

// Credential headers (e.g. Authorization, Cookie) are redacted in copied cURL by default
DebugSwift.Network.shared.redactCurlCredentials = false
```
```

### Network History Management

```swift
// Clear HTTP/HTTPS request history (useful when switching environments)
DebugSwift.Network.shared.clearNetworkHistory()

// Clear WebSocket connection history
await DebugSwift.Network.shared.clearWebSocketHistory()

// Clear all network data (HTTP + WebSocket)
await DebugSwift.Network.shared.clearAllNetworkData()

// Example: Clear network data when switching environments
DebugSwift.App.shared.customAction = {
    [
        .init(title: "Environment", actions: [
            .init(title: "Switch to Production") {
                // Your environment switch logic
                DebugSwift.Network.shared.clearNetworkHistory()
            },
            .init(title: "Switch to Development") {
                // Your environment switch logic
                DebugSwift.Network.shared.clearNetworkHistory()
            }
        ])
    ]
}
```

### Authentication Challenges (Client Certificates)

DebugSwift proxies requests through its own `URLSession`, so credentials set on your networking layer (e.g. Alamofire's `.authenticate(with:)`) are not used. Provide them with `authenticationChallengeHandler`:

```swift
// `credential` is the URLCredential your app builds from its client certificate
DebugSwift.Network.shared.authenticationChallengeHandler = { challenge, completion in
    guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodClientCertificate,
          challenge.protectionSpace.host == "api.myapp.com" else {
        return false
    }
    completion(.useCredential, credential)
    return true
}
```

Return `true` if you call `completion`. Return `false` without calling it to let DebugSwift continue with the registered delegate or the default handling.
If you need to use multiple hosts, you can do a `switch case`:

```swift
DebugSwift.Network.shared.authenticationChallengeHandler = { challenge, completion in
    guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodClientCertificate else {
        return false
    }
    switch challenge.protectionSpace.host {
    case "api.myapp.com":
        completion(.useCredential, apiCredential)
    case "cms.myapp.com":
        completion(.useCredential, cmsCredential)
    default:
        return false
    }
    return true
}
```


### Analytics Events

Log your app's analytics events into the Event Timeline (DebugSwift → App → Event
Timeline) to check what was sent, and with which properties, without reading console
logs. Events appear under the **Analytics** filter; tap any event to see its source,
time and payload as syntax-coloured JSON, and copy it.

```swift
// Anywhere in the app, typically inside your own analytics wrapper:
DebugSwift.Events.log(
    name: "purchase_completed",
    source: "Firebase",            // free text: the SDK or destination (optional)
    properties: ["item_id": "sku_42", "value": 9.99]
)

// Stop recording (defaults to true):
DebugSwift.Events.isEnabled = false
```

- Callable from any queue; listeners are notified on the main queue.
- Property values are stringified (`nil`/`NSNull` become `null`); nested dictionaries
  and arrays become JSON with sorted keys.
- Events are kept in the in-memory Event Timeline buffer (5,000 events).
- The Example app has an "Analytics Events Demo" screen that logs sample events.

### Custom Request Logging (gRPC and other non-URLSession transports)

DebugSwift captures `URLSession` traffic automatically, but traffic that bypasses
`URLSession` — gRPC over SwiftNIO, custom sockets, hand-rolled transports — is
invisible to the swizzler. Use `logRequest` to record those calls manually; they
show up in the Network tab next to the captured traffic and respect
`ignoredURLs`/`onlyURLs`:

```swift
// Example: logging a gRPC call from a grpc-swift client interceptor
DebugSwift.Network.shared.logRequest(
    url: URL(string: "grpc://api.example.com/example.v1.UserService/GetUser")!,
    method: "POST",
    requestHeaders: requestMetadata,
    requestBody: requestJSON.data(using: .utf8),
    responseStatusCode: status.isOk ? 200 : 500,
    responseHeaders: responseMetadata,
    responseBody: responseJSON.data(using: .utf8),
    error: transportError,
    startTime: callStartDate,
    endTime: Date()
)
```

### Manual URLSessionConfiguration Injection

If you create `URLSessionConfiguration` instances **before** calling `DebugSwift.setup()`, you can manually inject the network monitoring protocol:

```swift
// Option 1: Inject into existing configuration
let config = URLSessionConfiguration.default
DebugSwift.Network.shared.injectIntoConfiguration(config)
let session = URLSession(configuration: config)

// Option 2: Get pre-configured default configuration
let config = DebugSwift.Network.shared.defaultConfiguration()
let session = URLSession(configuration: config)

// Option 3: Get pre-configured ephemeral configuration
let config = DebugSwift.Network.shared.ephemeralConfiguration()
let session = URLSession(configuration: config)

// Option 4: Direct protocol class injection (advanced)
var config = URLSessionConfiguration.default
var protocolClasses = config.protocolClasses ?? []
protocolClasses.insert(CustomHTTPProtocol.self, at: 0)
config.protocolClasses = protocolClasses
```

**Note:** This is particularly useful when migrating from other network debugging tools like Netfox or when working with pre-existing URLSession configurations.

### Network Encryption/Decryption

DebugSwift supports automatic decryption of encrypted API responses, making it easier to debug apps with end-to-end encryption.

```swift
// Enable decryption feature
DebugSwift.Network.shared.setDecryptionEnabled(true)

// Register decryption key for specific API endpoints
if let key = "your-32-byte-aes-key-here-123456".data(using: .utf8) {
    DebugSwift.Network.shared.registerDecryptionKey(for: "api.example.com", key: key)
}

// Register custom decryptor for complex encryption schemes
DebugSwift.Network.shared.registerCustomDecryptor(for: "api.myapp.com") { encryptedData in
    // Your custom decryption logic here
    return customDecrypt(encryptedData)
}
```

### Selective Features

```swift
debugSwift.setup(
    hideFeatures: [.performance, .interface], // .network, .performance, .interface, .resources, .app
    disable: [.leaksDetector, .console]       // .network, .webSocket, .wkWebView, .location, .views,
                                              // .crashManager, .leaksDetector, .console, .pushNotifications,
                                              // .swiftUIRender, .orientationForwarding, .superCallDetector
)
```

### Beta Features

```swift
// Enable beta features (disabled by default)
debugSwift.setup(
    enableBetaFeatures: [
        .swiftUIRenderTracking,      // Enable experimental SwiftUI render tracking
        .networkSessionPersistence,  // Enable experimental network session history
        .networkBreakpoints,         // Enable experimental live HTTP request/response breakpoints
        .agentDebugLog               // Enable experimental NDJSON log export for AI agents
    ]
)
```

### Core Data Browser

```swift
// Register a container, single context, or multiple labeled contexts
DebugSwift.Resources.shared.configureCoreData(container: persistentContainer)
// DebugSwift.Resources.shared.configureCoreData(contexts: ["Main": mainContext])

// Optional: lock browser editing
DebugSwift.Resources.shared.coreDataReadOnly = true
```

### SwiftData Browser (iOS 17+)

```swift
import SwiftData

// Define your model registrations
let swiftDataModels: [SwiftDataModelRegistration] = [
    .init(Trip.self),
    .init(Accommodation.self)
]

// Register one or more containers
DebugSwift.Resources.shared.configureSwiftData(contexts: [
    .init(name: "Main", container: appModelContainer, models: swiftDataModels)
])

// Optional: lock browser editing
DebugSwift.Resources.shared.swiftDataReadOnly = true
```

### App Group Configuration

```swift
// Configure app groups for file browser access
DebugSwift.Resources.shared.configureAppGroups([
    "group.com.yourcompany.yourapp"
])
```

### Performance Monitoring

```swift
// Configure memory leak detection
DebugSwift.Performance.shared.leakDetector.onDetect(detectionDelay: 1) { leakData in
    print("🔴 Memory leak detected: \(leakData.message)")
}
DebugSwift.Performance.shared.leakDetector.ignoredViewControllerClassNames = ["LegacyVC"]

// Performance chart window (default: 120s)
DebugSwift.Performance.Chart.setTimeWindow(minutes: 5)

// Thread checker & missing super-call checker
DebugSwift.Performance.ThreadChecker.enable()
DebugSwift.Performance.SuperCallChecker.onDetect { violation in
    print("⚠️ Missing super call: \(violation)")
}

// Programmatic backtrace capture (SE-0419)
DebugSwift.Performance.Backtrace.capture(label: "Checkout")

// Battery & disk write monitoring (call DiskWriteTracker.install() once at launch)
DebugSwift.Performance.shared.isBatteryMonitoringEnabled = true
DiskWriteTracker.install()
```

The Performance screen and floating HUD show resident set size (RSS) by default.
Set the metric on the main actor to monitor the app's physical memory footprint.

```swift
DebugSwift.Performance.Memory.metric = .physFootprint
```

You can switch back to `.rss` at runtime. The next sample starts a fresh memory
chart and resets the peak and minimum. If the selected metric is unavailable,
DebugSwift skips that sample. The Performance screen uses the same absolute
usage bands for either metric (below 200 MB, 200 to below 500 MB, and 500 MB
or more). These colors indicate measured usage, independently of system memory warnings.

### Color Palette & UI Measurements

```swift
// Register brand colors for drift detection and extract the live palette
DebugSwift.ColorPalette.brandColors = [.systemBlue, .systemGreen]
let snapshot = DebugSwift.ColorPalette.extract()

// Toggle the interactive UI spacing measurement overlay
DebugSwift.Measurement.toggle()
```

### Push Notification Simulation

```swift
// Enable push notification simulation
DebugSwift.PushNotification.enableSimulation()

// Simulate a notification
DebugSwift.PushNotification.simulate(
    title: "Test Notification",
    body: "This is a test notification"
)
```

### SwiftUI Render Tracking (Beta)

⚠️ **Beta Feature**: SwiftUI render tracking is experimental and must be enabled explicitly.

```swift
// First enable the beta feature in setup
debugSwift.setup(enableBetaFeatures: [.swiftUIRenderTracking])

// Then enable SwiftUI render tracking
DebugSwift.SwiftUIRender.shared.isEnabled = true

// Configure persistent overlays (stay visible until manually cleared)
DebugSwift.SwiftUIRender.shared.persistentOverlays = true

// Set overlay style (border, borderWithCount, none)
DebugSwift.SwiftUIRender.shared.overlayStyle = .borderWithCount

// Configure overlay duration
DebugSwift.SwiftUIRender.shared.overlayDuration = 1.0

// Enable console logging
DebugSwift.SwiftUIRender.shared.loggingEnabled = true

// Clear render statistics
DebugSwift.SwiftUIRender.shared.clearStats()

// Clear persistent overlays
DebugSwift.SwiftUIRender.shared.clearPersistentOverlays()
```

### Network Session History (Beta)

⚠️ **Beta Feature**: Network session history is experimental and must be enabled explicitly. It uses SQLite starting with iOS 13.

```swift
debugSwift.setup(enableBetaFeatures: [.networkSessionPersistence])

// Optional: retention period, write batch size, and payload compression (.lzfse or .uncompressed)
DebugSwift.Network.configureSessionHistory(
    retentionDays: 14,
    batchSize: 1,
    compressionMethod: .lzfse
)
```

After enabled, the Session History menu appears in the top toolbar. DebugSwift shows all captured network sessions within the retention period (default: 7 days), supports exporting sessions as HAR, and lets you import a full session into Response Modifier rules to mock the complete API state from that session.

### Agent Debug Log (Beta)

⚠️ **Beta Feature**: Streams network logs, crashes, console/stderr output, and debug events as NDJSON to `Documents/agent-debug.ndjson` (override with the `AGENT_DEBUG_LOG_PATH` environment variable) so AI agents can pull diagnostics from a simulator or device.

```swift
debugSwift.setup(enableBetaFeatures: [.agentDebugLog])
```

### Network Breakpoints (Beta)

⚠️ **Beta Feature**: Network breakpoints are experimental and must be enabled explicitly.

```swift
debugSwift.setup(enableBetaFeatures: [.networkBreakpoints])
```

Once enabled in `setup`, the breakpoint toggle shortcut appears in the Network traffic list (tap to toggle global breakpoints on/off, long-press to manage rules) and the **Breakpoints** section appears in **Network → Injection Settings**. Global interception stays off by default until toggled on.

- **Rule matching**: Wildcard URL patterns (`*`, `?`), optional HTTP method filter, and independent **Request** / **Response** phase switches, persisted across launches.
- **Live editing**: Pause matching traffic in a FIFO queue to edit HTTP status codes, headers, and UTF-8/JSON bodies (binary payloads are preserved read-only), then **Execute**, **Cancel**, **Abort**, or **Reset**.
- **Floating Mini Bar**: Minimize an active breakpoint sheet into a floating bar with a live 60-second auto-resume countdown and quick actions.
- **Injection precedence**: When an enabled breakpoint rule matches a request (request-only, response-only, or both), it takes precedence over overlapping Delay Injection, Failure Injection, and Response Modifier/Rewrite rules for that request.

---

## ⭐ Support the Project

If you find DebugSwift helpful, please consider giving us a star on GitHub! Your support helps us continue improving and adding new features.

[![GitHub stars](https://img.shields.io/github/stars/DebugSwift/DebugSwift.svg?style=social&label=Star)](https://github.com/DebugSwift/DebugSwift)

<a href="https://starmapper.bruniaux.com/debugswift/debugswift">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://starmapper.bruniaux.com/api/map-image/debugswift/debugswift?theme=dark" />
    <source media="(prefers-color-scheme: light)" srcset="https://starmapper.bruniaux.com/api/map-image/debugswift/debugswift?theme=light" />
    <img alt="StarMapper" src="https://starmapper.bruniaux.com/api/map-image/debugswift/debugswift" />
  </picture>
</a>

## Contributors

Our contributors have made this project possible. Thank you!

<a href="https://github.com/DebugSwift/DebugSwift/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=DebugSwift/DebugSwift" />
</a>

## Contributing

Contributions are welcome! If you have suggestions, improvements, or bug fixes, please submit a pull request. Let's make DebugSwift even more powerful together!

### AI Policy

AI is welcome as an assistant, not a replacement for engineering judgment. To protect DebugSwift's code quality, security, and maintainability:

- **Disclose AI usage** explicitly in your pull request.
- **Test your changes** thoroughly before opening a PR.
- **Prioritize human intuition and reviewer feedback** over AI output.
- **Own every line**—PRs that neglect code quality, security, or side effects will be rejected.

Read the full policy in [AI_POLICY.md](AI_POLICY.md).

## Repo Activity

![Alt](https://repobeats.axiom.co/api/embed/53a4d8a27ad851f52451b14b9a1671e7124f88e8.svg "Repobeats analytics image")

## Star History

[![Star History Chart](https://star-history.dera.page/svg?repos=DebugSwift/DebugSwift&type=Date)](https://star-history.dera.page/#DebugSwift/DebugSwift&type=Date)

## License

DebugSwift is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## References

- [InAppViewDebugger](https://github.com/indragiek/InAppViewDebugger) 
- [CocoaDebug](https://github.com/CocoaDebug/CocoaDebug) 
- [DBDebugToolkit](https://github.com/dbukowski/DBDebugToolkit)
- [LeakedViewControllerDetector](https://github.com/Janneman84/LeakedViewControllerDetector)
