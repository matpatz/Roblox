const API = '/api/v1/misc/pollinations';
// Chats live in the browser — this app has no database.
const STORE_KEY  = 'poll:convs';
const KEY_STORE  = 'poll:key';
const ACTIVE_KEY = 'poll:active';
const $ = (id) => document.getElementById(id);
const marked    = window.marked || null;
const DOMPurify = window.DOMPurify || null;
const hljs      = window.hljs || null;

const FILE_INLINE_BYTES = 10 * 1024;         // files ≤ this are inlined into the prompt
const MAX_FILE_BYTES    = 5 * 1024 * 1024;   // per-file upload cap

// Capabilities per model id (text is always assumed). Gates non-text uploads
// and drives the model tooltip in the composer.
const CAP_LABELS = { text: 'Text', vision: 'Images', audio: 'Audio', video: 'Video', search: 'Search', thinking: 'Thinking', tools: 'Tools' };
// Model capabilities come from the API (`GET ?type=models`); this starts empty
// and is filled once the model list loads.
let MODEL_CAPS = {};

const modelCaps = (id) => ['text', ...(MODEL_CAPS[id] || [])];

const escapeHtml = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

if (marked) {
  marked.setOptions({
    gfm: true,
    breaks: true,
    highlight(code, lang) {
      if (lang && hljs && hljs.getLanguage(lang)) {
        try { return hljs.highlight(code, { language: lang }).value; } catch {}
      }
      if (hljs) { try { return hljs.highlightAuto(code).value; } catch {} }
      return escapeHtml(code);
    }
  });
}

function renderMarkdown(text) {
  if (!text) return '';
  let html;
  if (marked) html = marked.parse(text);
  else html = '<p>' + escapeHtml(text).replace(/\n/g, '<br>') + '</p>';
  if (DOMPurify) html = DOMPurify.sanitize(html);
  const tpl = document.createElement('div');
  tpl.innerHTML = html;
  tpl.querySelectorAll('pre code').forEach((c) => c.classList.add('hljs'));
  return tpl.innerHTML;
}

const el = {
  authView:     $('authView'),
  chatView:     $('chatView'),
  messages:     $('messages'),
  input:        $('input'),
  sendBtn:      $('send'),
  modelSelect:  $('modelSelect'),
  chatMsg:      $('chatMsg'),
  authMsg:      $('authMsg'),
  form:         $('authForm'),
  accessKey:    $('accessKey'),
  submit:       $('authSubmit'),
  sidebar:      $('sidebar'),
  newChatBtn:   $('newChatBtn'),
  historyList:  $('historyList'),
  accountBlock: $('accountBlock'),
  accountEmail: $('accountEmail'),
  accountAvatar: $('accountAvatar'),
  logoutBtn:    $('logoutBtn'),
  attachBtn:    $('attachBtn'),
  fileInput:    $('fileInput'),
  pendingFiles: $('pendingFiles'),
  modelCaps:    $('modelCaps')
};

const EMPTY_HTML = `
  <div class="empty-state" id="emptyState">
    <svg width="36" height="36" viewBox="0 0 36 36" fill="none" xmlns="http://www.w3.org/2000/svg">
      <path d="M18 3C9.72 3 3 9.16 3 16.75c0 3.97 1.8 7.55 4.7 10.09L6 30.75l5.3-1.98A16.1 16.1 0 0 0 18 30.5c8.28 0 15-6.16 15-13.75S26.28 3 18 3Z" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round"/>
    </svg>
    <p>Send a message to start the conversation.</p>
  </div>`;

let key      = null;
let convs    = {};       // local conversations, mirrored to localStorage
let busy     = false;
let convId   = null;
let MODELS   = [];
let activeConv   = null; // conversation currently displayed
let pendingFiles = [];   // files staged in the composer

const setMsg = (n, text = '', error = false) => {
  n.textContent = text;
  n.classList.toggle('error', error && !!text);
};
const scrollBottom = () => (el.messages.scrollTop = el.messages.scrollHeight);
const authHeaders = () => (key ? { Authorization: `Bearer ${key}` } : {});

const loadStore = () => {
  try { return JSON.parse(localStorage.getItem(STORE_KEY)) || {}; } catch { return {}; }
};

