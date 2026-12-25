/* English ↔ Amharic for the whole site, and day / night mode.
   How translation works: the site is written in English; when Amharic is chosen, every piece of text
   that appears in the AM list below is swapped on screen (and swapped back for English).
   To improve or add a translation, edit the AM list: "English text exactly as on screen": "Amharic".
   Text typed by people (notices, lab titles, student names) stays as written. */
(() => {
const AM = {
  // menus and common words
  'Home': 'ቤት', 'Chemistry': 'ኬሚስትሪ', 'Electricity': 'ኤሌክትሪክ', 'Biology': 'ባዮሎጂ', 'Mathematics': 'ሒሳብ', 'Coding': 'ፕሮግራሚንግ',
  'Physics': 'ፊዚክስ', 'Playground': 'የኮድ መለማመጃ', 'Club': 'ክበብ', 'Learn': 'ኮርሶች', 'AI Studio': 'AI ስቱዲዮ', 'Log in': 'ግባ', 'Log out': 'ውጣ',
  'My progress': 'የኔ እድገት', 'Exams': 'ፈተናዎች', 'Certificates': 'ሰርተፊኬቶች', 'Overview': 'አጠቃላይ እይታ', 'Students': 'ተማሪዎች',
  'Exam builder': 'ፈተና ማዘጋጃ', 'Admin': 'አስተዳዳሪ', 'Notices': 'ማስታወቂያዎች', 'Guide': 'መመሪያ', 'Setup': 'ማዋቀሪያ', 'Courses': 'ኮርሶች',
  'Check a certificate': 'ሰርተፊኬት ያረጋግጡ', 'Join the club': 'ክበቡን ይቀላቀሉ', 'Save': 'አስቀምጥ', 'Cancel': 'ተው', 'Delete': 'ሰርዝ', 'Edit': 'አስተካክል',
  'Send': 'ላክ', 'Yes': 'አዎ', 'Close': 'ዝጋ', 'Back': 'ተመለስ', '← Back': '← ተመለስ', 'Next': 'ቀጣይ', 'Previous': 'ቀዳሚ', 'Loading…': 'በመጫን ላይ…',
  'Search': 'ፈልግ', 'All subjects': 'ሁሉም የትምህርት ዓይነቶች', 'All grades': 'ሁሉም ክፍሎች', 'Grade': 'ክፍል', 'Date': 'ቀን', 'Score': 'ውጤት', 'Result': 'ውጤት',
  'Name': 'ስም', 'Role': 'ሚና', 'Questions': 'ጥያቄዎች', 'Status': 'ሁኔታ', 'Student': 'ተማሪ', 'Exam': 'ፈተና', 'Lab': 'ቤተ ሙከራ', 'Subject': 'የትምህርት ዓይነት',
  'Grade 9': '9ኛ ክፍል', 'Grade 10': '10ኛ ክፍል', 'Grade 11': '11ኛ ክፍል', 'Grade 12': '12ኛ ክፍል', 'Teacher': 'መምህር',
  'student': 'ተማሪ', 'teacher': 'መምህር', 'admin': 'አስተዳዳሪ', 'Demo mode.': 'የሙከራ ሁኔታ።', 'Reset demo data': 'የሙከራ መረጃውን አድስ',
  'Accounts and results are saved only in this browser.': 'መለያዎችና ውጤቶች የሚቀመጡት በዚህ ብራውዘር ብቻ ነው።', 'How to go live': 'እንዴት በቀጥታ ማስጀመር ይቻላል',

  // home
  'STEM Club · Dangila General Secondary School': 'STEM ክበብ · ዳንግላ አጠቃላይ ሁለተኛ ደረጃ ትምህርት ቤት', 'Brana STEM': 'ብራና STEM', 'Askolar': 'አስኮላር', 'One Space. Many Ways to Learn.': 'አንድ ቦታ። ብዙ የመማሪያ መንገዶች።',
  'Brana STEM · STEM Club of Dangila General Secondary School': 'ብራና STEM · የዳንግላ አጠቃላይ ሁለተኛ ደረጃ ትምህርት ቤት STEM ክበብ',
  'News from the Brana STEM Club, a place to join, and a place to suggest the next experiment.': 'ከብራና STEM ክበብ ዜና፣ ለመቀላቀል ቦታ እና ቀጣዩን ሙከራ ለመጠቆም ቦታ።',
  'Every Askolar certificate has a code. Enter it to confirm it is real.': 'እያንዳንዱ የአስኮላር ሰርተፊኬት ኮድ አለው። እውነተኛ መሆኑን ለማረጋገጥ ኮዱን ያስገቡ።',
  'Earn certificates by completing labs and passing exams.': 'ቤተ ሙከራዎችን በማጠናቀቅና ፈተናዎችን በማለፍ ሰርተፊኬቶችን ያግኙ።',
  'Try science with your own hands': 'ሳይንስን በራሳችሁ እጅ ሞክሩ',
  'Mix chemicals, build circuits, watch living systems change and see maths move. Log in to track your progress, take exams and earn Brana STEM certificates.':
    'ኬሚካሎችን ቀላቅሉ፣ የኤሌክትሪክ ዑደቶችን ሥሩ፣ ሕያዋን ሥርዓቶች ሲለወጡ ተመልከቱ፣ ሒሳብ ሲንቀሳቀስ እዩ። እድገታችሁን ለመከታተል፣ ፈተና ለመውሰድና የብራና STEM ሰርተፊኬት ለማግኘት ግቡ።',
  'My dashboard': 'የኔ ዳሽቦርድ', 'Choose a lab': 'ቤተ ሙከራ ይምረጡ', 'All simulations': 'ሁሉም ሲሙሌሽኖች', 'Club notice board': 'የክበቡ ማስታወቂያ ሰሌዳ',
  'All notices and forms': 'ሁሉም ማስታወቂያዎችና ቅጾች', 'Earn Brana STEM certificates': 'የብራና STEM ሰርተፊኬቶችን ያግኙ',
  'Explorer': 'አሳሽ', 'Investigator': 'መርማሪ', 'Scientist': 'ሳይንቲስት', 'STEM Scholar': 'የSTEM ምሁር',
  'Open every lab': 'እያንዳንዱን ቤተ ሙከራ ይክፈቱ', 'Complete every lab and pass an exam': 'ሁሉንም ቤተ ሙከራዎች ያጠናቅቁና አንድ ፈተና ያልፉ',
  'Pass two exams, 85% average': 'ሁለት ፈተናዎችን በ85% አማካይ ያልፉ', 'Investigator in every subject': 'በሁሉም የትምህርት ዓይነቶች መርማሪ',
  'Search, e.g. acid, circuit, graph': 'ይፈልጉ፣ ለምሳሌ አሲድ፣ ዑደት፣ ግራፍ', 'No labs match. Try another word.': 'የሚስማማ ቤተ ሙከራ የለም። ሌላ ቃል ይሞክሩ።',
  '✓ Completed': '✓ ተጠናቋል', 'Started': 'ተጀምሯል', 'No notices yet.': 'እስካሁን ማስታወቂያ የለም።',

  // lab pages
  'Your task': 'የእርስዎ ተግባር', 'Check yourself': 'ራስዎን ይፈትሹ', 'Not started': 'አልተጀመረም', 'Completed': 'ተጠናቋል', 'In progress': 'በሂደት ላይ',
  'Outside simulation': 'የውጭ ሲሙሌሽን', 'Hands-on': 'በተግባር', 'Python': 'ፓይተን', 'I did this experiment': 'ይህን ሙከራ ሠርቻለሁ', '✓ Recorded': '✓ ተመዝግቧል',
  'Open full screen ↗': 'በሙሉ ገጽ ክፈት ↗', '✦ Ask the tutor about this lab': '✦ ስለዚህ ቤተ ሙከራ አስጠኚውን ይጠይቁ',
  'Reaction mixer': 'የኬሚካል ቅልቅል', 'pH and indicators': 'pH እና አመልካቾች', 'Circuit builder: series and parallel': 'የዑደት ግንባታ፡ ተከታታይና ትይዩ',
  'Ohm’s law lab': 'የኦም ሕግ ቤተ ሙከራ', 'Predators and prey': 'አዳኞችና ታዳኞች', 'Diffusion through a cell membrane': 'በሕዋስ ሽፋን በኩል ስርጭት',
  'Graph transformer': 'የግራፍ ለዋጭ', 'Unit circle and the sine wave': 'የአሃድ ክብና የሳይን ሞገድ', 'Two dice: probability': 'ሁለት ዳይስ፡ ዕድል',
  'Mix': 'ቀላቅል', 'Empty beaker': 'ቢከሩን አጽዳ', 'First chemical': 'የመጀመሪያው ኬሚካል', 'Second chemical': 'ሁለተኛው ኬሚካል',
  'You see:': 'የሚታየው፡', 'Why:': 'ምክንያቱ፡', 'Series': 'ተከታታይ', 'Parallel': 'ትይዩ', 'Open switch': 'ማብሪያውን ክፈት', 'Close switch': 'ማብሪያውን ዝጋ',
  'Battery voltage': 'የባትሪ ቮልቴጅ', 'Total resistance': 'ጠቅላላ ተቃውሞ', 'Current from battery': 'ከባትሪው የሚወጣ ፍሰት', 'Bulb 1 power': 'የአምፖል 1 ኃይል', 'Bulb 2 power': 'የአምፖል 2 ኃይል',
  'Replace burnt bulbs': 'የተቃጠሉ አምፖሎችን ቀይር', 'Record reading': 'ንባቡን መዝግብ', 'Clear': 'አጽዳ', 'Voltage': 'ቮልቴጅ', 'Ammeter reading': 'የአሚተር ንባብ',
  'Points taken': 'የተወሰዱ ነጥቦች', 'Pause': 'አቁም', 'Play': 'ቀጥል', 'Restart': 'እንደገና ጀምር', 'Antelope': 'ሚዳቋ', 'Lions': 'አንበሶች',
  'Pore size': 'የቀዳዳ መጠን', 'Temperature': 'ሙቀት', 'Speed': 'ፍጥነት', 'Roll once': 'አንድ ጊዜ ጣል', 'Roll 100': '100 ጊዜ ጣል', 'Roll 1,000': '1,000 ጊዜ ጣል', 'Reset': 'አድስ',
  'Reset sliders': 'ተንሸራታቾቹን አድስ', 'pH value': 'የpH ዋጋ', 'Acidic': 'አሲዳማ', 'Neutral': 'ገለልተኛ', 'Alkaline (basic)': 'አልካላይን (ቤዝ)',

  // coding
  '▶ Run': '▶ አሂድ', 'Check my answer': 'መልሴን አረጋግጥ', 'Stop': 'አቁም', 'Reset code': 'ኮዱን መልስ', 'Ask the tutor': 'አስጠኚውን ይጠይቁ',
  'Ctrl + Enter runs your code': 'Ctrl + Enter ኮድዎን ያሄዳል', 'Program input': 'የፕሮግራም ግብዓት', 'Python playground': 'የፓይተን መለማመጃ', 'Code playground': 'የኮድ መለማመጃ',
  'Open the Python playground': 'የፓይተን መለማመጃውን ክፈት', 'Save my code': 'ኮዴን አስቀምጥ', 'Download .py': '.py አውርድ', 'Coding exercises': 'የኮድ ልምምዶች', 'Example': 'ምሳሌ',

  // tutor and AI
  'AI tutor': 'AI አስጠኚ', 'Ask a question in English or Amharic…': 'በእንግሊዝኛ ወይም በአማርኛ ጥያቄ ይጠይቁ…', 'New chat': 'አዲስ ውይይት',
  'Explain this lab simply': 'ይህን ቤተ ሙከራ በቀላሉ አስረዳኝ', 'Give me a hint': 'ፍንጭ ስጠኝ', 'Quiz me with one question': 'በአንድ ጥያቄ ፈትነኝ',
  'Why does this happen?': 'ይህ ለምን ይሆናል?', 'Explain the main ideas': 'ዋና ሐሳቦቹን አስረዳኝ', 'Give me a real-life example': 'ከእውነተኛ ሕይወት ምሳሌ ስጠኝ',
  'The tutor can make mistakes. Check important facts with your teacher.': 'አስጠኚው ሊሳሳት ይችላል። አስፈላጊ እውነታዎችን ከመምህርዎ ጋር ያረጋግጡ።',

  // login and account
  'Username': 'የተጠቃሚ ስም', 'Password': 'የይለፍ ቃል', 'Use the username and password your teacher gave you.': 'መምህርዎ የሰጡዎትን የተጠቃሚ ስምና የይለፍ ቃል ይጠቀሙ።',
  'Forgot your password? Ask your teacher to reset it.': 'የይለፍ ቃልዎን ረሱ? መምህርዎ እንዲያድሱልዎት ይጠይቁ።', 'Demo accounts': 'የሙከራ መለያዎች',
  'Labs completed': 'የተጠናቀቁ ቤተ ሙከራዎች', 'Time in labs': 'በቤተ ሙከራ የቆዩበት ጊዜ', 'Exams passed': 'ያለፉባቸው ፈተናዎች', 'Average best score': 'አማካይ ከፍተኛ ውጤት',
  'Progress by subject': 'እድገት በትምህርት ዓይነት', 'Exam results': 'የፈተና ውጤቶች', 'Continue learning': 'መማርዎን ይቀጥሉ', 'Exam waiting': 'የሚጠብቅ ፈተና',
  'New certificate ready': 'አዲስ ሰርተፊኬት ዝግጁ ነው', 'Collect your certificate': 'ሰርተፊኬትዎን ይውሰዱ', 'You reached a new level': 'አዲስ ደረጃ ላይ ደርሰዋል',
  'No level yet': 'ገና ደረጃ የለም', 'Complete every lab': 'ሁሉንም ቤተ ሙከራዎች ያጠናቅቁ', 'Pass 1 exam': '1 ፈተና ያልፉ', 'Pass 2 exams, average 85%+': '2 ፈተናዎችን በ85%+ አማካይ ያልፉ',
  'Passed': 'አልፏል', 'Not passed': 'አላለፈም', 'No exams taken yet.': 'እስካሁን ፈተና አልተወሰደም።', 'No certificates yet.': 'እስካሁን ሰርተፊኬት የለም።',
  'My certificates': 'የኔ ሰርተፊኬቶች', 'Earned': 'የተገኙ', 'Next levels': 'ቀጣይ ደረጃዎች', 'Top level reached.': 'ከፍተኛው ደረጃ ላይ ደርሰዋል።',
  'Print or save as PDF': 'አትም ወይም PDF አስቀምጥ', 'Copy certificate code': 'የሰርተፊኬቱን ኮድ ቅዳ', 'Certificate code': 'የሰርተፊኬት ኮድ', 'Check': 'አረጋግጥ',
  '✓ Valid certificate': '✓ ትክክለኛ ሰርተፊኬት', 'No certificate found': 'ሰርተፊኬት አልተገኘም',

  // exams
  'Start exam': 'ፈተናውን ጀምር', 'Try again': 'እንደገና ሞክር', 'Start now': 'አሁን ጀምር', 'Not now': 'አሁን አይደለም', 'Submit exam': 'ፈተናውን አስገባ',
  'Marks': 'ማርክ', 'Time': 'ሰዓት', 'Pass mark': 'ማለፊያ ነጥብ', 'No limit': 'ገደብ የለም', 'You passed!': 'አልፈዋል!', 'Not passed this time': 'በዚህ ጊዜ አላለፉም',
  'Your answers': 'የእርስዎ መልሶች', 'See my progress': 'እድገቴን አሳይ', 'All exams': 'ሁሉም ፈተናዎች', 'No attempts left.': 'የቀረ ሙከራ የለም።',
  '+ New exam': '+ አዲስ ፈተና', 'Published': 'ታትሟል', 'Draft': 'ረቂቅ', 'Results': 'ውጤቶች', 'Copy': 'ቅዳ', '+ Add question': '+ ጥያቄ ጨምር', 'Save exam': 'ፈተናውን አስቀምጥ',
  'Paste questions from text': 'ጥያቄዎችን ከጽሑፍ ለጥፍ', '✦ Write questions with AI': '✦ ጥያቄዎችን በAI ጻፍ', 'Question analysis': 'የጥያቄዎች ትንተና', 'Download CSV': 'CSV አውርድ',

  // teacher
  'Students and progress': 'ተማሪዎችና እድገታቸው', '+ Add students': '+ ተማሪዎችን ጨምር', '+ Add teachers': '+ መምህራንን ጨምር', 'Labs': 'ቤተ ሙከራዎች', 'Subjects': 'የትምህርት ዓይነቶች',
  'Users': 'ተጠቃሚዎች', 'Last active': 'መጨረሻ የታዩበት', 'Average': 'አማካይ', 'Reset password': 'የይለፍ ቃል አድስ', 'Print slips': 'ወረቀቶቹን አትም', 'Copy all': 'ሁሉንም ቅዳ',
  'Latest exam results': 'የቅርብ ጊዜ የፈተና ውጤቶች', 'Lab use': 'የቤተ ሙከራ አጠቃቀም', 'Active this week': 'በዚህ ሳምንት ንቁ', 'Exams published': 'የታተሙ ፈተናዎች',
  'Certificates earned': 'የተገኙ ሰርተፊኬቶች', '+ Add a lab': '+ ቤተ ሙከራ ጨምር', '+ Add a subject': '+ የትምህርት ዓይነት ጨምር', '+ New notice': '+ አዲስ ማስታወቂያ',
  'Visible': 'ይታያል', 'Hidden': 'ተደብቋል', 'Hide': 'ደብቅ', 'Show': 'አሳይ',

  // club page
  'Club notices and ideas': 'የክበቡ ማስታወቂያዎችና ሐሳቦች', 'Notice board': 'የማስታወቂያ ሰሌዳ', 'Join': 'ተቀላቀል', 'Suggest an experiment': 'ሙከራ ይጠቁሙ',
  'Your name': 'ስምዎ', 'Your name (optional)': 'ስምዎ (አማራጭ)', 'Your idea': 'ሐሳብዎ', 'Send idea': 'ሐሳቡን ላክ', 'I am most interested in': 'በጣም የሚስበኝ',

  // e-learning
  'My courses': 'የኔ ኮርሶች', 'Start course': 'ኮርሱን ጀምር', 'Continue': 'ቀጥል', 'Lessons': 'ትምህርቶች', 'Assignments': 'የቤት ሥራዎች', 'Assignment': 'የቤት ሥራ',
  'Mark as complete': 'እንደተጠናቀቀ ምልክት አድርግ', '✓ Lesson complete': '✓ ትምህርቱ ተጠናቋል', 'Next lesson →': 'ቀጣይ ትምህርት →', '← Previous lesson': '← ቀዳሚ ትምህርት',
  'Open the lab': 'ቤተ ሙከራውን ክፈት', 'Take the exam': 'ፈተናውን ውሰድ', 'Resources': 'ግብዓቶች', 'Your answer': 'የእርስዎ መልስ', 'Submit': 'አስገባ',
  'Update answer': 'መልሱን አሻሽል', 'Submitted': 'ገብቷል', 'Graded': 'ታርሟል', 'Feedback': 'አስተያየት', 'Not submitted': 'አልገባም', 'Due': 'የመጨረሻ ቀን',
  '+ New course': '+ አዲስ ኮርስ', 'Edit course': 'ኮርሱን አስተካክል', 'Save course': 'ኮርሱን አስቀምጥ', '+ Add lesson': '+ ትምህርት ጨምር', '+ Add assignment': '+ የቤት ሥራ ጨምር',
  'Progress report': 'የእድገት ሪፖርት', 'Submissions': 'የገቡ ሥራዎች', 'Save grade': 'ውጤቱን አስቀምጥ',

  // AI studio
  'Choose a tool': 'መሣሪያ ይምረጡ', 'Choose an AI model': 'የAI ሞዴል ይምረጡ', 'Compare two models': 'ሁለት ሞዴሎችን አወዳድር', 'Ask anything': 'ማንኛውንም ይጠይቁ',
  'Explain simply': 'በቀላሉ አስረዳ', 'Step-by-step solver': 'ደረጃ በደረጃ ፈቺ', 'Translate': 'ተርጉም', 'Flashcards': 'የማስታወሻ ካርዶች', 'Practice quiz': 'የልምምድ ጥያቄዎች',
  'Feedback on my writing': 'በጽሑፌ ላይ አስተያየት', 'Make': 'ፍጠር', 'Flip': 'ገልብጥ',

  // default subject descriptions
  'Mix chemicals in a virtual beaker, watch what forms, and read the balanced equation.': 'ኬሚካሎችን በምናባዊ ቢከር ቀላቅሉ፣ የሚፈጠረውን ተመልከቱ፣ የተመጣጠነውን እኩልታ አንብቡ።',
  'Build circuits, change voltage and resistance, and see current flow.': 'ዑደቶችን ሥሩ፣ ቮልቴጅና ተቃውሞን ቀይሩ፣ የኤሌክትሪክ ፍሰትን ተመልከቱ።',
  'Watch populations rise and fall, and molecules move across a cell membrane.': 'የሕዝብ ብዛት ሲጨምርና ሲቀንስ፣ ሞለኪውሎች በሕዋስ ሽፋን ሲያልፉ ተመልከቱ።',
  'Move graphs with sliders, spin the unit circle, and test probability with dice.': 'ግራፎችን በተንሸራታቾች አንቀሳቅሱ፣ የአሃድ ክብን አሽከርክሩ፣ ዕድልን በዳይስ ፈትሹ።',
  'Write real Python in your browser: solve science and maths problems with code, and get your work checked straight away.': 'በብራውዘራችሁ እውነተኛ ፓይተን ጻፉ፤ የሳይንስና የሒሳብ ችግሮችን በኮድ ፍቱ፣ ሥራችሁም ወዲያውኑ ይፈተሻል።',

  // classroom and sign-up
  'Classes': 'ክፍሎች', 'Stream': 'መልእክቶች', 'Classwork': 'የክፍል ሥራ', 'People': 'አባላት', 'Grades': 'ውጤቶች', 'Join class': 'ክፍሉን ተቀላቀል', 'Class code': 'የክፍል ኮድ',
  '+ New class': '+ አዲስ ክፍል', '+ Create classwork': '+ የክፍል ሥራ ፍጠር', 'Post': 'ለጥፍ', 'Upcoming': 'የሚመጡ', 'Nothing due soon.': 'በቅርቡ የሚደርስ ሥራ የለም።',
  'Teachers': 'መምህራን', 'Leave this class': 'ከዚህ ክፍል ውጣ', 'Open course': 'ኮርሱን ክፈት', 'Open exam': 'ፈተናውን ክፈት', 'Open assignment': 'የቤት ሥራውን ክፈት', 'Open lab': 'ቤተ ሙከራውን ክፈት',
  'To do from my classes': 'ከክፍሎቼ የሚጠበቁ ሥራዎች', 'All caught up!': 'ሁሉንም ጨርሰዋል!', 'Create a student account': 'የተማሪ መለያ ይፍጠሩ', 'Create my account': 'መለያዬን ፍጠር',
  'Full name': 'ሙሉ ስም', 'Choose a username': 'የተጠቃሚ ስም ይምረጡ', 'Choose a password': 'የይለፍ ቃል ይምረጡ', 'Type the password again': 'የይለፍ ቃሉን እንደገና ይጻፉ',
  'Create an account with your class code': 'በክፍል ኮድዎ መለያ ይፍጠሩ', 'New student?': 'አዲስ ተማሪ ነዎት?', 'You need the class code from your teacher.': 'ከመምህርዎ የክፍል ኮድ ያስፈልግዎታል።',
  'Not taken': 'አልተወሰደም', 'Not submitted': 'አልገባም', 'Edit class': 'ክፍሉን አስተካክል', 'New code': 'አዲስ ኮድ', '← Classes': '← ክፍሎች',
  // new labs
  'Physics lab': 'የፊዚክስ ቤተ ሙከራ', 'Projectile motion: launch and land': 'የተወረወረ ነገር እንቅስቃሴ', 'Pendulum and energy': 'ፔንዱለምና ኃይል', 'Forces and motion: F = m × a': 'ኃይልና እንቅስቃሴ፡ F = m × a',
  'Human body explorer': 'የሰው አካል ዳሰሳ', 'Inside the heart': 'የልብ ውስጣዊ ክፍል', 'Cell explorer: animal and plant cells': 'የሕዋስ ዳሰሳ፡ የእንስሳና የዕፅዋት ሕዋሳት',
  'Reactions up close: collision theory': 'ኬሚካላዊ ምላሽ በቅርበት፡ የግጭት ንድፈ ሐሳብ', 'Balancing chemical equations': 'የኬሚካል እኩልታዎችን ማመጣጠን',
  'Launch': 'ወርውር', 'Clear paths': 'መንገዶቹን አጽዳ', 'New target': 'አዲስ ዒላማ', 'Launch angle': 'የመወርወሪያ ማዕዘን', 'Launch speed': 'የመወርወሪያ ፍጥነት', 'Planet': 'ፕላኔት',
  'Release': 'ልቀቅ', 'String length': 'የገመድ ርዝመት', 'Mass of the box': 'የሳጥኑ ክብደት', 'Surface': 'ወለል', 'Stop the box': 'ሳጥኑን አቁም', 'Friction': 'ሰበቃ', 'Net force': 'ተጣማሪ ኃይል',
  'Acceleration': 'ፍጥነት መጨመር', 'Velocity': 'ፍጥነት', 'Exercise!': 'ስፖርት ሥራ!', 'Eat food': 'ምግብ ብላ', 'Labels': 'ስያሜዎች', 'Heart rate': 'የልብ ምት', 'Breathing rate': 'የአተነፋፈስ ፍጥነት',
  'Animal cell': 'የእንስሳ ሕዋስ', 'Plant cell': 'የዕፅዋት ሕዋስ', 'Click an organ': 'አንድ የአካል ክፍል ይጫኑ', 'Click a part of the cell': 'የሕዋሱን አንድ ክፍል ይጫኑ', 'Click a chamber': 'አንድ ክፍል ይጫኑ',
  'Start again': 'እንደገና ጀምር', 'Add a catalyst (lowers the energy needed)': 'ካታሊስት ጨምር (የሚያስፈልገውን ኃይል ይቀንሳል)', 'Hint': 'ፍንጭ', 'Next reaction →': 'ቀጣይ ምላሽ →', '← Previous': '← ቀዳሚ',
  'Physics': 'ፊዚክስ',
  'Electricity and mechanics: build circuits, launch projectiles, swing pendulums and push boxes to discover the laws of motion and energy.': 'ኤሌክትሪክና መካኒክስ፡ ዑደቶችን ሥሩ፣ ነገሮችን ወርውሩ፣ ፔንዱለም አወዛውዙ፣ ሳጥኖችን ግፉ፤ የእንቅስቃሴና የኃይል ሕጎችን ፈልጉ።',
  'Explore the human body, the beating heart and the cell, and watch populations and molecules change.': 'የሰውን አካል፣ የሚመታውን ልብና ሕዋስን ዳስሱ፤ የሕዝብ ብዛትና ሞለኪውሎች ሲለወጡ ተመልከቱ።',
  'Mix chemicals, watch reactions happen particle by particle, and balance chemical equations.': 'ኬሚካሎችን ቀላቅሉ፣ ምላሾችን በቅንጣት ደረጃ ተመልከቱ፣ የኬሚካል እኩልታዎችን አመጣጥኑ።',

  // footer and guide
  'Guide for teachers and admins': 'ለመምህራንና ለአስተዳዳሪዎች መመሪያ', 'Site setup and check': 'የድረ-ገጹ ማዋቀሪያና ፍተሻ',
  'Page not found': 'ገጹ አልተገኘም', 'Go home': 'ወደ ዋና ገጽ', 'Not available': 'አይገኝም', 'Go to my dashboard': 'ወደ ዳሽቦርዴ ሂድ'
};
// text with numbers or names inside: [pattern, Amharic with $1, $2…] (captured words are translated too when they are in the list)
const PATTERNS = [
  [/^Hello, (.+)$/, 'ሰላም፣ $1'], [/^(\d+) of (\d+) labs completed$/, 'ከ$2 ቤተ ሙከራዎች $1 ተጠናቀዋል'], [/^(\d+) labs$/, '$1 ቤተ ሙከራዎች'],
  [/^(.+) lab$/, 'የ$1 ቤተ ሙከራ'], [/^Go to (.+) labs →$/, 'ወደ $1 ቤተ ሙከራዎች →'], [/^Start with (.+)$/, 'በ$1 ይጀምሩ'],
  [/^(\d+) of (\d+) answered$/, 'ከ$2 ጥያቄዎች $1 ተመልሰዋል'], [/^Score: (\d+) of (\d+)$/, 'ውጤት፡ ከ$2 $1'], [/^In progress · (.+)$/, 'በሂደት ላይ · $1'],
  [/^(\d+) questions$/, '$1 ጥያቄዎች'], [/^(\d+) lessons$/, '$1 ትምህርቶች'], [/^(\d+) of (\d+) lessons done$/, 'ከ$2 ትምህርቶች $1 ተጠናቀዋል'],
  [/^(\d+) min$/, '$1 ደቂቃ'], [/^(\d+):(\d\d) left$/, '$1:$2 ቀርቷል'], [/^Next: (.+)\. (.+)\.$/, 'ቀጣይ፡ $1። $2።']
];

// Phase 5: app, teacher sign-up, ratings, likes, leaderboard
Object.assign(AM, {
  'Install': 'ጫን', 'Install Askolar': 'አስኮላር ጫን', 'Get the app': 'መተግበሪያውን ያግኙ', 'Get the Askolar app': 'የአስኮላር መተግበሪያን ያግኙ',
  'Install it once and open it like any other app, on phones, tablets and computers. The labs keep working without internet.': 'አንዴ ጭነው እንደ ማንኛውም መተግበሪያ በስልክ፣ በታብሌትና በኮምፒውተር ይክፈቱት። ቤተ ሙከራዎቹ ያለ ኢንተርኔትም ይሠራሉ።',
  'Android phone or tablet': 'አንድሮይድ ስልክ ወይም ታብሌት', 'iPhone or iPad': 'አይፎን ወይም አይፓድ', 'Windows, Mac, Linux or Chromebook': 'ዊንዶውስ፣ ማክ፣ ሊኑክስ ወይም ክሮምቡክ',
  'Computer lab with no internet': 'ኢንተርኔት የሌለው የኮምፒውተር ክፍል', 'More ways to install': 'ሌሎች የመጫኛ መንገዶች',
  'You are offline. The labs still work. Logins, classes, exams and the AI tutor need the internet.': 'ከመስመር ውጭ ነዎት። ቤተ ሙከራዎቹ አሁንም ይሠራሉ። መግባት፣ ክፍሎች፣ ፈተናዎችና AI አስጠኚው ኢንተርኔት ያስፈልጋቸዋል።',
  'A new version of Askolar is ready.': 'አዲስ የአስኮላር ስሪት ዝግጁ ነው።', 'Update now': 'አሁን አዘምን', 'Later': 'በኋላ',
  'Me': 'እኔ', 'Code': 'ኮድ', 'Quick menu': 'ፈጣን ምናሌ', 'My account': 'የኔ መለያ', 'Python playground': 'የፓይተን መለማመጃ',
  '🎒 I am a student': '🎒 ተማሪ ነኝ', '🧑‍🏫 I am a teacher': '🧑‍🏫 መምህር ነኝ', 'Create a teacher account': 'የመምህር መለያ ይፍጠሩ', 'Create a student account': 'የተማሪ መለያ ይፍጠሩ',
  'School teacher code (optional)': 'የትምህርት ቤቱ የመምህራን ኮድ (አማራጭ)', 'Subject(s) you teach': 'የሚያስተምሩት ትምህርት', 'Choose a username': 'የተጠቃሚ ስም ይምረጡ',
  'Choose a password': 'የይለፍ ቃል ይምረጡ', 'Type the password again': 'የይለፍ ቃሉን እንደገና ይጻፉ', 'Create my account': 'መለያዬን ፍጠር', 'Full name': 'ሙሉ ስም', 'Grade': 'ክፍል',
  'Teacher sign-up': 'የመምህራን ምዝገባ', 'Student sign-up with your class code': 'በክፍል ኮድ የተማሪ ምዝገባ', 'New here?': 'አዲስ ነዎት?',
  'Your teacher account is waiting for approval.': 'የመምህር መለያዎ ፈቃድ እየጠበቀ ነው።', 'Check again': 'እንደገና አረጋግጥ', 'Open the labs': 'ቤተ ሙከራዎቹን ክፈት',
  '☆ Rate this': '☆ ደረጃ ይስጡ', 'Save rating': 'ደረጃውን አስቀምጥ', 'No ratings yet': 'እስካሁን ደረጃ አልተሰጠም', 'Choose stars': 'ኮከቦችን ይምረጡ',
  'Poor': 'ደካማ', 'Fair': 'መካከለኛ', 'Good': 'ጥሩ', 'Very good': 'በጣም ጥሩ', 'Excellent': 'እጅግ በጣም ጥሩ', 'Thank you for your rating!': 'ስለ ደረጃዎ እናመሰግናለን!',
  'Like': 'ወደድኩት', 'Liked': 'ተወዷል', 'Leaderboard': 'የደረጃ ሰንጠረዥ', '(you)': '(እርስዎ)', 'pts': 'ነጥብ', 'Hide from students': 'ከተማሪዎች ደብቅ', 'Show to students': 'ለተማሪዎች አሳይ',
  'Students can see this leaderboard.': 'ተማሪዎች ይህን የደረጃ ሰንጠረዥ ማየት ይችላሉ።', 'Hidden from students. Only teachers see it.': 'ከተማሪዎች ተደብቋል። መምህራን ብቻ ያዩታል።',
  'Points: each lab completed 10 · each exam passed 20 · each certificate 30 · each lesson finished 5. Points count all your work on Askolar, not only this class.': 'ነጥቦች፡ እያንዳንዱ የተጠናቀቀ ቤተ ሙከራ 10 · የታለፈ ፈተና 20 · ሰርተፊኬት 30 · የተጠናቀቀ ትምህርት 5። ነጥቦቹ በአስኮላር ላይ ያለውን ሥራዎን በሙሉ ይቆጥራሉ።',
  'Show the class leaderboard to students': 'የክፍሉን የደረጃ ሰንጠረዥ ለተማሪዎች አሳይ', 'Teachers waiting for approval': 'ፈቃድ የሚጠብቁ መምህራን', 'Approve': 'አጽድቅ', 'Reject': 'አትቀበል',
  'School teacher code:': 'የትምህርት ቤቱ የመምህራን ኮድ፡', 'New code': 'አዲስ ኮድ', 'Copy': 'ቅዳ',
  'Menu': 'ምናሌ', 'Open menu': 'ምናሌ ክፈት', 'Close menu': 'ምናሌ ዝጋ', 'My space': 'የኔ ቦታ', 'Labs': 'ቤተ ሙከራዎች', 'Settings': 'ቅንብሮች', 'Language': 'ቋንቋ', 'Day / night': 'ቀን / ማታ', 'App': 'መተግበሪያ', 'Sign up': 'ይመዝገቡ', 'teacher (waiting for approval)': 'መምህር (ፈቃድ በመጠበቅ ላይ)'
});
Object.assign(AM, {
  'About': 'ስለ እኛ', 'About us': 'ስለ እኛ', 'About Brana STEM': 'ስለ ብራና STEM', 'The STEM Club of Dangila General Secondary School': 'የዳንግላ አጠቃላይ ሁለተኛ ደረጃ ትምህርት ቤት STEM ክበብ',
  'Our mission': 'ተልዕኳችን', 'Club leaders': 'የክበቡ መሪዎች', 'Teacher advisors': 'አማካሪ መምህራን', 'Members': 'አባላት', 'Join the club': 'ክበቡን ይቀላቀሉ', 'Create an account': 'መለያ ይፍጠሩ', 'Edit this page': 'ይህን ገጽ ያስተካክሉ',
  'School': 'ትምህርት ቤት', 'Where': 'ቦታ', 'We meet': 'የምንገናኘው', 'Founded': 'የተመሰረተው', 'Email': 'ኢሜል', 'Phone': 'ስልክ',
  'Labs': 'ቤተ ሙከራዎች', 'Club': 'ክበብ', 'Contact': 'አድራሻ', 'About us and team': 'ስለ እኛ እና ቡድኑ', 'Notices and join the club': 'ማስታወቂያዎች እና መቀላቀል', 'Check a certificate': 'ሰርተፊኬት ያረጋግጡ', 'Guide': 'መመሪያ', 'Site setup': 'የድረ-ገጹ ዝግጅት', 'Meet the team →': 'ቡድኑን ይተዋወቁ →',
  'Interactive STEM labs': 'በይነተገናኝ የSTEM ቤተ ሙከራዎች', 'Learn science by doing it.': 'ሳይንስን በመሥራት ይማሩ።',
  'Run real experiments on screen, design circuits and 3D parts, write code, and see maths move. Track your progress, take exams and earn certificates.': 'እውነተኛ ሙከራዎችን በስክሪን ያድርጉ፣ ወረዳዎችንና 3D ክፍሎችን ይንደፉ፣ ኮድ ይጻፉ፣ ሒሳብ ሲንቀሳቀስ ይመልከቱ። እድገትዎን ይከታተሉ፣ ፈተና ይውሰዱ፣ ሰርተፊኬት ያግኙ።',
  'interactive labs': 'በይነተገናኝ ቤተ ሙከራዎች', 'subjects': 'ትምህርቶች', 'project studios': 'የፕሮጀክት ስቱዲዮዎች', 'Offline': 'ከመስመር ውጭ', 'works without internet': 'ያለ ኢንተርኔት ይሠራል',
  'Explore the subjects': 'ትምህርቶቹን ያስሱ', 'Each subject has its own lab benches, from quick experiments to full projects.': 'እያንዳንዱ ትምህርት ከአጭር ሙከራ እስከ ሙሉ ፕሮጀክት የራሱ ቤተ ሙከራ አለው።',
  'Project studios': 'የፕሮጀክት ስቱዲዮዎች', 'Make your own work, save it as a project and show it on your profile.': 'የራስዎን ሥራ ይሥሩ፣ እንደ ፕሮጀክት ያስቀምጡ እና በመገለጫዎ ላይ ያሳዩ።',
  'Earn certificates': 'ሰርተፊኬቶችን ያግኙ', 'Notice board': 'የማስታወቂያ ሰሌዳ', 'All notices and forms →': 'ሁሉም ማስታወቂያዎችና ቅጾች →', 'All labs': 'ሁሉም ቤተ ሙከራዎች',
  'All': 'ሁሉም', 'Electricity': 'ኤሌክትሪክ', 'Mechanics': 'መካኒክስ', 'Reactions': 'ኬሚካላዊ ግብረመልሶች', 'Acids and bases': 'አሲዶችና ቤዞች', 'Organic chemistry': 'ኦርጋኒክ ኬሚስትሪ', 'Human body': 'የሰው አካል', 'Cells and molecules': 'ሴሎችና ሞለኪውሎች', 'Ecology': 'ስነ-ምህዳር', 'Functions': 'ፋንክሽኖች', 'Trigonometry': 'ትሪጎኖሜትሪ', 'Probability': 'ፕሮባቢሊቲ', 'Calculus': 'ካልኩለስ', 'More labs': 'ሌሎች ቤተ ሙከራዎች', 'Project studio': 'የፕሮጀክት ስቱዲዮ',
  'Missions': 'ተልዕኮዎች', 'Data log': 'የመረጃ መዝገብ', 'Download CSV': 'CSV አውርድ', 'Clear': 'አጽዳ', 'Nothing recorded yet.': 'እስካሁን ምንም አልተመዘገበም።', 'Record trial': 'ሙከራውን መዝግብ', 'Record': 'መዝግብ',
  'New project': 'አዲስ ፕሮጀክት', 'Not saved yet': 'ገና አልተቀመጠም', 'Log in to save your work': 'ሥራዎን ለማስቀመጥ ይግቡ', 'Log in to save': 'ለማስቀመጥ ይግቡ', 'New': 'አዲስ', 'Open': 'ክፈት', 'Save project': 'ፕሮጀክቱን አስቀምጥ', 'Share': 'አጋራ',
  'Lab view': 'የቤተ ሙከራ እይታ', 'Molecule view': 'የሞለኪውል እይታ', 'Lab bench': 'የቤተ ሙከራ ጠረጴዛ', 'Particle view': 'የቅንጣት እይታ', 'Range view': 'የተኩስ ሜዳ', 'Vectors and energy': 'ቬክተሮችና ኃይል', 'Function view': 'የፋንክሽን እይታ', 'Car on a track': 'መኪና በመንገድ ላይ',
  '3D model': '3D ሞዴል', 'Engineering drawing': 'የምህንድስና ስዕል', 'Structural formula': 'የመዋቅር ቀመር', 'Ball and stick': 'ኳስና ዘንግ', 'Calculus solver': 'የካልኩለስ መፍቻ', 'Gradient descent': 'ግራዲየንት ዲሰንት',
  'My profile': 'የኔ መገለጫ', 'Profile': 'መገለጫ', 'Save profile': 'መገለጫውን አስቀምጥ', 'View my CV': 'የኔን CV ይመልከቱ', 'Copy share link': 'የማጋሪያ አገናኙን ቅዳ', 'Copy link': 'አገናኙን ቅዳ', 'Print or save as PDF': 'አትም ወይም PDF አድርገህ አስቀምጥ', 'Edit': 'አስተካክል',
  'Choose a photo': 'ፎቶ ይምረጡ', 'Remove': 'አስወግድ', 'My projects': 'የኔ ፕሮጀክቶች', 'On my CV': 'በCVዬ ላይ', 'Skills': 'ክህሎቶች', 'Interests': 'ፍላጎቶች', 'Projects': 'ፕሮጀክቶች', 'Certificates': 'ሰርተፊኬቶች', 'Links': 'አገናኞች',
  'labs completed': 'የተጠናቀቁ ቤተ ሙከራዎች', 'exams passed': 'ያለፉ ፈተናዎች', 'certificates': 'ሰርተፊኬቶች', 'projects': 'ፕሮጀክቶች',
  'About & team': 'ስለ እኛ እና ቡድን', 'Add a person': 'ሰው ጨምር', 'About the club': 'ስለ ክበቡ', 'Team: leaders, advisors and members': 'ቡድን፡ መሪዎች፣ አማካሪዎችና አባላት',
  'All subjects': 'ሁሉም ትምህርቶች', 'All grades': 'ሁሉም ክፍሎች', 'Search courses': 'ኮርሶችን ይፈልጉ', 'General': 'አጠቃላይ', 'Logo and colour': 'አርማና ቀለም', 'Upload a picture': 'ምስል ይጫኑ', 'Use the subject icon': 'የትምህርቱን ምልክት ተጠቀም'
});
PATTERNS.push([/^💬 (\d+) comments?$/, '💬 $1 አስተያየቶች'], [/^★ Your rating: (\d)$/, '★ የእርስዎ ደረጃ፡ $1'], [/^Rate (.+)$/, '$1 ደረጃ ይስጡ'], [/^Ratings: (.+)$/, 'ደረጃዎች፡ $1'], [/^Welcome, (.+)$/, 'እንኳን ደህና መጡ፣ $1']);

const SKIP = 'script,style,textarea,pre,code,.ed,.console,.tmsgs,.certificate,[data-noi18n],.notice h3,.notice p,input';
const ATTRS = ['placeholder', 'aria-label', 'title'];
// Languages: English (the site is written in it), Amharic (AM below) and Afaan Oromoo (assets/js/space/i18n-om.js)
const LANGS = [['en', 'English', 'EN'], ['am', 'አማርኛ', 'አማ'], ['om', 'Afaan Oromoo', 'OM']];
const DICTS = { am: AM, om: {} };
const okLang = l => LANGS.some(x => x[0] === l) ? l : 'en';
let lang = 'en';
try { lang = okLang(localStorage.getItem('dscLang') || 'en'); } catch (e) {}

// Phase 7: menus, labs, reports, challenges, blog, library, branding
Object.assign(AM, {
  'Simulations': 'ሲሙሌሽኖች', 'Blog': 'ብሎግ', 'About': 'ስለ እኛ', 'Labs': 'ቤተ ሙከራዎች', 'Subjects': 'የትምህርት ዓይነቶች', 'Project studios': 'የፕሮጀክት ስቱዲዮዎች', 'Community': 'ማህበረሰብ',
  'Search all labs →': 'ሁሉንም ቤተ ሙከራዎች ፈልግ →', 'Simulation library (PhET and more) →': 'የሲሙሌሽን ቤተ መጽሐፍት (PhET እና ሌሎች) →', 'Simulation library': 'የሲሙሌሽን ቤተ መጽሐፍት', 'Simulation library (PhET and more)': 'የሲሙሌሽን ቤተ መጽሐፍት (PhET እና ሌሎች)',
  'Lab sounds': 'የቤተ ሙከራ ድምጾች', 'Open here': 'እዚህ ክፈት', 'New tab ↗': 'አዲስ ትር ↗', 'In the labs': 'በቤተ ሙከራዎች ውስጥ',
  'Optics bench': 'የብርሃን መሞከሪያ', 'Ray optics bench: lenses, mirrors and prisms': 'የብርሃን ጨረር መሞከሪያ፦ ሌንሶች፣ መስታወቶችና ፕሪዝሞች',
  'Genetics: DNA to protein and Punnett squares': 'ዘረመል፦ ከዲኤንኤ ወደ ፕሮቲን እና የፑኔት ሰንጠረዥ', 'Advanced calculus: integrals, series and slope fields': 'ከፍተኛ ካልኩለስ፦ ኢንቴግራል፣ ሲሪስ እና የተዳፋት መስኮች',
  'Applied maths: 3D shapes, chance and vectors': 'ተግባራዊ ሒሳብ፦ ባለ 3D ቅርጾች፣ ዕድል እና ቬክተሮች',
  'Area and volume': 'ስፋትና ይዘት', 'Series': 'ሲሪስ', 'Slope fields': 'የተዳፋት መስኮች', '3D shapes and nets': 'ባለ 3D ቅርጾችና መረቦቻቸው', 'Probability and statistics': 'ዕድልና ስታቲስቲክስ', 'Vectors and waves': 'ቬክተሮችና ሞገዶች',
  'DNA to protein': 'ከዲኤንኤ ወደ ፕሮቲን', 'Punnett square': 'የፑኔት ሰንጠረዥ', 'Record': 'መዝግብ', 'Check': 'አረጋግጥ', 'Missions': 'ተልዕኮዎች', 'Data log': 'የመረጃ መዝገብ', 'Download CSV': 'CSV አውርድ', 'Copy': 'ቅዳ', 'Clear': 'አጽዳ',
  '📝 Lab report': '📝 የቤተ ሙከራ ሪፖርት', 'Write up your experiment: hypothesis, snapshots, data and conclusion': 'ሙከራዎን ይጻፉ፦ መላምት፣ ምስሎች፣ መረጃ እና መደምደሚያ',
  'Title': 'ርዕስ', '1. Hypothesis': '1. መላምት', '2. Method': '2. ዘዴ', '3. Results': '3. ውጤቶች', '4. Conclusion': '4. መደምደሚያ',
  '📷 Add a snapshot of the lab': '📷 የቤተ ሙከራውን ምስል አክል', '📊 Add my data table': '📊 የመረጃ ሰንጠረዤን አክል', '🖨 Print or save as PDF': '🖨 አትም ወይም PDF አድርገህ አስቀምጥ',
  'Save to my profile': 'በመገለጫዬ አስቀምጥ', 'Save changes': 'ለውጦቹን አስቀምጥ', 'Show on my shared CV': 'በምጋራው CV ላይ አሳይ', 'Hand in for a challenge': 'ለፈተና አስረክብ', 'Start a new report': 'አዲስ ሪፖርት ጀምር',
  'My lab reports': 'የቤተ ሙከራ ሪፖርቶቼ', 'Lab reports': 'የቤተ ሙከራ ሪፖርቶች', 'Lab report': 'የቤተ ሙከራ ሪፖርት',
  'Challenges': 'ፈተናዎች (ቻሌንጆች)', '+ New challenge': '+ አዲስ ቻሌንጅ', 'New lab challenge': 'አዲስ የቤተ ሙከራ ቻሌንጅ', 'Class progress': 'የክፍሉ እድገት', '🖨 Print grade sheet': '🖨 የውጤት ሰንጠረዥ አትም',
  'Completion': 'የተጠናቀቀ', 'Points': 'ነጥቦች', 'Badges': 'ባጆች', 'My badges': 'ባጆቼ', 'Submit': 'አስገባ', 'Open the lab': 'ቤተ ሙከራውን ክፈት', 'to mark': 'ለመታረም',
  'Number answer (auto-graded)': 'የቁጥር መልስ (በራሱ የሚታረም)', 'Complete a lab mission (auto-graded)': 'የቤተ ሙከራ ተልዕኮ አጠናቅቅ (በራሱ የሚታረም)', 'Lab report (teacher marks it)': 'የቤተ ሙከራ ሪፖርት (መምህሩ ያርመዋል)',
  'Write a blog post': 'የብሎግ ጽሑፍ ጻፍ', '✎ Write a post': '✎ ጽሑፍ ጻፍ', 'All posts': 'ሁሉም ጽሑፎች', 'Comments': 'አስተያየቶች', 'Comment': 'አስተያየት ስጥ', 'Like': 'ወደድኩት', 'Liked': 'ተወዷል', 'Post it': 'ለጥፍ', 'Preview': 'ቅድመ እይታ',
  'Stories, projects and ideas from our students and teachers.': 'ከተማሪዎቻችንና ከመምህራኖቻችን የመጡ ታሪኮች፣ ፕሮጀክቶችና ሐሳቦች።', 'Log in to write': 'ለመጻፍ ይግቡ', 'My blog': 'የእኔ ብሎግ',
  'Continue with Google (Gmail)': 'በGoogle (Gmail) ይቀጥሉ', 'or': 'ወይም',
  'Profession or goal': 'ሙያ ወይም ግብ', 'LinkedIn (optional)': 'LinkedIn (ካስፈለገ)', 'Progress file': 'የእድገት ፋይል', 'Download my progress file': 'የእድገት ፋይሌን አውርድ', 'Load a progress file': 'የእድገት ፋይል ጫን', 'Send waiting progress now': 'የሚጠብቀውን እድገት አሁን ላክ',
  'Site & Branding': 'ድረ ገጽና መለያ', 'Save branding': 'መለያውን አስቀምጥ', 'Platform name (English)': 'የመድረኩ ስም (እንግሊዝኛ)', 'Platform name (Amharic)': 'የመድረኩ ስም (አማርኛ)', 'Tagline (English)': 'መለያ ሐረግ (እንግሊዝኛ)', 'Tagline (Amharic)': 'መለያ ሐረግ (አማርኛ)', 'Brand colour': 'የመለያ ቀለም', 'Certificate issuer': 'ሰርተፊኬት ሰጪ', 'Upload logo': 'አርማ ስቀል',
  '⇪ Import students (CSV)': '⇪ ተማሪዎችን አስገባ (CSV)', 'Import students from a CSV file': 'ተማሪዎችን ከCSV ፋይል አስገባ', 'Choose a CSV file': 'የCSV ፋይል ምረጥ', 'Download a template': 'ናሙና አውርድ', 'Import': 'አስገባ',
  'This page is taking longer than usual. The internet may be slow.': 'ይህ ገጽ ከወትሮው በላይ እየዘገየ ነው። ኢንተርኔቱ ቀርፋፋ ሊሆን ይችላል።', 'Try again': 'እንደገና ሞክር', 'Go home': 'ወደ ዋና ገጽ',
  'No internet right now. The labs still work. Logins, classes, exams and the AI tutor come back when you reconnect.': 'አሁን ኢንተርኔት የለም። ቤተ ሙከራዎቹ ይሰራሉ። መግቢያ፣ ክፍሎች፣ ፈተናዎችና የAI አስጠኚው ሲገናኙ ይመለሳሉ።',
  'labs work without internet': 'ቤተ ሙከራዎች ያለ ኢንተርኔት ይሰራሉ', 'Shape': 'ቅርጽ', 'Chain (straight or branched)': 'ሰንሰለት (ቀጥ ያለ ወይም ቅርንጫፍ ያለው)', 'Ring (cyclo-)': 'ቀለበት (ሳይክሎ-)', 'Carboxylic acid (–COOH on carbon 1)': 'ካርቦክሲሊክ አሲድ (–COOH በካርቦን 1 ላይ)'
});
const NUMERIC = /^[\s\d.,:;%+\-−–×÷=°()]*\d[\s\d.,:;%+\-−–×÷=°()]*(?:[a-zA-ZΩµμ]{1,3}(?:\/[a-zA-Z]{1,3})?[²³]?)?$/; // plain numbers like 20.0 Ω or 9.8 m/s² need no translation
const tr0 = k => {
  const D = DICTS[lang] || {};
  if (Object.prototype.hasOwnProperty.call(D, k)) return D[k];
  if (lang === 'am') for (const [re, out] of PATTERNS.concat(STEM.AM_PATTERNS || [])) { const m = re.exec(k); if (m) return out.replace(/\$(\d)/g, (_, i) => AM[m[i]] || m[i]); }
  if (lang === 'om') for (const [re, out] of (STEM.OM_PATTERNS || [])) { const m = re.exec(k); if (m) return out.replace(/\$(\d)/g, (_, i) => D[m[i]] || m[i]); }
  return null;
};
// The admin may rename the site (Admin → Site & Branding): look sentences up with the default name, show them with the new one.
const tr = s => {
  const k = s.trim(); if (!k || NUMERIC.test(k)) return null;
  const r = tr0(STEM.brandKey ? STEM.brandKey(k) : k);
  return r == null ? null : STEM.brandOut ? STEM.brandOut(r) : r;
};
const skip = el => el && el.closest && el.closest(SKIP);
const doText = n => {
  if (skip(n.parentElement)) return;
  const orig = n.__en != null ? n.__en : n.nodeValue;
  const t = tr(orig);
  if (t == null) return;
  n.__en = orig;
  const v = orig.replace(orig.trim(), t);
  if (n.nodeValue !== v) n.nodeValue = v;
};
const doAttrs = el => { if (skip(el.parentElement) && el.tagName !== 'INPUT' && el.tagName !== 'TEXTAREA') return; ATTRS.forEach(a => { if (!el.hasAttribute(a)) return; const key = '__en_' + a; const orig = el[key] != null ? el[key] : el.getAttribute(a); const t = tr(orig); if (t != null) { el[key] = orig; el.setAttribute(a, t); } }); };
const walk = root => {
  if (root.nodeType === 3) return doText(root);
  if (root.nodeType !== 1 || skip(root)) { if (root.nodeType === 1 && (root.tagName === 'INPUT' || root.tagName === 'TEXTAREA')) doAttrs(root); return; }
  doAttrs(root);
  const w = document.createTreeWalker(root, NodeFilter.SHOW_TEXT | NodeFilter.SHOW_ELEMENT);
  let n; while ((n = w.nextNode())) { if (n.nodeType === 3) doText(n); else doAttrs(n); }
};
const restore = () => {
  const w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT | NodeFilter.SHOW_ELEMENT); let n;
  while ((n = w.nextNode())) {
    if (n.nodeType === 3 && n.__en != null) { n.nodeValue = n.__en; n.__en = null; }
    else if (n.nodeType === 1) ATTRS.forEach(a => { if (n['__en_' + a] != null) { n.setAttribute(a, n['__en_' + a]); n['__en_' + a] = null; } });
  }
};
const obs = new MutationObserver(ms => { if (lang === 'en') return; ms.forEach(m => m.addedNodes.forEach(walk)); });

const label = () => (LANGS.find(x => x[0] === lang) || LANGS[0]);
const GLOBE = '<svg class="ico" viewBox="0 0 24 24" aria-hidden="true"><path d="M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM3.6 9h16.8M3.6 15h16.8M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18"/></svg>';
const paintButtons = () => {
  document.querySelectorAll('.langbtn').forEach(b => { b.innerHTML = GLOBE + `<span>${label()[2]}</span>`; b.setAttribute('aria-label', 'Language: ' + label()[1]); b.setAttribute('aria-haspopup', 'true'); });
  document.querySelectorAll('[data-setlang]').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.setlang === lang)));
};
STEM.i18n = {
  get lang() { return lang; },
  LANGS,
  t: s => lang !== 'en' ? (tr(s) ?? s) : s,
  set(l) {
    l = okLang(l);
    if (lang !== 'en') { obs.disconnect(); restore(); }
    lang = l;
    try { localStorage.setItem('dscLang', lang); } catch (e) {}
    document.documentElement.lang = lang;
    if (lang !== 'en') { walk(document.body); obs.observe(document.body, { childList: true, subtree: true }); }
    paintButtons();
    if (STEM.brand) STEM.brand.apply();
    if (STEM.fitNav) requestAnimationFrame(STEM.fitNav);
    if (STEM.renderTabbar) STEM.renderTabbar();
    if (STEM.syncLanguage) STEM.syncLanguage();
  },
  dict: AM,
  dicts: DICTS
};
// The language menu: one list for the header button, the phone menu and settings
const langMenu = btn => {
  const old = document.querySelector('.langmenu'); if (old) { old.remove(); if (old.__for === btn) return; }
  const m = document.createElement('div'); m.className = 'langmenu'; m.setAttribute('role', 'menu'); m.setAttribute('data-noi18n', ''); m.__for = btn;
  m.innerHTML = LANGS.map(([k, n]) => `<button type="button" role="menuitemradio" aria-checked="${k === lang}" data-setlang="${k}" lang="${k}">${n}${k === lang ? ' <span aria-hidden="true">✓</span>' : ''}</button>`).join('');
  document.body.appendChild(m);
  const r = btn.getBoundingClientRect();
  m.style.top = (r.bottom + 6 + window.scrollY) + 'px'; m.style.left = Math.max(8, Math.min(r.right - m.offsetWidth, innerWidth - m.offsetWidth - 8)) + 'px';
  const f = m.querySelector('[aria-checked=true]') || m.firstChild; f.focus();
};
document.addEventListener('keydown', e => { if (e.key === 'Escape') { const m = document.querySelector('.langmenu'); if (m) m.remove(); } });

