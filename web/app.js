import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.120.0';
import { SUPABASE_URL, SUPABASE_ANON_KEY } from './config.js';

const BUCKET = 'media';
const MAX_FILE_BYTES = 50 * 1024 * 1024; // Supabase free plan limit per file
const REFRESH_MS = 30_000;
const STATUS_LABELS = { undone: 'Undone', in_progress: 'In progress', done: 'Done' };
const PLATFORM_LABELS = { instagram: 'Instagram', tiktok: 'TikTok', both: 'Instagram + TikTok' };

const $ = (sel, root = document) => root.querySelector(sel);

// ---------------------------------------------------------------------------
// Secret key: comes in the link as #key=..., then is remembered on this device
// ---------------------------------------------------------------------------
function readBoardKey() {
  const hash = new URLSearchParams(location.hash.slice(1));
  const fromLink = hash.get('key');
  if (fromLink) {
    localStorage.setItem('como.boardKey', fromLink);
    history.replaceState(null, '', location.pathname + location.search);
    return fromLink;
  }
  return localStorage.getItem('como.boardKey');
}

const boardKey = readBoardKey();
const sb = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
  auth: { persistSession: false, autoRefreshToken: false },
  global: { headers: { 'x-board-key': boardKey ?? '' } },
});

let posts = [];
let signedUrls = new Map(); // path -> { url, expires }
let editingId = null;
let detailId = null;

// ---------------------------------------------------------------------------
// Startup
// ---------------------------------------------------------------------------
async function start() {
  if (!boardKey) return showGate('Open this board using the secret link you were sent.');

  const { data: ok, error } = await sb.rpc('has_board_key');
  if (error) return showGate(`Could not reach the server: ${error.message}`);
  if (!ok) {
    localStorage.removeItem('como.boardKey');
    return showGate('This link is not valid anymore. Ask for the new secret link.');
  }

  $('#board').hidden = false;
  $('#new-post-btn').hidden = false;
  await refresh();
  setInterval(refresh, REFRESH_MS);
  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'visible') refresh();
  });
}

function showGate(msg) {
  $('#gate-msg').textContent = msg;
  $('#gate').hidden = false;
}

// ---------------------------------------------------------------------------
// Data
// ---------------------------------------------------------------------------
async function refresh() {
  const { data, error } = await sb
    .from('posts')
    .select('*')
    .order('scheduled_at', { ascending: true });
  if (error) {
    $('#sync-status').textContent = 'Offline, retrying…';
    return;
  }
  posts = data;
  await ensureSignedUrls(posts.flatMap((p) => filesOf(p).map((m) => m.path)));
  render();
  $('#sync-status').textContent = `Updated ${formatClock(new Date())}`;
}

async function ensureSignedUrls(paths) {
  const now = Date.now();
  const missing = paths.filter((p) => {
    const hit = signedUrls.get(p);
    return !hit || hit.expires - now < 10 * 60_000;
  });
  if (!missing.length) return;
  const { data, error } = await sb.storage.from(BUCKET).createSignedUrls(missing, 60 * 60);
  if (error) return;
  for (const item of data) {
    if (item.signedUrl) signedUrls.set(item.path, { url: item.signedUrl, expires: now + 60 * 60_000 });
  }
}

const urlFor = (path) => signedUrls.get(path)?.url ?? '';

/** Every stored file of a post: its media plus the optional cover. */
const filesOf = (post) => (post.cover ? [...post.media, post.cover] : post.media);

async function setStatus(id, status) {
  const post = posts.find((p) => p.id === id);
  // Done posts give their storage back: the media files are deleted.
  const clearMedia = status === 'done' && filesOf(post).length > 0;
  if (clearMedia && !confirm('Mark as done? Its photos/videos will be deleted to free up storage.')) {
    render(); // put the dropdown back
    return;
  }
  const previous = { status: post.status, media: post.media, cover: post.cover };
  const changes = clearMedia ? { status, media: [], cover: null } : { status };
  Object.assign(post, changes);
  render();
  const { error } = await sb.from('posts').update(changes).eq('id', id);
  if (error) {
    Object.assign(post, previous);
    render();
    toast(`Could not update: ${error.message}`);
    return;
  }
  if (clearMedia) await removeFiles(filesOf(previous));
}