// Persist chats locally. If storage is full, drop attachment payloads so the
// text history survives rather than losing everything.
const saveStore = () => {
  try {
    localStorage.setItem(STORE_KEY, JSON.stringify(convs));
    return;
  } catch {}
  try {
    const slim = {};
    for (const [id, c] of Object.entries(convs)) {
      slim[id] = {
        ...c,
        messages: (c.messages || []).map((m) => ({
          ...m,
          attachments: (m.attachments || []).map(({ data, ...rest }) => rest)
        }))
      };
    }
    localStorage.setItem(STORE_KEY, JSON.stringify(slim));
    convs = slim;
    toast('Storage full — saved chat text only');
  } catch {
    toast('Storage full — could not save chat');
  }
};

const renderAuth = () => {
  const authed = !!key;
  el.authView.classList.toggle('hidden', authed);
  el.chatView.classList.toggle('hidden', !authed);
  el.sidebar.classList.toggle('hidden', !authed);
  el.input.disabled = !authed;
  el.sendBtn.disabled = !authed;
  el.modelSelect.disabled = !authed;
  el.attachBtn.disabled = !authed;
  setMsg(el.chatMsg);

  if (authed) {
    el.accountEmail.textContent = 'Signed in';
    el.accountAvatar.textContent = 'K';
    el.accountBlock.classList.remove('hidden');
  } else {
    el.accountBlock.classList.add('hidden');
  }
};

const loadModels = async () => {
  try {
    const res = await fetch(`${API}?type=models`, { headers: authHeaders() });
    if (res.ok) {
      const list = (await res.json())?.data;
      if (Array.isArray(list) && list.length) return list;
    }
  } catch {}
  return [{ label: 'GPT-5.4 Nano', id: 'openai/gpt-5.4-nano', caps: ['vision'] }];
};

const submitAuth = async (e) => {
  e.preventDefault();
  const candidate = el.accessKey.value.trim();
  if (!candidate) return;

  el.submit.disabled = true;
  setMsg(el.authMsg, 'Checking…');
  try {
    const res = await fetch(API, { headers: { Authorization: `Bearer ${candidate}` } });
    if (res.status === 401) {
      setMsg(el.authMsg, 'Invalid access key.', true);
      return;
    }
    if (!res.ok) {
      setMsg(el.authMsg, 'Server error — try again.', true);
      return;
    }
    key = candidate;
    try { localStorage.setItem(KEY_STORE, key); } catch {}
    el.accessKey.value = '';
    setMsg(el.authMsg);
    startSession();
  } catch {
    setMsg(el.authMsg, 'Network error — try again.', true);
  } finally {
    el.submit.disabled = false;
  }
};

const clearMessages = () => {
  el.messages.innerHTML = '';
  el.emptyState = null;
};

const showEmpty = () => {
  clearMessages();
  el.messages.innerHTML = EMPTY_HTML;
  el.emptyState = document.getElementById('emptyState');
};

const setBubbleContent = (bubble, text) => {
  bubble.innerHTML = renderMarkdown(text);
  bubble.querySelectorAll('a').forEach((a) => {
    a.target = '_blank';
    a.rel = 'noopener noreferrer';
  });
};

const addMessage = (role, content, attachments = []) => {
  if (el.emptyState) { el.emptyState.remove(); el.emptyState = null; }
  const group = document.createElement('div');
  group.className = `msg-group ${role}`;
  group._text = content || '';
  if (role === 'user' && attachments.length) {
    const tray = document.createElement('div');
    tray.className = 'attachments';
    for (const f of attachments) tray.appendChild(buildFileCard(f));
    group.appendChild(tray);
  }
  const bubble = document.createElement('div');
  bubble.className = 'bubble';
  setBubbleContent(bubble, content || '');
  group.appendChild(bubble);

  const copy = document.createElement('button');
  copy.type = 'button';
  copy.className = 'msg-copy';
  copy.textContent = 'Copy';
  copy.title = 'Copy message text';
  copy.onclick = () => copyMessageText(group);
  group.appendChild(copy);

  el.messages.appendChild(group);
  return group;
};

