import 'dotenv/config';
import express from 'express';
import session from 'express-session';
import multer from 'multer';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const {
  BASE_URL = 'http://localhost:3000',
  PORT = 3000,
  SESSION_SECRET = crypto.randomBytes(32).toString('hex'),
  GOOGLE_CLIENT_ID,
  GOOGLE_CLIENT_SECRET,
  TIKTOK_CLIENT_KEY,
  TIKTOK_CLIENT_SECRET,
} = process.env;

const app = express();
const upload = multer({
  dest: path.join(__dirname, 'uploads'),
  limits: { fileSize: 4 * 1024 * 1024 * 1024 }, // 4 GB
  fileFilter: (_req, file, cb) => cb(null, file.mimetype.startsWith('video/')),
});

app.use(express.json());
app.use(
  session({
    secret: SESSION_SECRET,
    resave: false,
    saveUninitialized: false,
    cookie: { httpOnly: true, sameSite: 'lax', secure: BASE_URL.startsWith('https') },
  }),
);
if (BASE_URL.startsWith('https')) app.set('trust proxy', 1);
// TikTok-Domainprüfung: /tiktok<TOKEN>.txt -> "tiktok-developers-site-verification=<TOKEN>"
// Optional überschreibbar mit TIKTOK_VERIFY_FILE / TIKTOK_VERIFY_CONTENT.
app.get('/:file', (req, res, next) => {
  const { TIKTOK_VERIFY_FILE, TIKTOK_VERIFY_CONTENT } = process.env;
  const file = req.params.file;
  if (TIKTOK_VERIFY_FILE && TIKTOK_VERIFY_CONTENT && file === TIKTOK_VERIFY_FILE.trim()) {
    return res.type('text/plain').send(TIKTOK_VERIFY_CONTENT.trim());
  }
  const m = /^tiktok([A-Za-z0-9]{16,64})\.txt$/.exec(file);
  if (m) return res.type('text/plain').send(`tiktok-developers-site-verification=${m[1]}`);
  next();
});
app.get('/terms', (_req, res) => res.redirect('/terms.html'));
app.get('/privacy', (_req, res) => res.redirect('/privacy.html'));
app.use(express.static(path.join(__dirname, 'public')));

const configured = {
  youtube: Boolean(GOOGLE_CLIENT_ID && GOOGLE_CLIENT_SECRET),
  tiktok: Boolean(TIKTOK_CLIENT_KEY && TIKTOK_CLIENT_SECRET),
};

// ---------- Hilfsfunktionen ----------
async function jsonFetch(url, opts = {}) {
  const res = await fetch(url, opts);
  const text = await res.text();
  let data;
  try { data = text ? JSON.parse(text) : {}; } catch { data = { raw: text }; }
  if (!res.ok) {
    const msg = data?.error?.message || data?.error_description || data?.error?.code || data?.raw || res.statusText;
    const err = new Error(typeof msg === 'string' ? msg : JSON.stringify(msg));
    err.status = res.status;
    err.code = data?.error?.code;
    throw err;
  }
  return { data, res };
}

function newState(req, provider) {
  const state = crypto.randomBytes(16).toString('hex');
  req.session.oauthState = { [provider]: state };
  return state;
}

function checkState(req, provider) {
  const ok = req.query.state && req.session.oauthState?.[provider] === req.query.state;
  delete req.session.oauthState;
  return ok;
}

// ---------- YouTube (Google OAuth 2.0) ----------
const GOOGLE_REDIRECT = `${BASE_URL}/auth/youtube/callback`;

app.get('/auth/youtube', (req, res) => {
  if (!configured.youtube) return res.redirect('/?error=youtube_not_configured');
  const params = new URLSearchParams({
    client_id: GOOGLE_CLIENT_ID,
    redirect_uri: GOOGLE_REDIRECT,
    response_type: 'code',
    access_type: 'offline',
    prompt: 'consent',
    include_granted_scopes: 'true',
    scope: [
      'https://www.googleapis.com/auth/youtube.upload',
      'https://www.googleapis.com/auth/youtube.readonly',
    ].join(' '),
    state: newState(req, 'youtube'),
  });
  res.redirect(`https://accounts.google.com/o/oauth2/v2/auth?${params}`);
});

