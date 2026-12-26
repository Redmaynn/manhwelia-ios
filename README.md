# Manhwelia iOS

Native SwiftUI iPhone and iPad app. The app does not load the Manhwelia website in a WebView.

Current native flows: published-series discovery and search, series details, published chapter list, a vertical chapter reader, and account sign-in/sign-out through Manhwelia's API. Covers and chapter pages use the URLs returned by the API/CDN, so the app does not bundle or duplicate chapter images.

## Build

On macOS with Xcode and XcodeGen:

```sh
xcodegen generate
xcodebuild -project Manhwelia.xcodeproj -scheme Manhwelia -configuration Release -sdk iphoneos CODE_SIGNING_ALLOWED=NO build
```

GitHub Actions produces an unsigned IPA artifact. An unsigned IPA cannot be installed directly on a normal iPhone; it must be signed with an Apple certificate and provisioning profile.

Backend: `https://manhwelia.com/api`
