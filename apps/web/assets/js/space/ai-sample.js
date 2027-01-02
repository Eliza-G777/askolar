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
STEM.sampleParts = STEM.sampleParts || {};
STEM.sampleAI = async body => {
  const own = STEM.sampleParts[body.mode]; if (own) return own(body);
  if (body.mode === 'studio' && body.tool === 'solve') return { reply: SOLVE[body.step] || SOLVE.hint, step: SOLVE[body.step] ? body.step : 'hint' };
  if (body.mode === 'studio' && body.tool === 'flashcards') return { cards: [{ front: 'Speed', back: 'Distance divided by time' }, { front: 'Unit of speed', back: 'Kilometres per hour or metres per second' }] };
  if (body.mode === 'studio' && body.tool === 'quiz') return { questions: QUIZ };
  if (body.mode === 'questions') return { questions: QUIZ.map(q => ({ question: q.question, options: q.options, answer: q.answer, points: 1, explanation: q.why })) };
  return { reply: 'This is a saved example, not a real answer. On the live site the AI answers: “' + last(body).replace(/[*`]/g, '') + '”' };
};
})();
