# SnapEdit

SnapEdit is a Flutter/Dart smart picture editing app with a dark professional UI,
gallery import, live adjustment preview, AI-style one-tap presets, and HD export
back to the Android gallery.

## What is included

- Branded splash, home, editor, AI tools, library, and save/export screens.
- Gallery image picker through a native Android MethodChannel.
- Full-resolution Android gallery save to `Pictures/SnapEdit`.
- JPEG and PNG export with adjustable JPEG quality.
- Exposure, contrast, saturation, warmth, and highlights controls.
- Working offline AI-style actions: Background Lift, AI Enhance, Object Cleaner,
  Cinematic Detail, and Portrait Polish.
- OpenAI image edit API support through `OPENAI_API_KEY`.
- Native Android export applies the same edit matrix at source resolution.

## Run

Use the local Flutter SDK for normal development:

```powershell
D:\flutter\flutter\bin\flutter.bat pub get
D:\flutter\flutter\bin\flutter.bat run
```

If `flutter` is already on PATH, `flutter pub get` and `flutter run` are enough.

## OpenAI API key

Do not hardcode your API key in Dart files. In Android Studio:

1. Open `Run > Edit Configurations`.
2. Select the Flutter run configuration for `main.dart`.
3. Add this in `Additional run args`:

```powershell
--dart-define=OPENAI_API_KEY=your_api_key_here --dart-define=OPENAI_IMAGE_MODEL=gpt-image-1.5
```

Command line run:

```powershell
D:\flutter\flutter\bin\flutter.bat run --dart-define=OPENAI_API_KEY=your_api_key_here --dart-define=OPENAI_IMAGE_MODEL=gpt-image-1.5
```

Optional values:

```powershell
--dart-define=OPENAI_ORG_ID=org_id_here
--dart-define=OPENAI_PROJECT_ID=project_id_here
```

If the API key is not provided, AI buttons still work with offline presets.
