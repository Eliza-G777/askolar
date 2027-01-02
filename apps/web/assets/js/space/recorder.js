/* The recorder (Supademy 3.2, stage 3): record the screen and the microphone (and, if you like, your face in a corner) in the browser.
   STEM.recorder.start({ lessonId, kind, onsaved })  opens the set-up, then a small bar that stays on every page while you record.
   A red "Recording" sign is on screen the whole time the camera, microphone or screen is being captured. Pause and resume work.
   After you stop you can set where the lesson starts and ends. Those marks are kept with the file and the player skips the rest;
   the file itself is not cut (that needs a video editor), so do not record anything private. Nothing leaves this browser until you press Save.
   On a phone, which cannot share its screen, the same recorder records the camera and microphone. Video is 720p at most, and its size is kept under the largest file the site takes (/api/config). */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, ico = STEM.ico;
const MAX_SECONDS = 50 * 60;
// the picture is as good as the site's largest file allows for about 25 minutes, and never above 1 Mbps
const SOUND = 48000, most = () => STEM.studioMax * 0.95, video = () => Math.round(Math.min(1e6, Math.max(25e4, most() * 8 / 1500 - SOUND))), minutes = () => Math.min(MAX_SECONDS / 60, Math.floor(most() * 8 / (video() + SOUND) / 60));
let cur = null;            // the recording in progress: one at a time

const supports = () => !!(window.MediaRecorder && navigator.mediaDevices);
const canScreen = () => !!(navigator.mediaDevices && navigator.mediaDevices.getDisplayMedia);
const mimeType = () => ['video/webm;codecs=vp9,opus', 'video/webm;codecs=vp8,opus', 'video/webm', 'video/mp4'].find(t => window.MediaRecorder && MediaRecorder.isTypeSupported && MediaRecorder.isTypeSupported(t)) || '';
const clock = s => { s = Math.max(0, Math.round(s)); return Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0'); };

const sign = () => { let b = document.getElementById('recsign');
  if (!b) { b = document.createElement('div'); b.id = 'recsign'; b.className = 'recsign'; b.setAttribute('role', 'status'); b.hidden = true;
    b.innerHTML = '<span class="recdot" aria-hidden="true"></span><b class="recword">Recording</b><span class="rectime">0:00</span><button type="button" class="btn sm ghost recpause">Pause</button><button type="button" class="btn sm bad recstop">Stop</button>'; document.body.appendChild(b); }
  return b; };

// the screen, with the face in a corner when asked; the sound of the microphone (and of the tab or screen when the browser gives it)
const capture = async o => {
  const tracks = [], stops = [];
  let screen = null, cam = null, mic = null;
  if (o.screen) {
    screen = await navigator.mediaDevices.getDisplayMedia({ video: { width: { max: 1280 }, height: { max: 720 }, frameRate: { max: 15 } }, audio: true });
    stops.push(screen);
  }
  if (o.camera || (!o.screen)) { cam = await navigator.mediaDevices.getUserMedia({ video: { width: { ideal: 640, max: 1280 }, height: { ideal: 360, max: 720 }, frameRate: { max: 24 } }, audio: false }).catch(e => { if (!o.screen) throw e; return null; }); if (cam) stops.push(cam); }
  if (o.mic) { mic = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: true, noiseSuppression: true } }).catch(() => null); if (mic) stops.push(mic); }
  let video;
  if (screen && cam) {            // draw both on one canvas, 1280 x 720 at most
    const sv = document.createElement('video'), cv = document.createElement('video'); sv.muted = cv.muted = true; sv.srcObject = screen; cv.srcObject = cam; await Promise.all([sv.play(), cv.play()].map(p => p.catch(() => {})));
    const cn = document.createElement('canvas'); cn.width = 1280; cn.height = 720; const g = cn.getContext('2d');
    const t = setInterval(() => { g.fillStyle = '#000'; g.fillRect(0, 0, 1280, 720); const w = sv.videoWidth || 1280, h = sv.videoHeight || 720, k = Math.min(1280 / w, 720 / h); g.drawImage(sv, (1280 - w * k) / 2, (720 - h * k) / 2, w * k, h * k);
      const d = 200, x = 1280 - d - 24, y = 720 - d - 24; g.save(); g.beginPath(); g.arc(x + d / 2, y + d / 2, d / 2, 0, 7); g.clip(); const cw = cv.videoWidth || 640, ch = cv.videoHeight || 360, ck = Math.max(d / cw, d / ch);
      g.drawImage(cv, x + d / 2 - cw * ck / 2, y + d / 2 - ch * ck / 2, cw * ck, ch * ck); g.restore(); g.lineWidth = 6; g.strokeStyle = '#fff'; g.beginPath(); g.arc(x + d / 2, y + d / 2, d / 2, 0, 7); g.stroke(); }, 1000 / 15);
    video = cn.captureStream(15).getVideoTracks()[0]; stops.push({ getTracks: () => [{ stop: () => clearInterval(t) }] });
  } else video = (screen || cam).getVideoTracks()[0];
  tracks.push(video);
  const audios = [mic, screen].filter(Boolean).flatMap(s => s.getAudioTracks());
  if (audios.length > 1 && window.AudioContext) {   // one sound track from both
    const ac = new AudioContext(), dest = ac.createMediaStreamDestination(); audios.forEach(a => ac.createMediaStreamSource(new MediaStream([a])).connect(dest)); tracks.push(dest.stream.getAudioTracks()[0]); stops.push({ getTracks: () => [{ stop: () => ac.close() }] });
  } else if (audios[0]) tracks.push(audios[0]);
  const stream = new MediaStream(tracks);
  if (screen) screen.getVideoTracks()[0].addEventListener('ended', () => cur && cur.stop());   // the person pressed the browser's own "Stop sharing"
  return { stream, release: () => stops.forEach(s => s.getTracks().forEach(t => t.stop())), hasAudio: audios.length > 0 };
};