app.get('/auth/youtube/callback', async (req, res) => {
  if (req.query.error || !checkState(req, 'youtube')) return res.redirect('/?error=youtube_auth');
  try {
    const { data } = await jsonFetch('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        code: req.query.code,
        client_id: GOOGLE_CLIENT_ID,
        client_secret: GOOGLE_CLIENT_SECRET,
        redirect_uri: GOOGLE_REDIRECT,
        grant_type: 'authorization_code',
      }),
    });
    req.session.youtube = {
      access_token: data.access_token,
      refresh_token: data.refresh_token,
      expires_at: Date.now() + data.expires_in * 1000,
    };
    res.redirect('/?connected=youtube');
  } catch (e) {
    console.error('YouTube Token-Fehler:', e.message);
    res.redirect('/?error=youtube_token');
  }
});

async function youtubeToken(req) {
  const yt = req.session.youtube;
  if (!yt) throw Object.assign(new Error('YouTube ist nicht verbunden'), { status: 401 });
  if (Date.now() < yt.expires_at - 60_000) return yt.access_token;
  if (!yt.refresh_token) throw Object.assign(new Error('YouTube-Sitzung abgelaufen – bitte neu verbinden'), { status: 401 });
  const { data } = await jsonFetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      client_id: GOOGLE_CLIENT_ID,
      client_secret: GOOGLE_CLIENT_SECRET,
      refresh_token: yt.refresh_token,
      grant_type: 'refresh_token',
    }),
  });
  yt.access_token = data.access_token;
  yt.expires_at = Date.now() + data.expires_in * 1000;
  return yt.access_token;
}

async function youtubeChannel(req) {
  const token = await youtubeToken(req);
  const { data } = await jsonFetch(
    'https://www.googleapis.com/youtube/v3/channels?part=snippet,statistics&mine=true',
    { headers: { Authorization: `Bearer ${token}` } },
  );
  const ch = data.items?.[0];
  if (!ch) return { name: 'Kein Kanal gefunden' };
  return {
    id: ch.id,
    name: ch.snippet.title,
    avatar: ch.snippet.thumbnails?.default?.url,
    subscribers: Number(ch.statistics.subscriberCount || 0),
    views: Number(ch.statistics.viewCount || 0),
    videos: Number(ch.statistics.videoCount || 0),
  };
}

async function uploadToYouTube(req, file, meta) {
  const token = await youtubeToken(req);
  const body = {
    snippet: {
      title: meta.title.slice(0, 100),
      description: meta.description.slice(0, 5000),
      tags: meta.tags,
      categoryId: meta.categoryId || '22',
    },
    status: {
      privacyStatus: meta.privacy, // public | unlisted | private
      selfDeclaredMadeForKids: meta.madeForKids,
    },
  };
  // 1) Resumable-Upload-Sitzung starten
  const init = await fetch(
    'https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status',
    {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json; charset=UTF-8',
        'X-Upload-Content-Length': String(file.size),
        'X-Upload-Content-Type': file.mimetype,
      },
      body: JSON.stringify(body),
    },
  );
  if (!init.ok) throw new Error(`YouTube: ${(await init.json().catch(() => ({})))?.error?.message || init.statusText}`);
  const uploadUrl = init.headers.get('location');

  // 2) Datei streamen
  const put = await fetch(uploadUrl, {
    method: 'PUT',
    headers: { 'Content-Type': file.mimetype, 'Content-Length': String(file.size) },
    body: fs.createReadStream(file.path),
    duplex: 'half',
  });
  const result = await put.json().catch(() => ({}));
  if (!put.ok) throw new Error(`YouTube: ${result?.error?.message || put.statusText}`);
  return { id: result.id, url: `https://youtu.be/${result.id}`, status: result.status?.uploadStatus };
}

// ---------- TikTok (Login Kit + Content Posting API) ----------
const TIKTOK_REDIRECT = `${BASE_URL}/auth/tiktok/callback`;
const TT = 'https://open.tiktokapis.com/v2';

app.get('/auth/tiktok', (req, res) => {
  if (!configured.tiktok) return res.redirect('/?error=tiktok_not_configured');
  const params = new URLSearchParams({
    client_key: TIKTOK_CLIENT_KEY,
    response_type: 'code',
    scope: 'user.info.basic,video.publish,video.upload',
    redirect_uri: TIKTOK_REDIRECT,
    state: newState(req, 'tiktok'),
  });
  res.redirect(`https://www.tiktok.com/v2/auth/authorize/?${params}`);
});

app.get('/auth/tiktok/callback', async (req, res) => {
  if (req.query.error || !checkState(req, 'tiktok')) return res.redirect('/?error=tiktok_auth');
  try {
    const { data } = await jsonFetch(`${TT}/oauth/token/`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        client_key: TIKTOK_CLIENT_KEY,
        client_secret: TIKTOK_CLIENT_SECRET,
        code: req.query.code,
        grant_type: 'authorization_code',
        redirect_uri: TIKTOK_REDIRECT,
      }),
    });
    if (data.error) throw new Error(data.error_description || data.error);
    req.session.tiktok = {
      access_token: data.access_token,
      refresh_token: data.refresh_token,
      open_id: data.open_id,
      expires_at: Date.now() + data.expires_in * 1000,
    };
    res.redirect('/?connected=tiktok');
  } catch (e) {
    console.error('TikTok Token-Fehler:', e.message);
    res.redirect('/?error=tiktok_token');
  }
});

