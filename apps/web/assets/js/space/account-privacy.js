/* Privacy and your account: the privacy page, the panel in account settings where a person downloads their
   data or asks for their account to be deleted (both app stores require that this can be started inside
   the app), and the Supademy team's list of those requests.
   Loaded by name the first time it is needed, so it is not part of the first visit. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
// Where people can write about their information. Empty: the page says to ask the school or the Supademy team.
const CONTACT = '';
const when = d => (d ? STEM.fmt.date(d) : '');
const notReady = x => /PGRST202|could not find the function|schema cache/i.test(String((x && x.message) || x));

/* ---------- the page ---------- */
// One block per language; the stylesheet shows the one in use, so switching language needs no redraw.
const TEXT = {
  en: [
    ['What we keep', ['Your account: your name, username and grade, and your email address if you sign in with email or Google.',
      'School work: your classes, marks, attendance, answers, handed-in work (including photos), lab results and certificates.',
      'What you write: messages, posts, comments and questions.',
      'Teachers and tutors: the lessons they record. A recording is private until they show it to their students.',
      'Competitions and tutoring: your entries, tutoring requests and sessions, and payment records.',
      'Tutors: a public profile with a photo, subjects, towns taught in (never a home address) and whether ID and references have been checked.']],
    ['Who can see it', ['You.', 'Your teachers and your school’s staff, for school work.', 'A parent linked to a child’s account: the child’s marks, attendance and tutoring.',
      'Other people see a child only as a first name and an initial.', 'A tutor sees nothing about a child until the child’s parent has approved the request.',
      'The Supademy team can see what it needs to run the service and keep people safe.', 'We do not sell your information.']],
    ['Services that help run Supademy', ['Supabase keeps the database and signs you in. Netlify serves the website.',
      'If you use the AI tutor, what you type is sent to the AI company the site uses (Anthropic, OpenAI or Google).',
      'When online payment is on, Chapa takes a course fee on its own page. Supademy does not send Chapa your name, email or phone number.',
      'Some lessons show pages from other websites, such as YouTube or PhET. Those sites have their own rules.',
      'If something breaks, a short error report without names may be sent to us.',
      'If you connect Telegram, your notices are sent to you through Telegram. You can stop it in Account settings.']],
    ['Your choices', ['Choose your notifications in Account settings.', 'Download what Supademy keeps about you as one file in Account settings.', 'Ask for your account to be deleted in Account settings (in the phone app: Me). The Supademy team does it by hand.']]
  ],
  am: [
    ['የምናስቀምጠው', ['መለያዎ፦ ስምዎ፣ የተጠቃሚ ስምዎና ክፍልዎ፤ በኢሜይል ወይም በGoogle የሚገቡ ከሆነ የኢሜይል አድራሻዎ።',
      'የትምህርት ሥራ፦ ክፍሎችዎ፣ ውጤቶችዎ፣ መገኘትዎ፣ መልሶችዎ፣ ያስረከቧቸው ሥራዎች (ፎቶዎችን ጨምሮ)፣ የቤተ ሙከራ ውጤቶችና የምስክር ወረቀቶች።',
      'የሚጽፉት፦ መልእክቶች፣ ልጥፎች፣ አስተያየቶችና ጥያቄዎች።',
      'መምህራንና አስጠኚዎች፦ የሚቀርጿቸው ትምህርቶች። ቅጂው ለተማሪዎቻቸው እስኪያሳዩት ድረስ የግል ነው።',
      'ውድድሮችና አስጠኚ፦ ተሳትፎዎችዎ፣ የአስጠኚ ጥያቄዎችና ክፍለ ጊዜዎች፣ የክፍያ መዝገቦች።',
      'አስጠኚዎች፦ ፎቶ፣ የትምህርት ዓይነቶች፣ የሚያስተምሩባቸው ከተሞች (የቤት አድራሻ በጭራሽ አይደለም) እና መታወቂያና ማጣቀሻዎች መረጋገጣቸውን የሚያሳይ ይፋዊ ገጽ።']],
    ['ማን ማየት ይችላል', ['እርስዎ።', 'ለትምህርት ሥራ፣ አስተማሪዎችዎና የትምህርት ቤትዎ ሠራተኞች።', 'ከልጅ መለያ ጋር የተገናኘ ወላጅ፦ የልጁን ውጤት፣ መገኘትና አስጠኚ።',
      'ሌሎች ሰዎች ልጅን የሚያዩት በመጀመሪያ ስምና በአንድ ፊደል ብቻ ነው።', 'የልጁ ወላጅ ጥያቄውን እስኪያጸድቅ ድረስ አስጠኚ ስለ ልጁ ምንም አያይም።',
      'የሱፓዴሚ ቡድን አገልግሎቱን ለማስኬድና ሰዎችን ለመጠበቅ የሚያስፈልገውን ማየት ይችላል።', 'መረጃዎን አንሸጥም።']],
    ['ሱፓዴሚን የሚያግዙ አገልግሎቶች', ['Supabase የመረጃ ቋቱን ይይዛል፤ መግቢያውንም ያስተናግዳል። Netlify ድረ ገጹን ያቀርባል።',
      'የAI አስጠኚውን ከተጠቀሙ፣ የሚጽፉት ጣቢያው ወደሚጠቀምበት የAI ኩባንያ (Anthropic፣ OpenAI ወይም Google) ይላካል።',
      'የመስመር ላይ ክፍያ ሲበራ፣ የኮርስ ክፍያ በChapa የራሱ ገጽ ይፈጸማል። ሱፓዴሚ ስምዎን፣ ኢሜይልዎን ወይም ስልክ ቁጥርዎን ለChapa አይልክም።',
      'አንዳንድ ትምህርቶች እንደ YouTube ወይም PhET ካሉ ሌሎች ድረ ገጾች ይዘት ያሳያሉ። እነዚያ ጣቢያዎች የራሳቸው ደንብ አላቸው።',
      'ችግር ሲፈጠር፣ ስም የሌለበት አጭር የስህተት ሪፖርት ሊላክልን ይችላል።',
      'Telegram ካገናኙ፣ ማሳወቂያዎችዎ በTelegram ይላኩልዎታል። በመለያ ቅንብሮች ማቆም ይችላሉ።']],
    ['የእርስዎ ምርጫዎች', ['ማሳወቂያዎችዎን በመለያ ቅንብሮች ይምረጡ።', 'ሱፓዴሚ ስለ እርስዎ የሚያስቀምጠውን መረጃ በመለያ ቅንብሮች ውስጥ እንደ አንድ ፋይል ያውርዱ።', 'መለያዎ እንዲሰረዝ በመለያ ቅንብሮች (በስልክ መተግበሪያው፦ እኔ) ይጠይቁ። የሱፓዴሚ ቡድን በእጅ ያደርገዋል።']]
  ],
  om: [
    ['Maal kuusna', ['Herrega keessan: maqaa, maqaa itti fayyadamaa fi kutaa keessan; yoo imeelii ykn Google’n seentan immoo teessoo imeelii keessan.',
      'Hojii barnootaa: daree, qabxii, argamuu, deebii, hojii galchitan (suuraa dabalatee), bu’aa laaboraatorii fi waraqaa ragaa.',
      'Wanta barreessitan: ergaa, maxxansa, yaada fi gaaffii.',
      'Barsiisotaa fi qorsiistota: barnoota isaan waraaban. Waraabbiin hanga barattoota isaaniitti agarsiisanitti dhuunfaadha.',
      'Dorgommii fi barsiisaa dhuunfaa: hirmaannaa keessan, gaaffii fi sagantaa barsiisaa dhuunfaa, fi galmee kaffaltii.',
      'Barsiistota dhuunfaa: fuula uummataaf mul’atu kan suuraa, gosa barnootaa, magaalaa itti barsiisan (teessoo manaa gonkumaa miti) fi waraqaan eenyummaa fi wabiiwwan mirkanaa’uu isaa qabu.']],
    ['Eenyutu arguu danda’a', ['Isin.', 'Hojii barnootaaf, barsiistota keessan fi hojjettoota mana barumsaa keessanii.', 'Maatiin herrega mucaa waliin walqabate: qabxii, argamuu fi barsiisaa dhuunfaa mucichaa.',
      'Namoonni biroo mucaa maqaa jalqabaa fi qubee tokkoon qofa argu.', 'Hanga maatiin mucichaa gaaffii mirkaneessutti, barsiisaan dhuunfaa waa’ee mucichaa homaa hin argu.',
      'Gareen Supademy tajaajila geggeessuu fi namoota eeguuf wanta barbaachisu arguu danda’a.', 'Odeeffannoo keessan hin gurgurru.']],
    ['Tajaajiloota Supademy gargaaran', ['Supabase kuusaa odeeffannoo qaba, seensas ni to’ata. Netlify marsariitii dhiheessa.',
      'Barsiisaa AI yoo fayyadamtan, wanti barreessitan dhaabbata AI marsariitiin fayyadamutti (Anthropic, OpenAI ykn Google) ergama.',
      'Kaffaltiin toora interneetii yeroo banamu, kaffaltiin koorsii fuula Chapa irratti raawwatama. Supademy maqaa, imeelii ykn lakkoofsa bilbilaa keessan Chapa’f hin ergu.',
      'Barnoonni tokko tokko qabiyyee marsariitii biroo, kan akka YouTube ykn PhET, ni agarsiisu. Marsariitonni sun seera mataa isaanii qabu.',
      'Rakkoon yoo uumame, gabaasni dogoggoraa gabaabaan maqaa hin qabne nuuf ergamuu danda’a.',
      'Telegram yoo walqabsiiftan, beeksisni keessan karaa Telegram isiniif ergama. Qindaa’ina Herregaa keessatti dhaabuu dandeessu.']],
    ['Filannoo keessan', ['Beeksisa keessan Qindaa’ina Herregaa keessatti filadhaa.', 'Odeeffannoo Supademy waa’ee keessan kuusu faayilii tokkoon Qindaa’ina Herregaa keessatti buufadhaa.', 'Herregni keessan akka haqamu Qindaa’ina Herregaa keessatti (app bilbilaa irratti: Ana) gaafadhaa. Gareen Supademy harkaan raawwata.']]
  ]
};
const ASK = { en: 'For anything else about your information, ask your school or the Supademy team.', am: 'ስለ መረጃዎ ሌላ ጥያቄ ካለዎት ትምህርት ቤትዎን ወይም የሱፓዴሚ ቡድንን ይጠይቁ።', om: 'Waa’ee odeeffannoo keessanii gaaffii biraa yoo qabaattan, mana barumsaa keessan ykn garee Supademy gaafadhaa.' };
const WRITE = { en: 'For anything else about your information, write to', am: 'ስለ መረጃዎ ሌላ ጥያቄ ካለዎት ይጻፉ፦', om: 'Waa’ee odeeffannoo keessanii gaaffii biraa yoo qabaattan, barreessaa:' };
const block = lang => `<div data-l="${lang}" lang="${lang}">${TEXT[lang].map(([h, items]) => `<h2>${E(h)}</h2><ul>${items.map(t => `<li>${E(t)}</li>`).join('')}</ul>`).join('')}
  <p class="note">${CONTACT ? E(WRITE[lang]) + ' ' + E(CONTACT) : E(ASK[lang])}</p></div>`;