const begin = async o => {
  const cap = await capture(o), type = mimeType(), chunks = []; let size = 0, ms = 0, mark = null;
  const rec = new MediaRecorder(cap.stream, { ...(type ? { mimeType: type } : {}), videoBitsPerSecond: video(), audioBitsPerSecond: SOUND });
  const bar = sign(), tick = () => { const s = ms + (mark ? Date.now() - mark : 0); bar.querySelector('.rectime').textContent = clock(s / 1000); if (s / 1000 > MAX_SECONDS && cur) { ui.toast('That is the longest a recording can be. It was stopped.'); cur.stop(); } return s; };
  const timer = setInterval(tick, 500);
  const done = new Promise(res => { rec.onstop = () => res(); });
  rec.ondataavailable = e => { if (e.data && e.data.size) { chunks.push(e.data); size += e.data.size; if (size > most() && cur) { ui.toast('The recording is as large as a file may be, so it was stopped.'); cur.stop(); } } };
  rec.start(2000); mark = Date.now(); bar.hidden = false; bar.classList.remove('paused'); bar.querySelector('.recword').textContent = 'Recording'; bar.querySelector('.recpause').textContent = 'Pause';
  document.body.classList.add('isrecording');
  const api = {
    get paused() { return rec.state === 'paused'; },
    pause() { if (rec.state === 'recording') { rec.pause(); ms += Date.now() - mark; mark = null; bar.classList.add('paused'); bar.querySelector('.recword').textContent = 'Paused'; bar.querySelector('.recpause').textContent = 'Resume'; } },
    resume() { if (rec.state === 'paused') { rec.resume(); mark = Date.now(); bar.classList.remove('paused'); bar.querySelector('.recword').textContent = 'Recording'; bar.querySelector('.recpause').textContent = 'Pause'; } },
    async stop() { if (!cur) return; const s = tick(); clearInterval(timer); if (rec.state !== 'inactive') rec.stop(); await done; cap.release(); bar.hidden = true; document.body.classList.remove('isrecording'); cur = null;
      return { blob: new Blob(chunks, { type: (type || 'video/webm').split(';')[0] }), seconds: Math.max(1, Math.round(s / 1000)), hasAudio: cap.hasAudio }; }
  };
  return api;
};

