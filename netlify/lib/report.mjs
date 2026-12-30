// Error reporting for Netlify functions and the browser (phase "hardening"). OFF unless the Netlify setting ERROR_REPORTING is "on".
// What is kept: the name of the function or page area, the kind of error, and a short message with everything personal cut out.
// What is never kept: names, emails, phone numbers, ids, tokens, keys, addresses of pages with their query, request bodies, IP addresses.
// Reports are written to the Netlify function log (Netlify -> Logs -> Functions); nothing is stored by Supademy and nothing is sent elsewhere.
export const reportingOn = () => String(process.env.ERROR_REPORTING || '').trim().toLowerCase() === 'on';

export const scrub = (v, max = 200) => String(v == null ? '' : v)
  .replace(/eyJ[\w-]{8,}\.[\w-]{8,}\.[\w-]{4,}/g, '[token]')                     // JWT (Supabase keys and sessions)
  .replace(/[\w.+-]+@[\w-]+\.[\w.-]+/g, '[email]')
  .replace(/https?:\/\/[^\s"')]+/g, u => { try { return new URL(u).origin + new URL(u).pathname.replace(/[0-9a-f-]{20,}/gi, ':id'); } catch (e) { return '[url]'; } })
  .replace(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/gi, '[id]')
  .replace(/\+?\d[\d ()-]{7,}\d/g, '[number]')
  .replace(/\b[A-Za-z0-9_-]{32,}\b/g, '[secret]')
  .replace(/\s+/g, ' ').trim().slice(0, max);

// Called from the "Server error" branch of a function
export const logError = (area, e) => {
  if (!reportingOn()) return;
  try { console.error('[askolar-error]', JSON.stringify({ side: 'function', area: scrub(area, 40), name: scrub(e && e.name || 'Error', 40), message: scrub(e && e.message || e) })); } catch (x) {}
};
