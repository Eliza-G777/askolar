// Gives the website its public settings from Netlify environment variables,
// so nobody has to edit assets/js/config.js. The anon key is public by design (row-level security protects the data).
import { publicFirebase } from '../lib/phone-app.mjs';
import { logError } from '../lib/report.mjs';
const normUrl = u => { u = String(u || '').trim(); const m = /https?:\/\/([a-z0-9-]+)\.supabase\.co/i.exec(u); if (m) return `https://${m[1].toLowerCase()}.supabase.co`; const d = /supabase\.com\/dashboard\/project\/([a-z0-9]+)/i.exec(u); if (d) return `https://${d[1].toLowerCase()}.supabase.co`; return u.replace(/\/+$/, ''); };
const handler = async () => {
  const url = normUrl(process.env.SUPABASE_URL);
  const anon = (process.env.SUPABASE_ANON_KEY || '').trim();
  const push = publicFirebase(process.env.FIREBASE_APP);   // for the phone app's alerts; absent until it is set
  const most = Math.min(5000, Math.max(1, Math.round(Number(process.env.MAX_UPLOAD_MB)) || 50));   // the largest file people may send, in MB: 50 is what Supabase's free plan takes
  return new Response(JSON.stringify({ maxUploadMB: most, supabaseUrl: url, supabaseAnonKey: anon, loginDomain: (process.env.LOGIN_DOMAIN || 'dangila-stem.netlify.app').trim(), schoolDomain: (process.env.SCHOOL_DOMAIN || 'supademy.com').trim().toLowerCase(), errorReporting: String(process.env.ERROR_REPORTING || '').trim().toLowerCase() === 'on', ...(push && { push }) }), {
    headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' }
  });
};
// Always answer with JSON, even when something unexpected breaks
export default async (req) => {
  try { return await handler(req); }
  catch (e) { logError('config', e); return new Response(JSON.stringify({ error: 'Server error: ' + (e && e.message ? e.message : String(e)) }), { status: 500, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } }); }
};

export const config = { path: '/api/config' };
