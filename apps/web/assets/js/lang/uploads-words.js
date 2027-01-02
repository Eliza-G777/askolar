/* The words of space/uploads.js (files on their way) and of the places that send files, in Amharic, Afaan Oromoo and Swahili.
   Loaded by name with the first file, only for these languages. First version: please have a native speaker check every line. */
(() => {
const W = {
  "Files on their way": ["በመላክ ላይ ያሉ ፋይሎች", "Faayiloota ergamaa jiran", "Faili zinazotumwa"],
  "All files are saved": ["ሁሉም ፋይሎች ተቀምጠዋል", "Faayiloonni hundi olkaa'amaniiru", "Faili zote zimehifadhiwa"],
  "Uploads paused": ["መላኩ ቆሟል", "Erguun dhaabbateera", "Kutuma kumesitishwa"],
  "Paused": ["ቆሟል", "Dhaabbateera", "Imesitishwa"],
  "Waiting": ["በመጠበቅ ላይ", "Eegaa jira", "Inasubiri"],
  "Waiting for the internet": ["ኢንተርኔት በመጠበቅ ላይ", "Interneetii eegaa jira", "Inasubiri intaneti"],
  "Finishing…": ["በማጠናቀቅ ላይ…", "Xumuraa jira…", "Inamalizia…"],
  "Saved": ["ተቀምጧል", "Olkaa'ameera", "Imehifadhiwa"],
  "Did not go up": ["አልተላከም", "Hin ergamne", "Haikutumwa"],
  "Pause": ["አቁም", "Dhaabi", "Sitisha"],
  "Go on": ["ቀጥል", "Itti fufi", "Endelea"],
  "Try again": ["እንደገና ሞክር", "Irra deebi'ii yaali", "Jaribu tena"],
  "Stop this upload": ["ይህን መላክ አቋርጥ", "Erguu kana dhaabi", "Acha kutuma faili hii"],
  "Take away from this list": ["ከዝርዝሩ አስወግድ", "Tarree kana keessaa baasi", "Ondoa kwenye orodha"],
  "Stop this upload? The file will not be added.": ["ይህን መላክ ያቋርጡ? ፋይሉ አይጨመርም።", "Erguu kana dhaabdaa? Faayilichi hin dabalamu.", "Uache kutuma? Faili haitaongezwa."],
  "Stop it": ["አቋርጥ", "Dhaabi", "Acha"],
  "The internet is needed to begin. Try again.": ["ለመጀመር ኢንተርኔት ያስፈልጋል። እንደገና ይሞክሩ።", "Jalqabuuf interneetiin barbaachisaadha. Irra deebi'ii yaali.", "Intaneti inahitajika kuanza. Jaribu tena."],
  "The connection was lost too often. Try again.": ["ግንኙነቱ በተደጋጋሚ ተቋርጧል። እንደገና ይሞክሩ።", "Walqunnamtiin yeroo baay'ee addaan cite. Irra deebi'ii yaali.", "Muunganisho ulikatika mara nyingi. Jaribu tena."],
  "This file is no longer on this device. Choose it again.": ["ይህ ፋይል በዚህ መሣሪያ ላይ የለም። እንደገና ይምረጡት።", "Faayilichi meeshaa kana irra hin jiru. Irra deebi'ii filadhu.", "Faili hii haipo tena kwenye kifaa hiki. Ichague tena."],
  "This file is empty.": ["ይህ ፋይል ባዶ ነው።", "Faayilichi duwwaadha.", "Faili hii ni tupu."],
  "This kind of file cannot be added here.": ["ይህ ዓይነት ፋይል እዚህ መጨመር አይቻልም።", "Gosti faayilaa kun as keessatti dabalamuu hin danda'u.", "Aina hii ya faili haiwezi kuongezwa hapa."],
  "This picture is too large.": ["ይህ ሥዕል በጣም ትልቅ ነው።", "Suuraan kun baay'ee guddaadha.", "Picha hii ni kubwa mno."],
  "This photo could not be opened. Choose a JPG or PNG picture.": ["ይህ ፎቶ ሊከፈት አልቻለም። JPG ወይም PNG ሥዕል ይምረጡ።", "Suuraan kun banamuu hin dandeenye. Suuraa JPG yookaan PNG filadhu.", "Picha hii haikufunguka. Chagua picha ya JPG au PNG."],
  "You may not add this file here.": ["ይህን ፋይል እዚህ መጨመር አይችሉም።", "Faayila kana as keessatti dabaluu hin dandeessu.", "Huruhusiwi kuongeza faili hii hapa."],
  "Files cannot be kept here yet. The site needs its latest database update.": ["ፋይሎችን እዚህ ማስቀመጥ ገና አይቻልም። ጣቢያው የቅርብ ጊዜውን የመረጃ ቋት ማሻሻያ ይፈልጋል።", "Faayiloonni amma as olkaa'amuu hin danda'an. Marsariitiin haaromsa kuusaa deetaa isa dhumaa barbaada.", "Faili haziwezi kuhifadhiwa hapa bado. Tovuti inahitaji sasisho jipya la hifadhidata."],
  "The server does not take a file this large. Make it smaller, or put a video on YouTube and paste its link.": ["አገልጋዩ ይህን ያህል ትልቅ ፋይል አይቀበልም። ያሳንሱት፣ ወይም ቪዲዮውን YouTube ላይ አድርገው አገናኙን ይለጥፉ።", "Sarvarri faayila guddaa akkanaa hin fudhatu. Xiqqeessi, yookaan viidiyoo YouTube irra kaa'ii geessituu isaa maxxansi.", "Seva haipokei faili kubwa hivi. Ipunguze, au weka video YouTube na ubandike kiungo chake."],
  "(up to four; they are made smaller by themselves)": ["(እስከ አራት፤ በራሳቸው ይታነሳሉ)", "(hanga afur; ofumaan xiqqaatu)", "(hadi nne; zinapunguzwa zenyewe)"],
  "Submitted. Your photos are still uploading: keep Supademy open until they are saved.": ["ገብቷል። ፎቶዎችዎ ገና በመላክ ላይ ናቸው፤ እስኪቀመጡ ድረስ Supademyን ክፍት ያድርጉ።", "Galfameera. Suuraawwan kee ammayyuu ergamaa jiru: hanga olkaa'amanitti Supademy banaa godhi.", "Imewasilishwa. Picha zako bado zinatumwa: acha Supademy wazi hadi zihifadhiwe."],
  "This photo is still on its way, or it could not be loaded.": ["ይህ ፎቶ ገና በመንገድ ላይ ነው፣ ወይም ሊጫን አልቻለም።", "Suuraan kun ammayyuu karaarra jira, yookaan fe'amuu hin dandeenye.", "Picha hii bado iko njiani, au haikuweza kupakiwa."],
  "You can go on working. The PDF is saved by itself when it has arrived.": ["ሥራዎን መቀጠል ይችላሉ። PDFው ሲደርስ በራሱ ይቀመጣል።", "Hojii kee itti fufuu dandeessa. PDF yeroo gahu ofumaan olkaa'ama.", "Unaweza kuendelea na kazi. PDF itahifadhiwa yenyewe ikifika."],
  "Keep a copy on this computer": ["ቅጂውን በዚህ ኮምፒውተር ላይ አስቀምጥ", "Garagalcha kompiitara kana irratti olkaa'i", "Weka nakala kwenye kompyuta hii"],
  "The recording is as large as a file may be, so it was stopped.": ["ቀረጻው የሚፈቀደው ትልቁ መጠን ላይ ስለደረሰ ቆሟል።", "Waraabbiin hamma guddaa heyyamame waan gaheef dhaabbate.", "Rekodi imefikia ukubwa wa mwisho unaoruhusiwa, kwa hiyo ilisimamishwa."],
};
const P = [
  [/^(\d+) files? uploading$/, "$1 ፋይሎች በመላክ ላይ", "Faayiloota $1 ergaa jira", "Faili $1 zinatumwa"],
  [/^(\d+) files? (?:is|are) still uploading$/, "$1 ፋይሎች ገና በመላክ ላይ ናቸው", "Faayiloonni $1 ammayyuu ergamaa jiru", "Faili $1 bado zinatumwa"],
  [/^(\d+) files? did not go up$/, "$1 ፋይሎች አልተላኩም", "Faayiloonni $1 hin ergamne", "Faili $1 hazikutumwa"],
  [/^([\d.]+ [KM]B) of ([\d.]+ [KM]B)$/, "$1 ከ$2", "$1 / $2", "$1 kati ya $2"],
  [/^Saved, ([\d.]+ [KM]B) made ([\d.]+ [KM]B)$/, "ተቀምጧል፤ ከ$1 ወደ $2 ቀንሷል", "Olkaa'ameera; $1 irraa gara $2 xiqqaateera", "Imehifadhiwa; kutoka $1 hadi $2"],
  [/^This file is ([\d.]+ [KM]B)\. The largest is (\d+) MB\.$/, "ይህ ፋይል $1 ነው። ትልቁ የሚፈቀደው $2 MB ነው።", "Faayilichi $1. Inni guddaan $2 MB.", "Faili hii ni $1. Kubwa zaidi ni $2 MB."],
  [/^This file is ([\d.]+ [KM]B)\. The largest is (\d+) MB\. Put a longer video on YouTube and paste its link\.$/, "ይህ ፋይል $1 ነው። ትልቁ የሚፈቀደው $2 MB ነው። ረዘም ያለ ቪዲዮ YouTube ላይ አድርገው አገናኙን ይለጥፉ።", "Faayilichi $1. Inni guddaan $2 MB. Viidiyoo dheeraa YouTube irra kaa'ii geessituu isaa maxxansi.", "Faili hii ni $1. Kubwa zaidi ni $2 MB. Weka video ndefu YouTube na ubandike kiungo chake."],
  [/^That file is over (\d+) MB\. Record a shorter lesson, or put it on YouTube and paste its link\.$/, "ያ ፋይል ከ$1 MB በላይ ነው። አጠር ያለ ትምህርት ይቅረጹ፣ ወይም YouTube ላይ አድርገው አገናኙን ይለጥፉ።", "Faayilichi $1 MB ol. Barnoota gabaabaa waraabi, yookaan YouTube irra kaa'ii geessituu isaa maxxansi.", "Faili hiyo inazidi $1 MB. Rekodi somo fupi zaidi, au liweke YouTube na ubandike kiungo chake."],
  [/^Files up to (\d+) MB\. For a longer video, paste a YouTube link in the lecture\.$/, "ፋይሎች እስከ $1 MB። ለረዥም ቪዲዮ በትምህርቱ ውስጥ የYouTube አገናኝ ይለጥፉ።", "Faayiloota hanga $1 MB. Viidiyoo dheeraaf, geessituu YouTube barnooticha keessatti maxxansi.", "Faili hadi $1 MB. Kwa video ndefu, bandika kiungo cha YouTube kwenye somo."],
  [/^About (\d+) minutes fit in one recording\. Nothing is saved until you press Save\.$/, "በአንድ ቀረጻ ውስጥ ወደ $1 ደቂቃ ይገባል። አስቀምጥ እስኪጫኑ ድረስ ምንም አይቀመጥም።", "Waraabbii tokko keessa daqiiqaa $1 ta'utu seena. Hanga Olkaa'i tuqxutti homtuu hin olkaa'amu.", "Takriban dakika $1 zinatosha katika rekodi moja. Hakuna kinachohifadhiwa hadi ubonyeze Hifadhi."],
];
['am', 'om', 'sw'].forEach((l, i) => { const d = STEM.i18n.dicts[l], key = l.toUpperCase() + '_PATTERNS';
  if (d) for (const k in W) if (!Object.prototype.hasOwnProperty.call(d, k)) d[k] = W[k][i];
  STEM[key] = (STEM[key] || []).concat(P.map(p => [p[0], p[i + 1]])); });
if (STEM.i18n.lang !== 'en') STEM.i18n.refresh();
})();
