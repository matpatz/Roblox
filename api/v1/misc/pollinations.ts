// @ts-nocheck
// Stateless streaming proxy to Pollinations. No database: the client keeps its
// own chat history locally and replays it with every request.
//
// Auth: every request carries `Authorization: Bearer <POLLINATIONS_ACCESS_KEY>`
//       — the single access key stored as a Vercel env secret.
//
// GET   auth check — returns { ok: true }
// POST  { message, model?, temperature?, attachments?, history? } -> SSE stream

import { handler, successResponse } from '../../_lib/response.js';
import { handleOptions } from '../../_lib/cors.js';
import { ApiError } from '../../_lib/errors.js';
import { timingSafeEqual } from 'node:crypto';

export const config = { runtime: 'nodejs' };

const POLL_URL = 'https://gen.pollinations.ai/text';
const POLL_CHAT_URL = 'https://gen.pollinations.ai/v1/chat/completions';
const MODELS_URL = 'https://gen.pollinations.ai/text/models';
const MODELS_TTL = 5 * 60 * 1000;
const DEFAULT_MODEL = 'openai';
const CONTEXT = 20;
const MAX_MSG = 40000000;
const MAX_ATTACH_BYTES = 5 * 1024 * 1024; // per-file attachment cap (raw bytes)
const MAX_ATTACH_COUNT = 20;

let modelsCache = null;
let modelsAt = 0;

function toModel(m) {
  const inputs = Array.isArray(m.input_modalities) ? m.input_modalities : [];
  const caps = Array.isArray(m.capabilities) ? m.capabilities : [];
  const out = [];
  if (inputs.includes('image')) out.push('vision');
  if (inputs.includes('audio')) out.push('audio');
  if (inputs.includes('video')) out.push('video');
  if (caps.includes('web_search')) out.push('search');
  if (caps.includes('reasoning') || m.reasoning === true) out.push('thinking');
  if (caps.includes('tool_calling') || m.tools === true) out.push('tools');
  return { id: m.name, label: m.title || m.name, caps: out };
}

// Chat-capable official models: text category and reachable from both the plain
// /text and the OpenAI-compatible /v1/chat/completions endpoints we proxy to.
function isChatModel(m) {
  const eps = Array.isArray(m.supported_endpoints) ? m.supported_endpoints : [];
  return m.category === 'text' && !m.community && eps.includes('/text') && eps.includes('/v1/chat/completions');
}

// Model list + capabilities straight from Pollinations, cached per instance.
async function listModels() {
  if (modelsCache && Date.now() - modelsAt < MODELS_TTL) return modelsCache;
  let r;
  try {
    r = await fetch(MODELS_URL, { headers: { Authorization: `Bearer ${process.env.POLLINATIONS}` } });
  } catch {
    throw new ApiError(502, 'Failed to load models');
  }
  if (!r.ok) throw new ApiError(502, `Failed to load models (${r.status})`);
  const raw = await r.json().catch(() => null);
  const list = (Array.isArray(raw) ? raw : [])
    .filter(isChatModel)
    .map(toModel)
    .filter((m) => m.id);
  if (!list.length) throw new ApiError(502, 'Failed to load models');
  list.sort((a, b) => a.label.localeCompare(b.label));
  modelsCache = list;
  modelsAt = Date.now();
  return list;
}

function parseBody(req) {
  if (typeof req.body !== 'string') return req.body || {};
  try {
    return JSON.parse(req.body);
  } catch {
    throw new ApiError(400, 'Invalid JSON');
  }
}

function safeEqual(a, b) {
  const ab = Buffer.from(String(a));
  const bb = Buffer.from(String(b));
  return ab.length === bb.length && timingSafeEqual(ab, bb);
}

function requireKey(req) {
  const expected = process.env.POLLINATIONS_ACCESS_KEY || '';
  if (!expected) throw new ApiError(500, 'Server access key is not configured');
  const token = String(req.headers?.authorization || '').replace(/^Bearer\s+/i, '').trim();
  if (!token || !safeEqual(token, expected)) throw new ApiError(401, 'Invalid access key');
}

// The client replays its local history. Only role + content matter upstream.
function normalizeHistory(raw) {
  if (!Array.isArray(raw)) return [];
  return raw
    .filter((m) => m && typeof m === 'object' && typeof m.content === 'string' && m.content.trim())
    .map((m) => ({ role: m.role === 'assistant' ? 'assistant' : 'user', content: m.content }))
    .slice(-CONTEXT);
}

// The client only sends images for vision-capable models. Vision lives on the
// OpenAI-compatible /v1/chat/completions endpoint, not the plain /text one.
function imageAttachments(attachments) {
  return (attachments || []).filter(
    (a) => a && typeof a.type === 'string' && a.type.startsWith('image/') && typeof a.data === 'string'
  );
}

function buildUserContent(message, images) {
  if (!images.length) return message;
  return [
    { type: 'text', text: message },
    ...images.map((img) => ({ type: 'image_url', image_url: { url: `data:${img.type};base64,${img.data}` } }))
  ];
}

// Reasoning models stream their chain-of-thought under a few different keys.
function extractThinking(j) {
  if (!j || typeof j !== 'object') return null;
  const delta = j.choices?.[0]?.delta;
  const src = delta?.reasoning_content ?? delta?.reasoning ?? delta?.thinking ?? delta?.reasoning_details ?? j.reasoning_content ?? j.reasoning;
  if (typeof src === 'string') return src || null;
  if (Array.isArray(src)) {
    const parts = src
      .map((r) => (typeof r === 'string' ? r : r?.text ?? r?.summary ?? ''))
      .filter((s) => typeof s === 'string' && s);
    return parts.length ? parts.join('\n') : null;
  }
  return null;
}

