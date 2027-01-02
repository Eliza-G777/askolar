/* The words of the teaching pages (AI studio, question kinds, the AI course maker, favourites, briefs, reports, live class) in Amharic, Afaan Oromoo and Swahili.
   Loaded by name, only for these languages; the site's own lists come first. First version: please have a native speaker check every line. */
(() => {
const W = {
  "Step-by-step helper": ["ደረጃ በደረጃ አጋዥ", "Gargaaraa tarkaanfii tarkaanfiin", "Msaidizi wa hatua kwa hatua"],
  "A hint first, then the method. The answer comes after your own try.": ["መጀመሪያ ፍንጭ፣ ከዚያ ዘዴው። መልሱ የሚመጣው እርስዎ ከሞከሩ በኋላ ነው።", "Jalqaba akeeka, itti aansee mala. Deebiin kan dhufu erga ati yaaltee booda.", "Kwanza kidokezo, kisha njia. Jibu linakuja baada ya wewe kujaribu."],
  "Between English and your language, with the key words.": ["በእንግሊዝኛና በቋንቋዎ መካከል፣ ከዋና ዋና ቃላት ጋር።", "Afaan Ingiliffaa fi afaan kee gidduutti, jechoota ijoo waliin.", "Kati ya Kiingereza na lugha yako, pamoja na maneno muhimu."],
  "Text to translate…": ["የሚተረጎም ጽሑፍ…", "Barreeffama hiikamu…", "Maandishi ya kutafsiri…"],
  "Language": ["ቋንቋ", "Afaan", "Lugha"],
  "Show me the method": ["ዘዴውን አሳየኝ", "Mala isaa na agarsiisi", "Nionyeshe njia"],
  "My own try": ["የራሴ ሙከራ", "Yaalii koo", "Jaribio langu"],
  "Write what you did and what you got. It may be wrong.": ["ያደረጉትንና ያገኙትን ይጻፉ። ስህተት ቢሆንም ችግር የለም።", "Waan hojjettee fi waan argatte barreessi. Dogoggora ta'uu danda'a.", "Andika ulichofanya na ulichopata. Huenda si sahihi."],
  "Check my try and show the answer": ["ሙከራዬን አርምና መልሱን አሳይ", "Yaalii koo ilaaliitii deebii agarsiisi", "Kagua jaribio langu na uonyeshe jibu"],
  "Write your own try first. Then the answer is shown.": ["መጀመሪያ የራስዎን ሙከራ ይጻፉ። ከዚያ መልሱ ይታያል።", "Jalqaba yaalii kee barreessi. Achiin booda deebiin ni mul'ata.", "Andika jaribio lako kwanza. Kisha jibu litaonyeshwa."],
  "The AI is switched off at the moment": ["AI ለጊዜው ጠፍቷል", "AI'n yeroof dhaamsameera", "AI imezimwa kwa sasa"],
  "Sample answers:": ["የናሙና መልሶች፦", "Deebii fakkeenyaa:", "Majibu ya mfano:"],
  "here the AI gives saved examples. On the live site it really answers.": ["እዚህ AI የተቀመጡ ምሳሌዎችን ይሰጣል። በዋናው ድረ-ገጽ ላይ በእውነት ይመልሳል።", "asitti AI'n fakkeenya olkaa'ame kenna. Marsariitii dhugaa irratti ni deebisa.", "hapa AI inatoa mifano iliyohifadhiwa. Kwenye tovuti halisi inajibu kweli."],
  "AI can make mistakes. Check important facts with your teacher. Never write names or private things here. Each request counts towards your daily AI limit.": ["AI ሊሳሳት ይችላል። አስፈላጊ እውነታዎችን ከአስተማሪዎ ጋር ያረጋግጡ። ስም ወይም የግል ነገር እዚህ አይጻፉ። እያንዳንዱ ጥያቄ ከቀኑ የAI ገደብዎ ይቆጠራል።", "AI'n dogoggoruu danda'a. Dhugaa barbaachisaa barsiisaa kee waliin mirkaneessi. Maqaa yookaan waan dhuunfaa as hin barreessin. Gaaffiin hundi daangaa AI guyyaa kee keessaa lakkaa'ama.", "AI inaweza kukosea. Hakikisha mambo muhimu na mwalimu wako. Usiandike majina au mambo ya siri hapa. Kila ombi linahesabiwa kwenye kikomo chako cha AI cha siku."],
  "Open the call in its own window": ["ጥሪውን በራሱ መስኮት ክፈት", "Waamicha foddaa mataa isaatti bani", "Fungua simu katika dirisha lake"],
  "Open the call, sound only": ["ጥሪውን በድምፅ ብቻ ክፈት", "Waamicha sagalee qofaan bani", "Fungua simu kwa sauti tu"],
  "The call opens in its own window.": ["ጥሪው በራሱ መስኮት ይከፈታል።", "Waamichi foddaa mataa isaatti banama.", "Simu inafunguka katika dirisha lake."],
  "The lab, the whiteboard and the questions stay on this page. Keep both open.": ["ላቡ፣ ነጭ ሰሌዳውና ጥያቄዎቹ በዚህ ገጽ ላይ ይቆያሉ። ሁለቱንም ክፍት አድርገው ይያዙ።", "Laabiin, gabateen adiin fi gaaffiileen fuula kana irra turu. Lachuu banaa godhi.", "Maabara, ubao mweupe na maswali vinabaki kwenye ukurasa huu. Acha vyote viwili wazi."],
  "Why is the call not on this page?": ["ጥሪው በዚህ ገጽ ላይ ያልሆነው ለምንድን ነው?", "Waamichi maaliif fuula kana irra hin jirre?", "Kwa nini simu haipo kwenye ukurasa huu?"],
  "Supademy uses a free public video server at the moment. That server stops calls that are shown inside another site. In its own window the call keeps going. The Supademy team can connect its own video server; then the call stands here.": ["ሱፓዴሚ አሁን ነጻ የሕዝብ የቪዲዮ አገልጋይ ይጠቀማል። ያ አገልጋይ በሌላ ድረ-ገጽ ውስጥ የሚታዩ ጥሪዎችን ያቋርጣል። በራሱ መስኮት ግን ጥሪው ይቀጥላል። የሱፓዴሚ ቡድን የራሱን የቪዲዮ አገልጋይ ማገናኘት ይችላል፤ ያኔ ጥሪው እዚህ ይሆናል።", "Supademy yeroo ammaa tajaajilaa viidiyoo uummataa bilisaa fayyadama. Tajaajilaan sun waamicha marsariitii biraa keessatti mul'atu addaan kuta. Foddaa mataa isaatti garuu waamichi itti fufa. Gareen Supademy tajaajilaa viidiyoo mataa isaa walqabsiisuu danda'a; yeroo sana waamichi as ta'a.", "Supademy inatumia seva ya video ya umma ya bure kwa sasa. Seva hiyo husimamisha simu zinazoonyeshwa ndani ya tovuti nyingine. Katika dirisha lake simu inaendelea. Timu ya Supademy inaweza kuunganisha seva yake ya video; ndipo simu itakuwa hapa."],
};
const P = [
  [/^(\d+) of (\d+) AI requests left today$/, "ዛሬ ከ$2 የAI ጥያቄዎች $1 ቀርተዋል", "Har'a gaaffii AI $2 keessaa $1 hafeera", "Leo yamebaki maombi $1 kati ya $2 ya AI"],
  [/^(\d+) left today$/, "ዛሬ $1 ቀርቷል", "Har'a $1 hafe", "Yamebaki $1 leo"],
];
['am', 'om', 'sw'].forEach((l, i) => { const d = STEM.i18n.dicts[l], key = l.toUpperCase() + '_PATTERNS';
  if (d) for (const k in W) if (!Object.prototype.hasOwnProperty.call(d, k)) d[k] = W[k][i];
  STEM[key] = (STEM[key] || []).concat(P.map(p => [p[0], p[i + 1]])); });
})();