async function tiktokToken(req) {
  const tt = req.session.tiktok;
  if (!tt) throw Object.assign(new Error('TikTok ist nicht verbunden'), { status: 401 });
  if (Date.now() < tt.expires_at - 60_000) return tt.access_token;
  const { data } = await jsonFetch(`${TT}/oauth/token/`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      client_key: TIKTOK_CLIENT_KEY,
      client_secret: TIKTOK_CLIENT_SECRET,
      grant_type: 'refresh_token',
      refresh_token: tt.refresh_token,
    }),
  });
  if (data.error) throw Object.assign(new Error('TikTok-Sitzung abgelaufen – bitte neu verbinden'), { status: 401 });
  Object.assign(tt, {
    access_token: data.access_token,
    refresh_token: data.refresh_token,
    expires_at: Date.now() + data.expires_in * 1000,
  });
  return tt.access_token;
}

async function ttApi(req, endpoint, body) {
  const token = await tiktokToken(req);
  const { data } = await jsonFetch(`${TT}${endpoint}`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json; charset=UTF-8' },
    body: JSON.stringify(body ?? {}),
  });
  if (data.error && data.error.code !== 'ok') {
    throw Object.assign(new Error(`TikTok: ${data.error.message || data.error.code}`), { code: data.error.code });
  }
  return data.data;
}

async function tiktokUser(req) {
  const token = await tiktokToken(req);
  const { data } = await jsonFetch(`${TT}/user/info/?fields=open_id,display_name,avatar_url`, {
    headers: { Authorization: `Bearer ${token}` },
  });
  const u = data.data?.user || {};
  const creator = await ttApi(req, '/post/publish/creator_info/query/').catch(() => null);
  return {
    name: u.display_name,
    avatar: u.avatar_url,
    username: creator?.creator_username,
    privacyOptions: creator?.privacy_level_options || ['SELF_ONLY'],
    maxDuration: creator?.max_video_post_duration_sec,
  };
}

function tiktokChunks(size) {
  const MB = 1024 * 1024;
  if (size <= 64 * MB) return { chunk_size: size, total_chunk_count: 1 };
  const chunk_size = 10 * MB;
  return { chunk_size, total_chunk_count: Math.floor(size / chunk_size) };
}

async function uploadToTikTok(req, file, meta) {
  const { chunk_size, total_chunk_count } = tiktokChunks(file.size);
  const caption = [meta.title, meta.hashtags].filter(Boolean).join(' ').slice(0, 2200);
  const source_info = { source: 'FILE_UPLOAD', video_size: file.size, chunk_size, total_chunk_count };
  const draft = meta.tiktokMode !== 'direct';
  // Entwurf: landet im TikTok-Postfach, der Nutzer postet selbst (auch öffentlich, ohne App-Prüfung).
  const init = draft
    ? await ttApi(req, '/post/publish/inbox/video/init/', { source_info })
    : await ttApi(req, '/post/publish/video/init/', {
        post_info: {
          title: caption,
          privacy_level: meta.tiktokPrivacy || 'SELF_ONLY',
          disable_comment: !meta.allowComments,
          disable_duet: !meta.allowDuet,
          disable_stitch: !meta.allowStitch,
        },
        source_info,
      });

  const fd = await fs.promises.open(file.path, 'r');
  try {
    for (let i = 0; i < total_chunk_count; i++) {
      const start = i * chunk_size;
      const end = i === total_chunk_count - 1 ? file.size - 1 : start + chunk_size - 1;
      const buf = Buffer.alloc(end - start + 1);
      await fd.read(buf, 0, buf.length, start);
      const put = await fetch(init.upload_url, {
        method: 'PUT',
        headers: {
          'Content-Type': file.mimetype === 'video/quicktime' ? 'video/quicktime' : 'video/mp4',
          'Content-Length': String(buf.length),
          'Content-Range': `bytes ${start}-${end}/${file.size}`,
        },
        body: buf,
      });
      if (!put.ok) throw new Error(`TikTok-Upload Teil ${i + 1}/${total_chunk_count}: ${put.status} ${await put.text()}`);
    }
  } finally {
    await fd.close();
  }
  return { publish_id: init.publish_id, mode: draft ? 'draft' : 'direct' };
}

