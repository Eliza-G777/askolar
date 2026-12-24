/// English, Amharic and Afaan Oromoo. Amharic and Afaan Oromoo strings need a native-reader review before release.
enum Lang { en, am, om }

extension LangInfo on Lang {
  String get label => switch (this) { Lang.en => 'English', Lang.am => 'አማርኛ', Lang.om => 'Afaan Oromoo' };
  /// A short name for tight places such as the language switch.
  String get shortLabel => switch (this) { Lang.en => 'English', Lang.am => 'አማርኛ', Lang.om => 'Oromoo' };
}

const Map<String, Map<Lang, String>> _t = {
  'home': {Lang.en: 'Home', Lang.am: 'ዋና ገጽ', Lang.om: 'Fuula jalqabaa'},
  'labs': {Lang.en: 'Labs', Lang.am: 'ቤተ ሙከራዎች', Lang.om: 'Laaboraatorii'},
  'learn': {Lang.en: 'Learn', Lang.am: 'ይማሩ', Lang.om: 'Baradhu'},
  'books': {Lang.en: 'Books', Lang.am: 'መጻሕፍት', Lang.om: 'Kitaabota'},
  'account': {Lang.en: 'Account', Lang.am: 'መለያ', Lang.om: 'Herrega'},
  'welcome': {Lang.en: 'Welcome to Askolar', Lang.am: 'እንኳን ወደ አስኮላር በደህና መጡ', Lang.om: 'Baga Askolaaritti nagaan dhuftan'},
  'hello': {Lang.en: 'Hello', Lang.am: 'ሰላም', Lang.om: 'Akkam'},
  'tagline': {Lang.en: 'One space. Many ways to learn.', Lang.am: 'አንድ ቦታ። ብዙ የመማሪያ መንገዶች።', Lang.om: 'Iddoo tokko. Karaa baruu baay’ee.'},
  'openLabs': {Lang.en: 'Try a lab', Lang.am: 'ቤተ ሙከራ ይሞክሩ', Lang.om: 'Laaboraatorii yaali'},
  'openLearn': {Lang.en: 'My classes and courses', Lang.am: 'ክፍሎቼና ኮርሶቼ', Lang.om: 'Kutaawwan fi koorsota koo'},
  'openBooks': {Lang.en: 'Books and exams', Lang.am: 'መጻሕፍትና ፈተናዎች', Lang.om: 'Kitaabotaa fi qormaata'},
  'labsDesc': {Lang.en: 'Simulations and experiments you can try right now.', Lang.am: 'አሁኑኑ መሞከር የሚችሏቸው ማስመሰያዎችና ሙከራዎች።', Lang.om: 'Fakkeenyaa fi qorannoo amma yaaltu.'},
  'learnDesc': {Lang.en: 'Classes, courses, assignments and marks from your school.', Lang.am: 'ከትምህርት ቤትዎ ክፍሎች፣ ኮርሶች፣ ስራዎችና ውጤቶች።', Lang.om: 'Kutaalee, koorsota, hojii fi qabxii mana barumsaa keetii.'},
  'booksDesc': {Lang.en: 'Textbooks, national exam information and free guides. Works offline.', Lang.am: 'የመማሪያ መጻሕፍት፣ የሀገር አቀፍ ፈተና መረጃና ነጻ መመሪያዎች። ያለ በይነመረብ ይሰራል።', Lang.om: 'Kitaabota barnootaa, odeeffannoo qormaata biyyaalessaa fi qajeelfama bilisaa. Intarneetii malee ni hojjata.'},
  'booksCount': {Lang.en: 'books and guides', Lang.am: 'መጻሕፍትና መመሪያዎች', Lang.om: 'kitaabotaa fi qajeelfamoota'},
  'signInHint': {Lang.en: 'Use the same username and password as on the website.', Lang.am: 'በድር ጣቢያው የሚጠቀሙትን የተጠቃሚ ስምና የይለፍ ቃል ይጠቀሙ።', Lang.om: 'Maqaa fayyadamaa fi jecha iccitii marsariitii wajjin tokko fayyadami.'},
  'saved': {Lang.en: 'Saved', Lang.am: 'የተቀመጡ', Lang.om: 'Kuufaman'},
  'save': {Lang.en: 'Save this book', Lang.am: 'ይህን መጽሐፍ አስቀምጥ', Lang.om: 'Kitaaba kana kuusi'},
  'unsave': {Lang.en: 'Remove from saved', Lang.am: 'ከተቀመጡት አስወግድ', Lang.om: 'Kuufamaa irraa baasi'},
  'clearFilters': {Lang.en: 'Clear', Lang.am: 'አጽዳ', Lang.om: 'Haqi'},
  'jumpTo': {Lang.en: 'Jump to', Lang.am: 'ወደ', Lang.om: 'Gara'},
  'cannotOpen': {Lang.en: 'Could not open this link. Check your internet connection.', Lang.am: 'ይህን አገናኝ መክፈት አልተቻለም። የበይነመረብ ግንኙነትዎን ይመልከቱ።', Lang.om: 'Hidhaa kana banuun hin danda’amne. Walqunnamtii intarneetii kee mirkaneessi.'},
  'showPassword': {Lang.en: 'Show password', Lang.am: 'የይለፍ ቃል አሳይ', Lang.om: 'Jecha iccitii agarsiisi'},
  'hidePassword': {Lang.en: 'Hide password', Lang.am: 'የይለፍ ቃል ደብቅ', Lang.om: 'Jecha iccitii dhoksi'},
  'welcomeBack': {Lang.en: 'Welcome back', Lang.am: 'እንኳን ደህና መጡ', Lang.om: 'Baga nagaan dhuftan'},
  'toTop': {Lang.en: 'Back to the top', Lang.am: 'ወደ ላይ ተመለስ', Lang.om: 'Gara ol deebi’i'},
  'reload': {Lang.en: 'Reload the page', Lang.am: 'ገጹን እንደገና ጫን', Lang.om: 'Fuula deebisii fe’i'},
  'signIn': {Lang.en: 'Log in', Lang.am: 'ግባ', Lang.om: 'Seeni'},
  'signOut': {Lang.en: 'Log out', Lang.am: 'ውጣ', Lang.om: 'Ba’i'},
  'username': {Lang.en: 'Username', Lang.am: 'የተጠቃሚ ስም', Lang.om: 'Maqaa fayyadamaa'},
  'password': {Lang.en: 'Password', Lang.am: 'የይለፍ ቃል', Lang.om: 'Jecha iccitii'},
  'needBoth': {Lang.en: 'Enter your username and password.', Lang.am: 'የተጠቃሚ ስምና የይለፍ ቃል ያስገቡ።', Lang.om: 'Maqaa fayyadamaa fi jecha iccitii galchi.'},
  'wrongLogin': {Lang.en: 'Wrong username or password.', Lang.am: 'የተጠቃሚ ስሙ ወይም የይለፍ ቃሉ ትክክል አይደለም።', Lang.om: 'Maqaan fayyadamaa ykn jechi iccitii dogoggora.'},
  'noProfile': {Lang.en: 'You are logged in, but there is no profile for this account yet. Ask your school.', Lang.am: 'ገብተዋል፣ ግን ለዚህ መለያ ገና መገለጫ የለም። ትምህርት ቤትዎን ይጠይቁ።', Lang.om: 'Seentee jirta, garuu herregni kun ammaaf profaayilii hin qabu. Mana barumsaa kee gaafadhu.'},
  'notConnected': {Lang.en: 'This copy of the app is not connected to Askolar yet, so logging in is off. Labs and books still work.', Lang.am: 'ይህ የመተግበሪያ ቅጂ ገና ከአስኮላር ጋር አልተገናኘም፣ ስለዚህ መግባት አይቻልም። ቤተ ሙከራዎችና መጻሕፍት ይሰራሉ።', Lang.om: 'Appiin kun ammaaf Askolaar waliin hin wal qabanne, kanaaf seenuun hin danda’amu. Laaboraatoriiwwanii fi kitaabonni ni hojjatu.'},
  'noDomain': {Lang.en: 'Type your full login, name@domain.', Lang.am: 'ሙሉ መግቢያዎን ይጻፉ፣ name@domain።', Lang.om: 'Seensa guutuu barreessi, name@domain.'},
  'signedInAs': {Lang.en: 'Signed in as', Lang.am: 'የገቡት እንደ', Lang.om: 'Akka seentetti'},
  'language': {Lang.en: 'Language', Lang.am: 'ቋንቋ', Lang.om: 'Afaan'},
  'theme': {Lang.en: 'Theme', Lang.am: 'ገጽታ', Lang.om: 'Bifa'},
  'themeSystem': {Lang.en: 'Auto', Lang.am: 'ራስ-ሰር', Lang.om: 'Ofumaan'},
  'themeLight': {Lang.en: 'Light', Lang.am: 'ብርሃን', Lang.om: 'Ifa'},
  'themeDark': {Lang.en: 'Dark', Lang.am: 'ጨለማ', Lang.om: 'Dukkana'},
  'search': {Lang.en: 'Search', Lang.am: 'ፈልግ', Lang.om: 'Barbaadi'},
  'searchHint': {Lang.en: 'Title or word', Lang.am: 'ርዕስ ወይም ቃል', Lang.om: 'Mata duree ykn jecha'},
  'allKinds': {Lang.en: 'All kinds', Lang.am: 'ሁሉም ዓይነት', Lang.om: 'Gosa hunda'},
  'allSubjects': {Lang.en: 'All subjects', Lang.am: 'ሁሉም ትምህርቶች', Lang.om: 'Gosa barnootaa hunda'},
  'allGrades': {Lang.en: 'All grades', Lang.am: 'ሁሉም ክፍሎች', Lang.om: 'Kutaa hunda'},
  'noMatch': {Lang.en: 'Nothing matches. Try another grade or subject.', Lang.am: 'ምንም አልተገኘም። ሌላ ክፍል ወይም ትምህርት ይሞክሩ።', Lang.om: 'Homtuu wal hin gitu. Kutaa ykn barnoota biraa yaali.'},
  'hostNote': {Lang.en: 'Askolar links to the official copies. It does not host the books.', Lang.am: 'አስኮላር ወደ ይፋዊ ቅጂዎች ያገናኛል። መጻሕፍቱን አያስቀምጥም።', Lang.om: 'Askolaarri gara waraqaa idilee geessa. Kitaabota hin kaa’u.'},
  'openSite': {Lang.en: 'Open', Lang.am: 'ክፈት', Lang.om: 'Bani'},
  'shelf_textbook': {Lang.en: 'Textbooks', Lang.am: 'የመማሪያ መጻሕፍት', Lang.om: 'Kitaabota barnootaa'},
  'shelf_teacher_guide': {Lang.en: 'Teacher guides', Lang.am: 'የመምህር መመሪያዎች', Lang.om: 'Qajeelfama barsiisaa'},
  'shelf_exam': {Lang.en: 'National exam', Lang.am: 'ሀገር አቀፍ ፈተና', Lang.om: 'Qormaata biyyaalessaa'},
  'shelf_framework': {Lang.en: 'Curriculum', Lang.am: 'ሥርዓተ ትምህርት', Lang.om: 'Kharikulamii'},
  'shelf_guide': {Lang.en: 'Guides', Lang.am: 'መመሪያዎች', Lang.om: 'Qajeelfamoota'},
  'noConnection': {Lang.en: 'Could not load the page. Check your internet connection.', Lang.am: 'ገጹን መጫን አልተቻለም። የበይነመረብ ግንኙነትዎን ይመልከቱ።', Lang.om: 'Fuulichi hin fe’amne. Walqunnamtii intarneetii kee mirkaneessi.'},
  'retry': {Lang.en: 'Try again', Lang.am: 'እንደገና ሞክር', Lang.om: 'Irra deebi’i'},
  'grade': {Lang.en: 'Grade', Lang.am: 'ክፍል', Lang.om: 'Kutaa'},
  'grades': {Lang.en: 'Grades', Lang.am: 'ክፍሎች', Lang.om: 'Kutaalee'},
  'allGradesTag': {Lang.en: 'All grades', Lang.am: 'ሁሉም ክፍሎች', Lang.om: 'Kutaa hunda'},
  'to': {Lang.en: 'to', Lang.am: 'እስከ', Lang.om: 'hanga'},
};

/// Looks up a phrase; falls back to English, then to the key, so a missing translation never crashes.
String tr(Lang lang, String key) => _t[key]?[lang] ?? _t[key]?[Lang.en] ?? key;

/// Every key has all three languages (checked by a test).
Iterable<String> get translationKeys => _t.keys;
bool hasAllLanguages(String key) => Lang.values.every((l) => (_t[key]?[l] ?? '').isNotEmpty);
