/* The AI of the sample site: saved examples of answers, in the same shape as netlify/functions/tutor.mjs gives them. Never loaded on the live site.
   Every answer is short and says what it is about, so the pages can be tried and tested without an AI key. */
(() => {
const last = b => { const m = (b.messages || []).filter(x => x.role === 'user').pop(); return String((m && m.content) || '').slice(0, 300); };
const SOLVE = {
  hint: 'Given: a distance of **120 km** and a time of **2 hours**. Asked: the speed.\nHint: how far does the car go in **one** hour?',
  method: '1. Speed tells how far something goes in one hour.\n2. Use speed = distance ÷ time.\n3. First step: write 120 km ÷ 2 h.\nNow finish it and write what you get, with the unit.',
  answer: 'You chose the right formula. Check the unit in your last line.\n1. speed = distance ÷ time\n2. speed = 120 km ÷ 2 h\n**Speed = 60 km/h**\nTry this one: a bus goes 150 km in 3 hours. What is its speed?'
};
const QUIZ = [{ question: 'What does speed tell us?', options: ['How far something goes in a time', 'How heavy something is', 'How hot something is', 'How long a road is'], answer: 0, why: 'Speed is distance divided by time.' },
  { question: 'A boat goes 30 km in 3 hours. What is its speed?', options: ['90 km/h', '10 km/h', '27 km/h', '33 km/h'], answer: 1, why: '30 km ÷ 3 h = 10 km/h.' }];
const QUESTIONS = [...QUIZ.map(q => ({ kind: 'choice', question: q.question, options: q.options, answer: q.answer, points: 1, explanation: q.why })),
  { kind: 'number', question: 'A train goes 180 km in 2 hours. What is its speed?', points: 2, explanation: '180 km ÷ 2 h = 90 km/h.', spec: { value: '90', margin: '0', unit: 'km/h', units: ['kmh'] } },
  { kind: 'short', question: 'Why does a car use more fuel in a town than on an open road?', points: 2, explanation: '', spec: { model: 'It stops and starts often, and every start needs energy.', accept: [] }, unsure: 'This depends on the car and its speed.' },
  { kind: 'order', question: 'Put in order, the slowest first', points: 3, explanation: 'Walking is about 5 km/h, a bicycle 15, a bus 60 and a plane 800.', spec: { items: ['Walking', 'Bicycle', 'Bus', 'Plane'] } },
  { kind: 'match', question: 'Match the quantity with its unit', points: 3, explanation: '', spec: { pairs: [['Distance', 'km'], ['Time', 'h'], ['Speed', 'km/h']], extra: ['kg'] } },
  { kind: 'label', question: 'Name the numbered parts', points: 2, explanation: '', spec: { picture: 'A bicycle from the side', points: [{ label: 'Wheel' }, { label: 'Pedal' }], extra: [] } },
  { kind: 'code', question: 'Write speed(d, t), which gives the distance divided by the time', points: 5, explanation: '', spec: { language: 'python', starter: 'def speed(d, t):\n    pass', tests: 'assert speed(120, 2) == 60, "120 km in 2 h"', solution: 'def speed(d, t):\n    return d / t' } }];
STEM.sampleParts = STEM.sampleParts || {};
// the course maker: each step in the shape of the real answers; the lab is one that exists
const IDEAS = ['What it is', 'How to measure it', 'Why it changes', 'Where we meet it', 'Solving problems', 'Looking back', 'Going further', 'Your own question'];
STEM.sampleParts.course = b => {
  const topic = String(b.topic || 'Your notes').slice(0, 80), l = b.lesson || {};
  if (b.do === 'read') return { text: 'Speed tells how far something goes in one hour.\nspeed = distance ÷ time' };
  if (b.do === 'plan') return { title: topic, about: `A short course about ${topic}.`, lessons: IDEAS.slice(0, b.lessons || 6).map(x => ({ title: x, goal: 'After this lesson you can explain it in your own words.' })) };
  if (b.do === 'ask') return { questions: QUESTIONS.filter(q => ['choice', 'number', 'short', 'order', 'match'].includes(q.kind)).slice(0, 5).map(q => JSON.parse(JSON.stringify(q))) };
  if (b.do === 'part') return { value: { easier: 'In easy words: ', shorter: 'In short: ', another: 'Another example: ', translate: '[' + b.lang_ui + '] ' }[b.how] + b.value };
  const lab = (b.labs || [])[0];
  return { goal: 'After this lesson you can explain it in your own words.', text: `**${l.title}.** This is a saved example of a lesson text. On the live site the AI writes it about “${topic}”.`, example: 'A car goes 120 km in 2 hours.\n1. speed = distance ÷ time\n2. 120 ÷ 2 = 60\nThe speed is 60 km/h.', lab: lab ? { id: lab[0], steps: 'Change one thing at a time and write down what you see.', why: 'You see it happen.' } : null, task: { title: 'Measure it', body: 'Walk 20 steps and count the seconds. Work out your speed in steps per second.' }, unsure: [{ part: 'text', what: 'Check the numbers for your country.' }] };
};
STEM.sampleAI = async body => {
  const own = STEM.sampleParts[body.mode]; if (own) return own(body);
  if (body.mode === 'studio' && body.tool === 'solve') return { reply: SOLVE[body.step] || SOLVE.hint, step: SOLVE[body.step] ? body.step : 'hint' };
  if (body.mode === 'studio' && body.tool === 'flashcards') return { cards: [{ front: 'Speed', back: 'Distance divided by time' }, { front: 'Unit of speed', back: 'Kilometres per hour or metres per second' }] };
  if (body.mode === 'studio' && body.tool === 'quiz') return { questions: QUIZ };
  if (body.mode === 'questions') { const pool = QUESTIONS.filter(q => !body.kinds || body.kinds.includes(q.kind)); return { questions: (pool.length ? pool : QUESTIONS).slice(0, body.count || 6).map(q => JSON.parse(JSON.stringify(q))) }; }
  return { reply: 'This is a saved example, not a real answer. On the live site the AI answers: “' + last(body).replace(/[*`]/g, '') + '”' };
};
})();