const copyMessageText = async (group) => {
  const text = (group?._text || '').trim();
  if (!text) { toast('Nothing to copy'); return; }
  try {
    await navigator.clipboard.writeText(text);
    toast('Copied');
  } catch {
    toast('Copy failed');
  }
};

/* ---------- Capabilities + token usage ---------- */

const renderCaps = () => {
  const caps = modelCaps(el.modelSelect.value || 'openai');
  el.modelSelect.title = 'Capabilities: ' + caps.map((c) => CAP_LABELS[c] || c).join(', ');
  el.modelCaps.innerHTML = '';
  for (const c of caps) {
    const b = document.createElement('span');
    b.className = `cap cap-${c}`;
    b.textContent = CAP_LABELS[c] || c;
    el.modelCaps.appendChild(b);
  }
};

const num = (v) => (Number.isFinite(Number(v)) ? Math.round(Number(v)) : null);

const fmtUsage = (u) => {
  if (!u || typeof u !== 'object') return '';
  const inT  = num(u.prompt_tokens ?? u.input_tokens);
  const outT = num(u.completion_tokens ?? u.output_tokens);
  const tot  = num(u.total_tokens ?? ((inT != null && outT != null) ? inT + outT : null));
  const parts = [];
  if (inT != null) parts.push(`in ${inT}`);
  if (outT != null) parts.push(`out ${outT}`);
  if (tot != null) parts.push(`total ${tot}`);
  return parts.length ? `Tokens — ${parts.join(' · ')}` : '';
};

const showUsage = (bubble, usage) => {
  const text = fmtUsage(usage);
  if (!text) return;
  const group = bubble.closest('.msg-group');
  if (!group) return;
  let foot = group.querySelector('.usage');
  if (!foot) {
    foot = document.createElement('div');
    foot.className = 'usage';
    group.appendChild(foot);
  }
  foot.textContent = text;
};

const showThinking = (group, text) => {
  let det = group.querySelector('.thinking');
  if (!det) {
    det = document.createElement('details');
    det.className = 'thinking';
    const sum = document.createElement('summary');
    sum.textContent = 'Thinking';
    const body = document.createElement('div');
    body.className = 'thinking-body';
    det.append(sum, body);
    const bubble = group.querySelector('.bubble');
    group.insertBefore(det, bubble);
  }
  det.querySelector('.thinking-body').textContent = text;
};

/* ---------- Files ---------- */

const fmtBytes = (n) => {
  n = Number(n) || 0;
  if (n < 1024) return `${n} B`;
  if (n < 1024 * 1024) return `${(n / 1024).toFixed(1)} KB`;
  return `${(n / (1024 * 1024)).toFixed(2)} MB`;
};

const TEXT_TYPE_RE = /^(text\/|application\/(json|javascript|x-javascript|x-yaml|x-sh|xml)$)/;
const TEXT_EXT_RE = /\.(txt|md|markdown|json|js|mjs|cjs|ts|tsx|jsx|css|html?|xml|ya?ml|csv|tsv|lua|luau|py|rb|php|java|c|h|cpp|hpp|cs|go|rs|swift|kt|kts|sh|bash|bat|ps1|sql|toml|ini|cfg|conf|log|env|gitignore)$/i;

const isTextFile = (f) => TEXT_TYPE_RE.test(f.type || '') || TEXT_EXT_RE.test(f.name || '');

const fileIconFor = (f) => {
  const t = f.type || '';
  if (t.startsWith('image/')) return '🖼️';
  if (t.startsWith('video/')) return '🎞️';
  if (t.startsWith('audio/')) return '🎵';
  if (/\.(lua|luau)$/i.test(f.name || '')) return '🧩';
  return '📄';
};

// Decode an attachment's base64 payload back to UTF-8 text (or null if binary).
const fileText = (f) => {
  if (!f?.data || typeof f.data !== 'string') return null;
  const b64 = f.data.startsWith('data:') ? f.data.slice(f.data.indexOf(',') + 1) : f.data;
  if (!isTextFile(f)) return null;
  try {
    const bin = atob(b64);
    const bytes = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
    return new TextDecoder('utf-8', { fatal: false }).decode(bytes);
  } catch {
    return null;
  }
};

