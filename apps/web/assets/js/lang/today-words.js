/* The words of Today (space/today.js). First version: to be checked by native speakers. */
(() => {
const W = {
  "Today": ["ዛሬ", "Har’a", "Leo"],
  "A few small steps. When they are done, you are done.": ["ጥቂት ትናንሽ እርምጃዎች። ሲጨርሱ ተጠናቀቀ።", "Tarkaanfii xixiqqoo muraasa. Yoo xumurte, xumurteerta.", "Hatua chache ndogo. Zikiisha, umemaliza."],
  "All done.": ["ሁሉም ተጠናቀቀ።", "Hundi xumurameera.", "Yote yamekamilika."],
  "Done for today. See you tomorrow.": ["ለዛሬ ተጠናቀቀ። ነገ እንገናኛለን።", "Har’aaf xumurameera. Borus wal argina.", "Umemaliza kwa leo. Tuonane kesho."],
  "Due soon": ["በቅርቡ የሚደርስ", "Dhiyeenyatti kan gaʼu", "Inakaribia"],
  "Practice": ["ልምምድ", "Shaakala", "Mazoezi"],
  "A lab": ["ቤተ ሙከራ", "Laabii", "Maabara"],
  "A puzzle": ["እንቆቅልሽ", "Mammaaksa", "Fumbo"],
  "Done": ["ተጠናቀቀ", "Xumurame", "Imekamilika"],
  "Three questions to practise": ["ለልምምድ ሦስት ጥያቄዎች", "Gaaffilee shaakalaa sadii", "Maswali matatu ya mazoezi"],
  "Today's puzzle": ["የዛሬው እንቆቅልሽ", "Mammaaksa har’aa", "Fumbo la leo"],
  "What number comes next?": ["ቀጣዩ ቁጥር ምንድን ነው?", "Lakkoofsi itti aanu maali?", "Nambari inayofuata ni ipi?"],
  "Back to Today": ["ወደ ዛሬ ተመለስ", "Gara Har’aatti deebi’i", "Rudi kwenye Leo"],
  "Right!": ["ትክክል!", "Sirrii!", "Sahihi!"],
  "Not this time.": ["በዚህ ጊዜ አይደለም።", "Yeroo kanaaf miti.", "Si mara hii."],
  "Start": ["ጀምር", "Jalqabi", "Anza"]
};
['am', 'om', 'sw'].forEach((l, i) => { const d = STEM.i18n.dicts[l];
  if (d) for (const k in W) if (!Object.prototype.hasOwnProperty.call(d, k)) d[k] = W[k][i]; });
})();
