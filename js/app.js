// Application entry point. Claim button -> reserve next article -> show it.

import { claimNextArticle, safeOutlineUrl, ClaimError } from './claims.js';
import * as ui from './ui.js';

let claiming = false;
let currentOutlineUrl = null;

function showClaimed(claim) {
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

  const opened = ui.openOutline(currentOutlineUrl);
  ui.setOutlineStatus(
    opened
      ? 'Outline opened in a new tab.'
      : 'Your browser blocked the automatic new tab. Use the button below to open the outline.',
    opened ? 'success' : 'warning'
  );
}

async function handleClaim() {
  if (claiming) return;
  claiming = true;
  ui.setBeforeMessage('');
  ui.setBusy('claim-btn', true, 'Claiming…');

  try {
    const claim = await claimNextArticle();
    showClaimed(claim);
  } catch (err) {
    const message = err instanceof ClaimError
      ? err.message
      : 'Could not reach the server. Please try again.';
    ui.setBeforeMessage(message, 'error');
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
  ui.renderBeforeClaim();
}

init();