const TIKTOK_ERRORS = {
  unaudited_client_can_only_post_to_private_accounts:
    'Deine TikTok-App ist noch nicht von TikTok geprüft. Bis dahin geht nur „Nur ich“ als Sichtbarkeit, und dein TikTok-Konto muss auf „Privat“ stehen.',
  privacy_level_option_mismatch: 'Diese Sichtbarkeit ist für dein Konto nicht erlaubt. Wähle eine andere.',
  spam_risk_too_many_posts: 'TikTok erlaubt heute keine weiteren Posts über die API. Versuch es morgen wieder.',
  spam_risk_user_banned_from_posting: 'Dein TikTok-Konto darf gerade nicht posten.',
  reached_active_user_cap: 'Das Tageslimit dieser TikTok-App ist erreicht. Versuch es später.',
  access_token_invalid: 'Die TikTok-Anmeldung ist abgelaufen. Bitte TikTok neu verbinden.',
  scope_not_authorized: 'TikTok hat nicht alle Berechtigungen erhalten. Bitte TikTok trennen und neu verbinden (alle Haken setzen).',
};
function friendlyError(platform, e) {
  if (platform === 'tiktok' && TIKTOK_ERRORS[e.code]) return TIKTOK_ERRORS[e.code];
  return e.code ? `${e.message} (${e.code})` : e.message;
}

// ---------- API ----------
app.get('/api/status', async (req, res) => {
  const out = { configured, youtube: null, tiktok: null };
  if (req.session.youtube) {
    out.youtube = await youtubeChannel(req).catch((e) => ({ error: e.message }));
  }
  if (req.session.tiktok) {
    out.tiktok = await tiktokUser(req).catch((e) => ({ error: e.message }));
  }
  res.json(out);
});

app.post('/api/disconnect/:provider', (req, res) => {
  const p = req.params.provider;
  if (p === 'youtube' || p === 'tiktok') delete req.session[p];
  res.json({ ok: true });
});

app.post('/api/publish', upload.single('video'), async (req, res) => {
  const file = req.file;
  if (!file) return res.status(400).json({ error: 'Bitte eine Videodatei auswählen.' });
  const b = req.body;
  const platforms = [].concat(b.platforms || []);
  if (!platforms.length) {
    fs.unlink(file.path, () => {});
    return res.status(400).json({ error: 'Bitte mindestens eine Plattform auswählen.' });
  }
  const meta = {
    title: (b.title || '').trim() || file.originalname,
    description: b.description || '',
    tags: (b.tags || '').split(',').map((t) => t.trim()).filter(Boolean).slice(0, 30),
    hashtags: b.hashtags || '',
    privacy: ['public', 'unlisted', 'private'].includes(b.privacy) ? b.privacy : 'private',
    madeForKids: b.madeForKids === 'true',
    categoryId: b.categoryId,
    tiktokPrivacy: b.tiktokPrivacy,
    tiktokMode: b.tiktokMode === 'direct' ? 'direct' : 'draft',
    allowComments: b.allowComments !== 'false',
    allowDuet: b.allowDuet !== 'false',
    allowStitch: b.allowStitch !== 'false',
  };

  const results = {};
  for (const p of platforms) {
    try {
      if (p === 'youtube') results.youtube = { ok: true, ...(await uploadToYouTube(req, file, meta)) };
      if (p === 'tiktok') results.tiktok = { ok: true, ...(await uploadToTikTok(req, file, meta)) };
    } catch (e) {
      console.error(`${p}-Upload fehlgeschlagen:`, e.message);
      results[p] = { ok: false, error: friendlyError(p, e) };
    }
  }
  fs.unlink(file.path, () => {});
  res.json({ results });
});

app.get('/api/tiktok/status/:publishId', async (req, res) => {
  try {
    const data = await ttApi(req, '/post/publish/status/fetch/', { publish_id: req.params.publishId });
    res.json(data);
  } catch (e) {
    res.status(e.status || 500).json({ error: e.message });
  }
});

app.use((err, _req, res, _next) => {
  console.error(err);
  res.status(err.status || 500).json({ error: err.message || 'Serverfehler' });
});

app.listen(PORT, () => {
  console.log(`ClipPilot läuft auf ${BASE_URL}`);
  if (!configured.youtube) console.log('  ⚠ YouTube nicht konfiguriert (GOOGLE_CLIENT_ID / GOOGLE_CLIENT_SECRET in .env)');
  if (!configured.tiktok) console.log('  ⚠ TikTok nicht konfiguriert (TIKTOK_CLIENT_KEY / TIKTOK_CLIENT_SECRET in .env)');
});
