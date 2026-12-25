<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="branding/logo/stacked-on-dark.svg">
    <img src="branding/logo/stacked-colour.svg" alt="TickPocket" width="300">
  </picture>
</p>

<p align="center">
  <strong>Never miss a renewal.</strong><br>
  Subscriptions, bills, domains and recurring payments, all in one pocket.
</p>

<p align="center">
  <a href="https://tickpocket.com">tickpocket.com</a><br>
  <a href="https://github.com/nazrulislambhat/tickpocket/releases">Download for Android</a>
</p>

## Why it exists

Recurring payments are easy to start and easy to forget. Streaming plans, rent,
insurance, broadband and domain names each renew on their own date, and the
reminders are scattered across emails, bank messages and apps. You often find
out when the money has gone, or when a domain has already lapsed.

TickPocket puts them all on one calendar. It shows what is still to pay this
month and what is coming next, and tells you early enough to pay, cancel or
change your mind.

It only tracks and reminds. It never connects to your bank or makes payments.

## Screenshots

<table>
  <tr>
    <td width="33%" align="center" valign="top">
      <img src="docs/screenshots/home.png" alt="Home screen with this month's remaining total, a calendar and a list of upcoming payments"><br>
      What's left to pay this month
    </td>
    <td width="33%" align="center" valign="top">
      <img src="docs/screenshots/page-turn.png" alt="A calendar page curling upwards to show the month beneath"><br>
      Flip to the next month
    </td>
    <td width="33%" align="center" valign="top">
      <img src="docs/screenshots/next-month.png" alt="January's calendar and the total due that month"><br>
      Next month's total and dates
    </td>
  </tr>
  <tr>
    <td width="33%" align="center" valign="top">
      <img src="docs/screenshots/reminders.png" alt="Edit screen with price, repeat and reminder choices"><br>
      Reminders weeks, days or hours before
    </td>
    <td width="33%" align="center" valign="top">
      <img src="docs/screenshots/everything.png" alt="A list of every subscription with its logo, next date and price"><br>
      Everything in one list
    </td>
    <td width="33%" align="center" valign="top">
      <img src="docs/screenshots/logo-picker.png" alt="Logo sheet with upload, website and search options"><br>
      Upload a logo or search for one
    </td>
  </tr>
  <tr>
    <td width="33%" align="center" valign="top">
      <img src="docs/screenshots/dark.png" alt="Home screen in dark mode"><br>
      Dark mode
    </td>
    <td width="33%" align="center" valign="top">
      <img src="docs/screenshots/first-run.png" alt="Empty home screen with an Add a renewal button"><br>
      First run, no account needed
    </td>
    <td width="33%" align="center" valign="top">
      <img src="docs/screenshots/sign-in.png" alt="Sign-in screen with an option to use the app without an account"><br>
      Optional account for backup
    </td>
  </tr>
</table>

