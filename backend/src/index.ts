import { Hono } from "hono";
import { cors } from "hono/cors";
import { z } from "zod";

/**
 * Blackout Memory – Production-oriented Worker
 * Private user data is synthetic / placeholder until real auth + D1 are wired.
 */

type Bindings = {
  AI: Ai;
  ENVIRONMENT: string;
  API_KEY?: string;
  // DB?: D1Database;
  // AUDIO?: R2Bucket;
};

type Variables = {
  requestId: string;
};

const app = new Hono<{ Bindings: Bindings; Variables: Variables }>();

app.use("*", async (c, next) => {
  const requestId = crypto.randomUUID().slice(0, 8);
  c.set("requestId", requestId);
  c.header("X-Request-Id", requestId);
  await next();
});

app.use("*", cors({
  origin: (origin) => {
    if (!origin) return "*";
    if (
      origin.startsWith("http://localhost") ||
      origin.startsWith("http://127.0.0.1") ||
      origin.endsWith(".workers.dev") ||
      origin.endsWith(".pages.dev")
    ) {
      return origin;
    }
    return "https://blackout-memory.pages.dev";
  },
  allowMethods: ["GET", "POST", "OPTIONS"],
  allowHeaders: ["Content-Type", "Authorization", "X-API-Key"],
  maxAge: 86400,
}));

app.use("/api/*", async (c, next) => {
  const required = c.env.API_KEY;
  if (!required) return next();
  const key = c.req.header("X-API-Key") || c.req.header("Authorization")?.replace("Bearer ", "");
  if (key !== required) {
    return c.json({ error: "Unauthorized", code: "AUTH_REQUIRED" }, 401);
  }
  return next();
});

app.get("/", (c) =>
  c.json({
    name: "blackout-memory",
    version: "0.2.0",
    status: "ok",
    environment: c.env.ENVIRONMENT || "unknown",
    endpoints: [
      "/api/scripts",
      "/api/frame",
      "/api/blackout",
      "/api/feedback",
      "/api/transcribe",
      "/api/model",
      "/api/progress",
    ],
  })
);

const ScriptSchema = z.object({
  text: z.string().min(20).max(20000),
  language: z.string().default("en"),
  title: z.string().max(120).optional(),
});

app.post("/api/scripts", async (c) => {
  const body = await c.req.json().catch(() => null);
  const parsed = ScriptSchema.safeParse(body);
  if (!parsed.success) {
    return c.json({ error: "Invalid input", details: parsed.error.flatten() }, 400);
  }

  const { text, language, title } = parsed.data;

  const paragraphs = text
    .split(/\n\s*\n/)
    .map((p) => p.trim())
    .filter((p) => p.length > 0);

  let sections = paragraphs.map((content, i) => ({
    id: `sec_${i + 1}`,
    index: i,
    title: `Section ${i + 1}`,
    content,
    purpose: null as string | null,
  }));

  if (sections.length === 1 && sections[0].content.length > 400) {
    const sentences = sections[0].content.match(/[^.!?]+[.!?]+/g) || [sections[0].content];
    const chunkSize = Math.max(2, Math.ceil(sentences.length / 4));
    const newSections: typeof sections = [];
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
    sections = newSections;
  }

  const scriptId = crypto.randomUUID();

  return c.json({
    id: scriptId,
    title: title || "Untitled script",
    language,
    sections,
    rawText: text,
    createdAt: new Date().toISOString(),
    ownership: Object.fromEntries(sections.map((s) => [s.id, 0])),
  });
});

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
          content: `You are a ruthless sales and performance coach.
Given a script section, respond with ONLY valid JSON (no markdown):
{
  "purpose": "one short sentence: the job this section must do for the other human",
  "oneJob": "the single most important outcome this section must produce",
  "keyPhrases": ["2-4 critical phrases the speaker must own cold"]
}
Language of the response: ${language}.`,
        },
        { role: "user", content },
      ],
      max_tokens: 280,
    });

    const raw = (result as any).response || JSON.stringify(result);
    const match = raw.match(/\{[\s\S]*\}/);
    if (match) {
      try {
        return c.json(JSON.parse(match[0]));
      } catch {
        // fall through
      }
    }
    return c.json({
      purpose: "Deliver this section cleanly and with intention",
      oneJob: "Own the intention, not just the words",
      keyPhrases: [],
    });
  } catch (err) {
    console.error("frame error", err);
    return c.json({
      purpose: "Deliver this section cleanly and with intention",
      oneJob: "Own the intention, not just the words",
      keyPhrases: [],
    });
  }
});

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
      return "█".repeat(Math.min(token.length, 10));
    }
    return token;
  });

  return c.json({
    original: text,
    blackedOut: result.join(""),
    level,
    visibleRatio: Math.round((1 - level) * 100) / 100,
  });
});