function page(el) {
  el.innerHTML = ui.band('Privacy', 'What Supademy keeps about you, and who can see it.') +
    `<div class="band"><div class="wrap pv" data-noi18n>${Object.keys(TEXT).map(block).join('')}</div></div>`;
}

/* ---------- account settings: a new password ---------- */
function password() {
  const u = STEM.state.user, min = u.role === 'student' ? 6 : 8;   // the same lengths as when an account is made
  const field = (label, name, auto) => `<label>${label}<input name="${name}" type="password" required ${name === 'current' ? '' : `minlength="${min}"`} maxlength="72" autocomplete="${auto}"></label>`;
  const m = ui.modal(`<h3>Change my password</h3><form class="form pwform"><input type="text" name="username" value="${E(u.username || '')}" autocomplete="username" hidden>
    ${field('Current password', 'current', 'current-password')}${field('New password', 'next', 'new-password')}<p class="note">At least ${min} characters.</p>${field('Type the new password again', 'again', 'new-password')}
    <label class="check"><input type="checkbox" class="pwshow"> Show the passwords</label>
    <p class="formmsg err" role="alert"></p><div class="row end"><button type="button" class="btn ghost cancel">Cancel</button><button class="btn y">Change password</button></div></form>`);
  const f = m.el.querySelector('form'), err = t => { f.querySelector('.err').textContent = t; };
  f.querySelector('.cancel').onclick = m.close;
  f.querySelector('.pwshow').onchange = e => ['current', 'next', 'again'].forEach(n => { f.elements[n].type = e.target.checked ? 'text' : 'password'; });
  f.onsubmit = async e => { e.preventDefault(); err('');
    const { current, next, again } = f.elements; if (next.value !== again.value) { err('The two new passwords are not the same'); again.focus(); return; }
    const b = f.querySelector('.btn.y'); b.disabled = true;
    try { await store().changePassword(current.value, next.value); m.close(); ui.toast('Password changed. Other devices have to log in again.'); }
    catch (x) { err(ui.err(x)); b.disabled = false; } };
}

