/* The words of /try (space/try.js). First version: to be checked by native speakers. */
(() => {
const W = {
  "Look around Supademy": ["ሱፓዴሚን ዙሪያውን ይመልከቱ", "Supademy naannoo ilaali", "Angalia Supademy"],
  "Pick who you want to be. You will see a sample school. It lives only in this browser, and nothing you do is kept.": ["መሆን የሚፈልጉትን ይምረጡ። የናሙና ትምህርት ቤት ያያሉ። በዚህ አሳሽ ውስጥ ብቻ ነው፤ የሚያደርጉት ምንም አይቀመጥም።", "Eenyu ta’uu akka barbaaddu filadhu. Mana barumsaa fakkeenyaa ni argita. Browser kana keessa qofa jiraata, waanti ati hojjettu tokkollee hin olkaa’amu.", "Chagua unataka kuwa nani. Utaona shule ya mfano. Iko kwenye kivinjari hiki tu, na hakuna unachofanya kinachohifadhiwa."],
  "Sample school, nothing is saved.": ["የናሙና ትምህርት ቤት፣ ምንም አይቀመጥም።", "Mana barumsaa fakkeenyaa, tokkollee hin olkaa’amu.", "Shule ya mfano, hakuna kinachohifadhiwa."],
  "Choose who you want to be.": ["መሆን የሚፈልጉትን ይምረጡ።", "Eenyu ta’uu akka barbaaddu filadhu.", "Chagua unataka kuwa nani."],
  "Next step": ["ቀጣዩ እርምጃ", "Tarkaanfii itti aanu", "Hatua inayofuata"],
  "The last step": ["የመጨረሻው እርምጃ", "Tarkaanfii dhumaa", "Hatua ya mwisho"],
  "Someone else": ["ሌላ ሰው", "Nama biraa", "Mtu mwingine"],
  "Make my own account": ["የራሴን መለያ ፍጠር", "Herrega ofiiko uumi", "Fungua akaunti yangu"],
  "Look around as a student": ["እንደ ተማሪ ዙሪያውን ይመልከቱ", "Akka barataatti naannoo ilaali", "Angalia kama mwanafunzi"],
  "Look around as a parent": ["እንደ ወላጅ ዙሪያውን ይመልከቱ", "Akka maatiitti naannoo ilaali", "Angalia kama mzazi"],
  "Look around as a teacher": ["እንደ አስተማሪ ዙሪያውን ይመልከቱ", "Akka barsiisaatti naannoo ilaali", "Angalia kama mwalimu"],
  "Look around as the head of a school": ["እንደ ትምህርት ቤት ኃላፊ ዙሪያውን ይመልከቱ", "Akka geggeessaa mana barumsaatti naannoo ilaali", "Angalia kama mkuu wa shule"],
  "Look around as a tutor": ["እንደ ሞግዚት ዙሪያውን ይመልከቱ", "Akka barsiisaa dhuunfaatti naannoo ilaali", "Angalia kama mkufunzi"]
};
['am', 'om', 'sw'].forEach((l, i) => { const d = STEM.i18n.dicts[l];
  if (d) for (const k in W) if (!Object.prototype.hasOwnProperty.call(d, k)) d[k] = W[k][i]; });
})();
