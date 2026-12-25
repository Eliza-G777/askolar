/* Error reporting (off by default). The site owner switches it on with the Netlify setting ERROR_REPORTING=on; /api/config then says so.
   While it is off, this file only keeps the last few errors in memory (nothing is saved or sent). When it is on, each different error is sent
   once to /api/report: the kind, a short message with names, emails, numbers, ids and tokens cut out, the script's file name and line, and the
   first parts of the page address (never anything after them). No names, no student work, no messages, no cookies. */
(function () {
  const S = (window.STEM = window.STEM || {});
  const seen = new Set(), queue = []; let on = false, sent = 0;
  const scrub = (v, max) => String(v == null ? '' : v)
    .replace(/eyJ[\w-]{8,}\.[\w-]{8,}\.[\w-]{4,}/g, '[token]').replace(/[\w.+-]+@[\w-]+\.[\w.-]+/g, '[email]')
    .replace(/https?:\/\/[^\s"')]+/g, '[url]').replace(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/gi, '[id]')
    .replace(/\+?\d[\d ()-]{7,}\d/g, '[number]').replace(/\b[A-Za-z0-9_-]{32,}\b/g, '[secret]').replace(/\s+/g, ' ').trim().slice(0, max || 200);
  const route = () => String(location.hash || '').replace(/^#\/?/, '').split('?')[0].split('/').slice(0, 3).join('/').replace(/[0-9a-f-]{20,}/gi, ':id').slice(0, 60);
  function flush() {
    while (on && queue.length && sent < 5) {
      const r = queue.shift(); sent++;
      try { fetch('/api/report', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(r), keepalive: true }).catch(() => {}); } catch (e) {}
    }
  }
  function add(kind, message, source, line) {
    const r = { kind, message: scrub(message), source: scrub(String(source || '').split('/').pop().split('?')[0], 60), line: Number(line) || 0, route: route(), v: String((S.version || '')).slice(0, 20) };
    const key = r.kind + '|' + r.message + '|' + r.source + '|' + r.line;
    if (seen.has(key) || seen.size >= 20) return; seen.add(key);
    if (queue.length < 5) queue.push(r);
    flush();
  }
  window.addEventListener('error', e => { if (e && e.message) add('error', e.message, e.filename, e.lineno); });
  window.addEventListener('unhandledrejection', e => { const r = e && e.reason; add('promise', r && r.message ? r.message : r, '', 0); });
  S.errors = { set(v) { on = !!v; flush(); }, scrub, _queue: queue };
})();
