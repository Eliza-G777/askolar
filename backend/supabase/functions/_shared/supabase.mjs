// The few calls the API makes to Supabase. With the service-role key only where a row rule cannot decide;
// otherwise with the caller's own token, so the database rules decide as they do everywhere else.
import { ApiError } from './http.mjs';

export const normUrl = u => {
  u = String(u || '').trim().replace(/\/+$/, '');
  const m = /https?:\/\/([a-z0-9-]+)\.supabase\.co/i.exec(u);
  return m ? `https://${m[1].toLowerCase()}.supabase.co` : u;
};

export const client = (env, fetchFn) => {
  const url = normUrl(env.SUPABASE_URL);
  const service = String(env.SUPABASE_SERVICE_ROLE_KEY || '').trim();
  const anon = String(env.SUPABASE_ANON_KEY || '').trim();
  const call = (path, key, token, opt = {}) =>
    fetchFn(url + path, { ...opt, headers: { apikey: key, Authorization: `Bearer ${token}`, 'Content-Type': 'application/json', ...(opt.headers || {}) } });
  const svc = (path, opt) => call(path, service, service, opt);
  const rows = async path => { const r = await svc(path); return r.ok ? r.json() : []; };

  return {
    url, anon, ready: !!(url && service),
    svc, rows,
    one: async path => (await rows(path))[0] || null,
    // a database function, as the server
    rpc: async (name, args) => {
      const r = await svc(`/rest/v1/rpc/${name}`, { method: 'POST', body: JSON.stringify(args) });
      if (!r.ok) throw new ApiError('unavailable', 'The database is not ready for this. Please try again later.');
      return r.status === 204 ? null : r.json().catch(() => null);
    },
    // a database function, as the person who asked
    rpcAs: (token, name, args) => call(`/rest/v1/rpc/${name}`, anon || service, token, { method: 'POST', body: JSON.stringify(args) }),
    userOf: async token => {
      const r = await call('/auth/v1/user', anon || service, token);
      return r.ok ? r.json() : null;
    },
    settingOf: async key => ((await rows(`/rest/v1/app_settings?key=eq.${encodeURIComponent(key)}&select=value`))[0] || {}).value ?? null,
  };
};