async function removeFiles(media) {
  if (!media.length) return;
  const { error } = await sb.storage.from(BUCKET).remove(media.map((m) => m.path));
  if (error) toast(`Files were not deleted: ${error.message}`);
}

async function deletePost(id) {
  const post = posts.find((p) => p.id === id);
  if (!post) return;
  const { error } = await sb.from('posts').delete().eq('id', id);
  if (error) return toast(`Could not delete: ${error.message}`);
  await removeFiles(filesOf(post));
  posts = posts.filter((p) => p.id !== id);
  render();
  toast('Post deleted');
}

// ---------------------------------------------------------------------------
// Rendering
// ---------------------------------------------------------------------------
function render() {
  for (const column of document.querySelectorAll('.column')) {
    const status = column.dataset.status;
    const list = posts.filter((p) => p.status === status);
    if (status === 'done') list.reverse(); // most recent first
    $('.count', column).textContent = list.length;
    const cards = $('.cards', column);
    cards.replaceChildren(...(list.length ? list.map(renderCard) : [emptyNote()]));
  }
}

function emptyNote() {
  const p = document.createElement('p');
  p.className = 'empty muted small';
  p.textContent = 'Nothing here';
  return p;
}

function renderCard(post) {
  const card = el('article', `card platform-${post.platform}`);
  if (post.status === 'undone' && new Date(post.scheduled_at) < new Date()) card.classList.add('overdue');

  const head = el('div', 'card-head');
  head.append(platformBadge(post.platform), el('span', 'card-time', formatWhen(post)));
  card.append(head);

  if (filesOf(post).length) card.append(renderThumbs(post));

  const caption = el('p', 'card-caption', post.caption || 'No caption');
  if (!post.caption) caption.classList.add('muted');
  card.append(caption);
  if (post.sound) card.append(el('p', 'card-sound', `♪ ${post.sound}`));

  const foot = el('div', 'card-foot');
  const select = el('select', 'status-select');
  select.setAttribute('aria-label', 'Status');
  for (const [value, label] of Object.entries(STATUS_LABELS)) {
    const opt = new Option(label, value, false, value === post.status);
    select.append(opt);
  }
  select.addEventListener('click', (e) => e.stopPropagation());
  select.addEventListener('change', () => setStatus(post.id, select.value));
  foot.append(select, el('span', 'muted small', mediaSummary(post)));
  card.append(foot);

  card.addEventListener('click', () => openDetail(post.id));
  return card;
}

function renderThumbs(post) {
  const wrap = el('div', 'thumbs');
  const all = post.cover ? [{ ...post.cover, isCover: true }, ...post.media] : post.media;
  const shown = all.slice(0, 3);
  for (const m of shown) {
    const box = el('div', 'thumb');
    if (m.isCover) box.append(el('span', 'thumb-cover', 'Cover'));
    if (m.type === 'video') {
      const v = document.createElement('video');
      v.src = urlFor(m.path) + '#t=0.1';
      v.muted = true;
      v.preload = 'metadata';
      box.append(v, el('span', 'thumb-tag', '▶ Reel'));
    } else {
      const img = document.createElement('img');
      img.src = urlFor(m.path);
      img.loading = 'lazy';
      img.alt = m.name ?? '';
      box.append(img);
    }
    wrap.append(box);
  }
  if (all.length > shown.length) {
    $('.thumb:last-child', wrap).append(el('span', 'thumb-more', `+${all.length - shown.length}`));
  }
  return wrap;
}

function platformBadge(platform) {
  return el('span', `platform-badge ${platform}`, PLATFORM_LABELS[platform]);
}

function mediaSummary(post) {
  const { media, cover } = post;
  if (!media.length && !cover) return post.status === 'done' ? 'Media cleared' : 'No media';
  const main = !media.length ? '' : media[0].type === 'video' ? '1 video' : media.length === 1 ? '1 photo' : `${media.length} photos`;
  return [main, cover && 'cover'].filter(Boolean).join(' + ');
}

