/**
 * YELLOWCORE — ArvanCloud Edge Computing Worker + Baserow REST Proxy
 *
 * Environment Secrets required in ArvanCloud Edge Panel:
 *   BASEROW_TOKEN       -> Baserow Database Token (Read + Create + Update)
 *   BASEROW_SCORES_ID   -> Table ID for Leaderboard Scores
 *   BASEROW_REFS_ID     -> Table ID for Referrals
 *   BASEROW_BASE_URL    -> e.g. "https://api.baserow.io" (or self-hosted URL)
 *   ALLOWED_ORIGIN      -> e.g. "https://yellowcore.arvanedge.ir"
 */

addEventListener('fetch', event => {
  event.respondWith(handleRequest(event.request));
});

const MAX_SCORE = 10000000;
const REFERRAL_REWARD = 50;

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
    .replace(/[\u0000-\u001f\u007f<>]/g, '')
    .replace(/[\u202a-\u202e\u2066-\u2069]/g, '')
    .trim()
    .slice(0, 16);
}

function isValidCode(code) {
  return /^YC-[A-Z0-9]{4,9}$/.test(String(code || '').trim().toUpperCase());
}

async function baserowFetch(path, options = {}) {
  const base = (typeof BASEROW_BASE_URL !== 'undefined' ? BASEROW_BASE_URL : 'https://api.baserow.io').replace(/\/$/, '');
  return fetch(`${base}${path}`, {
    ...options,
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Token ${BASEROW_TOKEN}`,
      ...(options.headers || {}),
    },
  });
}

async function handleRequest(request) {
  const origin = typeof ALLOWED_ORIGIN !== 'undefined' ? ALLOWED_ORIGIN : '*';
  if (request.method === 'OPTIONS') {
    return jsonResp({}, 204, origin);
  }

  const url = new URL(request.url);
  if (url.pathname === '/health') {
    return jsonResp({ ok: true, service: 'yellowcore-edge' }, 200, origin);
  }

  const inviteCode = String(request.headers.get('X-Invite-Code') || '').trim().toUpperCase();
  const clientToken = String(request.headers.get('X-Client-Token') || '').trim();

  try {
    if (request.method === 'GET' && url.pathname === '/top') {
      const res = await baserowFetch(`/api/database/rows/table/${BASEROW_SCORES_ID}/?user_field_names=true&order_by=-Score&size=50`);
      if (!res.ok) return jsonResp({ error: 'upstream_error' }, 502, origin);
      const data = await res.json();
      const entries = (data.results || []).map(r => ({
        name: sanitizeName(r.Name),
        score: Math.max(0, Math.min(MAX_SCORE, parseInt(r.Score || 0, 10) || 0)),
      })).filter(r => r.name.length > 0);
      return jsonResp({ entries }, 200, origin, { 'Cache-Control': 'public, max-age=30' });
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

      const q = encodeURIComponent(inviteCode);
      const existingRes = await baserowFetch(`/api/database/rows/table/${BASEROW_SCORES_ID}/?user_field_names=true&filter__InviteCode__equal=${q}`);
      const existing = existingRes.ok ? await existingRes.json() : { results: [] };
      const row = (existing.results || [])[0];

      if (row) {
        if (row.ClientToken && row.ClientToken !== clientToken) {
          return jsonResp({ error: 'token_mismatch' }, 403, origin);
        }
        const best = Math.max(score, parseInt(row.Score || 0, 10) || 0);
        await baserowFetch(`/api/database/rows/table/${BASEROW_SCORES_ID}/${row.id}/?user_field_names=true`, {
          method: 'PATCH',
          body: JSON.stringify({ Name: name, Score: best }),
        });
      } else {
        await baserowFetch(`/api/database/rows/table/${BASEROW_SCORES_ID}/?user_field_names=true`, {
          method: 'POST',
          body: JSON.stringify({ InviteCode: inviteCode, ClientToken: clientToken, Name: name, Score: score }),
        });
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
      const q = encodeURIComponent(inviteCode);
      const dupRes = await baserowFetch(`/api/database/rows/table/${BASEROW_REFS_ID}/?user_field_names=true&filter__JoinerCode__equal=${q}`);
      const dup = dupRes.ok ? await dupRes.json() : { results: [] };
      if ((dup.results || []).length > 0) {
        return jsonResp({ ok: false, duplicate: true }, 200, origin);
      }
      await baserowFetch(`/api/database/rows/table/${BASEROW_REFS_ID}/?user_field_names=true`, {
        method: 'POST',
        body: JSON.stringify({ InviterCode: refCode, JoinerCode: inviteCode, Redeemed: false, Reward: REFERRAL_REWARD }),
      });
      return jsonResp({ ok: true, invitee_reward: REFERRAL_REWARD }, 200, origin);
    }

    if (request.method === 'GET' && url.pathname === '/referral/status') {
      if (!isValidCode(inviteCode) || clientToken.length < 16) {
        return jsonResp({ error: 'unauthorized' }, 401, origin);
      }
      const q = encodeURIComponent(inviteCode);
      const res = await baserowFetch(`/api/database/rows/table/${BASEROW_REFS_ID}/?user_field_names=true&filter__InviterCode__equal=${q}&filter__Redeemed__boolean=false`);
      const data = res.ok ? await res.json() : { results: [] };
      const joined = [];
      for (const r of (data.results || [])) {
        joined.push(r.JoinerCode);
        await baserowFetch(`/api/database/rows/table/${BASEROW_REFS_ID}/${r.id}/?user_field_names=true`, {
          method: 'PATCH',
          body: JSON.stringify({ Redeemed: true }),
        });
      }
      return jsonResp({ joined_friends: joined }, 200, origin);
    }

    return jsonResp({ error: 'not_found' }, 404, origin);
  } catch (err) {
    return jsonResp({ error: 'server_error' }, 500, origin);
  }
}
