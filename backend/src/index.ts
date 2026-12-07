import { Hono } from "hono";
import { cors } from "hono/cors";
import { z } from "zod";

type Bindings = {
  AI: Ai;
  ENVIRONMENT: string;
  // DB?: D1Database;
  // AUDIO?: R2Bucket;
};

const app = new Hono<{ Bindings: Bindings }>();

app.use("*", cors({
  origin: ["*"], // tighten in production
  allowMethods: ["GET", "POST", "OPTIONS"],
  allowHeaders: ["Content-Type", "Authorization"],
}));

// Health
app.get("/", (c) => c.json({
  name: "blackout-memory",
  version: "0.1.0",
  status: "ok",
  endpoints: ["/api/scripts", "/api/blackout", "/api/feedback", "/api/transcribe", "/api/model"],
}));

// ---------- Script structuring ----------
const ScriptSchema = z.object({
  text: z.string().min(20).max(20000),
  language: z.string().default("en"),
});

app.post("/api/scripts", async (c) => {
  const body = await c.req.json().catch(() => null);
  const parsed = ScriptSchema.safeParse(body);
  if (!parsed.success) {
    return c.json({ error: "Invalid input", details: parsed.error.flatten() }, 400);
  }

  const { text, language } = parsed.data;

  // Simple deterministic sectioning for MVP.
  // Later: use AI to detect natural beats (intro, discovery, value, close, objection handling).
  const paragraphs = text
    .split(/\n\s*\n/)
    .map((p) => p.trim())
    .filter((p) => p.length > 0);

  const sections = paragraphs.map((content, i) => ({
    id: `sec_${i + 1}`,
    index: i,
    title: `Section ${i + 1}`,
    content,
    purpose: null as string | null,
  }));

  // If only one big block, split by sentences into reasonable chunks
  if (sections.length === 1 && sections[0].content.length > 400) {
    const sentences = sections[0].content.match(/[^.!?]+[.!?]+/g) || [sections[0].content];
    const chunkSize = Math.max(2, Math.ceil(sentences.length / 4));
    const newSections = [];
    for (let i = 0; i < sentences.length; i += chunkSize) {
      const chunk = sentences.slice(i, i + chunkSize).join(" ").trim();
      if (chunk) {
        newSections.push({
          id: `sec_${newSections.length + 1}`,
          index: newSections.length,
          title: `Section ${newSections.length + 1}`,
          content: chunk,
          purpose: null,
        });
      }
    }
    return c.json({
      id: crypto.randomUUID(),
      language,
      sections: newSections,
      rawText: text,
    });
  }

  return c.json({
    id: crypto.randomUUID(),
    language,
    sections,
    rawText: text,
  });
});

// ---------- Frame a section (purpose + one job) ----------
app.post("/api/frame", async (c) => {
  const body = await c.req.json().catch(() => null);
  if (!body?.content) return c.json({ error: "content required" }, 400);

  const content = String(body.content).slice(0, 3000);
  const language = body.language || "en";

  try {
    const result = await c.env.AI.run("@cf/meta/llama-3.1-8b-instruct", {
      messages: [
        {
          role: "system",
          content: `You are a ruthless sales / performance coach. 
Given a script section, respond with ONLY valid JSON:
{
  "purpose": "one short sentence describing the job this section must do for the other human",
  "oneJob": "the single most important outcome this section must produce",
  "keyPhrases": ["2-4 critical phrases the speaker must own"]
}
No markdown, no extra text. Language of the response: ${language}.`,
        },
        { role: "user", content },
      ],
      max_tokens: 300,
    });

    const raw = (result as any).response || JSON.stringify(result);
    const match = raw.match(/\{[\s\S]*\}/);
    if (match) {
      const parsed = JSON.parse(match[0]);
      return c.json(parsed);
    }
    return c.json({ purpose: "Deliver this section cleanly", oneJob: "Own the intention", keyPhrases: [] });
  } catch (err) {
    console.error("frame error", err);
    return c.json({ purpose: "Deliver this section cleanly", oneJob: "Own the intention", keyPhrases: [] });
  }
});

// ---------- Blackout progressive hiding ----------
const BlackoutSchema = z.object({
  text: z.string().min(1),
  level: z.number().min(0).max(1).default(0.3),
  seed: z.number().optional(),
});

