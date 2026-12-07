# Production Readiness Checklist

## Already in place
- [x] Core blackout + single-note loop
- [x] Workers AI framing & feedback (Llama 3.1)
- [x] Whisper transcription endpoint
- [x] CORS with origin allow-list
- [x] Optional API-key gate
- [x] Request IDs
- [x] Input validation (zod)
- [x] Audio size guard (25 MB)
- [x] Synthetic progress store + D1 schema ready
- [x] Dark focused UI + ownership tracking

## Required before public / paid use
- [ ] Real auth (Cloudflare Access, Clerk, or Auth0) – currently synthetic user
- [ ] D1 wired + migrations run
- [ ] R2 for audio retention (optional)
- [ ] Rate limiting (Workers rate limiting or Durable Object)
- [ ] Abuse controls on /api/transcribe and /api/feedback
- [ ] Proper CORS production origin only
- [ ] Secrets via `wrangler secret` (never in client)
- [ ] Monitoring / error tracking (Sentry or CF Analytics)
- [ ] Full mic → bytes → Whisper path tested on iOS + Android + Web
- [ ] TTS “Model it” step (Workers AI or external)
- [ ] Localization (en / es / pt) with ARB files
- [ ] Privacy policy + data retention policy

## Synthetic data policy
All private-looking identifiers (`synthetic-user-001`, in-memory progress, null confidence, etc.) are placeholders.
Replace them when you generate real user accounts and durable storage.
Do not treat current progress as authoritative.

## Deploy sequence
1. Create D1 + (optional) R2
2. Uncomment bindings in wrangler.toml
3. `npx wrangler d1 execute ... --file=./schema.sql`
4. `npx wrangler secret put API_KEY` (if using)
5. `npx wrangler deploy`
6. Point Flutter builds at the Worker URL with `--dart-define=API_URL=...`
