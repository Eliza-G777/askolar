/* #help: answers to the questions people ask most, grouped, with a search box. Loaded when it is opened (space/doors.js). */
(() => {
const ui = STEM.ui;
// [group, [question, answer, address, button, who the button is for (a guest sees every button; it leads through the login)]]
const HELP = [
  ['Getting in', [
    ['I forgot my password', 'Ask your teacher or school admin to reset it, or use the Supademy team if you are on your own. Your username stays the same.'],
    ['How do I join my school?', 'Ask your school for its code, or find the school on the Schools page.', 'schools', 'Find your school'],
    ['How do I join a class?', 'Ask your teacher for the class code. Open Classes and type it there.', 'classes', 'Join a class', ['student']],
    ['In which languages?', 'English, Amharic, Afaan Oromoo and Swahili. Change the language in the account menu or the globe button.']]],
  ['Labs and learning', [
    ['Do I need the internet?', 'Install Supademy on your phone or computer from the Install page. Labs you have opened work without internet.', 'app', 'Install the app'],
    ['My internet is slow or costs a lot', 'Turn on “Save data” in Account settings. Pictures and videos then wait for a tap.', 'my/home/settings', 'Account settings'],
    ['How do I earn a certificate?', 'Do the labs of a subject and pass its exams. The Certificates page shows what is left to do.', 'certificates', 'My certificates', ['student']],
    ['Is it free?', 'Labs, the code playground and competitions are free for everyone. Some tutors and courses ask a fee, shown before you agree.']]],
  ['For parents', [
    ['How do I see my child’s marks?', 'Link your child with a family code. Your child makes one in “My family”, or the school gives you a printed slip.', 'my/family/link', 'Link a child', ['parent']],
    ['Is it safe for children?', 'Children are shown by first name and an initial. Under-18s cannot pay. A parent must say yes before a tutor can teach a child.']]],
  ['For teachers and schools', [
    ['How do I bring my school to Supademy?', 'Make a school account. Then add your teachers, make classes and give each class its code.', 'signup-school', 'Add your school', []],
    ['How do marks reach the report card?', 'Add tests and tasks in the Gradebook and type each mark. The weighted result goes on the report card.', 'my/academy/gradebook', 'Gradebook', ['teacher']]]],
  ['Privacy and safety', [
    ['Something is wrong or unkind', 'Press “Report” under the post or comment. The answer comes to your notifications.'],
    ['How do I get or delete my data?', 'Open Account settings. You can download what we keep about you, or delete your account.', 'privacy', 'Privacy']]]
];
STEM.helpPage = el => {
  const me = STEM.state.user;
  el.innerHTML = ui.band('Help', 'Answers to the questions people ask most.', '#1d4ed8') + `<div class="band"><div class="wrap narrow">
    <label style="display:grid;gap:6px;font-weight:600">Search the answers<input type="search" class="hq" autocomplete="off" style="width:100%"></label>
    ${HELP.map(([g, list]) => `<section class="hgroup"><h2 class="dh2" style="margin:28px 0 12px">${g}</h2><div class="lfaq">${list.map(([q, a, to, go, who]) => `<details><summary>${q}</summary><p>${a}</p>${to && (!me || !who || who.includes(me.role)) ? `<p><a class="btn ghost sm" href="#${to}">${go}</a></p>` : ''}</details>`).join('')}</div></section>`).join('')}
    <p class="empty hnone" role="status" hidden>No answer has these words. Try another word.</p>
    <div class="row" style="margin-top:24px"><a class="btn" href="#about">About Supademy</a><a class="btn ghost" href="#app">Install the app</a><a class="btn ghost" href="#schools">Find your school</a></div></div></div>`;
  // it searches the words on the screen, so it works in every language
  const q = el.querySelector('.hq'), items = [...el.querySelectorAll('.lfaq details')], groups = [...el.querySelectorAll('.hgroup')];
  q.oninput = () => { const w = q.value.toLowerCase().split(/\s+/).filter(Boolean);
    items.forEach(d => { const t = d.textContent.toLowerCase(); d.hidden = !w.every(x => t.includes(x)); });
    groups.forEach(g => { g.hidden = !g.querySelector('details:not([hidden])'); }); el.querySelector('.hnone').hidden = groups.some(g => !g.hidden); };
};
})();