// ---------------------------------------------------------------------------
// Detail dialog
// ---------------------------------------------------------------------------
function openDetail(id) {
  const post = posts.find((p) => p.id === id);
  if (!post) return;
  detailId = id;
  const dlg = $('#detail-dialog');
  const badge = $('.platform-badge', dlg);
  badge.className = `platform-badge ${post.platform}`;
  badge.textContent = PLATFORM_LABELS[post.platform];
  $('.detail-time', dlg).textContent = formatWhen(post);
  $('.detail-caption', dlg).textContent = post.caption || '(no caption)';
  $('.detail-sound-wrap', dlg).hidden = !post.sound;
  $('#detail-copy-sound').hidden = !post.sound;
  const sound = $('.detail-sound', dlg);
  sound.replaceChildren();
  if (/^https?:\/\/\S+$/.test(post.sound)) {
    const a = el('a', '', post.sound);
    a.href = post.sound;
    a.target = '_blank';
    a.rel = 'noopener noreferrer';
    sound.append(a);
  } else {
    sound.textContent = post.sound;
  }

  const figure = (m) => {
    const fig = el('figure');
    if (m.type === 'video') {
      const v = document.createElement('video');
      v.src = urlFor(m.path);
      v.controls = true;
      v.preload = 'metadata';
      fig.append(v);
    } else {
      const img = document.createElement('img');
      img.src = urlFor(m.path);
      img.alt = m.name ?? '';
      fig.append(img);
    }
    const link = el('a', 'small', 'Download');
    link.href = urlFor(m.path) + `&download=${encodeURIComponent(m.name ?? '')}`;
    fig.append(link);
    return fig;
  };
  // Cover on its own row, media on the row below.
  $('.detail-cover-wrap', dlg).hidden = !post.cover;
  $('.detail-cover', dlg).replaceChildren(...(post.cover ? [figure(post.cover)] : []));
  $('.detail-media-title', dlg).hidden = !post.media.length;
  $('.detail-media', dlg).replaceChildren(...post.media.map(figure));
  dlg.showModal();
}

$('#detail-copy').addEventListener('click', async () => {
  const post = posts.find((p) => p.id === detailId);
  await navigator.clipboard.writeText(post?.caption ?? '');
  toast('Caption copied');
});

$('#detail-copy-sound').addEventListener('click', async () => {
  const post = posts.find((p) => p.id === detailId);
  await navigator.clipboard.writeText(post?.sound ?? '');
  toast('Sound copied');
});

$('#detail-edit').addEventListener('click', () => {
  $('#detail-dialog').close();
  openForm(detailId);
});

$('#detail-delete').addEventListener('click', async () => {
  if (!confirm('Delete this post and its media?')) return;
  $('#detail-dialog').close();
  await deletePost(detailId);
});

// ---------------------------------------------------------------------------
// New / edit form
// ---------------------------------------------------------------------------
const form = $('#post-form');

$('#new-post-btn').addEventListener('click', () => openForm(null));

function openForm(id) {
  editingId = id;
  form.reset();
  $('#media-preview').replaceChildren();
  hideFormMessages();
  const post = posts.find((p) => p.id === id);
  $('#post-dialog-title').textContent = post ? 'Edit post' : 'New post';
  $('#media-field').hidden = !!post; // media is fixed once uploaded
  $('#cover-field').hidden = !!post;
  form.media.required = false;
  if (post) {
    form.platform.value = post.platform;
    form.caption.value = post.caption;
    form.sound.value = post.sound ?? '';
    form.scheduled_at.value = toLocalInput(new Date(post.scheduled_at));
  } else {
    const soon = new Date(Date.now() + 60 * 60_000);
    soon.setMinutes(0, 0, 0);
    form.scheduled_at.value = toLocalInput(soon);
  }
  $('#post-dialog').showModal();
}

form.media.addEventListener('change', () => {
  const preview = $('#media-preview');
  preview.replaceChildren(
    ...[...form.media.files].map((f) => el('span', 'chip', `${f.type.startsWith('video') ? '🎬' : '🖼️'} ${f.name}`)),
  );
  hideFormMessages();
});

form.addEventListener('submit', async (e) => {
  e.preventDefault();
  hideFormMessages();
  const values = {
    platform: form.platform.value,
    caption: form.caption.value.trim(),
    sound: form.sound.value.trim(),
    scheduled_at: new Date(form.scheduled_at.value).toISOString(),
  };
  const submit = $('#post-submit');
  submit.disabled = true;
  try {
    if (editingId) {
      const { error } = await sb.from('posts').update(values).eq('id', editingId);
      if (error) throw error;
      toast('Post updated');
    } else {
      await createPost(values, [...form.media.files], form.cover.files[0] ?? null);
      toast('Post added');
    }
    $('#post-dialog').close();
    await refresh();
  } catch (err) {
    showFormError(err.message ?? String(err));
  } finally {
    submit.disabled = false;
    $('#form-progress').hidden = true;
  }
});

