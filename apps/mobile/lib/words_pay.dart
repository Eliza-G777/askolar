/// Words of paying a tutor and of a tutor's earnings. Amharic and Afaan Oromoo need a native reader before release.
library;

import 'i18n.dart' show Lang;

const Map<String, Map<Lang, String>> payWords = {
  'pwSend': {Lang.en: '1. Send the money', Lang.am: '1. ገንዘቡን ይላኩ', Lang.om: '1. Maallaqa ergi'},
  'pwTell': {Lang.en: '2. Tell the tutor', Lang.am: '2. ለአስጠኚው ያሳውቁ', Lang.om: '2. Barsiisaatti himi'},
  'pwSafe': {Lang.en: 'Check the name before you send. Supademy holds no money and never asks for your PIN.', Lang.am: 'ከመላክዎ በፊት ስሙን ያረጋግጡ። ሱፓዴሚ ገንዘብ አይይዝም፤ የይለፍ ቁጥርዎንም (PIN) በፍጹም አይጠይቅም።', Lang.om: 'Osoo hin ergin dura maqaa mirkaneessi. Supademy maallaqa hin qabatu; PIN kees gonkumaa hin gaafatu.'},
  'pwRef': {Lang.en: 'Payment number', Lang.am: 'የክፍያ ቁጥር', Lang.om: 'Lakkoofsa kaffaltii'},
  'pwRefHelp': {Lang.en: 'It is in the message you get after you pay.', Lang.am: 'ከከፈሉ በኋላ በሚደርስዎ መልእክት ውስጥ አለ።', Lang.om: 'Ergaa erga kaffaltee booda si ga’u keessa jira.'},
  'pwPaid': {Lang.en: 'I have paid', Lang.am: 'ከፍያለሁ', Lang.om: 'Kaffaleera'},
  'pwPayTutor': {Lang.en: 'Pay the tutor', Lang.am: 'ለአስጠኚው ይክፈሉ', Lang.om: 'Barsiisaaf kaffali'},
  'pwCopy': {Lang.en: 'Copy the number', Lang.am: 'ቁጥሩን ቅዳ', Lang.om: 'Lakkoofsa garagalchi'},
  'pwCopied': {Lang.en: 'Copied', Lang.am: 'ተቀድቷል', Lang.om: 'Garagalfameera'},
  'pwCash': {Lang.en: 'Cash', Lang.am: 'በጥሬ ገንዘብ', Lang.om: 'Callaa'},
  'pwOtherBank': {Lang.en: 'Another bank', Lang.am: 'ሌላ ባንክ', Lang.om: 'Baankii biraa'},
  'pwWith': {Lang.en: 'Pay with', Lang.am: 'የመክፈያ መንገድ', Lang.om: 'Karaa kaffaltii'},
  'pwBank': {Lang.en: 'Name of the bank', Lang.am: 'የባንኩ ስም', Lang.om: 'Maqaa baankii'},
  'pwName': {Lang.en: 'Name on the account', Lang.am: 'በሒሳቡ ላይ ያለው ስም', Lang.om: 'Maqaa herrega irra jiru'},
  'pwPhone': {Lang.en: 'Phone number', Lang.am: 'የስልክ ቁጥር', Lang.om: 'Lakkoofsa bilbilaa'},
  'pwAccount': {Lang.en: 'Account number', Lang.am: 'የሒሳብ ቁጥር', Lang.om: 'Lakkoofsa herregaa'},
  'pwNoPin': {Lang.en: 'Only a family with a fee to pay you sees this. Never write a PIN or a password.', Lang.am: 'ይህን የሚያየው ለእርስዎ የሚከፍለው ክፍያ ያለበት ቤተሰብ ብቻ ነው። PIN ወይም የይለፍ ቃል በፍጹም አይጻፉ።', Lang.om: 'Kana kan argu maatii kaffaltii siif kaffaluu qabu qofa. PIN yookaan jecha icciitii gonkumaa hin barreessin.'},
  'pwWhoSees': {Lang.en: 'Only a family with a fee to pay you sees this.', Lang.am: 'ይህን የሚያየው ለእርስዎ የሚከፍለው ክፍያ ያለበት ቤተሰብ ብቻ ነው።', Lang.om: 'Kana kan argu maatii kaffaltii siif kaffaluu qabu qofa.'},
  'pwAddOnce': {Lang.en: 'Add your Telebirr, bank or M-Pesa once. Families see it when they have a fee to pay you, for every course and session.', Lang.am: 'ቴሌብር፣ ባንክ ወይም ኤም-ፔሳዎን አንድ ጊዜ ያስገቡ። ቤተሰቦች ለማንኛውም ኮርስ ወይም ክፍለ ጊዜ የሚከፍሉት ሲኖራቸው ያዩታል።', Lang.om: 'Telebirr, baankii yookaan M-Pesa kee yeroo tokko galchi. Maatiin koorsii fi yeroo barnootaa hundaaf yeroo kaffaltii qaban ni argu.'},
  'pwAdd': {Lang.en: 'Add', Lang.am: 'ጨምር', Lang.om: 'Dabali'},
  'pwSave': {Lang.en: 'Save', Lang.am: 'አስቀምጥ', Lang.om: 'Olkaa’i'},
  'pwRemove': {Lang.en: 'Remove', Lang.am: 'አስወግድ', Lang.om: 'Haqi'},
  'pwRemoveAsk': {Lang.en: 'Remove this? Families no longer see it.', Lang.am: 'ይህ ይወገድ? ቤተሰቦች ከእንግዲህ አያዩትም።', Lang.om: 'Kana haquu? Maatiin kana booda hin argan.'},
  'pwSeen': {Lang.en: 'This number was sent with another payment too. Check it.', Lang.am: 'ይህ ቁጥር ከሌላ ክፍያ ጋርም ተልኳል። ያረጋግጡ።', Lang.om: 'Lakkoofsi kun kaffaltii biraa wajjinis ergameera. Mirkaneessi.'},
  'eaMonth': {Lang.en: 'Birr this month', Lang.am: 'በዚህ ወር ብር', Lang.om: 'Birrii ji’a kanaa'},
  'eaWaitBirr': {Lang.en: 'Birr waiting for your answer', Lang.am: 'መልስዎን የሚጠብቅ ብር', Lang.om: 'Birrii deebii kee eegu'},
  'eaUnpaid': {Lang.en: 'Birr not paid yet', Lang.am: 'ገና ያልተከፈለ ብር', Lang.om: 'Birrii ammaaf hin kaffalamin'},
  'eaMonths': {Lang.en: 'Month by month', Lang.am: 'በየወሩ', Lang.om: 'Ji’aan ji’aan'},
  'eaReceived': {Lang.en: 'Received', Lang.am: 'የተቀበሉት', Lang.om: 'Kan fudhatame'},
  'eaAll': {Lang.en: 'Show all', Lang.am: 'ሁሉንም አሳይ', Lang.om: 'Hunda agarsiisi'},
  'eaOnline': {Lang.en: 'Paid by online checkout, to be sent on to you by the Supademy team: {n}', Lang.am: 'በኢንተርኔት የተከፈለ፤ የሱፓዴሚ ቡድን የሚልክልዎ፦ {n}', Lang.om: 'Toora interneetiin kan kaffalame, gareen Supademy kan siif ergu: {n}'},
  'eaNoteAll': {Lang.en: 'Supademy holds no money and takes no share: families pay you directly, and you confirm it here.', Lang.am: 'ሱፓዴሚ ገንዘብ አይይዝም፣ ድርሻም አይወስድም፤ ቤተሰቦች በቀጥታ ለእርስዎ ይከፍላሉ፣ እርስዎም እዚህ ያረጋግጣሉ።', Lang.om: 'Supademy maallaqa hin qabatu, qoodas hin fudhatu: maatiin kallattiin siif kaffalu, atis asitti mirkaneessita.'},
};
