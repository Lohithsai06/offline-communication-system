This folder contains a helper script to migrate the existing `apps/admin` Flutter code into a fresh Flutter project and build an Android APK.

Why: Your `apps/admin` Android/Gradle setup is incompatible with Flutter tooling. The safest fix is to scaffold a new Flutter app and copy the Dart code/assets into it.

What the script does (when you run it locally):
1. Runs `flutter create -t app admin_android` to create a new Flutter app at `apps/admin_android`.
2. Copies `apps/admin/lib/` to `apps/admin_android/lib/` (overwriting the scaffolded `lib/`).
3. Copies `apps/admin/assets/` and `apps/admin/web/` if present.
4. Attempts to merge `pubspec.yaml` dependencies by appending missing dependencies (manual review recommended).
5. Runs `flutter pub get` and then `flutter build apk --release`.

Important: The script runs `flutter create` and `flutter` commands — run it locally in PowerShell from the repository root. You must have Flutter installed and on PATH.

How to run (PowerShell):

1. Open PowerShell and go to repository root:

```powershell
cd 'C:\Users\USER\Desktop\offline-communication-system'
```

2. Run the migration script (it will prompt/print steps):

```powershell
cd apps\admin_migration
.\migrate_admin.ps1
```

3. Watch the output. On success the release APK will be in:

```
apps\admin_android\build\app\outputs\flutter-apk\app-release.apk
```

Notes & next steps:
- The script will try to merge `pubspec.yaml` dependencies but you should open `apps/admin_android/pubspec.yaml` and verify versions and any platform-specific setup (Android manifest, Gradle settings) before building.
- If `flutter build apk` still fails, paste the error output here and I will guide how to fix it.

If you want, I can also prepare a pre-merged `pubspec.yaml` in the new project automatically — say the word and I'll produce that too.