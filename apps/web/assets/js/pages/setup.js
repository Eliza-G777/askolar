/* #setup: checks every connection and creates or repairs the admin account. */
(() => {
const ui = STEM.ui, { E } = ui;
const row = (ok, title, fix) => `<li class="ck ${ok === true ? 'ok' : ok === false ? 'bad' : 'unk'}"><span class="ic">${ok === true ? '✓' : ok === false ? '✗' : '?'}</span><div><b>${title}</b>${ok === true || !fix ? '' : `<p class="note">${fix}</p>`}</div></li>`;

STEM.pages.push({
  name: 'setup', match: r => r === 'setup' ? {} : null,
  async render(el) {
    el.innerHTML = ui.band('Site setup and check', 'Everything the login system needs, checked in one place. No secrets are shown on this page.') + `<div class="band"><div class="wrap narrow2">${ui.loading}</div></div>`;
    const wrap = el.querySelector('.band:last-child .wrap');
    let h = null, err = '';
    try {
      const tok = STEM.store.accessToken ? await STEM.store.accessToken() : '';
      const r = await fetch('/api/setup', { cache: 'no-store', headers: tok ? { 'x-brana-auth': tok } : {} });
      const j = /json/.test(r.headers.get('content-type') || '') ? await r.json().catch(() => null) : null;
      if (j && j.adminOnly) {
        // The server decides: once the site has an admin, only admins may see or use setup
        wrap.innerHTML = `<div class="card"><h3>Administrators only</h3><p>${E(j.error)}</p><div class="row">${STEM.state.user ? '<a class="btn ghost" href="#home">Go home</a>' : '<a class="btn y" href="#login">Log in as admin</a>'}</div></div>`;
        return;
      }
      if (r.ok && j) h = j; else err = r.status === 401 || r.status === 403 ? 'Netlify is blocking the server: the site is locked by "Visitor access" (team login). In Netlify open Project configuration → Access & security → Visitor access and set it to "Non-production deploys only" (or turn it off). Students cannot open the site until you do.' : `The setup check (/api/setup) did not answer (error ${r.status}). This page only works on your Netlify site, after the latest files are deployed.`;
    } catch (e) { err = 'The setup check could not be reached. This page only works on your Netlify site.'; }
    const live = STEM.store.mode === 'live';
    const items = [];
    items.push(row(live, `Website mode: ${live ? 'LIVE (connected to Supabase)' : 'DEMO (not connected)'}`,
      'The site could not get its Supabase settings. Add SUPABASE_URL and SUPABASE_ANON_KEY in Netlify → Environment variables, then redeploy.'));
    if (h) {
      const v = h.env;
      items.push(row(v.SUPABASE_URL, 'Netlify variable SUPABASE_URL', 'Add it: your Project URL from Supabase → Project Settings → Data API.'));
      items.push(row(v.SUPABASE_URL ? h.urlLooksRight : null, 'SUPABASE_URL has the right form (https://xxxx.supabase.co)', 'Copy the Project URL again. It must start with https:// and end in .supabase.co, with nothing after it.'));
      items.push(row(v.SUPABASE_ANON_KEY, 'Netlify variable SUPABASE_ANON_KEY', 'Add it: the anon public key (starts with eyJ) from Supabase → Project Settings → API Keys → Legacy API keys.'));
      items.push(row(h.anonOk, 'Supabase accepts the anon key', 'The anon key or URL is wrong, or they come from two different Supabase projects. Copy both again from the same project.'));
      items.push(row(v.SUPABASE_SERVICE_ROLE_KEY, 'Netlify variable SUPABASE_SERVICE_ROLE_KEY', 'Add it (mark it secret): the service_role key from the same Legacy API keys page.'));
      items.push(row(h.serviceOk, 'Supabase accepts the service_role key', 'The service_role key is wrong or from another project. Copy it again, save it in Netlify and redeploy.'));
      items.push(row(h.schema, `Database tables${h.project ? ` in project <code>${E(h.project)}</code>` : ''}`,
        `Run backend/supabase/ALL_IN_ONE.sql in the SQL Editor of <b>this</b> project. Check that the Supabase page address contains <code>/project/${E(h.project || '…')}</code>: if it shows a different code, you are in another project.${h.schemaWhy && typeof h.schemaWhy === 'string' ? `<br><small>Details: ${E(h.schemaWhy)}${/404|PGRST|schema cache/i.test(h.schemaWhy) ? ' (if you already ran the SQL in this project, wait one minute and reload: Supabase needs a moment to see new tables)' : ''}</small>` : ''}`));
      const older = ['phase2', 'phase3', 'phase4', 'phase5', 'phase6', 'phase7'].filter(k => k in h), olderOk = older.every(k => h[k] === true) ? true : older.some(k => h[k] === false) ? false : null;
      items.push(row(olderOk, 'Learning tables: labs, AI, courses, classes, ratings, projects, reports, challenges and blog', 'Run the database migrations (SETUP.md, step 2), or run backend/supabase/ALL_IN_ONE.sql again in the SQL Editor. Both are safe and keep your data.'));
      if ('foundation' in h) items.push(row(h.foundation, 'Supademy foundation: schools, memberships, notifications, reports and audit log', 'Run the database migrations (SETUP.md, step 2), or run backend/supabase/ALL_IN_ONE.sql again in the SQL Editor. Both are safe and keep your data.'));
      items.push(row(h.admins == null ? null : h.admins > 0, `Admin account${h.admins ? `: ${h.admins} found` : ''}`, 'Create it with the form below.'));
      if (h.usersWithoutProfile) items.push(row(false, `${h.usersWithoutProfile} login(s) without a profile`, 'Probably created before the database was set up. Use the form below with the same username to repair your admin account. Students can be deleted and created again from the site.'));
      if (h.usersOtherDomain) items.push(row(false, `${h.usersOtherDomain} login(s) with an email not ending in @${E(v.LOGIN_DOMAIN)}`, `The site turns a username into username@${E(v.LOGIN_DOMAIN)}. Accounts with other emails can only log in by typing their full email. Simplest fix: create your admin again with the form below.`));
      items.push(row(v.SETUP_CODE, 'Netlify variable SETUP_CODE (needed for the form below)', 'Add SETUP_CODE with any secret word you choose (mark it secret), then redeploy.'));
      if (live && STEM.store.authProviders) { const p = await STEM.store.authProviders().catch(() => ({})); items.push(row(p.google ? true : null, `Sign in with Google: ${p.google ? 'switched on' : 'off (the button is hidden on the login page)'}`, 'Optional. To switch it on, follow SETUP.md → “Sign in with Google”.')); }
      items.push(row(h.ai, 'AI service (Netlify AI Gateway)', 'Switches on after a production deploy on a credit-based Netlify plan. Only needed for the AI tutor and AI Studio.'));
    }
    wrap.innerHTML = `${err ? `<div class="out badbox"><p>${E(err)}</p></div>` : ''}
      <ul class="checklist">${items.join('')}</ul>
      <form class="card stackform adminform">
        <h3>Create or repair the admin account</h3>
        <p class="note">This creates your admin login${h ? ` as <b>username@${E(h.env.LOGIN_DOMAIN)}</b>` : ''}. If the account already exists, it sets the new password and makes sure it is admin. Protected by the SETUP_CODE you put in Netlify.</p>
        <label>Setup code<input name="code" type="password" required autocomplete="off"></label>
        <label>Username<input name="username" required autocapitalize="none" spellcheck="false" autocomplete="off"></label>
        <label>Full name<input name="full_name" autocomplete="off"></label>
        <label>New password (at least 6 characters)<input name="password" type="password" required minlength="6" autocomplete="new-password"></label>
        <button class="btn y">Create or repair admin</button><p class="formmsg" aria-live="polite"></p>
      </form>
      <p class="note">Everything green? <a href="#login">Go to the login page</a>.</p>`;
    // Sign in with Google: is it on, and which addresses must Supabase allow? (the site's address changes when the site moves)
    wrap.querySelector('.checklist').insertAdjacentHTML('afterend', `<div class="card gcheck"><h3>Sign in with Google</h3><ul class="checklist"><li class="ck unk"><span class="ic">?</span><div><b>Checking…</b></div></li></ul>
      <p class="note">In Supabase → Authentication → URL Configuration, the <b>Site URL</b> must be <code>${E(location.origin)}</code>, and <b>Redirect URLs</b> must include <code>${E(location.origin)}/**</code>. If the site moved (for example from an old Netlify address), Google sends people back to the old address until you change this.</p>
      <p class="note">In Google Cloud → Credentials, the OAuth client's <b>Authorised redirect URI</b> must be your Supabase address followed by <code>/auth/v1/callback</code>. The full steps are in SETUP.md, “Sign in with Google”.</p></div>`);
    STEM.store.authProviders().then(p => { const ul = wrap.querySelector('.gcheck .checklist');
      ul.innerHTML = row(!!(p && p.google), p && p.google ? 'Google sign-in is switched on in Supabase' : 'Google sign-in is switched off', p && p.google ? '' : 'Supabase → Authentication → Sign In / Providers → Google: switch it on and paste the Client ID and Client secret from Google Cloud.'); }).catch(() => {});
    const f = wrap.querySelector('.adminform');
    f.onsubmit = async e => {
      e.preventDefault(); const msg = f.querySelector('.formmsg'); msg.textContent = 'Working…';
      try {
        const d = await STEM.callApi('/api/setup', { code: f.code.value, username: f.username.value, full_name: f.full_name.value, password: f.password.value }, '', 'The setup server');
        msg.innerHTML = `✓ Admin account ${d.action}. Log in with username <b>${E(d.username)}</b> and your new password. <a href="#login">Go to login</a>`;
        f.password.value = '';
      } catch (er) { msg.textContent = ui.err(er); }
    };
  }
});
})();
