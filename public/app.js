const $ = (s, r = document) => r.querySelector(s);
const $$ = (s, r = document) => [...r.querySelectorAll(s)];
const fmt = (n) => new Intl.NumberFormat('de-DE', { notation: 'compact' }).format(n || 0);
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

let state = { configured: {}, youtube: null, tiktok: null };

function toast(msg, ms = 4000) {
  const t = $('#toast');
  t.textContent = msg;
  t.hidden = false;
  clearTimeout(toast._t);
  toast._t = setTimeout(() => (t.hidden = true), ms);
}

// ---------- Tabs ----------
$$('.tab').forEach((b) =>
  b.addEventListener('click', () => {
    $$('.tab').forEach((x) => x.classList.toggle('active', x === b));
    $$('.view').forEach((v) => (v.hidden = v.id !== `view-${b.dataset.view}`));
    if (b.dataset.view === 'history') renderHistory();
  }),
);

// ---------- Hinweise aus OAuth-Redirect ----------
const MESSAGES = {
  connected: { youtube: 'YouTube verbunden ✓', tiktok: 'TikTok verbunden ✓' },
  error: {
    youtube_not_configured: 'YouTube ist auf dem Server noch nicht eingerichtet (siehe README).',
    tiktok_not_configured: 'TikTok ist auf dem Server noch nicht eingerichtet (siehe README).',
    youtube_auth: 'YouTube-Anmeldung abgebrochen.',
    tiktok_auth: 'TikTok-Anmeldung abgebrochen.',
    youtube_token: 'YouTube-Anmeldung fehlgeschlagen.',
    tiktok_token: 'TikTok-Anmeldung fehlgeschlagen.',
  },
};
{
  const q = new URLSearchParams(location.search);
  for (const k of ['connected', 'error']) if (q.get(k)) toast(MESSAGES[k][q.get(k)] || q.get(k));
  if (q.toString()) history.replaceState(null, '', '/');
}

// ---------- Kontostatus ----------
const TT_PRIVACY = {
  PUBLIC_TO_EVERYONE: 'Alle',
  MUTUAL_FOLLOW_FRIENDS: 'Freunde',
  FOLLOWER_OF_CREATOR: 'Follower',
  SELF_ONLY: 'Nur ich',
};

function renderAccount(provider) {
  const el = $(`#acc-${provider}`);
  const data = state[provider];
  const stateEl = $('.acc-state', el);
  const body = $('.acc-body', el);
  const actions = $('.acc-actions', el);
  const label = provider === 'youtube' ? 'YouTube' : 'TikTok';

  if (!state.configured[provider]) {
    stateEl.textContent = 'Nicht eingerichtet';
    stateEl.className = 'acc-state';
    body.innerHTML = `<span class="meta">Zugangsdaten fehlen noch (Umgebungsvariablen beim Hoster, siehe README).</span>`;
    actions.innerHTML = '';
    return;
  }
  if (!data) {
    stateEl.textContent = 'Nicht verbunden';
    stateEl.className = 'acc-state';
    body.innerHTML = '';
    actions.innerHTML = `<a class="btn primary" href="/auth/${provider}">Mit ${label} verbinden</a>`;
    return;
  }
  if (data.error) {
    stateEl.textContent = 'Fehler';
    stateEl.className = 'acc-state';
    body.innerHTML = `<span class="meta">${esc(data.error)}</span>`;
    actions.innerHTML = `<a class="btn primary" href="/auth/${provider}">Neu verbinden</a>`;
    return;
  }
  stateEl.textContent = 'Verbunden';
  stateEl.className = 'acc-state on';
  const avatar = data.avatar ? `<img src="${esc(data.avatar)}" alt="" referrerpolicy="no-referrer">` : '';
  const stats =
    provider === 'youtube'
      ? `<div class="stats"><span><b>${fmt(data.subscribers)}</b>Abos</span><span><b>${fmt(data.views)}</b>Aufrufe</span><span><b>${fmt(data.videos)}</b>Videos</span></div>`
      : `<div class="stats"><span>${data.username ? '@' + esc(data.username) : ''}</span></div>`;
  body.innerHTML = `${avatar}<div><strong>${esc(data.name)}</strong>${stats}</div>`;
  actions.innerHTML = `<button class="btn ghost danger" data-disconnect="${provider}">Trennen</button>`;
}