/* ---------- Day / night mode ---------- */
const SUN = '<svg class="ico" viewBox="0 0 24 24" aria-hidden="true"><path d="M12 16a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/></svg>';
const MOON = '<svg class="ico" viewBox="0 0 24 24" aria-hidden="true"><path d="M20.5 14.5A8.5 8.5 0 1 1 9.5 3.5a7 7 0 0 0 11 11z"/></svg>';
let theme = 'auto';
try { theme = localStorage.getItem('dscTheme') || 'auto'; } catch (e) {}
const applyTheme = () => { STEM.themeDirty = true;
  const root = document.documentElement;
  if (theme === 'auto') root.removeAttribute('data-theme'); else root.setAttribute('data-theme', theme);
  const dark = theme === 'dark' || (theme === 'auto' && matchMedia('(prefers-color-scheme: dark)').matches);
  document.querySelectorAll('.themebtn').forEach(b => { b.innerHTML = dark ? SUN : MOON; b.title = dark ? 'Switch to day mode' : 'Switch to night mode'; b.setAttribute('aria-label', b.title); b.setAttribute('aria-pressed', String(dark)); });
  document.querySelectorAll('[data-settheme]').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.settheme === theme)));
};
STEM.theme = {
  // A gentle cross-fade between day and night. Browsers with View Transitions fade the whole page as one picture
  // (smooth even on slow phones); others fade colours for a moment. Nothing moves when "reduce motion" is on.
  toggle() {
    const dark = theme === 'dark' || (theme === 'auto' && matchMedia('(prefers-color-scheme: dark)').matches); theme = dark ? 'light' : 'dark';
    try { localStorage.setItem('dscTheme', theme); } catch (e) {}
    const root = document.documentElement, still = matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (still) return applyTheme();
    if (document.startViewTransition) { root.classList.add('vt-theme'); const vt = document.startViewTransition(() => applyTheme()); vt.finished.finally(() => root.classList.remove('vt-theme')); return; }
    root.classList.add('theme-anim'); applyTheme(); clearTimeout(STEM._themeT); STEM._themeT = setTimeout(() => root.classList.remove('theme-anim'), 450);
  },
  apply: applyTheme,
  // Light, dark, or follow the device ("auto")
  set(t) { theme = ['light', 'dark', 'auto'].includes(t) ? t : 'auto'; try { localStorage.setItem('dscTheme', theme); } catch (e) {} applyTheme(); },
  get mode() { return theme; }
};
applyTheme();
matchMedia('(prefers-color-scheme: dark)').addEventListener('change', applyTheme);

/* The two buttons work on their own, even before the rest of the site has loaded. */
document.addEventListener('click', e => {
  const t = e.target.closest && e.target.closest('.themebtn, .langbtn, [data-setlang], [data-settheme]');
  if (!t) { const m = document.querySelector('.langmenu'); if (m && !e.target.closest('.langmenu')) m.remove(); return; }
  e.preventDefault();
  if (t.classList.contains('themebtn')) STEM.theme.toggle();
  else if (t.dataset.settheme) STEM.theme.set(t.dataset.settheme);
  else if (t.dataset.setlang) { const m = document.querySelector('.langmenu'); if (m) m.remove(); STEM.i18n.set(t.dataset.setlang); if (t.closest('.dash')) STEM.route({ keepScroll: true }); }
  else langMenu(t);
});
const start = () => { applyTheme(); if (lang !== 'en') STEM.i18n.set(lang); else paintButtons(); };
if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start); else start();
})();
