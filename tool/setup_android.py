#!/usr/bin/env python3
"""Prepares the android/ folder that `flutter create` generates.

Run from the project root, after:
  flutter create --platforms=android --org com.stacknothing --project-name tickpocket .
Safe to run more than once. Stops with an error if Flutter's template changes in
a way it doesn't recognise, rather than producing a half-configured app.
"""
import os
import pathlib
import shutil

APP = pathlib.Path("android/app")


def insert(text, anchor, addition, *, after=True):
    if addition in text:
        return text
    if text.count(anchor) != 1:
        raise SystemExit(f"Expected exactly one {anchor!r}; Flutter's template changed.")
    return text.replace(anchor, anchor + addition if after else addition + anchor)


def swap(text, old, new):
    if new in text:
        return text
    if text.count(old) != 1:
        raise SystemExit(f"Expected exactly one {old!r}; Flutter's template changed.")
    return text.replace(old, new)


# --- Manifest -------------------------------------------------------------
path = APP / "src/main/AndroidManifest.xml"
m = path.read_text()
m = insert(
    m,
    '<manifest xmlns:android="http://schemas.android.com/apk/res/android">',
    """
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>""",
)
m = insert(
    m,
    """                <category android:name="android.intent.category.LAUNCHER"/>
            </intent-filter>""",
    """
            <!-- Email links and Google sign-in return here. -->
            <intent-filter>
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="com.stacknothing.tickpocket" android:host="login-callback"/>
            </intent-filter>""",
)
# supabase_flutter handles links itself; stop Flutter's router also opening them.
m = insert(
    m,
    "        </activity>",
    """            <meta-data android:name="flutter_deeplinking_enabled" android:value="false"/>
""",
    after=False,
)
m = insert(
    m,
    "    </application>",
    """        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver"/>
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
""",
    after=False,
)
# Only for copies from GitHub. Google Play rejects apps that update themselves.
if os.environ.get("SELF_UPDATE") == "true":
    m = insert(
        m,
        '<manifest xmlns:android="http://schemas.android.com/apk/res/android">',
        """
    <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"/>""",
    )
    m = insert(
        m,
        "    </application>",
        """        <provider android:name=".UpdateFiles" android:authorities="${applicationId}.updates" android:exported="false" android:grantUriPermissions="true">
            <meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/update_files"/>
        </provider>
""",
        after=False,
    )
m = swap(m, 'android:label="tickpocket"', 'android:label="TickPocket"')
path.write_text(m)

# --- Gradle ---------------------------------------------------------------
path = APP / "build.gradle.kts"
g = path.read_text()
g = swap(g, "compileSdk = flutter.compileSdkVersion", "compileSdk = 37")
g = insert(g, "    compileOptions {", "\n        isCoreLibraryDesugaringEnabled = true")
g = insert(
    g,
    "    buildTypes {",
    """    // Uses your own key when CI provides one, so updates install over the old app.
    val storePath = System.getenv("TICKPOCKET_KEYSTORE")
    if (storePath != null) {
        signingConfigs.create("release") {
            storeFile = file(storePath)
            storePassword = System.getenv("TICKPOCKET_KEYSTORE_PASSWORD")
            keyAlias = "tickpocket"
            keyPassword = System.getenv("TICKPOCKET_KEYSTORE_PASSWORD")
        }
    }

""",
    after=False,
)
g = swap(
    g,
    'signingConfig = signingConfigs.getByName("debug")',
    'signingConfig = signingConfigs.getByName(if (storePath != null) "release" else "debug")',
)
dep = 'coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")'
if dep not in g:
    g += f'\ndependencies {{\n    {dep}\n    implementation("androidx.core:core:1.13.1")\n}}\n'
path.write_text(g)

# --- Kotlin ---------------------------------------------------------------
main = APP / "src/main/kotlin/com/stacknothing/tickpocket/MainActivity.kt"
if not main.exists():
    raise SystemExit("MainActivity.kt isn't where it was; Flutter's template changed.")
shutil.copy("android_overlay/kotlin/MainActivity.kt", main)

# --- Icons and sounds ---------------------------------------------------
shutil.copytree("android_overlay/res", APP / "src/main/res", dirs_exist_ok=True)
print("Android project ready.")
