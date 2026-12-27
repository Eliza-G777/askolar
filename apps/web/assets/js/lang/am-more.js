/* Amharic, continued: the product menus, front doors and poster; the Competition Arena; the Tutor Studio.
   Same rule as the other lists. First version: please have a native speaker check every line. */
(() => {
// menus, front doors, poster
Object.assign(STEM.i18n.dicts.am, {
  'Experiment in virtual labs, learn with your school, build projects, take on challenges and learn with others. One account for all of it, in English, Amharic and Afaan Oromoo, even without internet.':
    'በምናባዊ ቤተ ሙከራዎች ይሞክሩ፣ ከትምህርት ቤትዎ ጋር ይማሩ፣ ፕሮጀክቶችን ይገንቡ፣ በውድድሮች ይሳተፉ እና ከሌሎች ጋር ይማሩ። ለሁሉም አንድ መለያ፣ በእንግሊዝኛ፣ በአማርኛ እና በአፋን ኦሮሞ፣ ያለ ኢንተርኔትም ጭምር።',
  'Books': 'መጻሕፍት', 'Books and exams': 'መጻሕፍትና ፈተናዎች',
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
// the Competition Arena
Object.assign(STEM.i18n.dicts.am, {
  'Prizes': 'ሽልማቶች', 'Rules': 'ደንቦች', 'Winners': 'አሸናፊዎች', 'Leaderboard': 'የውጤት ሰሌዳ', 'Share it': 'ያጋሩት', 'Enter': 'ይግቡ', 'Your entry': 'የእርስዎ ምዝገባ', 'People': 'ሰዎች', 'Teams': 'ቡድኖች', 'Clubs': 'ክበቦች', 'Schools': 'ትምህርት ቤቶች',
  'Join now': 'አሁን ይቀላቀሉ', 'Enter the competition': 'ውድድሩን ይግቡ', 'Go to my entry': 'ወደ ምዝገባዬ ሂድ', 'Join the competition': 'ውድድሩን ይቀላቀሉ', 'Share': 'አጋራ', 'Share the link': 'አገናኙን አጋራ', 'Share picture': 'ምስል አጋራ', 'Poster with QR code': 'ፖስተር ከQR ኮድ ጋር',
  'Continue with Google': 'በGoogle ይቀጥሉ', 'Create an account': 'መለያ ይክፈቱ', 'Log in': 'ይግቡ', 'For myself': 'ለራሴ', 'For my club': 'ለክበቤ', 'For my school': 'ለትምህርት ቤቴ', 'Who do you compete for?': 'ለማን ይወዳደራሉ?',
  'Who can enter, and how': 'ማን መግባት ይችላል፣ እንዴትስ', 'Who can enter': 'ማን መግባት ይችላል', 'With thanks to': 'ለአመስጋኝነት', 'Past winners': 'ያለፉ አሸናፊዎች', 'Our wins': 'ድሎቻችን', 'Starts in': 'ይጀምራል በ', 'Ends in': 'ያበቃል በ', 'days': 'ቀናት', 'hours': 'ሰዓታት', 'min': 'ደቂቃ', 'sec': 'ሰከንድ',
  'Make a team': 'ቡድን ይፍጠሩ', 'Join a team': 'ቡድን ይቀላቀሉ', 'Make the team': 'ቡድኑን ፍጠር', 'Join the team': 'ቡድኑን ተቀላቀል', 'Team name': 'የቡድን ስም', 'Team code': 'የቡድን ኮድ', 'Start the quiz': 'ጥያቄውን ጀምር', 'Open the lab challenge': 'የቤተ ሙከራ ፈተናውን ክፈት', 'Lab challenge': 'የቤተ ሙከራ ፈተና',
  'Check my number': 'ቁጥሬን አረጋግጥ', 'Open the lab in a new tab': 'ቤተ ሙከራውን በአዲስ ትር ክፈት', 'Type the number you got': 'ያገኙትን ቁጥር ይጻፉ', 'Open the lab': 'ቤተ ሙከራውን ክፈት', 'Hand in': 'አስረክብ', 'Print the poster': 'ፖስተሩን አትም', 'Scan to join': 'ለመቀላቀል ይቃኙ',
  'Start a competition': 'ውድድር ጀምር', 'Make the draft': 'ረቂቁን ፍጠር', 'Quiz contest': 'የጥያቄ ውድድር', 'Hackathon': 'ሃካቶን', 'Three-round cup': 'ባለሦስት ዙር ዋንጫ', 'Prizes and judges': 'ሽልማቶችና ዳኞች', 'Save prizes': 'ሽልማቶችን አስቀምጥ', 'Save sponsors': 'ስፖንሰሮችን አስቀምጥ', 'Save rubric': 'የውጤት መስፈርቱን አስቀምጥ', 'Add the judge': 'ዳኛውን ጨምር',
  'Sponsors': 'ስፖንሰሮች', 'Rubric': 'የውጤት መስፈርት', 'Judges': 'ዳኞች', 'Run the round': 'ዙሩን አስተዳድር', 'Open the round': 'ዙሩን ክፈት', 'Close it now': 'አሁን ዝጋው', 'Publish results and certificates': 'ውጤትና የምስክር ወረቀት አትም', 'Publish the results': 'ውጤቱን አትም', 'Send them on': 'ወደ ቀጣዩ ላካቸው', 'Mark as handed over': 'እንደተሰጠ ምልክት አድርግ', 'Download CSV': 'CSV አውርድ',
  'Teams to confirm': 'የሚረጋገጡ ቡድኖች', 'Confirm and coach': 'አረጋግጥና አሰልጥን', 'Confirmed': 'ተረጋግጧል', 'Competitions I judge': 'የምዳኛቸው ውድድሮች', 'Save my marks': 'ውጤቴን አስቀምጥ', 'My prizes': 'የኔ ሽልማቶች', 'Judged': 'ተዳኝቷል', 'To judge': 'የሚዳኝ', 'Judge with the rubric': 'በውጤት መስፈርቱ ዳኝ',
  'How the judges mark it': 'ዳኞች እንዴት እንደሚመዘኑ', 'The results are out': 'ውጤቱ ወጥቷል', 'Handed over': 'ተሰጥቷል', 'Waiting': 'በመጠባበቅ ላይ', 'Competitions': 'ውድድሮች', 'Back to the competition': 'ወደ ውድድሩ ተመለስ', 'All competitions': 'ሁሉም ውድድሮች'
});
// the Tutor Studio
Object.assign(STEM.i18n.dicts.am, {
  'My studio': 'የእኔ ስቱዲዮ', 'Record a lesson': 'ትምህርት ቅዳ', 'Start recording': 'መቅዳት ጀምር', 'Recording': 'በመቅዳት ላይ', 'Paused': 'ቆሟል', 'Pause': 'ለአፍታ አቁም', 'Resume': 'ቀጥል', 'Stop': 'አቁም', 'Save the recording': 'ቅጂውን አስቀምጥ', 'Throw it away': 'ጣለው',
  'Your recording': 'ቅጂዎ', 'Recordings and files': 'ቅጂዎችና ፋይሎች', 'Add a video or PDF': 'ቪዲዮ ወይም PDF ጨምር', 'Add from the library': 'ከቤተ መጻሕፍት ጨምር', 'Free preview lesson': 'ነጻ የቅድመ እይታ ትምህርት', 'Studio': 'ስቱዲዮ',
  'In the class': 'በክፍሉ ውስጥ', 'Show to class': 'ለክፍሉ አሳይ', 'Stop showing': 'ማሳየት አቁም', 'On screen': 'በማያ ገጽ ላይ', 'Whiteboard': 'ነጭ ሰሌዳ', 'Audio and slides only': 'ድምፅና ስላይድ ብቻ', 'Record this class': 'ይህን ክፍል ቅዳ',
  'Pen': 'እስክሪብቶ', 'Line': 'መስመር', 'Box': 'ሳጥን', 'Circle': 'ክብ', 'Text': 'ጽሑፍ', 'Undo': 'ቀልብስ', 'Clear': 'አጽዳ', 'Copy the link': 'አገናኙን ቅዳ', 'QR poster': 'የQR ፖስተር', 'Share this page': 'ይህን ገጽ ያጋሩ', 'Print the poster': 'ፖስተሩን አትም' });
// low-data mode
Object.assign(STEM.i18n.dicts.am, {
  'Display': 'ማሳያ', 'Save data': 'ዳታ ቆጥብ', 'On': 'በርቷል', 'Off': 'ጠፍቷል', 'Pictures and videos wait for a tap, and screens refresh less often. Automatic follows your phone.': 'ምስሎችና ቪዲዮዎች እስኪነኩ ይጠብቃሉ፤ ገጾችም ባነሰ ጊዜ ይታደሳሉ። ራስ-ሰር የስልክዎን ምርጫ ይከተላል።', 'Show picture': 'ምስሉን አሳይ', 'Play video': 'ቪዲዮውን አጫውት', 'Show slides': 'ስላይዶቹን አሳይ'
});
// the book reader on the library page
Object.assign(STEM.i18n.dicts.am, {
  'Read here': 'እዚህ ያንብቡ',
  'Go on reading': 'ንባብዎን ይቀጥሉ',
  'Read a book like a story': 'መጽሐፍን እንደ ታሪክ ያንብቡ',
  'One topic at a time: the main points light up, the pictures stay beside the words, and you tell it back at the end.': 'አንድ ርዕስ በአንድ ጊዜ፦ ዋና ዋና ነጥቦች ይበራሉ፣ ሥዕሎቹ ከቃላቱ ጎን ይቆያሉ፣ በመጨረሻም በራስዎ ቃል ይነግሩታል።',
  'Read a PDF from this device': 'ከዚህ መሣሪያ PDF ያንብቡ',
  'Page': 'ገጽ',
  'Add the PDF': 'PDF ጨምር',
  'Change the PDF': 'PDF ቀይር',
  'The PDF of this book': 'የዚህ መጽሐፍ PDF',
  'Paste the address of the PDF itself, not of a page about it. Google Drive and Dropbox links work if anyone with the link can open the file. Askolar keeps only the address; the PDF stays where it is.': 'ስለ PDFው የሚናገር ገጽ ሳይሆን የPDFውን ራሱን አድራሻ ይለጥፉ። የGoogle Drive እና Dropbox አድራሻዎች አድራሻው ያለው ሁሉ ፋይሉን መክፈት ከቻለ ይሠራሉ። አስኮላር የሚይዘው አድራሻውን ብቻ ነው፤ PDFው ባለበት ይቆያል።',
  'Link to the PDF': 'የPDF አድራሻ',
  '(starts with https://)': '(በ https:// የሚጀምር)',
  'The publisher allows Askolar to show this book to students.': 'አሳታሚው አስኮላር ይህን መጽሐፍ ለተማሪዎች እንዲያሳይ ፈቅዷል።',
  'Save and open it': 'አስቀምጥና ክፈት',
  'Take the PDF away': 'PDFን አንሳ',
  'PDF taken away': 'PDFው ተነሥቷል',
  'Paste the link or choose a PDF file first.': 'መጀመሪያ አድራሻውን ይለጥፉ ወይም የPDF ፋይል ይምረጡ።',
  'Book not found': 'መጽሐፉ አልተገኘም',
  'This book is not in the library.': 'ይህ መጽሐፍ በቤተ መጻሕፍቱ ውስጥ የለም።',
  'Confirm that Askolar may show this PDF': 'አስኮላር ይህን PDF ማሳየት እንደሚችል ያረጋግጡ',
  'The link must start with https://': 'አድራሻው በ https:// መጀመር አለበት',
  'Only the Askolar team can set the PDF of a book': 'የመጽሐፍን PDF ማስገባት የሚችለው የአስኮላር ቡድን ብቻ ነው',
  'This part of the library needs the latest database update. Ask the site admin to run the newest migrations.': 'ይህ የቤተ መጻሕፍቱ ክፍል የቅርብ ጊዜውን የመረጃ ቋት ማሻሻያ ይፈልጋል። የድረ ገጹን አስተዳዳሪ ይጠይቁ።',
});
STEM.AM_PATTERNS.push([/^The publisher’s website answered “(\d+)” for this book\. The link may have changed\.$/, 'የአሳታሚው ድረ ገጽ ለዚህ መጽሐፍ “$1” ብሎ መልሷል። አድራሻው ተቀይሮ ሊሆን ይችላል።']);
})();