async function loadStatus() {
  try {
    state = await (await fetch('/api/status')).json();
  } catch {
    toast('Server nicht erreichbar.');
  }
  renderAccount('youtube');
  renderAccount('tiktok');

  $('#pf-youtube').disabled = !state.youtube || !!state.youtube.error;
  $('#pf-tiktok').disabled = !state.tiktok || !!state.tiktok.error;
  if ($('#pf-youtube').disabled) $('#pf-youtube').checked = false;
  if ($('#pf-tiktok').disabled) $('#pf-tiktok').checked = false;

  const sel = $('#tt-privacy');
  const opts = state.tiktok?.privacyOptions || [];
  sel.innerHTML =
    '<option value="" disabled selected>Bitte auswählen</option>' +
    opts.map((o) => `<option value="${esc(o)}">${esc(TT_PRIVACY[o] || o)}</option>`).join('');
  syncOptions();
}

document.addEventListener('click', async (e) => {
  const p = e.target.dataset?.disconnect;
  if (!p) return;
  await fetch(`/api/disconnect/${p}`, { method: 'POST' });
  toast(`${p === 'youtube' ? 'YouTube' : 'TikTok'} getrennt`);
  loadStatus();
});

function syncTikTokMode() {
  const direct = $('#tt-mode').value === 'direct';
  $('#tt-direct-opts').hidden = !direct;
  $('#tt-draft-hint').hidden = direct;
}
$('#tt-mode').addEventListener('change', syncTikTokMode);
syncTikTokMode();

function syncOptions() {
  $('#yt-opts').classList.toggle('show', $('#pf-youtube').checked);
  $('#tt-opts').classList.toggle('show', $('#pf-tiktok').checked);
}
$('#pf-youtube').addEventListener('change', syncOptions);
$('#pf-tiktok').addEventListener('change', syncOptions);

// ---------- Video-Auswahl ----------
const drop = $('#drop');
const input = $('#video');
let selectedFile = null;

function setFile(file) {
  if (!file || !file.type.startsWith('video/')) return toast('Bitte eine Videodatei wählen.');
  selectedFile = file;
  const v = $('#preview');
  v.src = URL.createObjectURL(file);
  v.hidden = false;
  $('#drop-text').hidden = true;
  v.onloadedmetadata = () => {
    const dur = Math.round(v.duration);
    const ratio = v.videoWidth && v.videoHeight ? (v.videoHeight > v.videoWidth ? 'Hochformat' : 'Querformat') : '';
    $('#file-meta').textContent =
      `${file.name} · ${(file.size / 1048576).toFixed(1)} MB · ${Math.floor(dur / 60)}:${String(dur % 60).padStart(2, '0')} min · ${v.videoWidth}×${v.videoHeight} ${ratio}`;
  };
  if (!$('#title').value) {
    $('#title').value = file.name.replace(/\.[^.]+$/, '').replace(/[_-]+/g, ' ').slice(0, 100);
    scoreTitle();
  }
}
input.addEventListener('change', () => setFile(input.files[0]));
['dragenter', 'dragover'].forEach((ev) => drop.addEventListener(ev, (e) => { e.preventDefault(); drop.classList.add('over'); }));
['dragleave', 'drop'].forEach((ev) => drop.addEventListener(ev, (e) => { e.preventDefault(); drop.classList.remove('over'); }));
drop.addEventListener('drop', (e) => setFile(e.dataTransfer.files[0]));