/* ---------- account settings: ask for the account to be deleted, or take the request back ---------- */
function ask(done) {
  const m = ui.modal(`<h3>Delete my account</h3><p>Your account, school work, messages and certificates will be deleted. Once it is done it cannot be undone.</p>
    <form class="form pdform"><label>Anything the team should know? You can leave this empty.<textarea name="note" rows="3" maxlength="500"></textarea></label>
    <p class="note err" aria-live="polite"></p><div class="row end"><button type="button" class="btn ghost cancel">Cancel</button><button class="btn danger">Send the request</button></div></form>`);
  const f = m.el.querySelector('form');
  f.querySelector('.cancel').onclick = m.close;
  f.onsubmit = async e => {
    e.preventDefault(); const b = f.querySelector('.btn.danger'); b.disabled = true; f.querySelector('.err').textContent = '';
    try { await store().requestAccountDeletion(f.elements.note.value); m.close(); ui.toast('Request sent'); done(); }
    catch (x) { f.querySelector('.err').textContent = ui.err(x); b.disabled = false; }
  };
}
// "Download my data": everything the database (my_data) holds about this person, as one readable file.
// A page inside an Android or iPhone app (the Supademy app's too) cannot save a file, so there the text is shown to copy.
const insideApp = () => { const ua = navigator.userAgent; return /; wv\)/.test(ua) || (/iPhone|iPad|iPod/.test(ua) && !/Safari\//.test(ua) && !navigator.standalone); };
function showData(text) {
  const m = ui.modal(`<h3>Your data</h3><p>Files cannot be saved from inside an app. Copy the text, or open Supademy in a web browser and download it there.</p>
    <textarea class="pdtext" readonly rows="9" style="width:100%;box-sizing:border-box;font:12px ui-monospace,monospace;padding:10px;border-radius:10px;border:1px solid var(--line2);background:var(--panel);color:var(--ink)"></textarea>
    <div class="row end"><button type="button" class="btn ghost cancel">Close</button><button type="button" class="btn pdcopy">Copy</button></div>`);
  const t = m.el.querySelector('.pdtext'); t.value = text; t.setSelectionRange(0, 0);   // opened at the top, not the end
  m.el.querySelector('.cancel').onclick = m.close;
  m.el.querySelector('.pdcopy').onclick = () => ui.copy(text);
}
async function download(b) {
  b.disabled = true;
  try {
    const text = JSON.stringify(await store().myData(), null, 2);
    if (insideApp()) showData(text);
    else { ui.download(`supademy-my-data-${new Date().toISOString().slice(0, 10)}.json`, text, 'application/json'); ui.toast('Your data file is ready'); }
  }
  catch (x) { ui.toast(notReady(x) ? 'Downloading your data needs the latest database update.' : ui.err(x), 'bad'); }
  b.disabled = false;
}
async function panel(grid) {
  if (!grid || typeof store().myDeletionRequest !== 'function') return;
  const out = grid.lastElementChild;   // the sign-out panel stays last
  out.insertAdjacentHTML('beforebegin', STEM.ds.panel('Privacy and your account', '<div class="pdbody"></div>'));
  const card = out.previousElementSibling, body = card.querySelector('.pdbody');
  const draw = async () => {
    let r = null, missing = false, failed = '';
    try { r = await store().myDeletionRequest(); } catch (x) { if (notReady(x)) missing = true; else failed = ui.err(x); }
    if (!card.isConnected) return;
    body.innerHTML = `<p><a href="#privacy">What we keep about you</a></p><p style="margin-bottom:18px"><button type="button" class="btn ghost sm pddata">Download my data</button></p>` + (failed ? `<p class="note err">${E(failed)}</p>`
      : missing ? '<p class="note">Asking to delete an account needs the latest database update.</p>'
        : r ? `<p>You have asked for your account to be deleted. The Supademy team does this by hand.</p><p class="note"><span>Asked on</span> <span data-noi18n>${E(when(r.created_at))}</span></p><button type="button" class="btn ghost sm pdkeep">Keep my account</button>`
          : '<p>You can ask for your account and what is in it to be deleted.</p><button type="button" class="btn ghost sm pdask">Ask to delete my account</button>');
    const a = body.querySelector('.pdask'), k = body.querySelector('.pdkeep'), dl = body.querySelector('.pddata');
    dl.onclick = () => download(dl);
    if (a) a.onclick = () => ask(draw);
    if (k) k.onclick = async () => { k.disabled = true; try { await store().cancelAccountDeletion(); ui.toast('Request taken back'); await draw(); } catch (x) { ui.toast(ui.err(x), 'bad'); k.disabled = false; } };
  };
  await draw();
  await blockedPeople(card);
}

/* The people I blocked, with a way back. Nothing is shown when there is nobody. */
async function blockedPeople(card) {
  if (typeof store().myBlocks !== 'function') return;
  let rows; try { rows = await store().myBlocks(); } catch (x) { return; }   // a database without blocking yet
  if (!rows.length || !card.isConnected) return;
  const box = document.createElement('div'); box.className = 'pdblocks'; card.querySelector('.pdbody').after(box);
  const draw = () => {
    box.innerHTML = rows.length ? `<h4>People you blocked</h4><p class="note">You do not see what they write in clubs and under class posts.</p><ul style="list-style:none;margin:0;padding:0">${rows.map(r => `<li class="row" style="justify-content:space-between;align-items:center;min-height:44px"><b data-noi18n>${E(r.name)}</b><button type="button" class="btn ghost sm" data-unblock="${E(r.id)}" aria-label="Unblock ${E(r.name)}">Unblock</button></li>`).join('')}</ul>` : '';
    box.querySelectorAll('[data-unblock]').forEach(b => b.onclick = async () => { b.disabled = true; try { await store().unblockPerson(b.dataset.unblock); rows = rows.filter(r => r.id !== b.dataset.unblock); ui.toast('Unblocked'); draw(); } catch (x) { ui.toast(ui.err(x), 'bad'); b.disabled = false; } });
  };
  draw();
}

/* ---------- the Supademy team's list ---------- */
const ROLE = { student: 'Student', teacher: 'Teacher', admin: 'Admin', pending: 'Waiting for approval', parent: 'Parent', tutor: 'Tutor', educator: 'Independent teacher' };
async function requests(el) {
  let rows;
  try { rows = await store().deletionRequests(); }
  catch (x) { el.innerHTML = `<p class="empty">${E(notReady(x) ? 'Asking to delete an account needs the latest database update.' : ui.err(x))}</p>`; return; }
  el.innerHTML = `<p class="note">People who asked for their account to be deleted. Delete the account first (in Supabase: Authentication, then Users), then mark the request done here.</p>` +
    (rows.length ? `<div class="scroll">${ui.table([
      { h: 'Person', v: r => `<b data-noi18n>${E(r.full_name || r.username || '—')}</b>${r.username ? `<br><small class="muted" data-noi18n>@${E(r.username)}</small>` : ''}<br><small>${E(ROLE[r.role] || r.role || '')}</small>${r.school ? ` <small class="muted" data-noi18n>${E(r.school)}</small>` : ''}${r.child ? ' <span class="chip2 amber">Under 18</span>' : ''}` },
      { h: 'Asked', v: r => `<span data-noi18n>${E(when(r.created_at))}</span>` },
      { h: 'Note', v: r => `<span data-noi18n>${E(r.note || '')}</span>` },
      { h: '', v: r => `<div class="row" data-id="${E(r.id)}"><button type="button" class="btn y sm pddone">Mark as done</button><button type="button" class="btn ghost sm pdclose">Close without deleting</button></div>` }], rows)}</div>`
      : '<p class="empty">No open requests.</p>');
  const close = async (b, done, question, yes) => {
    if (!await ui.confirm(question, yes, !done)) return;
    try { await store().closeDeletionRequest(b.closest('[data-id]').dataset.id, done); ui.toast('Saved'); await requests(el); } catch (x) { ui.toast(ui.err(x), 'bad'); }
  };
  el.querySelectorAll('.pddone').forEach(b => b.onclick = () => close(b, true, 'Have you deleted this account in Supabase?', 'Yes, mark it done'));
  el.querySelectorAll('.pdclose').forEach(b => b.onclick = () => close(b, false, 'Close this request without deleting the account?', 'Close it'));
}

STEM.privacy = { password, page, panel, requests };
})();
