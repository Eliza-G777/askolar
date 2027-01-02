/* The words of the certificate pages (space/certificates.js) in Amharic, Afaan Oromoo and Swahili. Loaded by name. First version: to be checked by native speakers. */
(() => {
const W = {
  "Earn certificates by working in labs, finishing courses and taking part.": ["በቤተ ሙከራ ውስጥ በመሥራት፣ ኮርሶችን በመጨረስና በመሳተፍ ሰርተፊኬት ያግኙ።", "Laabii keessatti hojjechuudhaan, koorsii xumuruudhaan fi hirmaachuudhaan ragaa argadhu.", "Pata vyeti kwa kufanya kazi maabarani, kumaliza kozi na kushiriki."],
  "Work in ten labs of the subject (all of them when it has fewer)": ["በትምህርቱ ውስጥ በአሥር ቤተ ሙከራዎች ይሥሩ (ከአሥር ካነሱ ሁሉንም)", "Laabii kurnan keessatti hojjedhu (yoo kurnaa gadi ta’e hunda)", "Fanya kazi katika maabara kumi za somo (zote ikiwa ni chache)"],
  "Finish ten labs of the subject and pass at least one exam in it": ["አሥር ቤተ ሙከራዎችን ጨርሰው ቢያንስ አንድ ፈተና ይለፉ", "Laabii kurnan xumuri, qormaata yoo xiqqaate tokko darbi", "Maliza maabara kumi za somo na ufaulu angalau mtihani mmoja"],
  "Ready to collect": ["ለመውሰድ ዝግጁ", "Fudhachuuf qophaa’e", "Tayari kuchukuliwa"],
  "Published project": ["የታተመ ፕሮጀክት", "Pirojektii maxxanfame", "Mradi uliochapishwa"],
  "Get the certificate": ["ሰርተፊኬቱን ያግኙ", "Ragaa argadhu", "Pata cheti"],
  "Labs with saved work": ["ሥራ የተቀመጠባቸው ቤተ ሙከራዎች", "Laabii hojiin itti olkaa’ame", "Maabara zenye kazi iliyohifadhiwa"],
  "Labs finished": ["የተጠናቀቁ ቤተ ሙከራዎች", "Laabii xumuraman", "Maabara zilizokamilika"],
  "Exams passed": ["የተላለፉ ፈተናዎች", "Qormaata darban", "Mitihani iliyofaulu"],
  "Not yet": ["ገና አይደለም", "Ammaaf hin ta’ne", "Bado"],
  "Print or save as PDF": ["አትም ወይም እንደ PDF አስቀምጥ", "Maxxansi yookaan PDF godhii olkaa’i", "Chapisha au hifadhi kama PDF"],
  "Share a picture": ["ምስል አጋራ", "Suuraa qoodi", "Shiriki picha"],
  "Copy the link": ["አገናኙን ቅዳ", "Liinkii waraabi", "Nakili kiungo"],
  "Back": ["ተመለስ", "Duubatti", "Rudi"],
  "The picture to share has your first name only.": ["ለማጋራት የሚዘጋጀው ምስል የመጀመሪያ ስምዎን ብቻ ይይዛል።", "Suuraan qoodamu maqaa jalqabaa kee qofa qaba.", "Picha ya kushiriki ina jina lako la kwanza tu."],
  "Certificate of achievement": ["የስኬት ሰርተፊኬት", "Ragaa milkaa’inaa", "Cheti cha mafanikio"],
  "Competition certificate": ["የውድድር ሰርተፊኬት", "Ragaa dorgommii", "Cheti cha mashindano"],
  "Course certificate": ["የኮርስ ሰርተፊኬት", "Ragaa koorsii", "Cheti cha kozi"],
  "Project certificate": ["የፕሮጀክት ሰርተፊኬት", "Ragaa pirojektii", "Cheti cha mradi"],
  "This is to say that": ["ይህ የሚያረጋግጠው", "Kun ragaa kan ta’e", "Hiki kinathibitisha kwamba"],
  "For finishing every lesson of the course.": ["የኮርሱን እያንዳንዱን ትምህርት በመጨረስ።", "Barnoota koorsii hunda xumuruuf.", "Kwa kumaliza kila somo la kozi."],
  "For making a project and publishing it.": ["ፕሮጀክት ሠርቶ በማሳተም።", "Pirojektii hojjetee maxxansuuf.", "Kwa kutengeneza mradi na kuuchapisha."],
  "Date": ["ቀን", "Guyyaa", "Tarehe"],
  "Signed by the teacher": ["በአስተማሪው የተፈረመ", "Barsiisaan mallattoo kaa’e", "Imesainiwa na mwalimu"],
  "Valid certificate": ["ትክክለኛ ሰርተፊኬት", "Ragaa sirrii", "Cheti halali"],
  "Try the lab behind it": ["ከጀርባው ያለውን ቤተ ሙከራ ይሞክሩ", "Laabii isa duubaa yaali", "Jaribu maabara iliyo nyuma yake"],
  "Course finished": ["ኮርስ ተጠናቀቀ", "Koorsiin xumurameera", "Kozi imekamilika"],
  "The picture is saved": ["ምስሉ ተቀምጧል", "Suuraan olkaa’ameera", "Picha imehifadhiwa"],
  "Every Supademy certificate has a code. Enter it to see that it is real and what it was for.": ["እያንዳንዱ የሱፓዴሚ ሰርተፊኬት ኮድ አለው። እውነተኛ መሆኑንና ለምን እንደተሰጠ ለማየት ያስገቡት።", "Ragaan Supademy hundi koodii qaba. Dhugaa ta’uu isaa fi maaliif akka kennamee ilaaluuf galchi.", "Kila cheti cha Supademy kina msimbo. Uweke uone kwamba ni halisi na kilikuwa cha nini."]
};
['am', 'om', 'sw'].forEach((l, i) => { const d = STEM.i18n.dicts[l];
  if (d) for (const k in W) if (!Object.prototype.hasOwnProperty.call(d, k)) d[k] = W[k][i]; });
})();
