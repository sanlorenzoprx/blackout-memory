-- Blackout Memory – D1 schema (production)
-- Run after creating the D1 database:
--   npx wrangler d1 execute blackout-memory --file=./schema.sql

CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  email TEXT UNIQUE,
  display_name TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  -- synthetic / placeholder until real auth provider is connected
  is_synthetic INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS scripts (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  title TEXT,
  language TEXT NOT NULL DEFAULT 'en',
  raw_text TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  FOREIGN KEY (user_id) REFERENCES users(id)
);

CREATE TABLE IF NOT EXISTS sections (
  id TEXT PRIMARY KEY,
  script_id TEXT NOT NULL,
  idx INTEGER NOT NULL,
  title TEXT,
  content TEXT NOT NULL,
  purpose TEXT,
  one_job TEXT,
  FOREIGN KEY (script_id) REFERENCES scripts(id)
);

CREATE TABLE IF NOT EXISTS ownership (
  user_id TEXT NOT NULL,
  section_id TEXT NOT NULL,
  score REAL NOT NULL DEFAULT 0 CHECK (score >= 0 AND score <= 1),
  last_note TEXT,
  updated_at TEXT NOT NULL DEFAULT (datetime('now')),
  PRIMARY KEY (user_id, section_id),
  FOREIGN KEY (user_id) REFERENCES users(id),
  FOREIGN KEY (section_id) REFERENCES sections(id)
);

CREATE TABLE IF NOT EXISTS sessions (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  script_id TEXT NOT NULL,
  started_at TEXT NOT NULL DEFAULT (datetime('now')),
  ended_at TEXT,
  FOREIGN KEY (user_id) REFERENCES users(id),
  FOREIGN KEY (script_id) REFERENCES scripts(id)
);

-- Seed synthetic user for local / staging
INSERT OR IGNORE INTO users (id, email, display_name, is_synthetic)
VALUES ('synthetic-user-001', 'demo@blackout.local', 'Demo Rep', 1);