async function chat(req, res) {
  const body = parseBody(req);
  const message = typeof body.message === 'string' ? body.message.trim() : '';
  if (!message) throw new ApiError(400, 'Message is required');
  if (message.length > MAX_MSG) throw new ApiError(400, 'Message too long');
  const model =
    typeof body.model === 'string' && /^[A-Za-z0-9._/:+-]{1,64}$/.test(body.model)
      ? body.model
      : DEFAULT_MODEL;
  const rawT = Number(body.temperature);
  const temperature = Number.isFinite(rawT) ? Math.min(2, Math.max(0, rawT)) : 0.7;

  // Optional file attachments — the client sends files > 10KB as attachments.
  let attachments = null;
  if (Array.isArray(body.attachments)) {
    const clean = body.attachments
      .filter((a) => a && typeof a === 'object' && typeof a.name === 'string' && typeof a.data === 'string')
      .slice(0, MAX_ATTACH_COUNT)
      .map((a) => ({
        name: String(a.name).slice(0, 255),
        type: typeof a.type === 'string' ? String(a.type).slice(0, 128) : '',
        size: Number.isFinite(Number(a.size)) ? Math.max(0, Math.min(Number(a.size), MAX_ATTACH_BYTES)) : 0,
        data: String(a.data).slice(0, MAX_ATTACH_BYTES * 1.5)
      }));
    if (clean.length) attachments = clean;
  }

  const images = imageAttachments(attachments);
  const upstream = [
    { role: 'system', content: 'You are a helpful assistant.' },
    ...normalizeHistory(body.history),
    { role: 'user', content: buildUserContent(message, images) }
  ];

  let up;
  try {
    up = await fetch(images.length ? POLL_CHAT_URL : POLL_URL, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${process.env.POLLINATIONS}`
      },
      body: JSON.stringify({ model, messages: upstream, stream: true, temperature })
    });
  } catch {
    throw new ApiError(502, 'Upstream request failed');
  }
  if (!up.ok) {
    console.error('Pollinations error', up.status, await up.text().catch(() => ''));
    throw new ApiError(502, `Upstream error (${up.status})`);
  }

  res.writeHead(200, {
    'Content-Type': 'text/event-stream; charset=utf-8',
    'Cache-Control': 'no-cache, no-transform',
    Connection: 'keep-alive',
    'X-Accel-Buffering': 'no'
  });

  const emit = (o) => res.write(`data: ${JSON.stringify(o)}\n\n`);
  let out = '';
  let usage = null;
  let finished = false;

  try {
    if (!up.body || !(up.headers.get('content-type') || '').includes('text/event-stream')) {
      // Non-streaming response: plain text, or a JSON completion to unpack.
      const t = ((await up.text()) || '').trim();
      let content = t;
      if (t && (t[0] === '{' || t[0] === '[')) {
        try {
          const o = JSON.parse(t);
          const c = o?.choices?.[0]?.message?.content ?? o?.choices?.[0]?.text ?? o?.content ?? o?.output_text;
          if (typeof c === 'string') content = c;
          if (o?.usage) usage = o.usage;
        } catch {}
      }
      out = content;
      if (out) emit({ content: out });
    } else {
      const reader = up.body.getReader();
      const dec = new TextDecoder();
      let buf = '';
      let done = false;
      while (!done) {
        const { value, done: end } = await reader.read();
        if (end) break;
        buf += dec.decode(value, { stream: true });
        let i;
        while (!done && (i = buf.indexOf('\n')) !== -1) {
          const line = buf.slice(0, i).replace(/\r$/, '');
          buf = buf.slice(i + 1);
          if (!line.startsWith('data:')) continue;
          const p = line.slice(5).trim();
          if (!p) continue;
          if (p === '[DONE]') {
            done = true;
            break;
          }
          // Tolerate OpenAI JSON deltas, JSON strings, or plain-text tokens.
          let text = null;
          try {
            const j = JSON.parse(p);
            if (typeof j === 'string') text = j;
            else {
              if (j?.usage) usage = j.usage;
              const think = extractThinking(j);
              if (think) emit({ thinking: think });
              text =
                j?.choices?.[0]?.delta?.content ??
                j?.choices?.[0]?.message?.content ??
                j?.choices?.[0]?.text ??
                j?.content ??
                j?.delta ??
                j?.text;
            }
            if (typeof text !== 'string') text = null;
          } catch {
            text = p;
          }
          if (text && typeof text === 'string') {
            out += text;
            emit({ content: text });
          }
        }
      }
    }
    finished = true;
    if (usage) emit({ usage });
    res.write('data: [DONE]\n\n');
    res.end();
  } catch (err) {
    console.error('Stream failed:', err?.message || err);
    if (!finished) {
      try { emit({ error: 'Stream failed' }); } catch {}
    }
    try { res.end(); } catch {}
  }
}

async function handler_fn(req, res) {
  if (req.method === 'OPTIONS') return handleOptions(req, res);

  if (req.method === 'GET') {
    requireKey(req);
    if (req.query?.type === 'models') return successResponse(res, req, await listModels());
    return successResponse(res, req, { ok: true, defaultModel: DEFAULT_MODEL });
  }

  if (req.method === 'POST') {
    requireKey(req);
    return chat(req, res);
  }

  throw new ApiError(405, 'Method not allowed');
}

export default (req, res) => handler(req, res, handler_fn);
