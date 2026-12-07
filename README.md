# Blackout Memory

Force ownership of sales scripts, stage lines, and precise language **before** you practice on real leads or a real audience.

This is the blackout method + Frame → Model → Copy → Practice → Recap loop turned into software.

> The expensive practice happens on real humans.  
> This tool exists so that stops happening.

## Core loop (20 minutes)

1. Paste any script
2. AI frames each section (purpose + one job)
3. Progressive blackout until you still own the intention
4. Deliver → get **exactly one** coaching note
5. Fix that one thing. Move on.

No multi-bullet feedback. No soft managers. Volume until boredom.

## Stack

| Layer | Tech |
|-------|------|
| Client | Flutter (iOS / Android / Web / Desktop) |
| Backend | Cloudflare Workers + Hono |
| AI | Workers AI (Llama 3.1 8B + Whisper) |
| Storage (next) | D1 + R2 |

## Project structure

```
blackout-memory/
├── backend/          # Cloudflare Worker
│   ├── src/index.ts  # /api/scripts /frame /blackout /feedback /transcribe
│   ├── wrangler.toml
│   └── package.json
├── frontend/         # Flutter app
│   ├── lib/
│   │   ├── main.dart
│   │   ├── models/
│   │   ├── services/
│   │   └── screens/
│   └── pubspec.yaml
└── README.md
```

## Local development

### Backend

```bash
cd backend
npm install
npx wrangler login          # once
npx wrangler dev            # http://127.0.0.1:8787
```

### Frontend

```bash
cd frontend
flutter pub get
flutter run -d chrome       # or your device
```

Point the client at the Worker:

```bash
flutter run -d chrome --dart-define=API_URL=http://127.0.0.1:8787
```

## What works today

- Paste → automatic sectioning
- AI framing (purpose + one job)
- Progressive blackout with seeded reproducibility
- Single-note coaching via Llama 3.1
- Ownership % tracking (local, crude)
- Dark, focused UI

## What is deliberately not done yet

These are release gates, not TODOs for the next hour:

- Real microphone → upload → Whisper transcription
- Durable ownership scores (D1)
- Manager dashboard / team assignment
- Voice “Model it” step (TTS)
- Auth + abuse controls
- Full offline mode
- Production localization (en / es / pt first)

## Design principles

- **One note only.** Multiple corrections at once destroy focus.
- **Retrieval over recognition.** Blackout forces real ownership.
- **Transfer is the only metric.** Quiet perfect recall is worthless if it collapses under eye contact.
- **Boredom is the signal.** If the user is still entertained by the drill, they have not done enough volume.

## Deploy

```bash
cd backend
npx wrangler deploy
```

Then update `API_URL` in the Flutter build or environment.

---

Built for the people who still freeze on the first twenty dials or blank the moment blocking starts.
