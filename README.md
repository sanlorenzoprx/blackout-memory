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

No multi-bullet feedback. Volume until boredom.

## Stack

| Layer     | Tech                                      |
|-----------|-------------------------------------------|
| Client    | Flutter (iOS / Android / Web / Desktop)   |
| Backend   | Cloudflare Workers + Hono                 |
| AI        | Workers AI (Llama 3.1 8B + Whisper)       |
| Storage   | D1 (schema ready) + R2 (optional)         |

## Project structure

```
blackout-memory/
├── backend/
│   ├── src/index.ts      # all API routes
│   ├── schema.sql        # D1 schema + synthetic seed
│   ├── wrangler.toml
│   └── package.json
├── frontend/
│   ├── lib/
│   │   ├── main.dart
│   │   ├── models/
│   │   ├── services/
│   │   └── screens/
│   └── pubspec.yaml
├── docs/PRODUCTION.md
└── README.md
```

## Local development

### Backend

```bash
cd backend
npm install
npx wrangler login
npx wrangler dev            # http://127.0.0.1:8787
```

Optional local secret:

```bash
echo 'API_KEY=dev-secret' > dev.vars
```

### Frontend

```bash
cd frontend
flutter create . --project-name blackout_memory   # first time only
flutter pub get
flutter run -d chrome --dart-define=API_URL=http://127.0.0.1:8787
```

## What works today (v0.2)

- Paste → automatic sectioning
- AI framing (purpose + one job)
- Progressive blackout (seeded)
- Single-note coaching via Llama 3.1
- Ownership % tracking + synthetic progress endpoint
- Optional API-key auth
- Request IDs + tighter CORS
- Mic recording UI (path → full Whisper bytes still being hardened)
- D1 schema ready with synthetic user seed

## Synthetic / placeholder data

- User ID: `synthetic-user-001`
- Progress store: in-memory Map (lost on Worker restart)
- Confidence / duration fields: null until real metrics
- TTS audioUrl: null

These exist so the product can be exercised end-to-end without real private data. Replace when you wire real auth + D1.

## Production checklist

See [docs/PRODUCTION.md](docs/PRODUCTION.md).

## Design principles

- **One note only.** Multiple corrections destroy focus.
- **Retrieval over recognition.** Blackout forces real ownership.
- **Transfer is the only metric.** Quiet perfect recall is worthless if it collapses under eye contact.
- **Boredom is the signal.** If the user is still entertained by the drill, they have not done enough volume.

## Deploy

```bash
cd backend
npx wrangler deploy
```

Then point Flutter at the Worker URL.
