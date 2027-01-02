/* Runs a program with many inputs, one after the other, in a closed worker, and says what it printed each time. Loaded by name.
   STEM.arenaRun({ lang, code, inputs, limit, closed, onStep, onStatus })  ->  [{ out, error, ms, slow }], one for each input
   STEM.arenaRun.stop()
   Python is Pyodide without extra libraries; JavaScript is the browser's own. Input is read line by line with input() or prompt(), and a
   question inside them is not printed, so that it cannot spoil the answer.
   closed: for a program somebody else wrote (the final check of a judge). It runs in a frame without the address of Supademy, so it can reach
   neither the log-in nor anything saved, and the frame may only talk to the place Python comes from. */
(() => {
const PYODIDE = 'https://cdn.jsdelivr.net/pyodide/v0.26.4/full/';
const HARNESS = String.raw`
import sys, io, json, builtins
class _Out(io.StringIO):
    n = 0
    def write(self, s):
        self.n += len(s)
        if self.n > 200000: raise RuntimeError('The program printed too much. Is there a loop that never ends?')
        return super().write(s)
def arena_run(code, text):
    lines = iter(text.split('\n'))
    def ask(prompt=''):
        try: return next(lines)
        except StopIteration: raise EOFError('The program asked for more input than there is.') from None
    old = (sys.stdout, sys.stdin, builtins.input); out = _Out(); err = None
    sys.stdout = out; sys.stdin = io.StringIO(text); builtins.input = ask
    try: exec(compile(code, 'main.py', 'exec'), {'__name__': '__main__'})
    except SystemExit: pass
    except BaseException as e:
        line = e.lineno if isinstance(e, SyntaxError) and e.filename == 'main.py' else None; tb = e.__traceback__
        while tb:
            if tb.tb_frame.f_code.co_filename == 'main.py': line = tb.tb_lineno
            tb = tb.tb_next
        err = type(e).__name__ + ': ' + (e.msg if isinstance(e, SyntaxError) else str(e)) + (f' (line {line})' if line else '')
    finally: sys.stdout, sys.stdin, builtins.input = old
    return json.dumps({'out': out.getvalue(), 'error': err})
`;
const PY_WORKER = `importScripts('${PYODIDE}pyodide.js'); let run;
(async () => { const py = await loadPyodide({ indexURL: '${PYODIDE}' }); py.runPython(${JSON.stringify(HARNESS)}); run = py.globals.get('arena_run'); postMessage({ ready: 1 }); })().catch(e => postMessage({ fatal: String(e && e.message || e) }));
onmessage = e => { const t = performance.now(); let r; try { r = JSON.parse(run(e.data.code, e.data.input)); } catch (x) { r = { out: '', error: String(x && x.message || x).split('\\n').slice(-2).join(' ') }; } postMessage({ done: { ...r, ms: Math.round(performance.now() - t) } }); };`;
const JS_WORKER = `
const show = v => { if (typeof v === 'string') return v; if (typeof v === 'bigint') return String(v); if (v instanceof Error) return v.name + ': ' + v.message; if (v === undefined || typeof v === 'function') return String(v);
  try { const s = JSON.stringify(v, (k, x) => typeof x === 'bigint' ? String(x) : x instanceof Map ? Object.fromEntries(x) : x instanceof Set ? [...x] : x); return s === undefined ? String(v) : s; } catch (e) { return String(v); } };
let out = [], n = 0, lines = [];
const say = (...a) => { const s = a.map(show).join(' '); n += s.length; if (n > 200000) throw new Error('The program printed too much. Is there a loop that never ends?'); out.push(s); };
console.log = console.info = console.debug = console.warn = console.error = say;
self.prompt = self.input = self.readline = () => { if (!lines.length) throw new Error('The program asked for more input than there is.'); return lines.shift(); };
self.alert = say;
const where = e => { const m = /<anonymous>:(\\d+):\\d+/.exec(e && e.stack || ''); return m && +m[1] > 2 ? ' (line ' + (m[1] - 2) + ')' : ''; };
postMessage({ ready: 1 });
onmessage = async e => { lines = e.data.input.split('\\n'); const t = performance.now(); let error = null;
  try { await new (Object.getPrototypeOf(async function () {}).constructor)(e.data.code)(); } catch (x) { error = (x && x.name ? x.name + ': ' + x.message : String(x)) + where(x); }
  postMessage({ done: { out: out.join('\\n'), error, ms: Math.round(performance.now() - t) } }); };`;

// The part that keeps the workers. It is also sent as text into the closed frame, so it must use nothing from outside.
const host = (post, W) => {
  let w = null, kind = '', stop = null;
  const end = () => { if (w) { w.terminate(); w = null; } };
  const make = lang => new Promise((ok, bad) => { end(); kind = lang; w = new Worker(URL.createObjectURL(new Blob([W[lang]], { type: 'text/javascript' })));
    w.onmessage = e => { if (e.data.ready) ok(); else if (e.data.fatal) bad(new Error(e.data.fatal)); }; w.onerror = e => { if (e.preventDefault) e.preventDefault(); bad(new Error(e.message || 'load')); }; });
  const one = (code, input, limit) => new Promise(ok => { let t = setTimeout(() => fin({ out: '', error: '', ms: limit, slow: true }, true), limit);
    const fin = (r, kill) => { clearTimeout(t); stop = null; if (kill) end(); ok(r); };
    stop = () => fin({ out: '', error: '', ms: 0, stopped: true }, true);
    w.onmessage = e => { if (e.data.done) fin(e.data.done, kind === 'javascript'); }; w.onerror = e => { if (e.preventDefault) e.preventDefault(); fin({ out: '', error: e.message || 'Error', ms: 0 }, true); }; w.postMessage({ code, input }); });
  let turn = 0;
  return { stop() { turn++; if (stop) stop(); else end(); },
    async run({ id, lang, code, inputs, limit }) { const my = ++turn; let slow = 0;
      try { for (let i = 0; i < inputs.length; i++) {
          if (my !== turn) return post({ id, over: 1, stopped: 1 });
          if (!w || kind !== lang) { if (lang === 'python') post({ id, status: 'load' }); await make(lang); if (my !== turn) { end(); return post({ id, over: 1, stopped: 1 }); } post({ id, status: 'run' }); }
          const r = slow > 1 ? { out: '', error: '', ms: limit, slow: true, skipped: true } : await one(code, String(inputs[i]), limit);      // two that take too long are enough to know
          if (r.stopped) return post({ id, over: 1, stopped: 1 }); if (r.slow) slow++; post({ id, step: i, result: r }); } post({ id, over: 1 }); }
      catch (e) { end(); post({ id, over: 1, failed: String(e && e.message || e) }); } } };
};
const WORKERS = { python: PY_WORKER, javascript: JS_WORKER };
let own = null, frame = null, waiting = {}, last = 0;
const got = m => { const j = waiting[m.id]; if (!j) return; if (m.status) return j.onStatus && j.onStatus(m.status); if (m.step !== undefined) { j.res[m.step] = m.result; return j.onStep && j.onStep(m.step, m.result); }
  delete waiting[m.id]; if (m.failed) j.bad(new Error(/import|network|load|fetch/i.test(m.failed) && j.lang === 'python' ? 'Python could not be downloaded. Check your internet connection and try again.' : m.failed)); else if (m.stopped) j.ok(null); else j.ok(j.res); };
const closedFrame = () => frame || (frame = new Promise(ok => { const f = document.createElement('iframe'); f.hidden = true; f.setAttribute('sandbox', 'allow-scripts'); f.title = 'Closed place for programs';
  const safe = s => s.replace(/<\//g, '<\\/');
  addEventListener('message', e => { if (e.source !== f.contentWindow || !e.data) return; if (e.data.open) ok(f); else got(e.data); });
  f.srcdoc = `<!doctype html><meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline' 'unsafe-eval' blob: https://cdn.jsdelivr.net; connect-src https://cdn.jsdelivr.net; worker-src blob:"><script>const H = (${safe(host.toString())})(m => parent.postMessage(m, '*'), ${safe(JSON.stringify(WORKERS))}); onmessage = e => { if (e.source !== parent) return; if (e.data.stop) H.stop(); else H.run(e.data); }; parent.postMessage({ open: 1 }, '*');<\/script>`;
  document.body.append(f); }));
STEM.arenaRun = ({ lang, code, inputs, limit = 5000, closed = false, onStep, onStatus }) => new Promise((ok, bad) => { const id = ++last; waiting[id] = { ok, bad, onStep, onStatus, lang, res: [] }; const job = { id, lang, code, inputs, limit };
  if (closed) closedFrame().then(f => f.contentWindow.postMessage(job, '*')); else { own = own || host(got, WORKERS); own.run(job); } });
STEM.arenaRun.stop = () => { if (own) own.stop(); if (frame) frame.then(f => f.contentWindow.postMessage({ stop: 1 }, '*')); };
// the same rule as arena_tidy() in the database
STEM.arenaTidy = s => String(s == null ? '' : s).replace(/\r/g, '').replace(/[ \t]+(\n|$)/g, '$1').replace(/\n+$/, '');
STEM.onLeave.push(() => STEM.arenaRun.stop());
})();