// ---------- Titel-Score (Heuristik) ----------
const POWER = ['so', 'warum', 'wie', 'geheim', 'einfach', 'schnell', 'besten', 'fehler', 'nie', 'endlich', 'wirklich', 'tipps', 'trick', 'test', 'vs', 'neu', 'ultimative', 'niemand', 'sofort'];
function scoreTitle() {
  const t = $('#title').value.trim();
  $('#title-count').textContent = `${t.length}/100`;
  const tips = [];
  let s = 0;
  if (!t) {
    $('#score-fill').style.width = '0';
    $('#score-label').textContent = 'Titel-Score: –';
    $('#title-tips').innerHTML = '';
    return;
  }
  if (t.length >= 30 && t.length <= 70) s += 30; else tips.push('Ideal sind 30–70 Zeichen.');
  if (/\d/.test(t)) s += 15; else tips.push('Zahlen (z. B. „5 Tipps“) erhöhen die Klickrate.');
  const words = t.toLowerCase().split(/\s+/);
  if (words.some((w) => POWER.includes(w.replace(/[^a-zäöüß]/g, '')))) s += 20; else tips.push('Ein starkes Wort wie „einfach“, „Fehler“ oder „warum“ macht neugierig.');
  if (/[?!]/.test(t)) s += 10; else tips.push('Frage- oder Ausrufezeichen wecken Emotionen.');
  if (/[(\[]/.test(t)) s += 10; else tips.push('Klammern mit Zusatz wie „(2026)“ oder „[Anleitung]“ helfen.');
  const caps = (t.match(/[A-ZÄÖÜ]/g) || []).length / t.replace(/\s/g, '').length;
  if (caps < 0.5) s += 15; else tips.push('Weniger GROSSBUCHSTABEN – wirkt sonst wie Spam.');
  s = Math.min(100, s);
  const fill = $('#score-fill');
  fill.style.width = s + '%';
  fill.style.background = s >= 70 ? 'var(--ok)' : s >= 45 ? 'var(--warn)' : 'var(--bad)';
  $('#score-label').textContent = `Titel-Score: ${s}/100`;
  $('#title-tips').innerHTML = tips.slice(0, 3).map((x) => `<li>${esc(x)}</li>`).join('');
}
$('#title').addEventListener('input', scoreTitle);

// ---------- Veröffentlichen ----------
$('#publish-form').addEventListener('submit', (e) => {
  e.preventDefault();
  const form = e.target;
  const platforms = $$('input[name=platforms]:checked').map((x) => x.value);
  if (!selectedFile) return toast('Bitte zuerst ein Video auswählen.');
  if (!platforms.length) return toast('Bitte mindestens eine verbundene Plattform auswählen.');
  if (platforms.includes('tiktok') && $('#tt-mode').value === 'direct' && !$('#tt-privacy').value) return toast('Bitte bei TikTok auswählen, wer das Video sehen kann.');

  const fd = new FormData();
  fd.append('video', selectedFile);
  for (const name of ['title', 'description', 'tags', 'hashtags', 'privacy', 'categoryId', 'tiktokPrivacy', 'tiktokMode']) {
    fd.append(name, form.elements[name].value);
  }
  for (const name of ['madeForKids', 'allowComments', 'allowDuet', 'allowStitch']) {
    fd.append(name, form.elements[name].checked ? 'true' : 'false');
  }
  platforms.forEach((p) => fd.append('platforms', p));

  const btn = $('#submit');
  btn.disabled = true;
  $('#results').innerHTML = '';
  $('#progress').hidden = false;
  const fill = $('#progress-fill');
  const label = $('#progress-label');

  const xhr = new XMLHttpRequest();
  xhr.open('POST', '/api/publish');
  xhr.upload.onprogress = (ev) => {
    if (!ev.lengthComputable) return;
    const pct = Math.round((ev.loaded / ev.total) * 100);
    fill.style.width = pct + '%';
    label.textContent = pct < 100 ? `Lade auf Server hoch … ${pct} %` : 'Übertrage an die Plattformen …';
  };
  xhr.onload = () => {
    btn.disabled = false;
    $('#progress').hidden = true;
    let data = {};
    try { data = JSON.parse(xhr.responseText); } catch {}
    if (xhr.status >= 400) return toast(data.error || 'Upload fehlgeschlagen.');
    showResults(data.results || {}, form.elements.title.value || selectedFile.name);
  };
  xhr.onerror = () => {
    btn.disabled = false;
    $('#progress').hidden = true;
    toast('Netzwerkfehler beim Upload.');
  };
  xhr.send(fd);
});

function showResults(results, title) {
  const out = $('#results');
  for (const [p, r] of Object.entries(results)) {
    const name = p === 'youtube' ? 'YouTube' : 'TikTok';
    const div = document.createElement('div');
    div.className = `result ${r.ok ? 'ok' : 'fail'}`;
    if (!r.ok) {
      div.innerHTML = `<b>${name}:</b> Fehler – ${esc(r.error)}`;
      addHistory({ title, platform: name, status: 'Fehler' });
    } else if (p === 'youtube') {
      div.innerHTML = `<b>YouTube:</b> Hochgeladen ✓ <a href="${esc(r.url)}" target="_blank" rel="noopener">${esc(r.url)}</a>`;
      addHistory({ title, platform: name, status: 'Hochgeladen', url: r.url });
    } else {
      div.innerHTML = r.mode === 'draft'
        ? `<b>TikTok:</b> Entwurf gesendet ✓ <span class="tt-status">Verarbeitung läuft …</span><br><span class="meta">Öffne gleich die TikTok-App: Du bekommst eine Benachrichtigung, über die du das Video bearbeiten und posten kannst.</span>`
        : `<b>TikTok:</b> Upload übergeben ✓ <span class="tt-status">Verarbeitung läuft …</span>`;
      const entry = addHistory({ title, platform: name, status: 'Verarbeitung' });
      pollTikTok(r.publish_id, div.querySelector('.tt-status'), entry.id);
    }
    out.appendChild(div);
  }
}

const TT_STATUS = {
  PROCESSING_UPLOAD: 'Wird hochgeladen …',
  PROCESSING_DOWNLOAD: 'Wird verarbeitet …',
  SEND_TO_USER_INBOX: 'Im TikTok-Postfach angekommen ✓ – jetzt in der TikTok-App posten',
  PUBLISH_COMPLETE: 'Veröffentlicht ✓',
  FAILED: 'Fehlgeschlagen',
};
async function pollTikTok(id, el, historyId, tries = 0) {
  try {
    const r = await (await fetch(`/api/tiktok/status/${encodeURIComponent(id)}`)).json();
    const label = TT_STATUS[r.status] || r.status || r.error || 'Unbekannt';
    el.textContent = r.fail_reason ? `${label} (${r.fail_reason})` : label;
    updateHistory(historyId, label);
    if (['PUBLISH_COMPLETE', 'FAILED', 'SEND_TO_USER_INBOX'].includes(r.status) || tries > 40) return;
  } catch {}
  setTimeout(() => pollTikTok(id, el, historyId, tries + 1), 5000);
}

// ---------- Verlauf (lokal im Browser) ----------
const HKEY = 'clippilot-history';
const readH = () => { try { return JSON.parse(localStorage.getItem(HKEY)) || []; } catch { return []; } };
const writeH = (h) => { try { localStorage.setItem(HKEY, JSON.stringify(h.slice(0, 200))); } catch {} };
function addHistory(e) {
  const entry = { id: crypto.randomUUID(), date: new Date().toISOString(), ...e };
  writeH([entry, ...readH()]);
  return entry;
}
function updateHistory(id, status) {
  writeH(readH().map((e) => (e.id === id ? { ...e, status } : e)));
}
function renderHistory() {
  const h = readH();
  $('#history-empty').hidden = h.length > 0;
  $('#history-body').innerHTML = h
    .map(
      (e) => `<tr><td>${new Date(e.date).toLocaleString('de-DE', { dateStyle: 'short', timeStyle: 'short' })}</td>
      <td>${e.url ? `<a href="${esc(e.url)}" target="_blank" rel="noopener">${esc(e.title)}</a>` : esc(e.title)}</td>
      <td>${esc(e.platform)}</td><td>${esc(e.status)}</td></tr>`,
    )
    .join('');
}
$('#clear-history').addEventListener('click', () => { writeH([]); renderHistory(); });

// ---------- Creator-Tools ----------
const STOP = new Set('der die das und oder in im mit für auf ein eine einen zu von ist so wie was ich du es den dem des am an aus bei'.split(' '));
const GENERIC = ['fyp', 'foryou', 'viral', 'trending', 'fürdich', 'deutschland', 'tipps', 'tutorial', 'lifehack', 'shorts'];
let tagSelection = new Set();

$('#gen-tags').addEventListener('click', () => {
  const raw = $('#kw').value.toLowerCase().trim();
  if (!raw) return toast('Bitte ein Thema eingeben.');
  const words = raw.split(/[\s,]+/).map((w) => w.replace(/[^a-z0-9äöüß]/g, '')).filter((w) => w && !STOP.has(w));
  const combos = [];
  for (let i = 0; i < words.length - 1; i++) combos.push(words[i] + words[i + 1]);
  const suggestions = [...new Set([words.join(''), ...combos, ...words, ...words.map((w) => w + 'tipps'), ...GENERIC])].filter(Boolean).slice(0, 18);
  tagSelection = new Set(suggestions.slice(0, 8));
  $('#tag-out').innerHTML = suggestions
    .map((s) => `<button type="button" class="chip ${tagSelection.has(s) ? 'sel' : ''}" data-tag="${esc(s)}">#${esc(s)}</button>`)
    .join('');
});
$('#tag-out').addEventListener('click', (e) => {
  const t = e.target.dataset.tag;
  if (!t) return;
  tagSelection.has(t) ? tagSelection.delete(t) : tagSelection.add(t);
  e.target.classList.toggle('sel');
});
$('#use-tags').addEventListener('click', () => {
  if (!tagSelection.size) return toast('Erst Vorschläge erzeugen und auswählen.');
  const list = [...tagSelection];
  $('#hashtags').value = list.map((t) => '#' + t).join(' ');
  $('#tags').value = list.join(', ');
  $$('.tab')[0].click();
  toast('Tags & Hashtags übernommen');
});

$('#gen-titles').addEventListener('click', () => {
  const t = $('#topic').value.trim();
  if (!t) return toast('Bitte ein Thema eingeben.');
  const year = new Date().getFullYear();
  const ideas = [
    `${t} – so einfach geht's wirklich!`,
    `5 Fehler bei ${t}, die fast jeder macht`,
    `Ich habe ${t} 7 Tage getestet (ehrliches Ergebnis)`,
    `${t}: Der ultimative Guide für Anfänger [${year}]`,
    `Warum niemand über ${t} spricht …`,
    `${t} in unter 60 Sekunden erklärt`,
    `Das passiert, wenn du ${t} ausprobierst 😳`,
  ];
  $('#title-ideas').innerHTML = ideas.map((i) => `<li title="Klicken zum Übernehmen">${esc(i)}</li>`).join('');
});
$('#title-ideas').addEventListener('click', (e) => {
  if (e.target.tagName !== 'LI') return;
  $('#title').value = e.target.textContent.slice(0, 100);
  scoreTitle();
  $$('.tab')[0].click();
  toast('Titel übernommen');
});

loadStatus();