const fileDataUrl = (f) => {
  if (f?.data?.startsWith('data:')) return f.data;
  const mime = f.type || 'application/octet-stream';
  return `data:${mime};base64,${f.data}`;
};

const fileBtn = (label, fn) => {
  const b = document.createElement('button');
  b.type = 'button';
  b.className = 'file-btn';
  b.textContent = label;
  b.onclick = fn;
  return b;
};

const buildFileCard = (f) => {
  const card = document.createElement('div');
  card.className = 'file-card';
  const icon = document.createElement('span');
  icon.className = 'file-icon';
  icon.textContent = fileIconFor(f);
  const meta = document.createElement('div');
  meta.className = 'file-meta';
  const nm = document.createElement('span');
  nm.className = 'file-name';
  nm.textContent = f.name || 'file';
  nm.title = f.name || '';
  const sz = document.createElement('span');
  sz.className = 'file-size';
  sz.textContent = fmtBytes(f.size);
  if (f.inline) {
    const badge = document.createElement('span');
    badge.className = 'file-badge';
    badge.textContent = ' · inline';
    sz.append(badge);
  }
  meta.append(nm, sz);
  const actions = document.createElement('div');
  actions.className = 'file-actions';
  actions.append(
    fileBtn('Download', () => downloadFile(f)),
    fileBtn('Preview', () => previewFile(f)),
    fileBtn('Copy', () => copyFile(f))
  );
  card.append(icon, meta, actions);
  return card;
};

const downloadFile = (f) => {
  const a = document.createElement('a');
  a.href = fileDataUrl(f);
  a.download = f.name || 'download';
  document.body.appendChild(a);
  a.click();
  a.remove();
};

const copyFile = async (f) => {
  const text = fileText(f);
  const payload = text !== null ? text : fileDataUrl(f);
  try {
    await navigator.clipboard.writeText(payload);
    toast('Copied');
  } catch {
    toast('Copy failed');
  }
};

/* ---------- Preview modal / toast ---------- */

let modalEl = null;
const closeModal = () => { if (modalEl) { modalEl.remove(); modalEl = null; } };

const previewFile = (f) => {
  const mime = f.type || '';
  if (mime.startsWith('image/')) {
    showModal(`<img class="preview-img" src="${fileDataUrl(f)}" alt="${escapeHtml(f.name || '')}">`);
    return;
  }
  const text = fileText(f);
  if (text !== null) showModal(`<pre class="preview-text">${escapeHtml(text)}</pre>`);
  else showModal(`<div class="preview-none">No preview available.<br>${escapeHtml(f.name || '')} · ${fmtBytes(f.size)}</div>`);
};

const showModal = (inner) => {
  closeModal();
  modalEl = document.createElement('div');
  modalEl.className = 'modal-overlay';
  const box = document.createElement('div');
  box.className = 'modal-box';
  const close = document.createElement('button');
  close.type = 'button';
  close.className = 'modal-close';
  close.textContent = '×';
  close.onclick = closeModal;
  const body = document.createElement('div');
  body.className = 'modal-body';
  body.innerHTML = inner;
  box.append(close, body);
  modalEl.appendChild(box);
  modalEl.onclick = (e) => { if (e.target === modalEl) closeModal(); };
  document.body.appendChild(modalEl);
};

document.addEventListener('keydown', (e) => { if (e.key === 'Escape') closeModal(); });

let toastEl = null;
const toast = (msg) => {
  if (!toastEl) {
    toastEl = document.createElement('div');
    toastEl.className = 'toast';
    document.body.appendChild(toastEl);
  }
  toastEl.textContent = msg;
  toastEl.classList.add('show');
  clearTimeout(toastEl._t);
  toastEl._t = setTimeout(() => toastEl.classList.remove('show'), 1600);
};

/* ---------- Pending files (composer tray) ---------- */

