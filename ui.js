// DOM helpers and rendering. No data logic lives here.

const $ = (id) => document.getElementById(id);
const setVisible = (el, visible) => el.classList.toggle('hidden', !visible);

let toastTimer = null;

export function renderBeforeClaim() {
  setVisible($('state-before'), true);
  setVisible($('state-after'), false);
}

export function renderAfterClaim({ title, url }) {
  $('article-title').textContent = title;
  $('open-outline-btn').disabled = !url;
  setVisible($('state-before'), false);
  setVisible($('state-after'), true);
}

function setMessage(el, text, type) {
  el.textContent = text;
  el.className = `message message-${type}`;
  setVisible(el, Boolean(text));
}

export function setBeforeMessage(text, type = 'error') {
  setMessage($('before-message'), text, type);
}

export function setOutlineStatus(text, type = 'success') {
  setMessage($('outline-status'), text, type);
}

export function setBusy(buttonId, busy, label) {
  const button = $(buttonId);
  button.disabled = busy;
  button.textContent = label;
}

/**
 * Opens the outline in a new tab. Returns false when the browser blocks it.
 * window.open is called without 'noopener' because that always returns null;
 * opener is cleared manually instead.
 */
export function openOutline(url) {
  const win = window.open(url, '_blank');
  if (!win) return false;
  try {
    win.opener = null;
  } catch {
    /* cross-origin access may throw; the tab is still open */
  }
  return true;
}

export function toast(text, type = 'info') {
  const el = $('toast');
  el.textContent = text;
  el.className = `toast toast-${type}`;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => setVisible(el, false), 4500);
}
