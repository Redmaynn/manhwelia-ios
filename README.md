# Manhwelia iOS

Native SwiftUI iPhone and iPad app. The app does not load the Manhwelia website in a WebView.

Current native flows: home feed and announcements, series discovery/search/details, published chapter lists, vertical/single/double page reading, saved reader preferences and reading progress, favorites/ratings, comments/replies/reactions, account login/registration/password reset, notifications, and support requests. Covers and chapter pages use the URLs returned by the API/CDN, so the app does not bundle or duplicate chapter images.

The account screen also links to the site's privacy policy and terms. Registration and password-reset inputs follow the server's documented validation rules. The native v1 does not yet include the admin panel/upload bot, social sign-in, native push notifications, or avatar/banner file uploads; those flows need dedicated app/API integration rather than opening the site inside the app.

## Build

On macOS with Xcode and XcodeGen:

```sh
xcodegen generate
xcodebuild -project Manhwelia.xcodeproj -scheme Manhwelia -configuration Release -sdk iphoneos CODE_SIGNING_ALLOWED=NO build
```

GitHub Actions produces an unsigned IPA artifact. An unsigned IPA cannot be installed directly on a normal iPhone; it must be signed with an Apple certificate and provisioning profile.

This project has not been built or device-tested locally where Xcode is unavailable. The GitHub Actions build must complete before considering the IPA validated.

Backend: `https://manhwelia.com/api`