const renderPendingFiles = () => {
  el.pendingFiles.innerHTML = '';
  el.pendingFiles.classList.toggle('hidden', !pendingFiles.length);
  pendingFiles.forEach((f, i) => {
    const item = document.createElement('div');
    item.className = 'pending-file';
    const info = document.createElement('span');
    info.className = 'pending-info';
    info.textContent = `${fileIconFor(f)} ${f.name} · ${fmtBytes(f.size)}`;
    const badge = document.createElement('span');
    badge.className = 'pending-badge';
    badge.textContent = f.size > FILE_INLINE_BYTES ? 'file' : 'inline';
    const rm = document.createElement('button');
    rm.type = 'button';
    rm.className = 'pending-remove';
    rm.textContent = '×';
    rm.onclick = () => { pendingFiles.splice(i, 1); renderPendingFiles(); };
    item.append(info, badge, rm);
    el.pendingFiles.appendChild(item);
  });
};

const handleFiles = (list) => {
  for (const file of Array.from(list || [])) {
    if (file.size > MAX_FILE_BYTES) {
      toast(`"${file.name}" is too large (${fmtBytes(file.size)})`);
      continue;
    }
    const fr = new FileReader();
    fr.onload = () => {
      const dataUrl = String(fr.result);
      pendingFiles.push({
        name: file.name,
        type: file.type,
        size: file.size,
        data: dataUrl.slice(dataUrl.indexOf(',') + 1)
      });
      renderPendingFiles();
    };
    fr.onerror = () => toast(`Couldn't read "${file.name}"`);
    fr.readAsDataURL(file);
  }
};

const markActive = (id) => {
  el.historyList.querySelectorAll('.history-item').forEach((it) =>
    it.classList.toggle('active', it.dataset.id === id)
  );
};

const addConversation = (id, title, prepend = false) => {
  const item = document.createElement('div');
  item.className = 'history-item';
  item.dataset.id = id;
  item.textContent = title;
  item.title = title;
  item.onclick = () => openConversation(id);
  item.oncontextmenu = (e) => {
    e.preventDefault();
    openMenu(e.clientX, e.clientY, id);
  };
  if (prepend) el.historyList.prepend(item);
  else el.historyList.appendChild(item);
  return item;
};

let ctxMenu = null;
const closeMenu = () => {
  if (ctxMenu) { ctxMenu.remove(); ctxMenu = null; }
};
const openMenu = (x, y, id) => {
  closeMenu();
  ctxMenu = document.createElement('div');
  ctxMenu.className = 'ctx-menu';
  const del = document.createElement('button');
  del.type = 'button';
  del.textContent = 'Delete chat';
  del.onclick = async () => {
    closeMenu();
    await removeConversation(id);
  };
  ctxMenu.appendChild(del);
  ctxMenu.style.left = `${x}px`;
  ctxMenu.style.top = `${y}px`;
  document.body.appendChild(ctxMenu);
};
document.addEventListener('click', closeMenu);
document.addEventListener('contextmenu', (e) => {
  if (!e.target.closest('.history-item')) closeMenu();
});

const loadConversations = () => {
  el.historyList.innerHTML = '';
  const list = Object.values(convs).sort((a, b) => (b.updated_at || '').localeCompare(a.updated_at || ''));
  for (const c of list) addConversation(c.id, c.title);
  if (activeConv && convs[activeConv]) { markActive(activeConv); return; }
  if (list.length) {
    let saved = '';
    try { saved = sessionStorage.getItem(ACTIVE_KEY) || ''; } catch {}
    openConversation(saved && convs[saved] ? saved : list[0].id);
  } else {
    showEmpty();
  }
};

const openConversation = (id) => {
  const conv = convs[id];
  if (!conv) return;
  if (id === activeConv) return; // already showing — don't wipe a live stream
  activeConv = id;
  convId = id;
  markActive(id);
  clearMessages();
  const msgs = conv.messages || [];
  for (const m of msgs) {
    addMessage(m.role === 'assistant' ? 'assistant' : 'user', m.text ?? m.content ?? '', m.attachments || []);
  }
  if (!msgs.length) showEmpty();
  setMsg(el.chatMsg);
  saveState();
};

const removeConversation = (id) => {
  delete convs[id];
  saveStore();
  el.historyList.querySelector(`.history-item[data-id="${id}"]`)?.remove();
  if (convId === id) newChat();
};

const newChat = () => {
  convId = null;
  activeConv = null;
  showEmpty();
  setMsg(el.chatMsg);
  el.historyList.querySelectorAll('.history-item').forEach((i) => i.classList.remove('active'));
  saveState();
  el.input.focus();
};

