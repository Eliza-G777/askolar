/* The address of a book's PDF, given by an Askolar admin so the book opens in the reader. Loaded by name from books.js when it is asked for. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
const linkForm = b => `<h3>The PDF of this book</h3><p class="lead" data-noi18n>${E(b.title)}</p><p class="note">Paste the address of the PDF itself, not of a page about it. Google Drive and Dropbox links work if anyone with the link can open the file. Askolar keeps only the address; the PDF stays where it is.</p>
  <form class="stackform bkpdf"><label>Link to the PDF <small class="muted">(starts with https://)</small><input name="url" type="url" maxlength="500" placeholder="https://" value="${E(b.read_url || '')}"></label>
  <label class="check"><input type="checkbox" name="rights"> The publisher allows Askolar to show this book to students.</label>
  <div class="row"><button class="btn y">Save and open it</button>${b.read_url ? '<button type="button" class="btn ghost off">Take the link away</button>' : ''}</div><p class="formmsg" aria-live="polite"></p></form>`;
STEM.readerLink = (bk, changed) => {
  const m = ui.modal(linkForm(bk)), lf = m.el.querySelector('form'), msg = lf.querySelector('.formmsg'), off = lf.querySelector('.off');
  lf.onsubmit = async e => {
    e.preventDefault(); if (!lf.elements.url.value.trim()) { msg.textContent = 'Paste the link first.'; return; } msg.textContent = 'One moment…';
    try { await store().setBookReader(bk.id, lf.elements.url.value, lf.elements.rights.checked); m.close(); location.hash = 'read/' + bk.id; } catch (er) { msg.textContent = ui.err(er); }
  };
  if (off) off.onclick = async () => { try { await store().setBookReader(bk.id, '', false); m.close(); ui.toast('Link taken away'); await changed(); } catch (er) { msg.textContent = ui.err(er); } };
};
})();