const FeedbackSchema = z.object({
  original: z.string().min(1),
  transcript: z.string().min(1),
  previousNote: z.string().optional(),
  language: z.string().default("en"),
  sectionId: z.string().optional(),
});

app.post("/api/feedback", async (c) => {
  const body = await c.req.json().catch(() => null);
  const parsed = FeedbackSchema.safeParse(body);
  if (!parsed.success) {
    return c.json({ error: "Invalid input", details: parsed.error.flatten() }, 400);
  }

  const { original, transcript, previousNote, language } = parsed.data;

  const system = `You are a strict performance coach for sales scripts and stage lines.
Your only job is to give EXACTLY ONE correction.
Rules:
- One note only. Never list multiple issues.
- Prefer the highest-leverage problem (energy collapse, reading tone, missing intention, wrong pace, filler words, lost eye-contact energy).
- Be concrete and actionable in one or two short sentences.
- If the delivery is already strong, acknowledge briefly and pick the next micro-improvement.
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
      max_tokens: 130,
      temperature: 0.35,
    });

    const note =
      ((result as any).response || "").trim() ||
      "Keep the same energy through the whole section.";

    return c.json({
      note,
      model: "llama-3.1-8b",
      ownershipDelta: 0.12,
    });
  } catch (err) {
    console.error("feedback error", err);
    return c.json({
      note: "Focus on delivering the intention, not just the words.",
      model: "fallback",
      ownershipDelta: 0.05,
    });
  }
});

app.post("/api/transcribe", async (c) => {
  const contentType = c.req.header("content-type") || "";
  let audioBuffer: ArrayBuffer | null = null;

  try {
    if (contentType.includes("multipart/form-data")) {
      const form = await c.req.formData();
      const file = form.get("audio") as File | null;
      if (!file) return c.json({ error: "audio file required" }, 400);
      audioBuffer = await file.arrayBuffer();
    } else {
      const body = await c.req.json().catch(() => null);
      if (!body?.audioBase64) {
        return c.json({ error: "audioBase64 or multipart audio required" }, 400);
      }
      const b64 = String(body.audioBase64).replace(/^data:audio\/\w+;base64,/, "");
      const binary = atob(b64);
      const bytes = new Uint8Array(binary.length);
      for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
      audioBuffer = bytes.buffer;
    }

    if (audioBuffer.byteLength > 25 * 1024 * 1024) {
      return c.json({ error: "Audio too large (max 25 MB)" }, 413);
    }

    const result = await c.env.AI.run("@cf/openai/whisper", {
      audio: [...new Uint8Array(audioBuffer)],
    });

    return c.json({
      text: (result as any).text || "",
      language: (result as any).language || "en",
      durationSeconds: null,
      confidence: null,
    });
  } catch (err) {
    console.error("transcribe error", err);
    return c.json(
      { error: "Transcription failed", detail: String(err) },
      500
    );
  }
});

app.post("/api/model", async (c) => {
  const body = await c.req.json().catch(() => null);
  if (!body?.text) return c.json({ error: "text required" }, 400);

  return c.json({
    text: body.text,
    note: "Client should use system TTS or a future Workers AI TTS binding for the Model step.",
    language: body.language || "en",
    audioUrl: null,
  });
});

const syntheticProgress = new Map<string, any>();

app.post("/api/progress", async (c) => {
  const body = await c.req.json().catch(() => null);
  if (!body?.scriptId) return c.json({ error: "scriptId required" }, 400);

  const record = {
    scriptId: body.scriptId,
    sectionId: body.sectionId || null,
    ownership: body.ownership ?? 0,
    lastNote: body.lastNote || null,
    updatedAt: new Date().toISOString(),
    userId: body.userId || "synthetic-user-001",
  };

  syntheticProgress.set(`${record.userId}:${record.scriptId}`, record);

  return c.json({
    ok: true,
    stored: record,
    note: "Synthetic in-memory progress. Wire D1 for durability.",
  });
});

app.get("/api/progress/:scriptId", async (c) => {
  const scriptId = c.req.param("scriptId");
  const userId = c.req.query("userId") || "synthetic-user-001";
  const key = `${userId}:${scriptId}`;
  const record = syntheticProgress.get(key);

  if (!record) {
    return c.json({
      scriptId,
      ownership: {},
      note: "No progress yet (synthetic store).",
    });
  }
  return c.json(record);
});

function mulberry32(a: number) {
  return function () {
    let t = (a += 0x6d2b79f5);
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export default app;
