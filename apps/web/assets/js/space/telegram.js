/* Telegram messages, in account settings. Shown only when the site has switched Telegram on (the database answers
   telegram_status). Linking is a one-time code the person takes to the bot themselves; the demo opens no bot.
   Loaded by name from account settings, so it is not part of the first visit. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;

STEM.telegram = async grid => {
  if (!grid || typeof store().telegramStatus !== 'function') return;
  let st; try { st = await store().telegramStatus(); } catch (e) { return; }   // an older database: show nothing
  if (!grid.isConnected || !st || !st.on) return;
  grid.insertAdjacentHTML('beforeend', STEM.ds.panel('Telegram', '<div class="tgbox"></div>'));
  const box = grid.querySelector('.tgbox');
  const draw = () => {
    box.innerHTML = st.linked
      ? '<p><span class="chip2">Connected</span></p><p>Your phone alerts also arrive as Telegram messages.</p><button type="button" class="btn ghost tgoff">Stop Telegram messages</button>'
      : '<p>Get your phone alerts as Telegram messages too.</p><button type="button" class="btn tgon">Connect Telegram</button>';
    const on = box.querySelector('.tgon'), off = box.querySelector('.tgoff');
    if (off) off.onclick = async () => { off.disabled = true;
      try { await store().unlinkTelegram(); st.linked = false; ui.toast('Telegram messages stopped'); draw(); } catch (e) { ui.toast(ui.err(e), 'bad'); off.disabled = false; } };
    if (on) on.onclick = async () => { on.disabled = true;
      try {
        const code = await store().telegramLinkCode();
        if (store().mode === 'demo') { st.linked = true; ui.toast('Connected. The demo sends nothing.'); return draw(); }
        // a link the person presses, not a window the browser may block
        box.innerHTML = `<p><a class="btn" target="_blank" rel="noopener" href="https://t.me/${encodeURIComponent(st.bot)}?start=${encodeURIComponent(code)}">Open Telegram and press Start</a></p><p class="note">The link works for ten minutes.</p>`;
      } catch (e) { ui.toast(ui.err(e), 'bad'); on.disabled = false; } };
  };
  draw();
};
})();
