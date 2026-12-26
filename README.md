# PreNest

PreNest is a Flutter Android application designed to help couples preparing for pregnancy organize and understand their health-report information.

## Core Flow

```text
Report Image
     ↓
Image Quality & Correction
     ↓
OCR / Extraction
     ↓
User Verification
     ↓
Verified Data
     ↓
Safe Comparison & Trends
     ↓
Charts / Summary
```

## Important

PreNest is an informational application.

It does not diagnose medical conditions or prescribe treatment.

## Project Structure

- `lib/features/` — application features
- `lib/core/` — shared infrastructure and contracts
- `assets/` — application resources
- `eval/` — synthetic evaluation data
- `test/` — automated tests
- `docs/` — project documentation

## Development

Flutter project.

Target platform: Android.

### AI Advisor

The Gemini advisor requires `GEMINI_API_KEY` at runtime. For local testing:

```text
flutter run --dart-define=GEMINI_API_KEY=YOUR_API_KEY
```

Do not commit API keys or ship a client-embedded key in a production app. Use a
server-side proxy for production requests.