These are pictures of the real app with sample data, taken automatically on
each build. The newest full-size set is on the
[`screenshots`](https://github.com/nazrulislambhat/tickpocket/tree/screenshots)
branch.

## What it does

- **Calendar:** a desk calendar with pages that curl over. Each due date shows
  the service's logo, which fades once the date has passed.
- **Totals:** what is left to pay this month, or what is due in any other month.
- **Everything:** one list of all your items, with search and sorting.
- **Anything with a date:** one-time, weekly, monthly, every 3 months or yearly.
- **Reminders:** as many as you like per item, from a week before to the exact
  time, or any custom number of minutes, hours, days or weeks. They are set on
  the phone, so they work offline.
- **Logos:** over 4,500 built in. For other services, the app can fetch one
  from a website, or you can upload a picture and it is trimmed and centred.
- **Works without an account:** sign in only if you want a backup or a second
  phone. Items and currency follow you, changes made offline sync later, and
  the newest edit wins.
- **Currencies:** rupee, US dollar, euro, pound and New Zealand dollar. One
  currency is used for the whole app.
- **Accessible:** built with screen reader labels, larger text and Android's
  "remove animations" setting in mind. Light and dark modes.

## Install

You need Android 7 or newer.

1. Open the [releases page](https://github.com/nazrulislambhat/tickpocket/releases)
   on your phone and tap `tickpocket.apk` under the newest build.
2. Allow installs from your browser when Android asks.
3. Allow notifications when you save your first reminder. In Settings, turn on
   **Exact timing** so reminders arrive on the minute.

Open the app now and then: it schedules the next 200 reminders each time.

Phones get an update only when `assets/whats_new.json` has a new version for
Android. If a version changes just the web app, add `"web": true` to its entry.

## Status

In testing, and not on the Play Store yet. Android only for now. Google sign-in
is built but switched off.

## Privacy

The full [privacy policy](https://tickpocket.com/privacy) and
[terms](https://tickpocket.com/terms) are on the website. Their words live in
`site-src/pages.py`; run it after a change, and change them whenever the app
starts keeping or sending anything new.

- Without an account, your items stay on your phone.
- With an account, they are stored in Supabase, where row-level security lets
  each person read only their own. You can delete your account and everything in
  it from Settings.
- Fetching a logo contacts that service's website and, if needed, Google's icon
  service. Only the website name is sent, never your prices or dates.

## How it's built

| Part | Used for |
|---|---|
| Flutter | The app, including the page curl, which bends a picture of the page with `drawVertices` |
| Supabase | Optional accounts and sync, with row-level security |
| flutter_local_notifications | Reminders scheduled on the phone |
| GitHub Actions | Tests, screenshots and an APK on every merge to `main` |

### Where things are

- `lib/core/billing.dart`: renewal dates and reminder times
- `lib/core/curl.dart`: page-curl geometry
- `lib/core/brands.dart`, `lib/core/logo_fit.dart`: logo matching and fitting
- `lib/ui/`: screens
- `lib/data/store.dart`: offline-first storage and sync
- `lib/services/reminders.dart`: Android notifications
- `lib/auth/`: sign in, sign up, reset, sign out, delete account
- `supabase/migrations/`: database tables and rules
- `android_overlay/`, `tool/`: Android setup and logo scripts
- `branding/`: logos, icons, wallpapers and store pictures
- `web/` and `webapp/`: the same app for browsers, built by Vercel for
  app.tickpocket.com.
- `site/`: the website, as Vercel serves it. `site-src/` holds its code and
  the 3D calendar its pictures are taken from. After a change there, run
  `npm install && npm run build` in it. Visitors get the live calendar; devices
  without 3D get still pictures of it. `npm run pictures` takes the pictures
  again (needs Playwright); do that before December 2027, the last month they cover.
- The project URL and publishable key are in `lib/core/config.dart`. Both are
  public by design. Never commit the secret or service-role key.
- The database lives in `supabase/migrations/`.
- For email links to open the app, add `com.stacknothing.tickpocket://login-callback`
  in Supabase under Authentication > URL Configuration > Redirect URLs.
- Before other people use it, set up your own SMTP server. Supabase's built-in
  email is heavily rate limited.

Google sign-in uses the Google provider in Supabase, with one "Web application"
client for both Android and the web. Build with
`--dart-define=GOOGLE_SIGN_IN=false` to leave the button out.

## Signing key

Android refuses an update signed with a different key. Until you add your own
key, builds share a cached test key, which GitHub deletes after a week unused.

    keytool -genkeypair -v -keystore release.jks -alias tickpocket \
      -storetype PKCS12 -keyalg RSA -keysize 2048 -validity 10000
    base64 -w0 release.jks

Save the output as the secret `KEYSTORE_BASE64` and the password as
`KEYSTORE_PASSWORD`. Keep a backup: a lost key can't be replaced.

## Logo sources

Typing a name picks its logo. `assets/logos` holds over 4,500, built by
`tool/build_logos.py` from Simple Icons (CC0), gilbarbara/logos (CC0) and
LobeHub Icons (MIT). Services without open artwork are listed in that script
with their website, and the app fetches the logo from there, falling back to
Google's public icon service. Only the website name is sent.

Uploaded pictures are trimmed, centred and stored as a small PNG with the item.
Logos are trademarks of their owners and are used only to identify the service.
"Check website logos" under Actions reports which websites still provide one.

## Brand

Logos, icons, wallpapers and store pictures are in [`branding/`](branding), with
a one-page [brand guide](branding/brand-guide.pdf). `branding/build.py` draws
everything.

Write the name as TickPocket: capital T, capital P, no space. Web addresses,
social handles and code use `tickpocket`.

Fonts: Instrument Sans, with the rupee sign from Inter. Both are under the SIL
Open Font License.

---

A [StackNothing](https://stacknothing.com) product.