/* ---------- Review: trim the start and the end, name it, save it ---------- */
const review = (res, o, onsaved) => {
  const url = URL.createObjectURL(res.blob), live = !!o.lessonId, solo = o.kinds || [live ? ['class', 'Class recording: only this course\'s students and parents, for 30 days'] : null, ['solo', 'A lesson I recorded alone: I can publish it'], ['intro', 'My introduction video for my public page']].filter(Boolean);
  const m = ui.modal(`<h3>Your recording <small class="muted">${clock(res.seconds)}</small></h3><form class="stackform recrev">
    <video class="recprev" controls playsinline src="${E(url)}"></video>
    ${res.hasAudio ? '' : '<p class="note warnline">No sound was recorded. Allow the microphone next time, or add your voice another way.</p>'}
    <fieldset class="rectrim"><legend>Where the lesson starts and ends</legend>
      <label>Starts at (seconds)<input type="number" name="ts" min="0" max="${res.seconds}" value="0"></label><label>Ends at (seconds)<input type="number" name="te" min="1" max="${res.seconds}" value="${res.seconds}"></label>
      <p class="note">${ico('shield')} The player skips the start and the end you cut. The file keeps them, so a cut is not a delete: record again if something private is in it.</p></fieldset>
    <label>Title<input name="title" maxlength="120" value="${E(o.title || '')}" placeholder="For example: Fractions, part 1"></label>
    ${solo.length > 1 ? `<label>Keep it as<select name="kind">${solo.map(([k, t]) => `<option value="${k}">${E(t)}</option>`).join('')}</select></label>` : `<input type="hidden" name="kind" value="${solo[0][0]}">`}
    <div class="row end"><button type="button" class="btn ghost rdel">Throw it away</button><a class="btn ghost" download="${E((o.title || 'Recording').replace(/[^\p{L}\p{N} _-]/gu, '').trim() || 'Recording')}.${/mp4/.test(res.blob.type) ? 'mp4' : 'webm'}" href="${E(url)}">${ico('down')} Keep a copy on this computer</a><button class="btn y">${ico('upload')} Save the recording</button></div><p class="formmsg" aria-live="polite"></p></form>`);
  const f = m.el.querySelector('.recrev'), v = f.querySelector('video'), msg = f.querySelector('.formmsg');
  const gone = () => { try { URL.revokeObjectURL(url); } catch (e) {} };
  v.addEventListener('loadedmetadata', () => { if (!isFinite(v.duration)) { v.currentTime = 1e6; v.addEventListener('timeupdate', function t() { v.removeEventListener('timeupdate', t); v.currentTime = 0; }); } });
  f.querySelector('.rdel').onclick = async () => { if (await ui.confirm('Throw this recording away? It has not been saved.', 'Throw it away', true)) { gone(); m.close(); } };
  f.onsubmit = async e => { e.preventDefault(); const ts = Math.max(0, +f.ts.value || 0), te = Math.min(res.seconds, +f.te.value || res.seconds);
    if (te - ts < 1) { msg.textContent = 'The end must be after the start.'; return; }
    const btn = f.querySelector('button.y'); btn.disabled = true; msg.textContent = 'Saving…';
    // from here it goes up by itself: the dialog closes as soon as the recording is safe in this browser
    try { const kind = f.kind.value, sent = store().uploadFile({ kind, blob: res.blob, title: f.title.value.trim() || (kind === 'intro' ? 'Hello from me' : 'Recording'), seconds: res.seconds, lessonId: kind === 'intro' ? null : o.lessonId || null, trimStart: ts, trimEnd: te >= res.seconds ? null : te, intro: kind === 'intro' });
      await Promise.race([sent, new Promise(r => setTimeout(r, 1200))]); gone(); m.close(); const id = await sent; ui.toast(kind === 'intro' ? 'Your introduction video is on your page' : 'The recording is saved'); if (onsaved) onsaved(id, kind); }
    catch (er) { if (!f.isConnected) { ui.toast(ui.err(er), 'bad'); return; } btn.disabled = false; msg.textContent = ui.err(er); } };
};

/* ---------- Set-up ---------- */
const setup = (o = {}) => {
  if (cur) { ui.toast('You are already recording. Stop it first.'); return; }
  if (!supports()) { ui.modal('<h3>Recording is not available</h3><p>This browser cannot record. Try the latest Chrome, Edge or Firefox.</p><div class="row end"><button class="btn y mclose">OK</button></div>').el.querySelector('.mclose').onclick = () => ui.closeModal && ui.closeModal(); return; }
  const scr = canScreen(), m = ui.modal(`<h3>${ico('video')} Record a lesson</h3><form class="stackform recset">
    ${scr ? `<label class="check"><input type="checkbox" name="screen" checked> Share my screen, a window or a tab <small class="muted">(open the lab or slides you will teach with)</small></label>`
      : `<p class="note">${ico('shield')} This device cannot share its screen, so the camera and microphone will be recorded.</p>`}
    <label class="check"><input type="checkbox" name="mic" checked> Record my voice (microphone)</label>
    <label class="check"><input type="checkbox" name="camera" ${scr ? '' : 'checked disabled'}> Show my face in a corner of the picture</label>
    <p class="note">${ico('eye')} A red <b>Recording</b> sign stays on the page the whole time. You can pause, and stop at any time. About ${minutes()} minutes fit in one recording. Nothing is saved until you press Save.</p>
    <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">${ico('video')} Start recording</button></div><p class="formmsg" aria-live="polite"></p></form>`);
  const f = m.el.querySelector('.recset'), msg = f.querySelector('.formmsg'); f.querySelector('.c').onclick = () => m.close();
  f.onsubmit = async e => { e.preventDefault(); msg.textContent = 'Asking the browser…';
    try { cur = await begin({ screen: scr && f.screen.checked, camera: scr ? f.camera.checked : true, mic: f.mic.checked }); m.close(); ui.toast('Recording started. The red sign shows while it runs.'); cur.opts = o; if (o.onstart) o.onstart(); }
    catch (er) { cur = null; msg.textContent = /denied|NotAllowed|Permission/i.test(String(er && (er.name || er.message))) ? 'The browser was not allowed to record. Allow it, then try again.' : ui.err(er); } };
};

const stopNow = async () => { if (!cur) return; const o = cur.opts || {}, r = await cur.stop(); if (r) review(r, o, o.onsaved); };
document.addEventListener('click', e => { const b = e.target.closest && e.target.closest('#recsign button'); if (!b || !cur) return; if (b.classList.contains('recstop')) stopNow(); else if (cur.paused) cur.resume(); else cur.pause(); });
window.addEventListener('beforeunload', e => { if (cur) { e.preventDefault(); e.returnValue = ''; } });

STEM.recorder = { start: setup, active: () => !!cur, stop: stopNow, supports, canScreen };
})();
