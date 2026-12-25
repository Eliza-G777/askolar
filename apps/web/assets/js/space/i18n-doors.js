/* Askolar 3.2: Amharic and Afaan Oromoo for the product menus, the front doors, the poster and the account menu.
   Same rule as the other lists: the English text exactly as on screen. Text that is not listed stays in English.
   First version: please have a native speaker check every line. Add or fix lines here; no other file needs to change. */
(() => {
Object.assign(STEM.i18n.dicts.am, {
  // top bar and menus
  'More': 'ተጨማሪ', 'Sign up': 'ይመዝገቡ', 'My products': 'የኔ ምርቶች', 'Settings': 'ቅንብሮች', 'Language': 'ቋንቋ', 'Dark mode': 'ጨለማ ገጽታ', 'My profile': 'የኔ መገለጫ', 'More products': 'ተጨማሪ ምርቶች',
  'Community and clubs': 'ማኅበረሰብና ክበቦች', 'Blog': 'ብሎግ', 'About Askolar': 'ስለ አስኮላር', 'Help': 'እገዛ',
  'All labs': 'ሁሉም ቤተ ሙከራዎች', 'By subject': 'በትምህርት', 'By grade': 'በክፍል', 'My progress': 'የኔ ሂደት', 'My lab reports': 'የኔ የቤተ ሙከራ ሪፖርቶች', 'Assign a lab': 'ቤተ ሙከራ መድብ', 'Class results': 'የክፍል ውጤቶች',
  'Courses': 'ኮርሶች', 'Lectures this week': 'የዚህ ሳምንት ትምህርቶች', 'Exams': 'ፈተናዎች', 'Assignments': ' aሳይመንቶች'.replace('aሳይመንቶች', 'የቤት ሥራዎች'), 'Marks': 'ውጤቶች', 'Certificates': 'የምስክር ወረቀቶች', 'My classes': 'የኔ ክፍሎች', 'New course': 'አዲስ ኮርስ', 'Marking': 'ማረም', 'Gradebook': 'የውጤት መዝገብ',
  'Find a tutor': 'አስጠኚ ያግኙ', 'Tutor courses': 'የአስጠኚ ኮርሶች', 'How it works': 'እንዴት እንደሚሠራ', 'Requests': 'ጥያቄዎች', 'My courses': 'የኔ ኮርሶች', 'Payments': 'ክፍያዎች', 'My tutoring': 'የኔ ማስጠናት', 'Tutor': 'አስጠኚ',
  'Live classes': 'ቀጥታ ክፍሎች', 'Students': 'ተማሪዎች', 'Earnings': 'ገቢ',
  'Open now': 'አሁን ክፍት', 'Coming soon': 'በቅርብ ጊዜ', 'Results and winners': 'ውጤቶችና አሸናፊዎች', 'My entries': 'የኔ ተሳትፎዎች', 'My competitions': 'የኔ ውድድሮች', 'My team': 'የኔ ቡድን', 'Organize': 'አዘጋጅ', 'New competition': 'አዲስ ውድድር', 'Judging': 'ዳኝነት', 'Publish results': 'ውጤት አውጣ',
  'Find your school': 'ትምህርት ቤትዎን ያግኙ', 'School login': 'የትምህርት ቤት መግቢያ', 'My school': 'የኔ ትምህርት ቤት', 'Portal': 'መግቢያ ገጽ', 'Calendar': 'የቀን መቁጠሪያ', 'Notices': 'ማሳሰቢያዎች', 'Attendance': 'የተገኝነት መዝገብ', 'Report cards': 'የውጤት ካርዶች',
  'Run the school': 'ትምህርት ቤቱን ማስተዳደር', 'People': 'ሰዎች', 'Sections and terms': 'ክፍሎችና ወሮች', 'School site': 'የትምህርት ቤት ድር ጣቢያ', 'My children': 'ልጆቼ', 'Link a child': 'ልጅ አገናኝ',
  'Code playground': 'የኮድ መለማመጃ', 'Projects': 'ፕሮጀክቶች', 'AI studio': 'የAI ስቱዲዮ', 'My portfolio': 'የኔ ስብስብ', 'My work': 'የኔ ሥራ', 'My labs': 'የኔ ቤተ ሙከራዎች', 'My studio': 'የኔ ስቱዲዮ', 'Teach': 'አስተምር',
  'Become a tutor': 'አስጠኚ ይሁኑ', 'Join a competition': 'በውድድር ይሳተፉ', 'Bring your school': 'ትምህርት ቤትዎን ያምጡ',
  // front doors
  'Try a lab': 'ቤተ ሙከራ ይሞክሩ', 'Start learning': 'መማር ይጀምሩ', 'Open the code playground': 'የኮድ መለማመጃውን ክፈት', 'Share this page': 'ይህን ገጽ ያጋሩ', 'Print a poster': 'ፖስተር አትም', 'Print the poster': 'ፖስተሩን አትም', 'Share the link': 'አገናኙን ያጋሩ',
  'Do the experiment, not just read about it.': 'ሙከራውን ይሥሩ፣ ማንበብ ብቻ አይበቃም።', 'Your lessons, assignments and marks in one place.': 'ትምህርቶችዎ፣ የቤት ሥራዎችና ውጤቶችዎ በአንድ ቦታ።',
  'A checked tutor, online or at home.': 'የተረጋገጠ አስጠኚ፣ በበይነ መረብ ወይም በቤት።', 'Compete. Learn. Represent your school.': 'ይወዳደሩ። ይማሩ። ትምህርት ቤትዎን ይወክሉ።', 'Every school has its own page.': 'እያንዳንዱ ትምህርት ቤት የራሱ ገጽ አለው።', 'Learn it. Then build it.': 'ይማሩት። ከዚያ ይገንቡት።',
  'Run real labs in your browser, free': 'እውነተኛ ቤተ ሙከራዎችን በአሳሽዎ በነጻ ያካሂዱ', 'Practise any lab as often as you like': 'ማንኛውንም ቤተ ሙከራ እንደ ፈለጉ ደጋግመው ይለማመዱ', 'Works offline once installed': 'ከተጫነ በኋላ ያለ በይነ መረብ ይሠራል',
  'Join your class with a code': 'በኮድ ክፍልዎን ይቀላቀሉ', 'See what is due and your marks': 'የሚጠበቀውንና ውጤትዎን ይመልከቱ', 'Take exams and earn certificates': 'ፈተና ይውሰዱ፣ የምስክር ወረቀት ያግኙ',
  'Find a tutor who is checked by Askolar': 'በአስኮላር የተረጋገጠ አስጠኚ ያግኙ', 'Join a tutor course for a weekly lecture': 'ለሳምንታዊ ትምህርት የአስጠኚ ኮርስ ይቀላቀሉ', 'Parents see and agree to everything': 'ወላጆች ሁሉንም ያያሉ፣ ይስማማሉም',
  'Join quizzes and hackathons': 'በጥያቄ ውድድሮችና ሃካቶኖች ይሳተፉ', 'Compete alone, in a team, or for your school': 'ብቻዎን፣ በቡድን ወይም ለትምህርት ቤትዎ ይወዳደሩ', 'Climb the board and earn certificates': 'ደረጃ ይውጡ፣ የምስክር ወረቀት ያግኙ',
  'Find a school and read its notices': 'ትምህርት ቤት ያግኙ፣ ማሳሰቢያዎቹን ያንብቡ', 'Log in to your school portal': 'ወደ ትምህርት ቤትዎ መግቢያ ገጽ ይግቡ', 'Bring your own school to Askolar': 'ትምህርት ቤትዎን ወደ አስኮላር ያምጡ',
  'Write and run code in four languages': 'በአራት ቋንቋዎች ኮድ ይጻፉና ያሂዱ', 'Save circuits, models and maths as projects': 'ወረዳዎችን፣ ሞዴሎችንና ሒሳብን እንደ ፕሮጀክት ያስቀምጡ', 'Show your work on your portfolio': 'ሥራዎን በስብስብዎ ላይ ያሳዩ',
  'Scan to start': 'ለመጀመር ስካን ያድርጉ', 'Free. Works on a phone, even with slow internet.': 'ነጻ ነው። በስልክ ላይ፣ በዝግተኛ በይነ መረብም ይሠራል።',
  'Alerts': 'ማሳወቂያዎች', 'Me': 'እኔ', 'Menu': 'ምናሌ'
});
Object.assign(STEM.i18n.dicts.om, {
  'More': 'Kan biraa', 'Sign up': 'Galmaa’i', 'My products': 'Oomishoota koo', 'Settings': 'Qindaa’ina', 'Language': 'Afaan', 'Dark mode': 'Haalata dukkanaa\'aa', 'My profile': 'Seenaa koo', 'More products': 'Oomishoota biroo',
  'Community and clubs': 'Hawaasaa fi kilaboota', 'Blog': 'Blogii', 'About Askolar': 'Waa’ee Askolar', 'Help': 'Gargaarsa',
  'All labs': 'Laaboraatoriiwwan hunda', 'By subject': 'Gosa barnootaan', 'By grade': 'Kutaadhaan', 'My progress': 'Adeemsa koo', 'My lab reports': 'Gabaasa laaboraatorii koo', 'Assign a lab': 'Laaboraatorii kenni', 'Class results': 'Bu’aa kutaa',
  'Courses': 'Koorsiiwwan', 'Lectures this week': 'Leeqchara torban kanaa', 'Exams': 'Qormaata', 'Assignments': 'Hojii manaa', 'Marks': 'Qabxii', 'Certificates': 'Ragaa', 'My classes': 'Kutaalee koo', 'New course': 'Koorsii haaraa', 'Marking': 'Sirreessuu', 'Gradebook': 'Galmee qabxii',
  'Find a tutor': 'Barsiisaa barbaadi', 'Tutor courses': 'Koorsiiwwan barsiisaa', 'How it works': 'Akkamitti hojjeta', 'Requests': 'Gaaffiiwwan', 'My courses': 'Koorsiiwwan koo', 'Payments': 'Kaffaltii', 'My tutoring': 'Barsiisuu koo', 'Tutor': 'Barsiisaa',
  'Live classes': 'Kutaalee kallattii', 'Students': 'Barattoota', 'Earnings': 'Galii',
  'Open now': 'Amma banaadha', 'Coming soon': 'Dhiyootti', 'Results and winners': 'Bu’aa fi mo’attoota', 'My entries': 'Hirmaannaa koo', 'My competitions': 'Dorgommii koo', 'My team': 'Garee koo', 'Organize': 'Qopheessi', 'New competition': 'Dorgommii haaraa', 'Judging': 'Murteessuu', 'Publish results': 'Bu’aa ifa godhi',
  'Find your school': 'Mana barumsaa kee barbaadi', 'School login': 'Seensa mana barumsaa', 'My school': 'Mana barumsaa koo', 'Portal': 'Fuula seensaa', 'Calendar': 'Kaalaandarii', 'Notices': 'Beeksisa', 'Attendance': 'Argama', 'Report cards': 'Kaardii qabxii',
  'Run the school': 'Mana barumsaa bulchi', 'People': 'Namoota', 'Sections and terms': 'Kutaalee fi yeroo barnootaa', 'School site': 'Marsariitii mana barumsaa', 'My children': 'Ijoollee koo', 'Link a child': 'Ijoollee wal qabsiisi',
  'Code playground': 'Iddoo koodii shaakaluu', 'Projects': 'Pirojektoota', 'AI studio': 'Istuudiyoo AI', 'My portfolio': 'Hojii koo', 'My work': 'Hojii koo ', 'My labs': 'Laaboraatorii koo', 'My studio': 'Istuudiyoo koo', 'Teach': 'Barsiisi',
  'Become a tutor': 'Barsiisaa ta’i', 'Join a competition': 'Dorgommii irratti hirmaadhu', 'Bring your school': 'Mana barumsaa kee fidi',
  'Try a lab': 'Laaboraatorii yaali', 'Start learning': 'Barachuu jalqabi', 'Open the code playground': 'Iddoo koodii bani', 'Share this page': 'Fuula kana qoodi', 'Print a poster': 'Poostarii maxxansi', 'Print the poster': 'Poostarii maxxansi', 'Share the link': 'Hidhaa qoodi',
  'Do the experiment, not just read about it.': 'Qorannoo hojjedhu, dubbisuu qofa miti.', 'Your lessons, assignments and marks in one place.': 'Barnoota, hojii manaa fi qabxiin kee iddoo tokkotti.',
  'A checked tutor, online or at home.': 'Barsiisaa mirkanaa’e, toora interneetiin yookaan mana keessatti.', 'Compete. Learn. Represent your school.': 'Dorgomi. Baradhu. Mana barumsaa kee bakka bu’i.', 'Every school has its own page.': 'Mana barumsaa hundi fuula mataa isaa qaba.', 'Learn it. Then build it.': 'Baradhu. Achiis ijaari.',
  'Run real labs in your browser, free': 'Laaboraatorii dhugaa biraawzara kee irratti bilisaan hojjedhu', 'Practise any lab as often as you like': 'Laaboraatorii kamiyyuu si’a barbaadde shaakali', 'Works offline once installed': 'Erga fe’amee booda interneetii malee hojjeta',
  'Join your class with a code': 'Koodii fayyadamuun kutaa kee makami', 'See what is due and your marks': 'Waan eegamu fi qabxii kee ilaali', 'Take exams and earn certificates': 'Qormaata fudhadhu, ragaa argadhu',
  'Find a tutor who is checked by Askolar': 'Barsiisaa Askolar mirkaneesse barbaadi', 'Join a tutor course for a weekly lecture': 'Leeqchara torbanii argachuuf koorsii barsiisaa makami', 'Parents see and agree to everything': 'Maatiin hunda ilaalu, ni walii galu',
  'Join quizzes and hackathons': 'Dorgommii gaaffii fi hakaatoonii irratti hirmaadhu', 'Compete alone, in a team, or for your school': 'Kophaa kee, garee waliin yookaan mana barumsaa keef dorgomi', 'Climb the board and earn certificates': 'Sadarkaa ol baʼi, ragaa argadhu',
  'Find a school and read its notices': 'Mana barumsaa barbaadi, beeksisa isaa dubbisi', 'Log in to your school portal': 'Fuula seensa mana barumsaa keetti seeni', 'Bring your own school to Askolar': 'Mana barumsaa kee gara Askolar fidi',
  'Write and run code in four languages': 'Afaan afurin koodii barreessiitii hojjachiisi', 'Save circuits, models and maths as projects': 'Sakatta’aa, moodela fi herrega akka pirojektiitti kuusi', 'Show your work on your portfolio': 'Hojii kee fuula kee irratti agarsiisi',
  'Scan to start': 'Jalqabuuf iskaan godhi', 'Free. Works on a phone, even with slow internet.': 'Bilisa. Bilbila irratti, interneetii suuta jedhuun illee hojjeta.',
  'Alerts': 'Beeksisoota', 'Me': 'Ana', 'Menu': 'Tarreeffama'
});
})();