const readSSE = async (res, onMsg) => {
  const reader = res.body.getReader();
  const decoder = new TextDecoder();
  let buf = '';
  for (;;) {
    let value, done;
    try {
      ({ value, done } = await reader.read());
    } catch {
      return; // stream aborted (e.g. tab backgrounded) — stop gracefully
    }
    if (done) break;
    buf += decoder.decode(value, { stream: true });
    let i;
    while ((i = buf.indexOf('\n')) !== -1) {
      const line = buf.slice(0, i).replace(/\r$/, '');
      buf = buf.slice(i + 1);
      if (!line.startsWith('data:')) continue;
      const payload = line.slice(5).trim();
      if (!payload || payload === '[DONE]') return;
      let obj;
      try { obj = JSON.parse(payload); } catch { continue; }
      onMsg(obj);
    }
  }
};

const send = async () => {
  const text = el.input.value.trim();
  if ((!text && !pendingFiles.length) || busy || !key) return;

  // Reject files the selected model can't handle.
  const caps = modelCaps(el.modelSelect.value || 'openai');
  const blocked = [];
  for (const f of pendingFiles) {
    if (isTextFile(f)) continue;
    const m = f.type || '';
    const need = m.startsWith('image/') ? 'vision'
               : m.startsWith('audio/') ? 'audio'
               : m.startsWith('video/') ? 'video'
               : null;
    if (need && !caps.includes(need)) blocked.push(`${f.name} (${CAP_LABELS[need] || need})`);
  }
  if (blocked.length) {
    const modelName = el.modelSelect.options[el.modelSelect.selectedIndex]?.text || 'This model';
    setMsg(el.chatMsg, `${modelName} can't read ${blocked.join(', ')} — pick another model or remove the file.`, true);
    return;
  }

  // Split staged files: small text files inline into the prompt, big ones as attachments.
  const attachments = [];
  const cards = [];
  const inline = [];
  for (const f of pendingFiles) {
    const txt = fileText(f);
    if (f.size <= FILE_INLINE_BYTES && txt !== null) {
      inline.push(`--- File: ${f.name} ---\n\`\`\`\n${txt}\n\`\`\``);
      cards.push({ name: f.name, type: f.type, size: f.size, data: f.data, inline: true });
    } else {
      attachments.push({ name: f.name, type: f.type, size: f.size, data: f.data });
      cards.push({ name: f.name, type: f.type, size: f.size, data: f.data });
    }
  }

  let prompt = text;
  if (attachments.length) inline.push(attachments.map((a) => `[Attached file: ${a.name} (${fmtBytes(a.size)})]`).join('\n'));
  if (inline.length) prompt = [prompt, inline.join('\n')].filter(Boolean).join('\n\n');
  if (!prompt) prompt = 'Files attached below.';

  if (!convId || !convs[convId]) {
    convId = crypto.randomUUID ? crypto.randomUUID() : `${Date.now()}-${Math.random().toString(16).slice(2)}`;
    convs[convId] = {
      id: convId,
      title: (text || prompt).replace(/\s+/g, ' ').trim().slice(0, 60) || 'New chat',
      updated_at: new Date().toISOString(),
      messages: []
    };
    addConversation(convId, convs[convId].title, true);
    markActive(convId);
  }
  activeConv = convId;
  const history = convs[convId].messages.map((m) => ({ role: m.role, content: m.content || m.text || '' }));

  busy = true;
  el.sendBtn.disabled = true;
  setMsg(el.chatMsg);

  addMessage('user', text, cards);
  const botGroup = addMessage('assistant', '');
  const botBubble = botGroup.querySelector('.bubble');
  setBubbleContent(botBubble, '…');
  el.input.value = '';
  el.input.style.height = 'auto';
  pendingFiles = [];
  renderPendingFiles();
  scrollBottom();

  let received = false;
  let acc = '';
  let thinking = '';
  try {
    const res = await fetch(API, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', ...authHeaders() },
      body: JSON.stringify({
        message: prompt,
        model: el.modelSelect.value || 'openai',
        history,
        attachments: attachments.length ? attachments : undefined
      })
    });
    if (!res.ok) {
      const json = await res.json().catch(() => null);
      throw new Error(json?.error?.message || 'Request failed');
    }
    await readSSE(res, (obj) => {
      if (obj.error) {
        setMsg(el.chatMsg, obj.error, true);
      } else if (obj.content) {
        if (!received) { setBubbleContent(botBubble, ''); received = true; }
        acc += obj.content;
        botGroup._text = acc;
        setBubbleContent(botBubble, acc);
        scrollBottom();
      } else if (obj.thinking) {
        thinking += obj.thinking;
        showThinking(botGroup, thinking);
      } else if (obj.usage) {
        showUsage(botBubble, obj.usage);
      }
    });
  } catch (err) {
    setMsg(el.chatMsg, err.message || 'Network error', true);
  } finally {
    if (!received) setBubbleContent(botBubble, '(no response)');
    const now = new Date().toISOString();
    const conv = convs[convId];
    if (conv) {
      conv.messages.push({ role: 'user', content: prompt, text, attachments: cards, created_at: now });
      if (acc.trim()) conv.messages.push({ role: 'assistant', content: acc, text: acc, created_at: now });
      conv.updated_at = now;
      saveStore();
    }
    busy = false;
    el.sendBtn.disabled = false;
    el.input.focus();
  }
};

