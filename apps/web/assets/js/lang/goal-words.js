/* The words of the weekly goal card (space/weekly-goal.js) in Amharic, Afaan Oromoo and Swahili. Loaded by name, only for these languages.
   First version: please have a native speaker check every line (they are also in the owner's file words-to-check-look.md). */
(() => {
const W = {
  "Your week": ["የእርስዎ ሳምንት", "Torban kee", "Wiki yako"],
  "Their week": ["የእነሱ ሳምንት", "Torban isaanii", "Wiki yao"],
  "The ring fills as you work.": ["በሚሠሩበት ጊዜ ክቡ ይሞላል።", "Yeroo hojjettu geengoon ni guuta.", "Duara linajaa unapofanya kazi."],
  "No goal yet.": ["ገና ግብ የለም።", "Ammaaf kaayyoon hin jiru.", "Bado hakuna lengo."],
  "Goal reached this week": ["በዚህ ሳምንት ግቡ ተሳክቷል", "Kaayyoon torban kanaa galmaa’eera", "Lengo limefikiwa wiki hii"],
  "Going well": ["በጥሩ ሁኔታ እየሄደ ነው", "Gaarii deemaa jira", "Inaenda vizuri"],
  "A new week. Start with anything you like.": ["አዲስ ሳምንት። የሚወዱትን ነገር ይጀምሩ።", "Torban haaraa. Waan feete jalqabi.", "Wiki mpya. Anza na chochote unachopenda."],
  "Weeks in a row start here": ["ተከታታይ ሳምንታት እዚህ ይጀምራሉ", "Torbanoonni walitti aanan as jalqabu", "Wiki mfululizo zinaanzia hapa"],
  "Change goal": ["ግቡን ቀይር", "Kaayyoo geeddari", "Badilisha lengo"],
  "Pick a goal for the week.": ["ለሳምንቱ ግብ ይምረጡ።", "Kaayyoo torbanichaa filadhu.", "Chagua lengo la wiki."],
  "My own": ["የራሴ", "Kan ofiiko", "Langu mwenyewe"],
  "Number": ["ቁጥር", "Lakkoofsa", "Nambari"],
  "Unit": ["መለኪያ", "Safartuu", "Kipimo"],
  "Save": ["አስቀምጥ", "Olkaa’i", "Hifadhi"],
  "Saved": ["ተቀምጧል", "Olkaa’ameera", "Imehifadhiwa"],
  "Sent": ["ተልኳል", "Ergameera", "Imetumwa"],
  "Send a cheer": ["ማበረታቻ ላክ", "Jajjabeessa ergi", "Tuma pongezi"],
  "Well done this week": ["በዚህ ሳምንት በጣም ጥሩ ሠርተዋል", "Torban kana gaarii hojjette", "Umefanya vizuri wiki hii"],
  "I am proud of you": ["በእርስዎ እኮራለሁ", "Sin jajjadha", "Najivunia wewe"],
  "Keep going, you are doing well": ["ይቀጥሉ፣ በጥሩ ሁኔታ ላይ ነዎት", "Itti fufi, gaarii hojjechaa jirta", "Endelea, unafanya vizuri"],
  "Thank you for trying hard": ["ጠንክረው ስለሞከሩ አመሰግናለሁ", "Cimsitee yaaltuuf galatoomi", "Asante kwa kujitahidi"],
  "That was a big step": ["ያ ትልቅ እርምጃ ነበር", "Sun tarkaanfii guddaa ture", "Hiyo ilikuwa hatua kubwa"],
  "See you at the next lab": ["በሚቀጥለው ላብ እንገናኝ", "Laabii itti aanu irratti wal argina", "Tuonane kwenye maabara ijayo"],
  "From a parent": ["ከወላጅ", "Maatii irraa", "Kutoka kwa mzazi"],
  "From a teacher": ["ከአስተማሪ", "Barsiisaa irraa", "Kutoka kwa mwalimu"]
};
['am', 'om', 'sw'].forEach((l, i) => { const d = STEM.i18n.dicts[l];
  if (d) for (const k in W) if (!Object.prototype.hasOwnProperty.call(d, k)) d[k] = W[k][i]; });
})();
