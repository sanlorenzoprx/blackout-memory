# Blackout Memory

Flutter + Cloudflare script rehearsal MVP. Progressive retrieval practice, not a validated measure of mastery.

## Local setup

Install Flutter and Node.js. In `frontend`, run `flutter create --platforms=android,ios,web .`, then `flutter pub get` and `flutter run -d chrome`. In `backend`, run `npm install` and `npx wrangler dev`. Configure `API_URL` and `API_TOKEN` with `--dart-define` for local testing only. Never ship a shared token in a public client.

## Scope

Local blackout drills, recall comparison and optional AI feedback. Production identity, recording, speech transcription, voice modeling, durable progress and localization remain release gates. Do not deploy publicly until authentication and abuse controls are implemented.
