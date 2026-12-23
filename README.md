# tickpocket

Never miss a renewal. Subscriptions, bills, domains and recurring payments, all
in one pocket. Flutter, Android first. Product by StackNothing.

## Get the APK

Push to `main`. GitHub Actions builds it and attaches `tickpocket.apk` to a new
release. Open the release on your phone and tap the file. Android asks once to
allow installs from your browser.

## Accounts

The app opens straight to the calendar and works without an account. Signing in
is optional, under Settings, and backs everything up to Supabase.

- The project URL and publishable key are in `lib/core/config.dart`. Both are
  public by design. Never commit the secret or service-role key.
- The database lives in `supabase/migrations/`.
- For email links to open the app, add `com.stacknothing.tickpocket://login-callback`
  in Supabase under Authentication > URL Configuration > Redirect URLs.
- Before other people use it, set up your own SMTP server. Supabase's built-in
  email is heavily rate limited.

Google sign-in is built but off. To use it, enable the Google provider in
Supabase, then add the GitHub Actions variable `GOOGLE_SIGN_IN` = `true`.

## Logos

Typing a name picks its logo. `assets/logos` holds over 4,500, built by
`tool/build_logos.py` from Simple Icons (CC0), gilbarbara/logos (CC0) and
LobeHub Icons (MIT). Services without open artwork are listed in that script
with their website, and the app fetches the logo from there, falling back to
Google's public icon service. Only the website name is sent.

Uploaded pictures are trimmed, centred and stored as a small PNG with the item.
Logos are trademarks of their owners and are used only to identify the service.
"Check website logos" under Actions reports which websites still provide one.

## Signing

Android refuses an update signed with a different key. Until you add your own
key, builds share a cached test key, which GitHub deletes after a week unused.

    keytool -genkeypair -v -keystore release.jks -alias tickpocket \
      -storetype PKCS12 -keyalg RSA -keysize 2048 -validity 10000
    base64 -w0 release.jks

Save the output as the secret `KEYSTORE_BASE64` and the password as
`KEYSTORE_PASSWORD`. Keep a backup: a lost key can't be replaced.

## Run locally

    flutter create --platforms=android --org com.stacknothing --project-name tickpocket .
    rm -f test/widget_test.dart
    python3 tool/setup_android.py
    flutter run

`android/` is generated, so change `tool/setup_android.py` or `android_overlay/`.

## Brand

Sources and exports are in `branding/`. `branding/build.py` draws everything.

## Where things are

- `lib/core/billing.dart`: renewal dates and reminder times
- `lib/core/curl.dart`: page-curl geometry
- `lib/data/store.dart`: offline-first storage and sync
- `lib/services/reminders.dart`: Android notifications
- `lib/auth/`: sign in, sign up, reset, sign out, delete account

Fonts: Inter and Familjen Grotesk, SIL Open Font License (`assets/fonts`).