async function createPost(values, files, coverFile) {
  const problem = validateFiles(files) ?? validateCover(coverFile);
  if (problem) throw new Error(problem);

  const id = crypto.randomUUID();
  const media = [];
  try {
    for (const [i, file] of files.entries()) {
      showProgress(`Uploading ${i + 1} of ${files.length}: ${file.name}…`);
      const path = `${id}/${i}-${safeName(file.name)}`;
      const { error } = await sb.storage.from(BUCKET).upload(path, file, {
        contentType: file.type,
        upsert: false,
      });
      if (error) throw error;
      media.push({
        path,
        type: file.type.startsWith('video') ? 'video' : 'image',
        name: file.name,
        size: file.size,
      });
    }
    let cover = null;
    if (coverFile) {
      showProgress('Uploading cover…');
      const path = `${id}/cover-${safeName(coverFile.name)}`;
      const { error } = await sb.storage.from(BUCKET).upload(path, coverFile, {
        contentType: coverFile.type,
        upsert: false,
      });
      if (error) throw error;
      cover = { path, type: 'image', name: coverFile.name, size: coverFile.size };
      media.push(cover); // tracked for clean-up below; split out again on insert
    }
    showProgress('Saving…');
    const { error } = await sb
      .from('posts')
      .insert({ id, ...values, media: media.filter((m) => m !== cover), cover });
    if (error) throw error;
  } catch (err) {
    // Do not leave orphan files behind if something failed half way.
    if (media.length) await sb.storage.from(BUCKET).remove(media.map((m) => m.path));
    throw err;
  }
}

function validateFiles(files) {
  if (!files.length) return 'Add at least one photo or a video.';
  const videos = files.filter((f) => f.type.startsWith('video'));
  const others = files.filter((f) => !f.type.startsWith('video') && !f.type.startsWith('image'));
  if (others.length) return `Only photos and videos are allowed (${others[0].name}).`;
  if (videos.length && files.length > 1) return 'A post is either photos, or one video. Not both.';
  const big = files.find((f) => f.size > MAX_FILE_BYTES);
  if (big) return `${big.name} is bigger than 50 MB.`;
  return null;
}

function validateCover(file) {
  if (!file) return null;
  if (!file.type.startsWith('image')) return 'The cover must be an image.';
  if (file.size > MAX_FILE_BYTES) return 'The cover is bigger than 50 MB.';
  return null;
}

function safeName(name) {
  return name.normalize('NFKD').replace(/[^\w.-]+/g, '_').slice(-80) || 'file';
}

function showProgress(msg) {
  const p = $('#form-progress');
  p.textContent = msg;
  p.hidden = false;
}
function showFormError(msg) {
  const p = $('#form-error');
  p.textContent = msg;
  p.hidden = false;
}
function hideFormMessages() {
  $('#form-error').hidden = true;
  $('#form-progress').hidden = true;
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------
for (const btn of document.querySelectorAll('[data-close]')) {
  btn.addEventListener('click', () => btn.closest('dialog').close());
}

function el(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}

function toLocalInput(d) {
  const pad = (n) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

function formatClock(d) {
  return d.toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
}

function formatWhen(post) {
  const d = new Date(post.scheduled_at);
  const date = d.toLocaleDateString([], { weekday: 'short', day: 'numeric', month: 'short' });
  return `${date}, ${formatClock(d)} · ${relative(d)}`;
}

function relative(d) {
  const mins = Math.round((d - Date.now()) / 60_000);
  const abs = Math.abs(mins);
  const text = abs < 60 ? `${abs}m` : abs < 48 * 60 ? `${Math.round(abs / 60)}h` : `${Math.round(abs / 1440)}d`;
  if (abs < 1) return 'now';
  return mins > 0 ? `in ${text}` : `${text} ago`;
}

let toastTimer;
function toast(msg) {
  const t = $('#toast');
  t.textContent = msg;
  t.hidden = false;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => (t.hidden = true), 2500);
}

start();
