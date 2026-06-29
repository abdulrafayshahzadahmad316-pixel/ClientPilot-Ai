# ybt_shop (Luminary App)

Flutter app -- a dark-themed gallery/ AI image app backed by Supabase.

## Quick start

```bash
flutter pub get
flutter run          # launch on connected device/emulator
flutter run -d chrome  # web
```

## Project structure

`lib/` is feature-based under `features/`:
- `auth/` -- Supabase auth (email/password, Google OAuth, OTP)
- `gallery/` -- image gallery with categories, search, download
- `ai/` -- AI generator + AI voice screens
- `profile/` -- user profile
- `admin/` -- admin panel

Entrypoint: `lib/main.dart` -- inits Supabase, sets up Riverpod + go_router with ShellRoute + bottom nav.

## Key dependencies

- **Riverpod** (`flutter_riverpod`) -- state management; uses `StateNotifierProvider`, `FutureProvider`, `StateProvider`
- **go_router** -- routing with `ShellRoute` for the bottom navigation bar
- **Supabase** (`supabase_flutter`) -- backend; url/anonKey hardcoded in `main.dart:22-23`
- **flutter_lints** -- lint rules via `analysis_options.yaml`

## Architecture notes

- No tests, no CI, no code generation
- All supabase queries use `Supabase.instance.client` directly (no repository layer)
- Platform-specific files use the `_web.dart` / `.dart` convention (e.g., `thumbnail_helper_web.dart`, `web_download_helper_web.dart`)
- `ImageModel` in `gallery/gallery_provider.dart` maps from Supabase `images` table
- Auth flow: email/password, Google OAuth, OTP; admin check reads `profiles.is_admin`
- `redirectTo` for password reset is set to `http://localhost:3000/reset-password` -- update for production
- Google OAuth redirect on mobile: `io.supabase.flutter://callback`