const saveState = () => {
  try {
    sessionStorage.setItem('poll:draft', el.input.value);
    sessionStorage.setItem(ACTIVE_KEY, convId || '');
  } catch {}
};

const restoreDraft = () => {
  try {
    const draft = sessionStorage.getItem('poll:draft');
    if (draft) {
      el.input.value = draft;
      el.input.style.height = 'auto';
      el.input.style.height = Math.min(el.input.scrollHeight, 140) + 'px';
    }
  } catch {}
};

const initModels = async () => {
  MODELS = await loadModels();
  MODEL_CAPS = {};
  el.modelSelect.innerHTML = '';
  for (const { label, id, caps } of MODELS) {
    MODEL_CAPS[id] = Array.isArray(caps) ? caps : [];
    const opt = document.createElement('option');
    opt.value = id;
    opt.textContent = label;
    el.modelSelect.appendChild(opt);
  }
  const pref = MODELS.find((m) => m.id === 'openai/gpt-5.4-nano') || MODELS.find((m) => /^openai\//.test(m.id));
  if (pref) el.modelSelect.value = pref.id;
  renderCaps();
};

const startSession = async () => {
  convs = loadStore();
  renderAuth();
  loadConversations();
  await initModels();
};

const init = async () => {
  try { key = localStorage.getItem(KEY_STORE) || null; } catch { key = null; }
  if (key) {
    // Drop a stale key (e.g. rotated secret) so the form comes back.
    try {
      const res = await fetch(API, { headers: authHeaders() });
      if (res.status === 401) {
        key = null;
        try { localStorage.removeItem(KEY_STORE); } catch {}
      }
    } catch {}
  }

  renderAuth();
  if (key) await startSession();
  else setMsg(el.authMsg, 'Enter your access key to continue.');
  restoreDraft();
};

el.form.onsubmit = submitAuth;
el.sendBtn.onclick = send;
el.newChatBtn.onclick = newChat;
el.logoutBtn.onclick = () => {
  key = null;
  try { localStorage.removeItem(KEY_STORE); } catch {}
  convs = {};
  activeConv = null;
  convId = null;
  el.historyList.innerHTML = '';
  showEmpty();
  renderAuth();
  setMsg(el.authMsg, 'Enter your access key to continue.');
};
el.attachBtn.onclick = () => el.fileInput.click();
el.fileInput.onchange = () => {
  handleFiles(el.fileInput.files);
  el.fileInput.value = '';
};
el.modelSelect.onchange = renderCaps;

el.input.onkeydown = (e) => {
  if (e.key === 'Enter' && !e.shiftKey) {
    e.preventDefault();
    send();
  }
};
el.input.oninput = () => {
  el.input.style.height = 'auto';
  el.input.style.height = Math.min(el.input.scrollHeight, 140) + 'px';
  saveState();
};

window.addEventListener('pagehide', saveState);
window.addEventListener('beforeunload', saveState);
document.addEventListener('visibilitychange', () => { if (document.hidden) saveState(); });

init();
