// Application entry point. No login: the writer session is created
// silently, then the workspace shows either the claim button or the
// writer's existing assignment.

import { ensureWriterSession, friendlyAuthError } from './auth.js';
import { getActiveClaim, claimNextArticle, safeOutlineUrl } from './claims.js';
import * as ui from './ui.js';

let claiming = false;
let currentOutlineUrl = null;

function showAfterClaim(claim, { autoOpen }) {
  currentOutlineUrl = safeOutlineUrl(claim.outline_url);
  ui.renderAfterClaim({ title: claim.title, url: currentOutlineUrl });
  ui.setOutlineStatus('');

  if (!currentOutlineUrl) {
    ui.setOutlineStatus(
      'This assignment has an invalid outline link. Please contact the administrator.',
      'error'
    );
    return;
  }

  if (autoOpen) {
    const opened = ui.openOutline(currentOutlineUrl);
    ui.setOutlineStatus(
      opened
        ? 'Outline opened in a new tab.'
        : 'Your browser blocked the automatic new tab. Use the button below to open the outline.',
      opened ? 'success' : 'warning'
    );
  }
}

/** Runs on every page load: restores the writer's active claim, if any. */
async function start() {
  try {
    await ensureWriterSession();
    const claim = await getActiveClaim();
    if (claim) {
      showAfterClaim(claim, { autoOpen: false }); // restored claim: never auto-open
    } else {
      ui.renderBeforeClaim();
    }
  } catch (err) {
    ui.renderBeforeClaim();
    ui.setBeforeMessage(friendlyAuthError(err), 'error');
  }
}

async function handleClaim() {
  if (claiming) return;
  claiming = true;
  ui.setBeforeMessage('');
  ui.setBusy('claim-btn', true, 'Claiming…');

  try {
    await ensureWriterSession();
    const claim = await claimNextArticle();
    showAfterClaim(claim, { autoOpen: claim.isNew });
  } catch (err) {
    ui.setBeforeMessage(err.message || friendlyAuthError(err), 'error');
  } finally {
    claiming = false;
    ui.setBusy('claim-btn', false, 'Claim Article Writing Guide');
  }
}

function handleOpenOutline() {
  if (!currentOutlineUrl) return;
  if (!ui.openOutline(currentOutlineUrl)) {
    ui.toast('Popup blocked. Allow popups for this site and try again.', 'error');
  }
}

function init() {
  document.getElementById('claim-btn').addEventListener('click', handleClaim);
  document.getElementById('open-outline-btn').addEventListener('click', handleOpenOutline);
  document.getElementById('screen-workspace').classList.remove('hidden');
  start();
}

init();
