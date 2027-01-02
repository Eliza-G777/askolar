/* The words of the progress report page (space/report.js). First version: to be checked by native speakers. */
(() => {
const W = {
  "Progress report": ["የእድገት ሪፖርት", "Gabaasa guddina", "Ripoti ya maendeleo"],
  "Labs worked on": ["የተሠሩ ቤተ ሙከራዎች", "Laabii hojjetaman", "Maabara zilizofanyiwa kazi"],
  "Minutes in labs": ["በቤተ ሙከራ ውስጥ ደቂቃዎች", "Daqiiqaa laabii keessa", "Dakika maabarani"],
  "Exam average": ["የፈተና አማካይ", "Giddugaleessa qormaataa", "Wastani wa mitihani"],
  "Days at school": ["በትምህርት ቤት የቆዩ ቀናት", "Guyyaa mana barumsaa", "Siku shuleni"],
  "Subjects": ["ትምህርቶች", "Gosoota barnootaa", "Masomo"],
  "Subject": ["ትምህርት", "Barnoota", "Somo"],
  "Labs with saved work": ["ሥራ የተቀመጠባቸው ቤተ ሙከራዎች", "Laabii hojiin itti olkaa’ame", "Maabara zenye kazi iliyohifadhiwa"],
  "Progress": ["እድገት", "Guddina", "Maendeleo"],
  "Finished": ["የተጠናቀቀ", "Xumurame", "Imekamilika"],
  "Marks": ["ውጤቶች", "Qabxii", "Alama"],
  "Work": ["ሥራ", "Hojii", "Kazi"],
  "Mark": ["ውጤት", "Qabxii", "Alama"],
  "Date": ["ቀን", "Guyyaa", "Tarehe"],
  "Hand-in": ["የገባ ሥራ", "Hojii galfame", "Kazi iliyowasilishwa"],
  "What comes next": ["ቀጥሎ ምን ይመጣል", "Kan itti aanu", "Kinachofuata"],
  "Open a lab and start.": ["ቤተ ሙከራ ከፍተው ይጀምሩ።", "Laabii bani, jalqabi.", "Fungua maabara na uanze."],
  "Print or save as PDF": ["አትም ወይም እንደ PDF አስቀምጥ", "Maxxansi yookaan PDF godhii olkaa’i", "Chapisha au hifadhi kama PDF"],
  "Copy the link": ["አገናኙን ቅዳ", "Liinkii waraabi", "Nakili kiungo"],
  "From": ["ከ", "Irraa", "Kuanzia"], "To": ["እስከ", "Hanga", "Hadi"],
  "Week": ["ሳምንት", "Torban", "Wiki"], "Month": ["ወር", "Ji’a", "Mwezi"], "Three months": ["ሦስት ወር", "Ji’a sadii", "Miezi mitatu"],
  "Save the line": ["መስመሩን አስቀምጥ", "Sarara olkaa’i", "Hifadhi mstari"],
  "This report is private. It opens for the student, their linked parent, their class teacher and their tutor, and for nobody else.": ["ይህ ሪፖርት የግል ነው። ለተማሪው፣ ለተገናኘው ወላጅ፣ ለክፍል አስተማሪው እና ለሞግዚቱ ብቻ ይከፈታል።", "Gabaasni kun dhuunfaadha. Barataa, maatii walitti hidhame, barsiisaa daree fi barsiisaa dhuunfaa isaaf qofa banama.", "Ripoti hii ni ya faragha. Inafunguka kwa mwanafunzi, mzazi aliyeunganishwa, mwalimu wa darasa na mkufunzi wake tu."]
};
['am', 'om', 'sw'].forEach((l, i) => { const d = STEM.i18n.dicts[l];
  if (d) for (const k in W) if (!Object.prototype.hasOwnProperty.call(d, k)) d[k] = W[k][i]; });
})();