app.post("/api/blackout", async (c) => {
  const body = await c.req.json().catch(() => null);
  const parsed = BlackoutSchema.safeParse(body);
  if (!parsed.success) return c.json({ error: "Invalid input" }, 400);

  const { text, level, seed } = parsed.data;
  const words = text.split(/(\s+)/);
  const rng = mulberry32(seed ?? 42);

  const result = words.map((token) => {
    if (/^\s+$/.test(token) || token.length <= 2) return token;
    if (rng() < level) {
      return "█".repeat(Math.min(token.length, 8));
    }
    return token;
  });

  return c.json({
    original: text,
    blackedOut: result.join(""),
    level,
    visibleRatio: 1 - level,
  });
});

// ---------- Single-note feedback ----------
const FeedbackSchema = z.object({
  original: z.string().min(1),
  transcript: z.string().min(1),
  previousNote: z.string().optional(),
  language: z.string().default("en"),
});

app.post("/api/feedback", async (c) => {
  const body = await c.req.json().catch(() => null);
  const parsed = FeedbackSchema.safeParse(body);
  if (!parsed.success) return c.json({ error: "Invalid input", details: parsed.error.flatten() }, 400);

  const { original, transcript, previousNote, language } = parsed.data;

  const system = `You are a strict performance coach for sales scripts and stage lines.
Your only job is to give EXACTLY ONE correction.
Rules:
- One note only. Never list multiple issues.
- Prefer the highest-leverage problem (energy collapse, reading tone, missing intention, wrong pace, filler, etc.).
- Be concrete and actionable in one or two sentences.
- If the delivery is already strong, say so and pick the next micro-improvement.
- Never praise more than one short clause.
- Respond in ${language}.
- Output ONLY the note text. No JSON, no markdown, no "Note:" prefix.`;

  const user = `SCRIPT SECTION:
${original}

USER TRANSCRIPT:
${transcript}

${previousNote ? `PREVIOUS NOTE GIVEN: ${previousNote}\n(Do not repeat the same note.)` : ""}`;

  try {
    const result = await c.env.AI.run("@cf/meta/llama-3.1-8b-instruct", {
      messages: [
        { role: "system", content: system },
        { role: "user", content: user },
      ],
      max_tokens: 120,
      temperature: 0.4,
    });

    const note = ((result as any).response || "").trim() || "Keep the same energy through the whole section.";
    return c.json({ note, model: "llama-3.1-8b" });
  } catch (err) {
    console.error("feedback error", err);
    return c.json({ note: "Focus on delivering the intention, not just the words.", model: "fallback" });
  }
});

// ---------- Transcribe (Workers AI Whisper) ----------
app.post("/api/transcribe", async (c) => {
  const contentType = c.req.header("content-type") || "";
  let audioBuffer: ArrayBuffer | null = null;

  if (contentType.includes("multipart/form-data")) {
    const form = await c.req.formData();
    const file = form.get("audio") as File | null;
    if (!file) return c.json({ error: "audio file required" }, 400);
    audioBuffer = await file.arrayBuffer();
  } else {
    const body = await c.req.json().catch(() => null);
    if (!body?.audioBase64) return c.json({ error: "audioBase64 or multipart audio required" }, 400);
    const b64 = body.audioBase64.replace(/^data:audio\/\w+;base64,/, "");
    const binary = atob(b64);
    const bytes = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
    audioBuffer = bytes.buffer;
  }

  try {
    const result = await c.env.AI.run("@cf/openai/whisper", {
      audio: [...new Uint8Array(audioBuffer)],
    });
    return c.json({
      text: (result as any).text || "",
      language: (result as any).language || "en",
    });
  } catch (err) {
    console.error("transcribe error", err);
    return c.json({ error: "Transcription failed", detail: String(err) }, 500);
  }
});

// ---------- Model delivery (TTS placeholder) ----------
app.post("/api/model", async (c) => {
  const body = await c.req.json().catch(() => null);
  if (!body?.text) return c.json({ error: "text required" }, 400);

  return c.json({
    text: body.text,
    note: "Wire Workers AI TTS or external provider here. Client can use system TTS for MVP.",
    language: body.language || "en",
  });
});

// Simple seeded RNG for reproducible blackouts
function mulberry32(a: number) {
  return function () {
    let t = (a += 0x6d2b79f5);
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export default app;
