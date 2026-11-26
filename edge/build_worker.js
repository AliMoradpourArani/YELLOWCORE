'use strict';
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
const htmlPath = path.join(__dirname, 'game.html');
const workerTemplate = path.join(__dirname, 'arvan_worker.js');
const uploadOut = path.join(root, 'build', 'edge', 'yellowcore-worker.upload.js');

const rawHtml = fs.readFileSync(htmlPath, 'utf8');

// Parse embedded client script syntax strictly before packing.
const scriptMatch = rawHtml.match(/<script>([\s\S]*?)<\/script>/);
if (!scriptMatch) throw new Error('Missing <script> in edge/game.html');
new Function(scriptMatch[1]);

// Safe whitespace trim on CSS/HTML lines only (never alter JS string literals).
const scriptIdx = rawHtml.indexOf('<script>');
const headPart = rawHtml.slice(0, scriptIdx).replace(/^[ \t]+/gm, '').replace(/\r?\n+/g, '\n');
const bodyTail = rawHtml.slice(scriptIdx).replace(/\r\n/g, '\n');
const packedHtml = headPart + bodyTail;

const workerSrc = `/**
 * YELLOWCORE — Single-File ArvanCloud Edge Computing Application + Baserow REST API
 *
 * Serves the complete playable HTML5 game at GET / and handles Baserow
 * leaderboard & mutual +50 referral persistence on Table 1346818.
 */

const DEFAULT_ENV = {
  BASEROW_TOKEN: '__BASEROW_TOKEN__',
  BASEROW_TABLE_ID: '1346818',
  BASEROW_BASE_URL: 'https://api.baserow.io',
  ALLOWED_ORIGIN: '*',
};

const GAME_HTML = ${JSON.stringify(packedHtml)};

if (typeof addEventListener === 'function') {
  addEventListener('fetch', event => {
    event.respondWith(handleRequest(event.request, event.env));
  });
}

const MAX_SCORE = 10000000;
const REFERRAL_REWARD = 50;

function envVar(name, runtimeEnv = null) {
  try {
    if (runtimeEnv && runtimeEnv[name] !== undefined && runtimeEnv[name] !== '') {
      return String(runtimeEnv[name]);
    }
    if (typeof process !== 'undefined' && process && process.env && process.env[name]) {
      return String(process.env[name]);
    }
    if (typeof globalThis !== 'undefined' && globalThis[name] !== undefined && globalThis[name] !== '') {
      return String(globalThis[name]);
    }
  } catch (_) {}
  return DEFAULT_ENV[name] !== undefined ? String(DEFAULT_ENV[name]) : '';
}

function jsonResp(body, status = 200, origin = '*', extraHeaders = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'Access-Control-Allow-Origin': origin,
      'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, X-Invite-Code, X-Client-Token',
      'X-Content-Type-Options': 'nosniff',
      ...extraHeaders,
    },
  });
}

function sanitizeName(raw) {
  return String(raw || '')
    .replace(/[\\u0000-\\u001f\\u007f<>]/g, '')
    .replace(/[\\u202a-\\u202e\\u2066-\\u2069]/g, '')
    .trim()
    .slice(0, 16);
}

function isValidCode(code) {
  return /^YC-[A-Z0-9]{4,9}$/.test(String(code || '').trim().toUpperCase());
}

function safeJsonParse(str) {
  try { return JSON.parse(String(str || '')); } catch (_) { return null; }
}

async function baserowFetch(apiPath, options = {}, runtimeEnv = null) {
  const base = envVar('BASEROW_BASE_URL', runtimeEnv).replace(/\\/$/, '');
  const token = envVar('BASEROW_TOKEN', runtimeEnv);
  return fetch(\`\${base}\${apiPath}\`, {
    ...options,
    headers: {
      'Content-Type': 'application/json',
      'Authorization': \`Token \${token}\`,
      ...(options.headers || {}),
    },
  });
}

async function handleRequest(request, runtimeEnv = null) {
  const origin = envVar('ALLOWED_ORIGIN', runtimeEnv);
  const tableId = envVar('BASEROW_TABLE_ID', runtimeEnv);
  const hasToken = envVar('BASEROW_TOKEN', runtimeEnv).length > 0;

  if (request.method === 'OPTIONS') {
    return jsonResp({}, 204, origin);
  }

  const url = new URL(request.url);
  if (request.method === 'GET' && (url.pathname === '/' || url.pathname === '/index.html')) {
    return new Response(GAME_HTML, {
      status: 200,
      headers: {
        'Content-Type': 'text/html; charset=utf-8',
        'Cache-Control': 'public, max-age=300',
        'X-Content-Type-Options': 'nosniff',
      },
    });
  }

  if (url.pathname === '/health') {
    return jsonResp({
      ok: true,
      service: 'yellowcore-edge',
      table: tableId,
      configured: hasToken,
      routes: ['/', '/health', '/top', '/score', '/referral/claim', '/referral/status'],
    }, 200, origin);
  }

  if (!hasToken) {
    return jsonResp({ error: 'missing_baserow_token' }, 503, origin);
  }

  const inviteCode = String(request.headers.get('X-Invite-Code') || '').trim().toUpperCase();
  const clientToken = String(request.headers.get('X-Client-Token') || '').trim();

  try {
    if (request.method === 'GET' && url.pathname === '/top') {
      const res = await baserowFetch(\`/api/database/rows/table/\${tableId}/?user_field_names=true&filter__Name__contains=SC:&size=200\`, {}, runtimeEnv);
      if (!res.ok) return jsonResp({ error: 'upstream_error' }, 502, origin);
      const data = await res.json();
      const entries = [];
      for (const r of (data.results || [])) {
        const meta = safeJsonParse(r.Notes);
        if (!meta || meta.t !== 'sc') continue;
        const name = sanitizeName(meta.name);
        const score = Math.max(0, Math.min(MAX_SCORE, parseInt(meta.score || 0, 10) || 0));
        const code = String(meta.code || '').trim().toUpperCase();
        if (name) entries.push({ name, score, code });
      }
      entries.sort((a, b) => b.score - a.score);
      return jsonResp({ entries: entries.slice(0, 50) }, 200, origin, { 'Cache-Control': 'public, max-age=30' });
    }

    if (request.method === 'POST' && url.pathname === '/score') {
      if (!isValidCode(inviteCode) || clientToken.length < 16) {
        return jsonResp({ error: 'unauthorized' }, 401, origin);
      }
      const payload = await request.json();
      const name = sanitizeName(payload.name);
      const score = parseInt(payload.score, 10);
      if (!name || !Number.isFinite(score) || score < 0 || score > MAX_SCORE) {
        return jsonResp({ error: 'invalid_payload' }, 400, origin);
      }

      const keyName = \`SC:\${inviteCode}\`;
      const existingRes = await baserowFetch(\`/api/database/rows/table/\${tableId}/?user_field_names=true&filter__Name__equal=\${encodeURIComponent(keyName)}\`, {}, runtimeEnv);
      if (!existingRes.ok) return jsonResp({ error: 'upstream_error' }, 502, origin);
      const existing = await existingRes.json();
      const row = (existing.results || [])[0];

      if (row) {
        const prev = safeJsonParse(row.Notes) || {};
        if (prev.tok && prev.tok !== clientToken) {
          return jsonResp({ error: 'token_mismatch' }, 403, origin);
        }
        const best = Math.max(score, parseInt(prev.score || 0, 10) || 0);
        const notes = JSON.stringify({ t: 'sc', name, score: best, code: inviteCode, tok: clientToken });
        const patchRes = await baserowFetch(\`/api/database/rows/table/\${tableId}/\${row.id}/?user_field_names=true\`, {
          method: 'PATCH',
          body: JSON.stringify({ Name: keyName, Notes: notes, Active: true }),
        }, runtimeEnv);
        if (!patchRes.ok) return jsonResp({ error: 'upstream_error' }, 502, origin);
      } else {
        const notes = JSON.stringify({ t: 'sc', name, score, code: inviteCode, tok: clientToken });
        const postRes = await baserowFetch(\`/api/database/rows/table/\${tableId}/?user_field_names=true\`, {
          method: 'POST',
          body: JSON.stringify({ Name: keyName, Notes: notes, Active: true }),
        }, runtimeEnv);
        if (!postRes.ok) return jsonResp({ error: 'upstream_error' }, 502, origin);
      }
      return jsonResp({ ok: true }, 200, origin);
    }

    if (request.method === 'POST' && url.pathname === '/referral/claim') {
      if (!isValidCode(inviteCode) || clientToken.length < 16) {
        return jsonResp({ error: 'unauthorized' }, 401, origin);
      }
      const payload = await request.json();
      const refCode = String(payload.ref || '').trim().toUpperCase();
      if (!isValidCode(refCode) || refCode === inviteCode) {
        return jsonResp({ error: 'invalid_referral' }, 400, origin);
      }
      const dupRes = await baserowFetch(\`/api/database/rows/table/\${tableId}/?user_field_names=true&filter__Name__contains=\${encodeURIComponent(':' + inviteCode)}\`, {}, runtimeEnv);
      if (!dupRes.ok) return jsonResp({ error: 'upstream_error' }, 502, origin);
      const dup = await dupRes.json();
      if ((dup.results || []).some(r => String(r.Name || '').startsWith('RF:') && String(r.Name || '').endsWith(':' + inviteCode))) {
        return jsonResp({ ok: false, duplicate: true }, 200, origin);
      }
      const rfKey = \`RF:\${refCode}:\${inviteCode}\`;
      const rfNotes = JSON.stringify({ t: 'rf', inviter: refCode, joiner: inviteCode, reward: REFERRAL_REWARD });
      const rfPost = await baserowFetch(\`/api/database/rows/table/\${tableId}/?user_field_names=true\`, {
        method: 'POST',
        body: JSON.stringify({ Name: rfKey, Notes: rfNotes, Active: false }),
      }, runtimeEnv);
      if (!rfPost.ok) return jsonResp({ error: 'upstream_error' }, 502, origin);
      return jsonResp({ ok: true, invitee_reward: REFERRAL_REWARD }, 200, origin);
    }

    if (request.method === 'GET' && url.pathname === '/referral/status') {
      if (!isValidCode(inviteCode) || clientToken.length < 16) {
        return jsonResp({ error: 'unauthorized' }, 401, origin);
      }
      const prefix = \`RF:\${inviteCode}:\`;
      const res = await baserowFetch(\`/api/database/rows/table/\${tableId}/?user_field_names=true&filter__Name__contains=\${encodeURIComponent(prefix)}&filter__Active__boolean=false\`, {}, runtimeEnv);
      const data = res.ok ? await res.json() : { results: [] };
      const joined = [];
      for (const r of (data.results || [])) {
        const meta = safeJsonParse(r.Notes);
        if (!meta || meta.t !== 'rf' || meta.inviter !== inviteCode) continue;
        joined.push(meta.joiner);
        await baserowFetch(\`/api/database/rows/table/\${tableId}/\${r.id}/?user_field_names=true\`, {
          method: 'PATCH',
          body: JSON.stringify({ Active: true }),
        }, runtimeEnv);
      }
      return jsonResp({ joined_friends: joined }, 200, origin);
    }

    return jsonResp({ error: 'not_found' }, 404, origin);
  } catch (err) {
    return jsonResp({ error: 'server_error' }, 500, origin);
  }
}
`;

fs.writeFileSync(workerTemplate, workerSrc.replace("'__BASEROW_TOKEN__'", "''"), 'utf8');
const token = process.env.BASEROW_TOKEN || '';
fs.mkdirSync(path.dirname(uploadOut), { recursive: true });
fs.writeFileSync(uploadOut, workerSrc.replace("'__BASEROW_TOKEN__'", JSON.stringify(token)), 'utf8');
console.log(JSON.stringify({
  htmlBytes: Buffer.byteLength(packedHtml, 'utf8'),
  workerBytes: Buffer.byteLength(workerSrc, 'utf8'),
  uploadReady: token.length > 0,
}));
