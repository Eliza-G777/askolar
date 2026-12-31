/* Biology: the human body, alive and opened up.
   Explore: a glass body with its systems at work. Choose a system, make it exercise, follow a meal, tap an organ.
   Dissect: cut each layer with the scalpel, lift the organs out and look behind them.
   From either one, look inside an organ: organ → tissue → cell → molecule, with what each part is and how it works.
   The body is drawn in 3D by body3d.js. A device that cannot do that gets the flat drawing further down. */
(() => {
const { $, clamp, fit, SIMS, T, kit, slider } = STEM;
const E = STEM.escapeHTML;
const LEVELS = ['Organ', 'Tissue', 'Cell', 'Molecule'];
const ORGANS = {
  brain: { name: 'Brain', am: 'አንጎል', om: 'Sammuu', sys: 'Nervous system',
    L: [['The brain', 'About 1.4 kg and 86 billion neurons. The cerebrum thinks and moves muscles, the cerebellum keeps balance, and the brain stem controls breathing and heartbeat.', 'Uses about 20% of the body’s energy, but is only 2% of its mass.'],
        ['Nervous tissue', 'Neurons are linked in huge networks. Glial cells support and feed them. Grey matter holds cell bodies; white matter holds axons wrapped in fatty myelin.', 'One neuron can connect to 10 000 others.'],
        ['A neuron', 'Dendrites collect signals, the cell body adds them up, and an electrical impulse (action potential) races down the axon to the next cell.', 'Impulses travel up to 120 m/s in myelinated axons.'],
        ['The synapse', 'At the end of the axon, the impulse releases neurotransmitter molecules (like acetylcholine). They cross the tiny gap and fit receptors on the next cell, like keys in locks.', 'Many drugs work by blocking or copying neurotransmitters.']] },
  lungs: { name: 'Lungs', am: 'ሳንባ', om: 'Somba', sys: 'Respiratory system',
    L: [['The lungs', 'Air goes down the trachea into two bronchi and then thousands of bronchioles. The diaphragm moves down to breathe in.', 'Spread flat, the inside of your lungs is about the size of a tennis court.'],
        ['Alveoli', 'Bronchioles end in tiny air sacs called alveoli, wrapped in capillaries. Oxygen diffuses into the blood and carbon dioxide diffuses out.', 'About 480 million alveoli; each wall is only one cell thick.'],
        ['Alveolar wall cell and red blood cell', 'A very thin, flat cell lines the alveolus. Red blood cells squeeze through the capillary next to it, so oxygen has less than 1 µm to travel.', 'Short distance + big area + steep concentration difference = fast diffusion.'],
        ['Haemoglobin', 'Each red blood cell holds about 270 million haemoglobin molecules. Each haemoglobin has four iron (haem) groups, and each carries one O₂ molecule.', 'Carbon monoxide binds to haemoglobin 200 times more strongly than oxygen: that is why it is poisonous.']] },
  heart: { name: 'Heart', am: 'ልብ', om: 'Onnee', sys: 'Circulatory system',
    L: [['The heart', 'Four chambers: two atria on top, two ventricles below. The right side pumps blood to the lungs, the left side pumps it to the whole body. Valves stop blood flowing backwards.', 'It beats about 100 000 times a day.'],
        ['Cardiac muscle', 'Branching, striped (striated) muscle fibres joined by intercalated discs, so the electrical signal spreads and the whole chamber squeezes together.', 'Cardiac muscle never gets tired like skeletal muscle.'],
        ['A heart muscle cell', 'Packed with mitochondria (about 35% of the cell) to make ATP non-stop, and with sarcomeres: the repeating units that shorten to contract.', 'Each cell has one or two nuclei in the middle.'],
        ['Actin and myosin', 'Myosin heads grab the thin actin filaments, pull, let go and grab again, using one ATP each time. Millions of these tiny pulls make the cell shorter.', 'This is called the sliding filament model.']] },
  liver: { name: 'Liver', am: 'ጉበት', om: 'Tiruu', sys: 'Digestive system',
    L: [['The liver', 'The largest internal organ (about 1.5 kg). It stores glucose as glycogen, makes bile to digest fats, removes toxins like alcohol, and makes urea from extra amino acids.', 'It can grow back after up to 70% is removed.'],
        ['Liver lobules', 'Tiny six-sided units. Blood from the gut flows from the corners towards a central vein, past rows of liver cells that clean it and take out nutrients.', 'About 1 litre of blood passes through every minute.'],
        ['A liver cell (hepatocyte)', 'A busy chemical factory: lots of mitochondria, smooth and rough ER to make proteins and break down toxins, and granules of stored glycogen.', 'One cell does hundreds of different reactions.'],
        ['Glycogen and glucose', 'After a meal, insulin tells liver cells to join glucose molecules into long branched glycogen chains. Between meals, glucagon tells them to break it back into glucose.', 'This keeps your blood sugar steady.']] },
  stomach: { name: 'Stomach', am: 'ጨጓራ', om: 'Garaacha', sys: 'Digestive system',
    L: [['The stomach', 'A muscular bag that churns food for hours and mixes it with gastric juice. Rings of muscle (sphincters) keep the food in until it is ready.', 'It can stretch to hold over 1 litre.'],
        ['Stomach lining', 'The lining is folded into millions of gastric pits leading to glands. Mucus cells protect the wall; other cells make acid and enzymes.', 'The lining renews itself every few days.'],
        ['Parietal cell', 'This cell pumps hydrogen ions (H⁺) into the stomach, making hydrochloric acid at pH 1–2. The acid kills microbes and switches on pepsin.', 'Its membrane is deeply folded to fit in more pumps.'],
        ['Pepsin cutting a protein', 'Pepsin is an enzyme that works best in acid. Its active site fits a protein chain and breaks the peptide bonds, cutting it into shorter pieces.', 'Most enzymes would denature in such strong acid: pepsin is built for it.']] },
  intestine: { name: 'Intestines', am: 'አንጀት', om: 'Mar’ummaan', sys: 'Digestive system',
    L: [['The intestines', 'The small intestine is about 6 m long. Digestion finishes here, and almost all nutrients pass into the blood. The large intestine around it takes water back.', 'Folds, villi and microvilli give it the surface area of a small flat.'],
        ['Villi', 'The lining is covered in finger-like villi. Each has a network of capillaries to take up sugars and amino acids, and a lacteal for fats.', 'There are about 10 villi on every square millimetre.'],
        ['Lining cell (enterocyte)', 'The top of the cell has a brush border of tiny microvilli. Proteins in this membrane absorb nutrients, using active transport when needed.', 'These cells only live for 3–5 days.'],
        ['Glucose absorption', 'Enzymes split starch and sugars into glucose. Carrier proteins move glucose into the cell, together with sodium ions, and then on into the blood.', 'This is why oral rehydration drinks contain both salt and sugar.']] },
  kidney: { name: 'Kidneys', am: 'ኩላሊት', om: 'Kalee', sys: 'Excretory system',
    L: [['The kidneys', 'Two bean-shaped organs that filter all your blood about 40 times a day, keep water and salt balanced, and make urine to remove urea.', 'You can live a healthy life with just one kidney.'],
        ['Nephrons', 'Each kidney has about a million nephrons. The glomerulus filters the blood; the tubule takes back what the body needs (glucose, water, salts).', 'About 180 litres are filtered each day, but only 1.5 litres leave as urine.'],
        ['Tubule cell', 'These cells are covered in microvilli and full of mitochondria, because taking substances back needs active transport and lots of ATP.', 'ADH hormone controls how much water they take back.'],
        ['Aquaporin water channels', 'Aquaporins are protein tunnels in the cell membrane that let water molecules through one at a time, very fast. ADH puts more of them into the membrane.', 'Peter Agre won the 2003 Nobel Prize for discovering them.']] }
};
// parts with a card of their own but no deeper pictures
const MORE = {
  skin: { name: 'Skin', am: 'ቆዳ', om: 'Gogaa', sys: 'The body’s cover', L: [['The skin', 'The body’s largest organ. It keeps water in and germs out, feels touch and heat, and sweats to cool you. Under it is a yellow layer of fat that stores energy and keeps heat in.', 'The outer layer is renewed about every four weeks.']] },
  muscle: { name: 'Muscles', am: 'ጡንቻ', sys: 'Muscular system', L: [['Muscles', 'Muscles move the body by pulling on bones. They can pull but never push, so they work in pairs. The belly muscles bend the body and help you breathe out hard.', 'You have more than 600 muscles.']] },
  bone: { name: 'Bones', am: 'አጥንት', om: 'Lafee', sys: 'Skeletal system', L: [['Ribs and backbone', 'The ribs are a cage that guards the heart and lungs and swings up with each breath. The backbone holds you up and protects the spinal cord. Red marrow inside bones makes blood cells.', 'Most people have 12 pairs of ribs.']] },
  skull: { name: 'Skull', am: 'የራስ ቅል', sys: 'Skeletal system', L: [['The skull', 'A box of joined bones that protects the brain, eyes and inner ears. Only the lower jaw moves.', 'It is made of 22 bones.']] },
  vessels: { name: 'Blood vessels', am: 'የደም ስሮች', sys: 'Circulatory system', L: [['Blood vessels', 'Arteries carry blood away from the heart and veins bring it back. Drawings show veins in blue, but blood is always red: bright red with oxygen, dark red without much.', 'The aorta, the largest artery, is 2 to 3 cm wide.']] },
  nerves: { name: 'Spinal cord and nerves', am: 'ሕብለ ሰረሰር', sys: 'Nervous system', L: [['Spinal cord and nerves', 'The spinal cord carries messages between the brain and the rest of the body, and nerves branch from it to every part. Some fast reflexes are handled here, without waiting for the brain.', 'It is protected inside the backbone.']] },
  diaphragm: { name: 'Diaphragm', am: 'ድያፍራም', sys: 'Respiratory system', L: [['The diaphragm', 'A dome of muscle under the lungs. When it tightens it moves down, the chest gets bigger and air flows in. When it relaxes, air goes out.', 'A hiccup is a sudden twitch of the diaphragm.']] },
  spleen: { name: 'Spleen', am: 'ጣፊያ', sys: 'Immune system', L: [['The spleen', 'Filters the blood. It takes out old red blood cells and holds white blood cells that fight infection.', 'A red blood cell lives for about 120 days.']] },
  pancreas: { name: 'Pancreas', am: 'ቆሽት', sys: 'Digestive system', L: [['The pancreas', 'It has two jobs. It sends digestive enzymes into the small intestine, and it releases insulin and glucagon into the blood to keep blood sugar steady.', 'In type 1 diabetes the cells that make insulin are lost, so people inject it.']] },
  bladder: { name: 'Bladder', am: 'ፊኛ', sys: 'Excretory system', L: [['The bladder', 'A stretchy bag of muscle that stores the urine made by the kidneys until it leaves the body.', 'An adult bladder holds about 400 to 600 ml.']] }
};
const ALL = { ...ORGANS, ...MORE }, KEYS = Object.keys(ORGANS), MAIN = [...KEYS, 'bladder'];
const lang = () => (STEM.i18n && STEM.i18n.lang) || 'en', nameOf = k => (lang() !== 'en' && ALL[k][lang()]) || ALL[k].name;
const SYS = [['blood', 'Blood', ['heart', 'vessels']], ['air', 'Breathing', ['lungs', 'diaphragm']], ['food', 'Food', ['stomach', 'liver', 'intestine', 'pancreas']], ['nerve', 'Nerves', ['brain', 'nerves']], ['water', 'Kidneys', ['kidney', 'bladder']], ['bone', 'Bones', ['bone', 'skull']]];
const MEAL = ['Mouth: teeth cut the food and saliva starts on the starch', 'Food pipe: rings of muscle push it down in about 10 seconds', 'Stomach: acid and enzymes, churned for 2 to 4 hours', 'Small intestine: the food passes into the blood (3 to 5 hours)', 'Large intestine: water is taken back (a day or more)'], TAKES = [1.6, 2.2, 5, 11, 7];
// close up in 3D: [point on the organ, its name]; ring: where the next zoom goes in [x, y, z, radius]
const MARKS = {
  heart: { ring: [4.4, 1, 6, 1.1], parts: [[[.1, 13.2, 2.2], 'aorta: blood to the body'], [[-3, 12.6, 1.3], 'vena cava: blood from the body'], [[2.3, 10.4, 3.7], 'pulmonary artery: blood to the lungs'], [[-4.6, 7, 2], 'right atrium'], [[3, 4.4, 7], 'coronary artery: feeds the heart itself'], [[-1.8, 2.4, 6], 'right ventricle'], [[6.4, 2.4, 3], 'left ventricle: the thickest wall']] },
  lungs: { ring: [-7, 1.6, 6, 1.9], parts: [[[0, 21, .6], 'windpipe (trachea)', 1], [[3, 9.9, -.8], 'bronchus: one to each lung', 1], [[-8, 13, 6], 'right lung: three lobes'], [[9, 13, 6], 'left lung: two lobes, with room for the heart']] },
  brain: { ring: [2.6, 42.6, 6, .9], parts: [[[-2.6, 45.4, 6], 'front: thinking and planning'], [[0, 48, 1.6], 'groove between the two halves'], [[4, 47.4, -4], 'top: touch and movement'], [[-2.4, 43, -10], 'back: seeing'], [[6.6, 40.6, 1], 'side: hearing and memory'], [[-3, 38, -8.6], 'cerebellum: balance'], [[.6, 34, -2.8], 'brain stem: breathing and heartbeat']] },
  liver: { ring: [-6, -4.4, 6, 1.4], parts: [[[-9, -3, 4], 'right lobe'], [[6, -3, 6], 'left lobe'], [[.2, -3, 7], 'ligament between the lobes'], [[-4.4, -9.8, 5.4], 'gall bladder: stores bile']] },
  stomach: { ring: [4.6, -9, 6, 1.2], parts: [[[1.4, 2.4, -2.6], 'from the food pipe'], [[5.4, .6, 1], 'top of the stomach'], [[-1.4, -9.2, 4.6], 'to the small intestine'], [[9.6, -5, 3], 'thick wall of muscle: churns the food']] },
  intestine: { ring: [-1, -18.4, 6.8, 1.4], parts: [[[-9.2, -15.6, 2.8], 'large intestine: takes water back'], [[3, -21.4, 6], 'small intestine: about 6 metres long'], [[9, -20, 2.4], 'on its way out'], [[-8.2, -25, 3.6], 'where the small one joins the large one']] },
  kidney: { ring: [8.5, -11.6, -5, .65], parts: [[[5.5, -4.3, -4.8], 'adrenal gland: makes adrenaline'], [[9.1, -8.4, -5], 'cortex: filters the blood'], [[7.5, -7, -5], 'medulla: saves water'], [[5.1, -9.4, -5], 'the hollow that collects urine'], [[3.7, -16, -3.4], 'ureter: urine to the bladder'], [[-7.6, -9, -2], 'the other kidney, whole']] },
  bone: { parts: [[[0, 8, 9], 'breastbone'], [[-10.6, 4, 4], 'ribs'], [[7, 19.4, 7], 'collar bone'], [[0, -12, -3], 'backbone'], [[-8, -18, 0], 'hip bone']] },
  skull: { parts: [[[3, 41.2, 6], 'eye socket'], [[0, 33.4, 7.6], 'lower jaw: the only part that moves'], [[-3, 49, 4], 'brain case']] },
  vessels: { parts: [[[1, -6, -3.6], 'aorta: the main artery'], [[-1.6, -9, -2.8], 'vena cava: the main vein'], [[21, 0, -.8], 'to and from the arm'], [[-8.6, -36, 1.4], 'to and from the leg']] },
  nerves: { parts: [[[0, 14, -7], 'spinal cord'], [[17, 13, -1.8], 'nerves of the arm'], [[7, -27, -6], 'sciatic nerve: the thickest in the body'], [[-10, 5, -4], 'nerves between the ribs']] },
  diaphragm: { parts: [[[2, -1.4, 1], 'tendon in the middle'], [[-9.6, -3.4, 1], 'muscle: tightens to pull it down']] },
  pancreas: { parts: [[[-2.2, -10.4, 1.2], 'head: joins the small intestine'], [[8.4, -5.6, -3], 'tail']] },
  muscle: { parts: [[[-8, 12, 8], 'chest muscle: pulls the arm in'], [[2.6, -4, 9], 'belly muscle: bends the body'], [[-10, -8, 5], 'side muscle: twists the body']] },
  skin: { parts: [] }, spleen: { parts: [] }, bladder: { parts: [] }
};
// where each main organ is seen from the front, for its name
const SPOT3 = { brain: [2, 46, 5], lungs: [-7.4, 13, 4], heart: [2.4, 5, 6], liver: [-7, -4, 5], stomach: [7.6, -5, 4], intestine: [3, -17, 6], kidney: [-7.4, -11, -3.6], bladder: [0, -28.6, 6], vessels: [21, 2, -.8], nerves: [16, 14, -1.8], diaphragm: [-9, -2, 2], pancreas: [6, -7, -2], bone: [-10.6, 4, 4], skull: [-3, 49, 4], spleen: [9.6, -4, -2], skin: [0, 0, 9], muscle: [-7, 10, 8] };
// the numbers a doctor would watch: name, unit, systems that light up, the part in charge, usual at rest, what it is, what to try, ends of its small graph
const SIGNS = {
  bp: ['Blood pressure', 'mmHg', ['blood'], 'heart', 'about 120/80 mmHg', 'The push of the blood on the walls of the arteries. The first number is when the heart squeezes, the second when it rests between two beats.', 'Press Exercise! Which of the two numbers changes?', 90, 200],
  o2: ['Blood oxygen', '%', ['air', 'blood'], 'lungs', '95 to 100%', 'How much of the haemoglobin in the arteries is carrying oxygen. In one study, people of the Ethiopian highlands living at about 3,500 m had 95% on average, close to people at sea level.', 'Go up to Ras Dashen, or breathe only 8 times a minute while the heart works hard.', 65, 101],
  co2: ['Carbon dioxide', 'mmHg', ['air', 'nerve'], 'brain', '35 to 45 mmHg', 'Cells make it as they release energy, and the lungs breathe it out. The brain stem measures it in the blood and sets how fast you breathe.', 'Set the heart to 120. Which breathing rate keeps it between 35 and 45?', 12, 82],
  co: ['Blood pumped', 'L/min', ['blood'], 'heart', 'about 5 L/min', 'Beats per minute × the blood in one beat (about 70 ml at rest). At rest, all of your blood goes round about once a minute.', 'During exercise each beat also pushes out more blood. Work out how much.', 2, 21],
  air: ['Air breathed', 'L/min', ['air'], 'diaphragm', '6 to 8 L/min', 'Breaths per minute × the air in one breath (about half a litre at rest). Hard work makes each breath deeper as well as faster.', 'How many times more air does the body need when it exercises?', 0, 80],
  temp: ['Temperature', '°C', ['blood'], 'vessels', '36.5 to 37.5 °C', 'Working muscles make heat. The skin loses it: more blood flows close to the surface and sweat dries on it.', 'Which goes back to normal first after exercise, the heart or the temperature?', 36.5, 39],
  sugar: ['Blood sugar', 'mg/dL', ['food'], 'pancreas', '70 to 100 mg/dL before a meal', 'Glucose in the blood, the fuel of every cell. After a meal the pancreas sends out insulin, and the liver stores the extra as glycogen.', 'Press Eat food. Where is the meal when the number starts to rise?', 60, 150],
  kcal: ['Energy used', 'kcal/min', ['blood', 'food'], 'liver', 'about 1.3 kcal/min', 'Respiration in the cells releases energy from glucose and oxygen. Only about a quarter can become movement; the rest is heat.', 'Compare it with the oxygen and the temperature during exercise.', 0, 17],
  urine: ['Urine made', 'ml/min', ['water'], 'kidney', 'about 1 ml/min', 'The kidneys filter about 120 ml of blood plasma every minute and take back nearly all of it. What is left is urine.', 'What happens to it during exercise, and why is that useful?', 0, 1.3],
  muscle: ['Blood to muscles', '%', ['blood'], 'vessels', 'about 20%', 'Small arteries widen in the muscles that work and narrow in the gut and kidneys, so the blood goes where it is needed.', 'Why is it a bad idea to run hard just after a big meal?', 0, 95]
};
// where the body is: name, metres above the sea, beats and breaths a minute at rest there (for a visitor)
const PLACE = [['Sea level', 0, 72, 14], ['Addis Ababa', 2355, 76, 15], ['Ras Dashen', 4550, 90, 17]];
// One step of the body's chemistry. The slow ones (heat, sugar, urine) run about a minute for each second.
function signs(v, bpm, br, at, gut, dt) {
  const [, high, b0] = PLACE[at], work = v.work = clamp((bpm - b0) / (160 - b0), 0, 1.25), hard = Math.min(1, work), one = clamp(.5 + (br - 14) * .075, .3, 2.2), near = (k, to, s) => v[k] += (to - v[k]) * (1 - Math.exp(-dt / s));
  const oxygen = .27 + 2.45 * work;                                                                        // litres used each minute
  near('co2', clamp(863 * oxygen * (.84 + .11 * hard) / Math.max(1, br * (one - .15)), 14, 80), 5);        // made ÷ breathed out
  const p = Math.max(20, .2095 * (760 * Math.pow(1 - 2.25577e-5 * high, 5.2559) - 47) - v.co2 / .84 - 6);  // oxygen pressure in the arteries
  near('o2', 100 / (23400 / (p * p * p + 150 * p) + 1), 3); near('sys', 118 + 65 * work + Math.min(0, bpm - b0) * .4, 2); near('dia', 78 - 4 * hard, 2);
  v.co = bpm * clamp(70 + (bpm - 72) * .45, 60, 115) / 1000; v.air = br * one; v.kcal = oxygen * 4.9;
  near('temp', 36.9 + 1.7 * work, 15); near('urine', 1 - .65 * hard, 5); near('muscle', 20 + 52 * work - (gut ? 4 : 0), 2); v.sugar += ((gut ? 8 : 0) - .12 * (v.sugar - 90 + 10 * hard)) * dt;
}
const READ = { bp: v => `${Math.round(v.sys)}/${Math.round(v.dia)}`, o2: v => Math.round(v.o2), co2: v => Math.round(v.co2), co: v => v.co.toFixed(1), air: v => Math.round(v.air), temp: v => v.temp.toFixed(1), sugar: v => Math.round(v.sugar), kcal: v => v.kcal.toFixed(1), urine: v => v.urine.toFixed(1), muscle: v => Math.round(v.muscle) };
const ALARM = { o2: v => v.o2 < 90 && 'low', co2: v => v.co2 > 50 ? 'high' : v.co2 < 26 && 'low', temp: v => v.temp > 38.7 && 'high', sugar: v => v.sugar < 68 && 'low' };
let shown = null;   // the 3D body on the page (one at a time: it is given back when the lab opens again)

SIMS.push({ id: 'dissection-lab', subject: 'biology', position: 0, title: 'The human body: explore and dissect', level: 'Grade 9–12',
  blurb: 'A living body in 3D. Turn it, switch on its systems, make it run and give it a meal. Then start the dissection: take the scalpel, lift the organs out, and zoom from an organ to its cells and molecules.',
  mount(el) {
    el.classList.add('bodylab');
    el.innerHTML = `<style>
      .bodylab .solid{background:linear-gradient(light-dark(#eef3f8,#22304a),light-dark(#c6d2df,#0e1626))}.bodylab .fig>canvas:not(.solid){z-index:1}.bodylab .fig>canvas:focus-visible{outline:3px solid var(--brand);outline-offset:-3px}
      .bodylab .bview:not([hidden]){position:absolute;right:8px;top:52px;z-index:2;display:grid;gap:6px}.bodylab .bview button{font:inherit;font-size:12px;font-weight:600;line-height:1;padding:0;width:52px;height:44px;border-radius:10px;border:1px solid var(--line);background:var(--bg);color:var(--ink);cursor:pointer;opacity:.9}.bodylab .bview button:hover{opacity:1}
      .bodylab .bcap{position:absolute;left:10px;top:10px;right:66px;z-index:2;margin:0;justify-self:start;padding:9px 13px;border-radius:10px;background:#14233a;color:#fff;font-size:15px;font-weight:600;line-height:1.35;width:fit-content}
      .bodylab .bcard{display:none}@media(max-width:980px){.bodylab .bview:not([hidden]){top:8px;gap:4px}}
      @media(max-width:980px){.bodylab .kfigwrap .fig.tall{min-height:max(440px,62vh)}.bodylab .bcard:not([hidden]){display:flex;position:absolute;left:8px;right:8px;bottom:8px;z-index:2;flex-flow:row nowrap;align-items:center;gap:10px;justify-content:space-between;padding:8px 8px 8px 14px;border-radius:12px;background:var(--bg);border:1px solid var(--line);box-shadow:0 4px 16px rgba(10,20,40,.18)}.bodylab .bcard .btn{flex:none;width:auto;margin:0}.bodylab .acts{margin-block:10px 4px}}
      .bodylab .vitals:not([hidden]){display:grid;gap:8px;margin-block:4px}.bodylab .vgrid{display:grid;grid-template-columns:repeat(5,minmax(0,1fr));gap:1px;border:1px solid var(--line);border-radius:12px;overflow:hidden;background:var(--line)}
      .bodylab .vgrid button{display:grid;grid-template-columns:minmax(0,1fr) auto;gap:1px 6px;align-content:space-between;text-align:start;padding:10px 12px 6px;border:0;border-radius:0;background:var(--bg);color:var(--ink);font:inherit;cursor:pointer}.bodylab .vgrid button:hover{background:var(--surface)}.bodylab .vgrid button:focus-visible{outline:3px solid var(--brand);outline-offset:-3px}
      .bodylab .vgrid span{font-size:13.5px;color:var(--mut)}.bodylab .vgrid i{font-style:normal;font-size:12.5px;font-weight:700;color:light-dark(#b3261e,#ffb4ab)}.bodylab .vgrid strong{grid-column:1/-1;font-size:23px;line-height:1.2;font-variant-numeric:tabular-nums}.bodylab .vgrid small{font-size:12.5px;font-weight:500;color:var(--mut)}
      .bodylab .vgrid svg{grid-column:1/-1;width:100%;height:24px;overflow:visible}.bodylab .vgrid path{fill:none;stroke:var(--brand);stroke-width:1.8;stroke-linejoin:round;vector-effect:non-scaling-stroke}.bodylab .vgrid [aria-pressed=true]{box-shadow:inset 0 3px 0 var(--brand);background:var(--surface)}
      .bodylab .vwhy h4{margin:0 0 2px}.bodylab .vwhy p{margin:0 0 4px;max-width:78ch}.bodylab .bnotes{display:grid;grid-template-columns:minmax(0,1fr) auto;gap:10px;align-items:end}.bodylab .bnotes textarea{display:block;box-sizing:border-box;width:100%;margin-top:4px;padding:9px 11px;border:1px solid var(--line);border-radius:10px;background:var(--bg);color:var(--ink);font:inherit;font-size:15px;resize:vertical}.bodylab .forx:not([hidden]),.bodylab .ford:not([hidden]){display:grid;gap:12px}
      @media(max-width:980px){.bodylab .vgrid{grid-template-columns:repeat(auto-fit,minmax(148px,1fr))}}@media(max-width:560px){.bodylab .bnotes{grid-template-columns:minmax(0,1fr)}}
      </style><div class="kproj"></div>` + kit.shell({ views: ['Explore', 'Dissect'], aria: 'A human body in 3D. Drag to turn it, tap an organ to learn about it. The organ buttons beside it do the same.', tall: true,
      extra: `<section class="vitals" aria-label="Vital signs"><div class="vgrid">${Object.entries(SIGNS).map(([k, s]) => `<button type="button" data-m="${k}" aria-pressed="false"><span>${s[0]}</span><i hidden></i><strong><b class="v-${k}"></b> <small>${s[1]}</small></strong><svg viewBox="0 0 80 24" preserveAspectRatio="none" aria-hidden="true"><path/></svg></button>`).join('')}</div><div class="vwhy" aria-live="polite"></div></section>
        <div class="bnotes"><label><b>My notes on this organ</b><textarea class="notes" rows="2" maxlength="600" placeholder="What surprised you? How does the structure fit the job?"></textarea></label><button type="button" class="btn ghost rec">Record this level</button></div>`, panel: `
      <div class="forx">
        <div><b class="flabel">Body systems</b><div class="chips sys" role="group" aria-label="Body systems"><button type="button" data-s="" class="on" aria-pressed="true">All</button>${SYS.map(([k, n]) => `<button type="button" data-s="${k}" aria-pressed="false">${n}</button>`).join('')}</div></div>
        ${slider('bpm', 'Heart rate', 50, 180, 1, 72, ' beats/min')}${slider('br', 'Breathing rate', 8, 40, 1, 14, ' breaths/min')}
        <div><b class="flabel">Place</b><div class="chips place" role="group" aria-label="Place">${PLACE.map(([n], i) => `<button type="button" data-p="${i}" class="${i ? '' : 'on'}" aria-pressed="${!i}">${n}</button>`).join('')}</div></div>
        <div class="row acts"><button type="button" class="btn y run">Exercise!</button><button type="button" class="btn ghost eat">Eat food</button><label class="check"><input type="checkbox" class="labels" checked> Labels</label></div>
      </div>
      <div class="ford" hidden><b class="flabel">Layers</b><div class="chips layers"><button type="button" data-l="skin" class="on">Skin</button><button type="button" data-l="muscle" class="on">Muscles</button><button type="button" data-l="bone" class="on">Ribs</button></div>
        <div class="row" style="margin-top:6px"><button type="button" class="btn y peel">Cut the next layer</button><button type="button" class="btn ghost reset">Close up</button></div></div>
      <nav class="zoomtrail" aria-label="Zoom level" style="display:flex;flex-wrap:wrap;align-items:center;gap:4px"></nav>
      <div class="chips orgs" role="group" aria-label="Organs"></div>
      <div class="out kinfo" aria-live="polite"></div>
      <div class="row"><button type="button" class="btn ghost out">− Zoom out</button><button type="button" class="btn y in">+ Look inside</button></div>` });
    let said = 'Drag to turn, tap an organ', flat = false, mode = 0, layers = { skin: true, muscle: true, bone: true }, organ = null, level = -1, anim = 1, t = 0, notes = {}, visited = {}, systems = new Set(), hover = null, ring = null;
    let bpm = 72, br = 14, at = 0, sign = null, run = 0, settle = 0, held = 0, thin = 0, hp = 0, ap = 0, flow = 0, spark = 0, pulse = 0, breath = 0, meal = -1, ate = false;
    const v = { sys: 118, dia: 78, o2: 97.4, co2: 40, temp: 36.9, sugar: 90, urine: 1, muscle: 20 }, past = {}; signs(v, bpm, br, at, false, 0);
    const met = new Set(), fig = $('.fig', el), cv = $('canvas', fig), solid = document.createElement('canvas'); solid.className = 'solid'; solid.setAttribute('aria-hidden', 'true'); cv.after(solid); cv.tabIndex = 0;
    fig.insertAdjacentHTML('beforeend', `<div class="bview" role="group" aria-label="Turn the body">${[['3D', 'iso'], ['Front', 0], ['Side', 1.57], ['Behind', 3.14]].map(([n, a]) => `<button type="button" data-y="${a}">${n}</button>`).join('')}</div><p class="bcap" role="status" hidden></p><div class="bcard" hidden><b></b><button type="button" class="btn y sm"></button></div>`);
    const cap = $('.bcap', fig), card = $('.bcard', fig);
    const log = kit.logger(el, ['Organ', 'Level', 'Part', 'Job'], { name: 'dissection-notes' });
    $('.rec', el).onclick = () => { if (!organ) { STEM.ui.toast('Choose an organ first'); return; } const l = Math.max(0, level), L = ALL[organ].L[l]; log.add([ALL[organ].name, LEVELS[l], L[0], L[1].split('. ')[0]]); };
    const mis = kit.missions(el, [
      { id: 'run', title: 'Push the heart past 140 beats a minute', hint: 'What does the breathing do at the same time, and why?', check: () => bpm >= 140 },
      { id: 'stem', title: 'Be the brain stem: with the heart at 120, keep carbon dioxide between 35 and 45', hint: 'Too few breaths and it climbs, too many and it falls. Hold it for 5 seconds.', check: () => held > 5 },
      { id: 'meal', title: 'Follow a meal all the way through', hint: 'In Explore, give the body something to eat.', check: () => ate },
      { id: 'behind', title: 'Lift the intestines out and find the kidneys', check: () => out.has('intestine') && met.has('kidney') },
      { id: 'deep', title: 'Go all the way down one organ', hint: 'Organ → tissue → cell → molecule.', check: () => Object.values(visited).some(v => v.size === 4) },
      { id: 'four', title: 'Look inside four different organs', hint: 'Different organs, different jobs: compare their cells.', check: () => Object.keys(visited).filter(k => ORGANS[k]).length >= 4 },
      { id: 'o2', title: 'Find where oxygen joins the blood', hint: 'Which molecule carries oxygen, and in which organ does it pick it up?', check: () => visited.lungs && visited.lungs.has(3) }
    ], 'dissection-lab');
    kit.projects(el, { kind: 'dissection', defaultTitle: 'My dissection notes', getData: () => ({ notes }), setData: d => { notes = (d && d.notes) || {}; show(); }, describe: () => `Notes on ${Object.keys(notes).filter(k => notes[k] && ALL[k]).map(k => ALL[k].name).join(', ') || 'no organs yet'}.` });

    // ---------- the controls ----------
    const LAY = ['skin', 'muscle', 'bone'], opened = { skin: 0, muscle: 0, bone: 0 }, top = () => LAY.find(k => layers[k]), free = () => !top() && LAY.every(k => opened[k] > .9);
    const floor = k => ORGANS[k] ? 4 : flat ? 0 : 1, small = matchMedia('(max-width:980px)'), tried = () => STEM.markTried('dissection-lab'), sound = n => { if (STEM.sound) STEM.sound.play(n); };
    kit.views(el, ['Explore', 'Dissect'], i => { mode = i; $('.forx', el).hidden = !!i; $('.ford', el).hidden = !i; $('.vitals', el).hidden = !!i; $('.acts', el).style.display = i ? 'none' : ''; organ = sign = null; level = -1; meal = -1; pose(i ? 0 : ISO); show(); });
    el.querySelectorAll('.sys button').forEach(b => b.onclick = () => { const k = b.dataset.s; if (!k) systems.clear(); else systems.has(k) ? systems.delete(k) : systems.add(k); if (systems.size === SYS.length) systems.clear(); organ = sign = null; level = -1; meal = -1; tried(); show(); });
    ['bpm', 'br'].forEach(k => $('.' + k, el).oninput = e => { run = settle = 0; if (k === 'bpm') bpm = +e.target.value; else br = +e.target.value; tell(); tried(); });
    const tell = () => { $('.bpm', el).value = bpm; $('.br', el).value = br; $('.bpmv', el).textContent = Math.round(bpm) + ' beats/min'; $('.brv', el).textContent = Math.round(br) + ' breaths/min'; };
    $('.run', el).onclick = () => { run = 8; organ = null; level = -1; meal = -1; tried(); show(); };
    el.querySelectorAll('.place button').forEach(b => b.onclick = () => { at = +b.dataset.p; el.querySelectorAll('.place button').forEach(x => { x.classList.toggle('on', x === b); x.setAttribute('aria-pressed', x === b); }); run = 0; settle = .01; thin = at ? 8 : 0; tried(); });
    el.querySelectorAll('.vgrid button').forEach(b => b.onclick = () => { sign = sign === b.dataset.m ? null : b.dataset.m; organ = null; level = -1; tried(); show(); });
    let place = ''; const home = () => { const at = el.closest('.staged') ? 'side' : small.matches ? 'under' : 'wide'; if (at === place || !el.isConnected) return; place = at; const V = $('.vitals', el), A = $('.acts', el), F = $('.forx', el);
      if (at === 'under') $('.kfigwrap', el).append(A, V); else { F[at === 'side' ? 'prepend' : 'append'](A); $('.kmain', el).after(V); }
      const bar = $('.kproj', el); if (at === 'wide') V.after(bar); else $('.klab', el).before(bar); }; home(); addEventListener('resize', home);   // theatre view: under its tabs, never over the picture
    $('.eat', el).onclick = () => { meal = 0; organ = null; level = -1; tried(); show(); };
    const setLayers = () => el.querySelectorAll('.layers button').forEach(b => { b.classList.toggle('on', layers[b.dataset.l]); b.setAttribute('aria-pressed', layers[b.dataset.l]); });
    el.querySelectorAll('.layers button').forEach(b => b.onclick = () => { layers[b.dataset.l] = !layers[b.dataset.l]; cut = 0; auto = false; setLayers(); go(null, -1); });
    $('.peel', el).onclick = () => { if (organ) go(null, -1); if (top()) { auto = true; spent = false; turnTo = 0; } else STEM.ui.toast('All layers are open: tap an organ.'); tried(); };
    $('.reset', el).onclick = () => { layers = { skin: true, muscle: true, bone: true }; out.clear(); cut = 0; auto = false; turnTo = 0; setLayers(); go(null, -1); };
    const go = (o, l) => { leave(o, l); if (o) sign = null; organ = o; level = l; anim = 0; meal = -1; if (o) { met.add(o); if (l >= 0) (visited[o] = visited[o] || new Set()).add(l); } if (l === 0) pose(0); else if (l < 0 && !mode) pose(ISO); show(); };
    const select = k => { if (k === organ && level < 0) k = null; if (k) { sound('tick'); sign = null; } organ = k; level = -1; meal = -1; if (k) met.add(k); tried(); show(); };
    const deeper = () => { if (!organ) { STEM.ui.toast(mode && top() ? 'Open the layers, then tap an organ' : 'Tap an organ'); return; } if (level + 1 < floor(organ)) go(organ, level + 1); };
    $('.in', el).onclick = $('button', card).onclick = deeper;
    $('.out', el).onclick = () => { if (level > 0) go(organ, level - 1); else if (level === 0) { const o = organ; go(null, -1); select(o); } else if (organ) select(null); };
    $('.notes', el).oninput = e => { if (organ) notes[organ] = e.target.value; };
    fig.querySelectorAll('.bview button').forEach(b => b.onclick = () => { still(); pose(b.dataset.y === 'iso' ? ISO : +b.dataset.y); tried(); });
    const title = k => { const x = ALL[k][lang()] || ALL[k].am; return ALL[k].name + (x ? ' · ' + x : ''); };
    const lit = () => meal >= 0 ? ['food'] : sign ? SIGNS[sign][2] : systems.size ? [...systems] : null, parts = () => lit() ? SYS.filter(s => lit().includes(s[0])).flatMap(s => s[2]) : MAIN;
    function show() {
      const O = organ && ALL[organ], l = Math.max(0, level), L = O && O.L[l], last = O && level + 1 >= floor(organ);
      $('.zoomtrail', el).hidden = level < 0; $('.zoomtrail', el).style.display = level < 0 ? 'none' : 'flex';
      $('.zoomtrail', el).innerHTML = `<button type="button" class="btn ghost sm" data-l="-1"${level < 0 ? ' aria-current="step"' : ''}>Body</button>${organ && level >= 0 ? LEVELS.map((n, i) => i <= level ? `<span>›</span><button type="button" data-l="${i}" class="btn ghost sm"${i === level ? ' aria-current="step"' : ''}>${i === 0 ? O.name : n}</button>` : '').join('') : ''}`;
      el.querySelectorAll('.zoomtrail button').forEach(b => b.onclick = () => +b.dataset.l < 0 ? go(null, -1) : go(organ, +b.dataset.l));
      const box = $('.kinfo', el);
      if (O) box.innerHTML = `<p class="note">${E(O.sys)}${level >= 0 && O.L.length > 1 ? ` · level ${l + 1} of 4: ${LEVELS[l].toLowerCase()}` : ''}</p><h4>${E(l ? L[0] : title(organ))}</h4><p>${E(L[1])}</p><p class="note">💡 ${E(L[2])}</p>${level >= 0 && !last ? '<p class="note">Tap the ring, or press “Zoom in”, to go deeper.</p>' : ''}`;
      else if (!mode) box.innerHTML = '<h4>This body is alive</h4><p>Tap an organ to see what it does. Choose a body system to see its parts work together, then make the body exercise or give it something to eat.</p>';
      else box.innerHTML = `<h4>${layers.skin ? 'Open the skin' : layers.muscle ? 'Open the muscles' : layers.bone ? 'Open the rib cage' : 'Every organ is in view'}</h4><p>${layers.skin ? 'Drag the scalpel down the dotted line. The skin is the body’s largest organ: it keeps water in and germs out.' : layers.muscle ? 'Cut down the middle again. Surgeons use this line because it is tough tissue between the muscles, with little blood in it.' : layers.bone ? 'Cut down the breastbone. The ribs guard the heart and lungs, and swing up each time you breathe in.' : 'Tap an organ to study it, or lift it out to see what lies behind. Where are the kidneys?'}</p>`;
      const W = sign && SIGNS[sign]; el.querySelectorAll('.vgrid button').forEach(b => b.setAttribute('aria-pressed', b.dataset.m === sign));
      $('.vwhy', el).innerHTML = W ? `<h4>${E(W[0])}</h4><p>${E(W[5])}</p><p class="note">Usual at rest: ${E(W[4])}. ${E(W[6])}</p>` : '<p class="note">Tap a number to see what it means and which organs control it. Heat, sugar and urine are speeded up: one second here is about a minute.</p>';
      const list = mode ? (top() ? [] : [...MAIN, 'spleen', 'pancreas']) : parts(), orgs = $('.orgs', el);
      orgs.hidden = level >= 0 || !list.length; orgs.innerHTML = list.map(k => `<button type="button" data-o="${k}" class="${k === organ ? 'on' : ''}" aria-pressed="${k === organ}">${ALL[k].name}</button>`).join(''); orgs.querySelectorAll('button').forEach(b => b.onclick = () => select(b.dataset.o));
      el.querySelectorAll('.sys button').forEach(b => { const on = b.dataset.s ? (lit() || []).includes(b.dataset.s) : !lit(); b.classList.toggle('on', on); b.setAttribute('aria-pressed', on); });
      $('.notes', el).value = organ ? notes[organ] || '' : ''; $('.notes', el).disabled = !organ;
      const word = level < 0 ? '+ Look inside' : '+ Zoom in'; $('.in', el).textContent = word; $('.in', el).disabled = !!last; $('.out', el).disabled = !organ;
      card.hidden = !O || level >= 0; if (O) { $('b', card).textContent = title(organ); $('button', card).textContent = 'Look inside'; $('button', card).hidden = !!last; }
      $('.bview', fig).hidden = level > 0 || flat;
      const say = mode && top() ? 'Drag the scalpel down' : flat ? 'Tap an organ' : 'Drag to turn, tap an organ', tip = $('.grabtip', fig); if (tip && say !== said) tip.textContent = said = say;
    }
    let turnTo = null, tiltTo = null, cut = 0, auto = false, spent = false, lift = null; const out = new Set();
    show();

    // ---------- the living body: heart, breath, blood, a meal ----------
    const ecg = p => { p -= Math.floor(p); const g = (m, s) => Math.exp(-(((p - m) / s) ** 2)); return .13 * g(.13, .028) - .12 * g(.225, .011) + g(.25, .013) - .24 * g(.277, .013) + .26 * g(.5, .055); };
    function live(dt) {
      const to = (a, b, s) => a < b ? Math.min(b, a + s * dt) : Math.max(b, a - s * dt), [, high, b0, r0] = PLACE[at], S = [...(B ? B.STAGE : [0, .015, .068, .119, .795]), 1], stage = meal < 0 ? -1 : Math.max(0, S.findIndex((q, k) => meal < S[k + 1]));
      if (run > 0) { run -= dt; bpm = to(bpm, Math.max(160, bpm), 30); br = to(br, Math.max(34, br), 7); tell(); if (run <= 0) { run = 0; settle = 3; } }
      else if (settle > 0 && dt) { settle = Math.max(.01, settle - dt); if (settle <= .01) { bpm = to(bpm, b0, 9); br = to(br, r0, 2.2); tell(); if (bpm === b0 && br === r0) settle = 0; } }
      signs(v, bpm, br, at, stage === 3, dt); thin -= dt; held = !run && !settle && bpm > 112 && bpm < 130 && v.co2 > 34.5 && v.co2 < 45.5 ? held + dt : 0;
      hp += dt * bpm / 60; ap += dt * br / 60; flow = (flow + dt * bpm / 60 * .55) % 1; spark = (spark + dt * 1.5) % 1;
      const p = hp % 1; pulse = p > .28 && p < .58 ? Math.sin((p - .28) / .3 * Math.PI) : 0; breath = (.5 - .5 * Math.cos(ap * 2 * Math.PI)) * clamp(.6 + (br - 14) * .02, .5, 1);
      if (stage >= 0) { meal += dt * (S[stage + 1] - S[stage]) / TAKES[stage]; if (meal >= 1) { meal = -1; ate = true; show(); } }
      const say = mode ? '' : stage >= 0 ? MEAL[stage] : v.co2 > 52 ? 'Too little air for this much work. The brain stem would make you breathe faster.' : v.work < .1 && br > r0 + 7 && v.co2 < 28 ? 'Breathing this fast at rest washes out carbon dioxide: people feel dizzy.' : thin > 0 ? `Thin air at ${high.toLocaleString('en')} m: each breath holds less oxygen, so the heart and the breathing speed up.` : '';
      if (cap.dataset.w !== say) { cap.dataset.w = say; cap.textContent = say; cap.hidden = !say; }
    }
    // the numbers under the body, and a small graph of the last half minute for each
    let next = 0, wrote = 0;
    function numbers(dt) {
      next -= dt; const now = performance.now(); if (next <= 0 && dt) { next = .4; for (const k in SIGNS) { const h = past[k] = past[k] || []; h.push(k === 'bp' ? v.sys : v[k]); if (h.length > 80) h.shift(); } }
      if (now - wrote < 240) return; wrote = now;
      for (const k in SIGNS) { const s = SIGNS[k], b = $('.v-' + k, el), txt = String(READ[k](v)), cell = b.closest('button'), bad = ALARM[k] ? ALARM[k](v) : ''; if (b.textContent !== txt) b.textContent = txt; const flag = $('i', cell); if (flag.dataset.w !== (bad || '')) { flag.dataset.w = bad || ''; flag.textContent = bad || ''; flag.hidden = !bad; }
        const h = past[k] || []; $('path', cell).setAttribute('d', h.map((n, i) => `${i ? 'L' : 'M'}${80 - h.length + 1 + i} ${(23 - clamp((n - s[7]) / (s[8] - s[7]), 0, 1) * 22).toFixed(1)}`).join('')); }
    }
    // a small monitor: the heart's signal and the breath
    function monitor(c, w, h) {
      const W = w < 480 ? 176 : 236, x = 10, y = h - 90, tr = W - 96;
      c.fillStyle = 'rgba(12,22,40,.86)'; c.beginPath(); c.roundRect ? c.roundRect(x, y, W, 80, 11) : c.rect(x, y, W, 80); c.fill();
      [['#4ade80', 34, 21, u => ecg(hp + u * bpm / 60), Math.round(bpm), 'beats/min'], ['#7dc4ff', 66, 9, u => -Math.cos((ap + u * br / 60) * 2 * Math.PI), Math.round(br), 'breaths/min']].forEach(([col, base, tall, f, n, unit], r) => {
        const span = r ? 9 : 3; c.strokeStyle = col; c.lineWidth = 1.8; c.lineJoin = 'round'; c.beginPath(); for (let i = 0; i <= tr; i += r ? 3 : .25) { const yy = y + base - f((i / tr - 1) * span) * tall; i ? c.lineTo(x + 10 + i, yy) : c.moveTo(x + 10, yy); } c.stroke();
        c.fillStyle = col; c.font = '700 18px system-ui,sans-serif'; c.textAlign = 'right'; c.fillText(n, x + W - 10, y + (r ? 60 : 25)); c.fillStyle = '#d5deec'; c.font = '11px system-ui,sans-serif'; c.fillText(unit, x + W - 10, y + (r ? 72 : 37)); });
    }

    // ---------- the 3D body ----------
    let B = null, asked = false, rest = 0, sway = 0; const still = () => { cam.yaw += sway; sway = rest = 0; };
    const start = () => { asked = true; if (shown) { shown.free(); shown = null; } STEM.loadScript('assets/js/body3d.js').then(() => { if (!solid.isConnected) return; shown = B = STEM.body3d(solid); if (!B) { flat = true; show(); } }).catch(() => { flat = true; show(); }); };
    const TAN = Math.tan(.25), ISO = [-.72, .5], cam = { yaw: ISO[0], pitch: ISO[1], far: 240, x: 0, y: 6, z: 0 }, off = {}, rise = {}, LIFT = [...MAIN, 'spleen', 'pancreas']; LIFT.forEach(k => { off[k] = [0, 0, 0]; rise[k] = [0, 0, 0, 1]; });
    const deep = () => ({ skin: 0, muscle: 1.2, bone: 2.6 })[top()] || 0, y0 = () => top() === 'bone' ? 17.4 : 20, y1 = () => top() === 'bone' ? .6 : -25.6, along = v => { const y = y0() + (y1() - y0()) * v; return B.at([0, y, B.front(y, deep())]); };
    const cutTo = v => { const L = top(); if (!L || spent) return; cut = Math.max(cut, clamp(v, 0, 1)); if (cut < .97) return; layers[L] = false; cut = 0; auto = false; spent = true; setLayers(); show(); tried(); sound('whoosh'); };
    function pose(p) { [turnTo, tiltTo] = p === ISO ? ISO : [p, null]; }   // turn the body to an angle, or to the view from a corner above
    // Going in and out: the last picture grows towards the point you go into (or shrinks away) while the next one appears
    let cross = null, fly = { key: '', t: 1, from: null }, dove = false;
    const shoot = (x, y, grow, len) => { const w = cv.clientWidth, h = cv.clientHeight; if (kit.calm || !w || !cv.width) return; const img = document.createElement('canvas'), g = img.getContext('2d'); img.width = cv.width; img.height = cv.height;
      if (is3() && level <= 0) { if (!view) return; B.draw({ ...view, dt: 0 }); g.fillStyle = dark() ? '#18233a' : '#dbe4ed'; g.fillRect(0, 0, img.width, img.height); g.drawImage(solid, 0, 0, img.width, img.height); } else g.drawImage(cv, 0, 0); cross = { img, x: x ?? w / 2, y: y ?? h / 2, grow, len, t: 0 }; };
    const leave = (o, l) => { if (!shown && !flat) return; if (l > 0 && l > level && ring) shoot(ring.x, ring.y, 3.4, .75); else if (l >= 0 && l < level) shoot(null, null, .3, .6); else if (level >= 0 && l < 0) shoot(null, null, level ? .3 : 1, level ? .6 : .4);
      else if (l === 0 && level < 0 && flat && HOME2[o]) shoot(G.cx + HOME2[o][0] * G.S, G.oy + HOME2[o][1] * G.S, 3, .75); };
    const ghost = (c, w, h, real) => { if (!cross) return; cross.t += Math.min(.3, pace || real) / cross.len; last = ''; if (cross.t >= 1) { cross = null; return; } const e = cross.t * cross.t * (3 - 2 * cross.t), k = 1 + (cross.grow - 1) * e; c.save(); c.globalAlpha = 1 - e; c.translate(cross.x, cross.y); c.scale(k, k); c.translate(-cross.x, -cross.y); c.drawImage(cross.img, 0, 0, w, h); c.restore(); };
    const is3 = () => B && !flat && !B.lost, scale = () => 2 * cam.far * TAN / Math.max(1, cv.clientHeight);
    let spin = null; const can = {
      knife: { down() { spent = false; auto = false; }, move(x, y) { if (!is3()) return cutTo(((y - G.oy) / G.S - F0()) / (F1() - F0())); let a = 0, b = 1; for (let i = 0; i < 13; i++) { const m = (a + b) / 2; along(m)[1] < y ? a = m : b = m; } cutTo(a); }, up() { spent = false; } },
      pick: (x, y) => { if (!is3() || !mode || level >= 0 || !free()) return null; const k = B.pick(x, y); return LIFT.includes(k) ? k : null; },
      turn: { down(x, y) { still(); spin = { x, y, yaw: cam.yaw, pitch: cam.pitch, far: 0 }; }, move(x, y) { const dx = x - spin.x, dy = y - spin.y; spin.far = Math.max(spin.far, Math.hypot(dx, dy)); if (spin.far < 6 || !is3() || level > 0) return; turnTo = null; rest = 0; cam.yaw = spin.yaw - dx * .011; cam.pitch = clamp(spin.pitch + dy * .007, -.5, 1.2); }, up(gone) { const s = spin; spin = null; if (s.far >= 6) tried(); else if (!gone) tap(s.x, s.y); } }
    };
    LIFT.forEach(k => can[k] = {
      down(x, y) { lift = { k, x, y, from: [...off[k]], far: 0 }; if (!out.has(k)) rise[k] = [...B.axes[2], 0]; },
      move(x, y) { const dx = x - lift.x, dy = y - lift.y, s = scale(), [r, u] = B.axes; lift.far = Math.max(lift.far, Math.hypot(dx, dy)); if (lift.far >= 6) off[k] = lift.from.map((v, i) => v + (r[i] * dx - u[i] * dy) * s); },
      up() { const only = lift.far < 6; lift = null; if (only) { select(k); return; } if (Math.hypot(...off[k]) < 8) out.delete(k); else out.add(k); tried(); sound('pop'); } });
    const tap = (x, y) => {
      if (ring && level >= 0) { if (anim > .5 && Math.hypot(x - ring.x, y - ring.y) < Math.max(22, ring.r)) deeper(); return; }
      if (level >= 0) return; const k = is3() ? B.pick(x, y) : flatPick(x, y); if (k) select(k); else if (organ) select(null);
    };
    const hand = kit.grab(cv, can, said);
    cv.addEventListener('keydown', e => { const a = { ArrowLeft: [.2, 0], ArrowRight: [-.2, 0], ArrowUp: [0, .12], ArrowDown: [0, -.12] }[e.key]; if (!a || !is3() || level > 0) return; e.preventDefault(); still(); turnTo = null; cam.yaw += a[0]; cam.pitch = clamp(cam.pitch + a[1], -.5, 1.2); });
    let looked = 0; cv.addEventListener('pointermove', e => { if (hand.held || e.pointerType === 'touch') return; const r = cv.getBoundingClientRect(), x = e.clientX - r.left, y = e.clientY - r.top;
      if (ring && level >= 0) { cv.style.cursor = Math.hypot(x - ring.x, y - ring.y) < Math.max(22, ring.r) ? 'pointer' : 'grab'; hover = null; return; } if (hand.over || level > 0) return;
      if (performance.now() - looked > 80) { looked = performance.now(); const k = is3() ? B.pick(x, y) : flatPick(x, y); hover = k && k !== 'skin' && k !== 'muscle' ? k : null; } cv.style.cursor = hover ? 'pointer' : 'grab'; });
    cv.addEventListener('pointerleave', () => { hover = null; });
    // names at the left and right edge, each with a line to its part
    const sides = {};
    function tags(c, w, h, list) {
      const fs = w < 520 ? 12 : 13, high = fs + 9; c.font = `600 ${fs}px system-ui,sans-serif`; c.textBaseline = 'middle';
      list.forEach(q => { const s = sides[q.txt]; q.side = sides[q.txt] = q.x < w * (s > 0 ? .43 : s < 0 ? .57 : .52) ? -1 : 1; });
      [-1, 1].forEach(side => { const own = list.filter(q => q.side === side).sort((a, b) => a.y - b.y); let y = side > 0 ? small.matches ? 214 : 258 : 58; own.forEach(q => { q.ty = Math.max(q.y, y); y = q.ty + high + 3; });
        let floor = h - (level < 0 && side < 0 ? 106 : 18); for (let i = own.length - 1; i >= 0; i--) { own[i].ty = Math.min(own[i].ty, floor); floor = own[i].ty - high - 3; }
        own.forEach(q => { const txt = w < 520 ? q.txt.split(':')[0] : q.txt, tw = c.measureText(txt).width + 14, x = side < 0 ? 8 : w - 8 - tw, e = side < 0 ? x + tw : x; c.strokeStyle = T.ink; c.globalAlpha = .55; c.lineWidth = 1.2; c.beginPath(); c.moveTo(e, q.ty); c.lineTo(q.x, q.y); c.stroke(); c.globalAlpha = 1; c.fillStyle = T.ink; c.beginPath(); c.arc(q.x, q.y, 2.6, 0, 7); c.fill();
          c.fillStyle = q.hot ? '#14233a' : T.bg; c.beginPath(); c.roundRect ? c.roundRect(x, q.ty - high / 2, tw, high, 6) : c.rect(x, q.ty - high / 2, tw, high); c.fill(); c.fillStyle = q.hot ? '#fff' : T.ink; c.textAlign = 'left'; c.fillText(txt, x + 7, q.ty + 1); }); });
      c.textBaseline = 'alphabetic';
    }
    const plate = (c, w, h, txt, x, y) => { const fs = 14; c.font = `600 ${fs}px system-ui,sans-serif`; c.textAlign = 'left'; c.textBaseline = 'middle'; const tw = c.measureText(txt).width; x = clamp(x - tw / 2, 8, w - tw - 8); y = clamp(y, 16, h - 16); c.fillStyle = '#14233a'; c.beginPath(); c.roundRect ? c.roundRect(x - 9, y - 13, tw + 18, 26, 7) : c.rect(x - 9, y - 13, tw + 18, 26); c.fill(); c.fillStyle = '#fff'; c.fillText(txt, x, y + 1); c.textBaseline = 'alphabetic'; };
    const scalpel = (c, x, y, s) => { c.save(); c.translate(x, y); c.scale(s, s); c.rotate(.55); c.shadowColor = 'rgba(0,0,0,.35)'; c.shadowBlur = 8; c.shadowOffsetX = 5; c.shadowOffsetY = 5; const g = c.createLinearGradient(-6, 0, 6, 0); g.addColorStop(0, '#aeb9c4'); g.addColorStop(.45, '#fff'); g.addColorStop(1, '#8d99a6'); c.fillStyle = g; c.beginPath(); c.moveTo(0, 0); c.quadraticCurveTo(-7, -14, -4, -30); c.lineTo(4, -30); c.closePath(); c.fill(); c.fillRect(-4.5, -96, 9, 66); c.shadowColor = 'transparent'; c.fillStyle = 'rgba(40,52,66,.5)'; for (let i = 0; i < 6; i++) c.fillRect(-4.5, -52 + i * 4, 9, 1.5); c.restore(); };
    const dark = () => { const m = String(T.ink).match(/[\d.]+/g); return !!m && +m[0] + +m[1] + +m[2] > 380; };
    let view = null;
    function scene(c, w, h, real, dt) {
      const asp = w / h, close = level === 0, open = free(), sys = mode || close ? null : lit() || ['blood', 'air', 'food', 'nerve', 'water'], seat = (x, y, z, a, b) => [x, y, z, Math.max(a, b / asp) / TAN];
      let aim = close ? seat(...B.HOME[organ], B.REACH[organ] * 1.32, B.REACH[organ] * (asp < .8 ? 1 : 1.12)) : mode ? (top() ? seat(0, -2.5, 0, 28, 22) : seat(0, 8.5, 0, 43.5, 31)) : seat(0, 3.4, 0, 52, 36);
      if (meal >= 0) { const f = B.FOOD[Math.min(400, Math.floor(meal * 400))]; aim = seat(0, clamp(f[1] * .8, -12, 26), 0, 26, 21); } else if (!mode && organ && !close && B.REACH[organ] < 20) { const q = B.HOME[organ], r = clamp(B.REACH[organ] * 1.75, 15, 30); aim = seat(q[0], q[1] - (small.matches ? r * .16 : 0), q[2], r, r * .9); }
      // a new place to look at: the camera flies there in one glide, and the rest of the body stays until it has nearly arrived
      const key = [close, organ, mode, meal >= 0, mode && !!top()].join(); if (key !== fly.key) fly = { key, t: fly.key && !kit.calm ? 0 : 1, from: { ...cam } }; fly.t = Math.min(1, fly.t + Math.min(.3, pace || real) / 1.25);
      const diving = close && fly.t < .82; if (dove && !diving && close && view) shoot(null, null, 1, .4); dove = diving;
      const k = kit.calm ? 1 : 1 - Math.exp(-real * 4.5); if (fly.t < 1) { const a = fly.from, e = fly.t * fly.t * (3 - 2 * fly.t), d = aim[3] - a.far; cam.far = a.far * (aim[3] / a.far) ** e; const u = Math.abs(d) > 4 ? (cam.far - a.far) / d : e; ['x', 'y', 'z'].forEach((n, i) => cam[n] = a[n] + (aim[i] - a[n]) * u); } else ['x', 'y', 'z', 'far'].forEach((n, i) => cam[n] += (aim[i] - cam[n]) * k);
      if (turnTo != null) { let d = (turnTo - cam.yaw) % (2 * Math.PI); if (d > Math.PI) d -= 2 * Math.PI; if (d < -Math.PI) d += 2 * Math.PI; cam.yaw += d * k; cam.pitch += ((close ? .12 : mode && open ? .1 : tiltTo ?? .03) - cam.pitch) * k; if (Math.abs(d) < .004) turnTo = null; }
      rest = spin || lift || turnTo != null || (mode && !close) || kit.calm ? 0 : rest + dt; sway = Math.sin(rest * .45) * .3 * Math.min(1, rest / 3);
      LAY.forEach(n => opened[n] = clamp(opened[n] + (layers[n] ? -1 : 1) * real * (kit.calm ? 9 : 1.5), 0, 1)); const ease = v => v * v * (3 - 2 * v);
      if (auto) { cutTo(cut + real * .8); spent = false; }
      LIFT.forEach(n => { const held = lift && lift.k === n && lift.far >= 6, up = held || out.has(n), q = rise[n]; q[3] += ((up ? 1 : 0) - q[3]) * (1 - Math.exp(-real * 8)); if (q[3] < .01) q[3] = 0; if (!up) off[n] = off[n].map(v => Math.abs(v) < .05 ? 0 : v * Math.exp(-real * 8)); });
      const away = {}; if (mode) LIFT.forEach(n => { const q = rise[n], a = off[n].map((v, i) => v + q[i] * q[3] * 12); if (a.some(v => v)) away[n] = a; });
      const name = lift && lift.far >= 6 ? lift.k : hand.held && LIFT.includes(hand.held) ? hand.held : hover || (level < 0 ? organ : null);
      if (B.ready < 1) { B.build(Math.max(7, real * 300)); solid.dataset.ready = Math.floor(B.ready * 100); }
      view = { yaw: cam.yaw + sway, pitch: cam.pitch, far: cam.far, look: [cam.x, cam.y, cam.z], only: close && !diving ? organ : null, sys: diving && !mode ? ['blood', 'air', 'food', 'nerve', 'water'] : sys, open: mode ? { skin: ease(opened.skin), muscle: ease(opened.muscle), bone: ease(opened.bone) } : { skin: 0, muscle: 0, bone: 0 }, layer: mode ? top() : null, blade: cut, off: away, hot: close ? diving ? organ : null : name || (sign && meal < 0 ? SIGNS[sign][3] : null), warm: mode ? 0 : clamp((v.temp - 37.2) / 1.3, 0, 1), lifted: lift && lift.far >= 6 ? lift.k : null, beat: pulse, air: breath, food: meal >= 0 ? B.FOOD[Math.min(400, Math.floor(meal * 400))] : null, flow, spark, dark: dark(), dt: pace };
      const now = JSON.stringify([w, h, cut, anim, meal, B.ready, organ, level, mode, $('.labels', el).checked, T.ink, small.matches, { ...view, dt: 0 }]); if (now === last) return; last = now;
      B.draw(view); ring = null; c.clearRect(0, 0, w, h);
      if (B.ready < 1) { plate(c, w, h, `Preparing the body… ${solid.dataset.ready}%`, w / 2, B.has('head') ? h - 26 : h / 2); return; }
      const toward = B.axes[2], P = q => { const [x, y] = B.at(q); return { x, y }; };
      hand.off('knife');
      if (diving) { ghost(c, w, h, real); return; }
      if (close) {
        ghost(c, w, h, real); const M = MARKS[organ] || { parts: [] }, home = B.HOME[organ], seen = q => { const d = q.map((v, i) => v - home[i]), l = Math.hypot(...d) || 1; return (d[0] * toward[0] + d[1] * toward[1] + d[2] * toward[2]) / l > -.25; };
        if (anim > .6 && !cross) tags(c, w, h, M.parts.map(([q, txt, asIs]) => [!asIs && ORGANS[organ] && organ !== 'kidney' && organ !== 'intestine' ? B.on(organ, q) : q, txt]).filter(([q]) => seen(q)).map(([q, txt]) => ({ ...P(q), txt })));
        if (M.ring) { const q = organ === 'kidney' || organ === 'intestine' ? M.ring.slice(0, 3) : B.on(organ, M.ring.slice(0, 3)); if (seen(q)) glowRing(c, ...B.at(q), Math.max(15, M.ring[3] / scale())); }
        plate(c, w, h, nameOf(organ), 0, 22); return;
      }
      if (mode && top() && opened[top()] < .05) {   // the line to cut, and the scalpel
        const L = top(), pts = Array.from({ length: 25 }, (_, i) => along(cut + (1 - cut) * i / 24)), facing = Math.cos(cam.yaw) > .45;
        if (facing) { if (L === 'bone' && cut > .01) { c.beginPath(); for (let i = 0; i <= 16; i++) c.lineTo(...along(cut * i / 16)); c.lineCap = 'round'; c.strokeStyle = '#fff3e0'; c.lineWidth = 6; c.stroke(); c.strokeStyle = '#4a1414'; c.lineWidth = 3; c.stroke(); }
          c.setLineDash([7, 6]); c.lineCap = 'butt'; [['rgba(20,30,50,.55)', 4.5], ['#fff', 2.4]].forEach(([col, wd]) => { c.strokeStyle = col; c.lineWidth = wd; c.beginPath(); pts.forEach(p => c.lineTo(...p)); c.stroke(); }); c.setLineDash([]);
          scalpel(c, ...pts[0], clamp(h / 480, .9, 1.35)); if (!auto) hand.at('knife', ...pts[0], 15); }
        else plate(c, w, h, 'Turn the body to face you', w / 2, h - 30);
      }
      LIFT.forEach(n => { const q = SPOT3[n].map((v, i) => v + ((away[n] || [])[i] || 0)), p = P(q); if (mode && open) hand.at(n, p.x, p.y, -1, true); else hand.off(n); });
      if (!mode && $('.labels', el).checked && meal < 0 && !organ) tags(c, w, h, parts().filter(n => B.axes[2][2] > -.2).map(n => ({ ...P(SPOT3[n]), txt: nameOf(n), hot: n === name })));
      else if (name) { const q = SPOT3[name].map((v, i) => v + ((away[name] || [])[i] || 0)), p = P(q); plate(c, w, h, nameOf(name), p.x, p.y - Math.min(60, (B.REACH[name] || 9) * .8 / scale()) - 12); }
      if (!mode && (!organ || !small.matches)) monitor(c, w, h);
    }
    // a picture of both layers, for the notebook and lab reports
    cv.__snap = () => { const o = document.createElement('canvas'); o.width = cv.width; o.height = cv.height; const c = o.getContext('2d'); c.fillStyle = dark() ? '#18243a' : '#dfe7ef'; c.fillRect(0, 0, o.width, o.height); if (is3() && view && level < 1) { B.draw(view); c.drawImage(solid, 0, 0, o.width, o.height); } c.drawImage(cv, 0, 0); return o; };
    // ---------- drawing helpers
    const blob = (c, x, y, rx, ry, col, wob = .06, seed = 0) => { c.beginPath(); for (let k = 0; k <= 48; k++) { const a = k / 48 * Math.PI * 2, f = 1 + wob * Math.sin(a * 3 + seed) + wob * .6 * Math.sin(a * 5 + seed * 2); c.lineTo(x + Math.cos(a) * rx * f, y + Math.sin(a) * ry * f); } c.closePath(); c.fillStyle = col; c.fill(); };
    const label = (c, x, y, txt, tx, ty) => { const W = c.canvas.width / (devicePixelRatio || 1), H = c.canvas.height / (devicePixelRatio || 1); c.font = '12px system-ui'; const tw = c.measureText(txt).width; tx = clamp(tx, 8, W - 8); ty = clamp(ty, 34, H - 10);
      let right = tx < x; if (right && tx - tw < 6) right = false; if (!right && tx + tw > W - 6) right = true;
      c.strokeStyle = T.ink; c.globalAlpha = .6; c.lineWidth = 1; c.beginPath(); c.moveTo(x, y); c.lineTo(tx, ty); c.stroke(); c.globalAlpha = 1;
      c.fillStyle = T.card; c.fillRect(right ? tx - tw - 7 : tx + 1, ty - 9, tw + 6, 16); c.fillStyle = T.ink; c.textAlign = right ? 'right' : 'left'; c.fillText(txt, tx + (right ? -4 : 4), ty + 4); };
    const glowRing = (c, x, y, r) => { ring = { x, y, r }; c.strokeStyle = '#f2b705'; c.lineWidth = 3; c.setLineDash([6, 5]); c.lineDashOffset = -t * 20; c.beginPath(); c.arc(x, y, r, 0, 7); c.stroke(); c.setLineDash([]); };
    // ---------- the flat drawing, for a device that cannot draw in 3D: the same steps on a picture seen from the front
    const HOME2 = { brain: [0, 34], lungs: [0, 196], heart: [9, 214], liver: [-22, 287], stomach: [38, 300], intestine: [0, 342], kidney: [0, 322] }, BACK = ['kidney', 'lungs', 'heart', 'liver', 'stomach', 'intestine'], off2 = {}; KEYS.forEach(k => off2[k] = [0, 0]);
    const SPOT = { brain: [[0, 0, 26]], lungs: [[-54, 0, 38], [54, -8, 34]], heart: [[0, 4, 27]], liver: [[-28, -4, 36]], stomach: [[8, 0, 27]], intestine: [[-34, 8, 30], [34, 8, 30], [0, 12, 34]], kidney: [[-46, 0, 22], [46, 0, 22]] };
    let near = null, close2 = 0, G = { S: 1, cx: 0, oy: 0 }; const F0 = () => top() === 'bone' ? 126 : 112, F1 = () => top() === 'bone' ? 262 : 404;
    const inside = k => { const x = HOME2[k][0] + off2[k][0], y = HOME2[k][1] + off2[k][1]; return k === 'brain' ? Math.hypot(...off2[k]) < 34 : Math.abs(x) < 108 && y > 100 && y < 404; };
    KEYS.forEach(k => SPOT[k].forEach((_, i) => can[k + i] = {
      down(x, y) { lift = { k, x, y, from: [...off2[k]], far: 0 }; },
      move(x, y) { const d = [(x - lift.x) / G.S, (y - lift.y) / G.S]; lift.far = Math.max(lift.far, Math.hypot(...d) * G.S); if (lift.far > 6) off2[k] = [lift.from[0] + d[0], lift.from[1] + d[1]]; },
      up() { const only = lift.far <= 6; lift = null; if (only) { select(k); return; } if (inside(k)) out.delete(k); else out.add(k); tried(); sound('pop'); } }));
    const flatPick = (x, y) => { if (mode && !free()) return null; const a = (x - G.cx) / G.S, b = (y - G.oy) / G.S; return ['heart', 'stomach', 'liver', 'intestine', 'lungs', 'brain', 'kidney'].find(k => SPOT[k].some(([u, v, r]) => Math.hypot(a - HOME2[k][0] - off2[k][0] - u, b - HOME2[k][1] - off2[k][1] - v) < r)) || null; };
    const WAY = [[0, 0, 62], [.015, 0, 74], [.068, 3, 262], [.09, 44, 296], [.119, -8, 320], ...[0, 1, 2, 3, 4].flatMap(r => { const s = r % 2 ? 44 : -44, y = 333 + r * 11.5, a = .125 + r * .133; return [[a, s, y], [a + .125, -s, y]]; }), [.795, -36, 391], [.85, -72, 352], [.88, -60, 320], [.93, 58, 318], [.97, 72, 356], [1, 18, 394]];
    const foodAt = f => { const i = Math.max(1, WAY.findIndex(p => p[0] >= f)), a = WAY[i - 1], b = WAY[i], k = clamp((f - a[0]) / (b[0] - a[0]), 0, 1); return [a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k]; };
    const curve = (c, p, X = x => x, Y = y => y) => { c.beginPath(); c.moveTo(X(p[0]), Y(p[1])); for (let i = 2; i + 5 < p.length; i += 6) c.bezierCurveTo(X(p[i]), Y(p[i + 1]), X(p[i + 2]), Y(p[i + 3]), X(p[i + 4]), Y(p[i + 5])); };
    const shade = (c, x0, ya, x1, yb, a, b) => { const g = c.createLinearGradient(x0, ya, x1, yb); g.addColorStop(0, a); g.addColorStop(1, b); return g; };
    const rim = (c, col = 'rgba(60,15,15,.75)', wd = 1.6) => { c.strokeStyle = col; c.lineWidth = wd; c.stroke(); }, wire = (c, p, col, wd) => { curve(c, p); c.strokeStyle = col; c.lineWidth = wd; c.stroke(); };
    // each organ is drawn round its own middle
    const PIC = {
      brain(c) { curve(c, [0, -26, 16, -30, 28, -16, 27, 0, 27, 14, 14, 22, 0, 20, -14, 22, -27, 14, -27, 0, -28, -16, -16, -30, 0, -26]); c.fillStyle = shade(c, 0, -28, 0, 22, '#f0bac2', '#d58c9c'); c.fill(); rim(c, '#8f4a5e'); c.lineCap = 'round';
        wire(c, [0, -26, 2, -10, -2, 6, 0, 20], '#8f4a5e', 1.8); [-1, 1].forEach(s => [[s * 5, -18, s * 12, -24, s * 16, -10, s * 22, -14], [s * 4, -8, s * 10, -14, s * 14, 0, s * 24, -5], [s * 4, 3, s * 12, -4, s * 14, 10, s * 24, 5], [s * 4, 12, s * 10, 6, s * 14, 18, s * 19, 12]].forEach(p => wire(c, p, 'rgba(143,74,94,.75)', 1.5))); },
      kidney(c) { [-1, 1].forEach(s => { wire(c, [s * 38, 4, s * 26, 20, s * 22, 50, s * 8, 76], '#dcb873', 3); wire(c, [s * 38, -2, s * 26, -6, s * 16, -8, s * 6, -6], s < 0 ? '#4c68b4' : '#c0392f', 3.4); curve(c, [s * 38, -22, s * 52, -30, s * 70, -14, s * 66, 6, s * 62, 26, s * 44, 32, s * 37, 20, s * 33, 10, s * 43, 6, s * 42, -1, s * 42, -8, s * 32, -12, s * 38, -22]); c.fillStyle = shade(c, 0, -26, 0, 28, '#b05355', '#7c2c34'); c.fill(); rim(c); curve(c, [s * 38, -23, s * 42, -36, s * 56, -32, s * 60, -22, s * 52, -27, s * 44, -27, s * 38, -23]); c.fillStyle = '#e2b765'; c.fill(); }); },
      lungs(c) { const b = 1 + .05 * (breath - .5); c.lineCap = 'butt'; wire(c, [0, -85, 0, -78, 0, -70, 0, -58], '#efe3d6', 13); [-1, 1].forEach(s => wire(c, [0, -62, s * 6, -54, s * 14, -48, s * 24, -42], '#efe3d6', 8)); for (let y = -82; y < -60; y += 7) wire(c, [-6, y, -2, y + 1, 2, y + 1, 6, y], '#c3a994', 1.6);
        c.save(); c.scale(b, b); curve(c, [-13, -66, -46, -86, -86, -40, -90, 30, -92, 66, -70, 76, -46, 62, -26, 52, -13, 40, -13, 8, -13, -20, -11, -40, -13, -66]); c.fillStyle = shade(c, -20, -70, -90, 70, '#f3b1aa', '#d6807c'); c.fill(); rim(c, '#8f4644'); wire(c, [-14, -8, -40, -14, -64, -10, -88, 2], '#a85b58', 1.6); wire(c, [-22, -34, -50, -6, -62, 30, -66, 68], '#a85b58', 1.6);
        curve(c, [13, -66, 46, -86, 86, -40, 90, 30, 92, 66, 72, 76, 54, 62, 40, 52, 46, 30, 32, 20, 18, 12, 13, -2, 13, -12, 13, -30, 11, -46, 13, -66]); c.fillStyle = shade(c, 20, -70, 90, 70, '#f3b1aa', '#d6807c'); c.fill(); rim(c, '#8f4644'); wire(c, [18, -36, 48, -10, 66, 26, 70, 68], '#a85b58', 1.6); c.restore(); },
      heart(c) { const b = 1 + .05 * pulse; c.lineCap = 'butt'; wire(c, [-13, -20, -14, -34, -14, -42, -14, -54], '#4c68b4', 9); wire(c, [-2, -20, -4, -46, 4, -56, 14, -52, 24, -48, 24, -38, 23, -26], '#c93a35', 10); c.save(); c.scale(b, b); curve(c, [-6, -28, -28, -26, -32, 2, -20, 18, -8, 34, 14, 44, 24, 42, 34, 34, 34, 2, 28, -14, 22, -28, 6, -32, -6, -28]); c.fillStyle = shade(c, -24, -28, 26, 40, '#d2544a', '#8f2226'); c.fill(); rim(c); wire(c, [2, -28, 0, -6, 12, 14, 24, 38], '#e9b45e', 2.4); wire(c, [2, -14, 10, -8, 20, -2, 26, 8], '#e9b45e', 1.6); wire(c, [2, -2, -8, 4, -12, 12, -12, 20], '#e9b45e', 1.6); c.restore(); },
      liver(c) { curve(c, [-74, 6, -80, -30, -44, -42, -4, -38, 36, -36, 66, -32, 80, -22, 62, -4, 32, 10, 2, 18, -20, 26, -62, 40, -74, 6]); c.fillStyle = shade(c, -40, -40, 0, 34, '#a04a38', '#6a231d'); c.fill(); rim(c, '#46130f'); wire(c, [14, -36, 10, -18, 8, 0, 6, 16], '#d9b08a', 2); curve(c, [-22, 14, -30, 18, -32, 32, -23, 34, -14, 34, -14, 20, -22, 14]); c.fillStyle = '#6f8b3c'; c.fill(); rim(c, '#3c4d1d'); },
      stomach(c) { curve(c, [-15, -44, -8, -50, 2, -40, 5, -28, 34, -46, 56, -10, 40, 18, 26, 42, -14, 46, -42, 32, -52, 26, -46, 12, -36, 16, -16, 22, 2, 10, -4, -12, -8, -24, -18, -32, -15, -44]); c.fillStyle = shade(c, -10, -40, 30, 40, '#eeb3a2', '#cd7f6e'); c.fill(); rim(c, '#8a4436'); [[12, -20, 32, -14, 30, 8, 14, 22], [22, -24, 44, -12, 38, 14, 20, 28], [4, -8, 12, 4, 4, 18, -16, 26]].forEach(p => wire(c, p, 'rgba(138,68,54,.55)', 1.6)); },
      intestine(c) { const P = [[-34, 50], [-58, 44], [-70, 30], [-72, 14], [-73, -2], [-70, -18], [-52, -24], [-32, -20], [-12, -16], [10, -16], [30, -20], [50, -25], [69, -20], [73, -4], [72, 12], [69, 28], [56, 42], [36, 48], [18, 52]]; P.forEach(([x, y], i) => { c.beginPath(); c.arc(x, y, 11.5, 0, 7); c.fillStyle = '#8f4a3c'; c.fill(); }); P.forEach(([x, y]) => { c.beginPath(); c.arc(x, y, 9.8, 0, 7); c.fillStyle = shade(c, x, y - 10, x, y + 10, '#dba08a', '#bb7561'); c.fill(); }); c.lineCap = c.lineJoin = 'round'; for (let r = 0; r < 5; r++) { const y = -9 + r * 11.5, s = r % 2 ? -1 : 1; [['#9c5647', 15], ['#eab0a4', 12], ['rgba(255,238,232,.6)', 3]].forEach(([col, wd], j) => { c.strokeStyle = col; c.lineWidth = wd; c.beginPath(); for (let i = 0; i <= 40; i++) { const x = -46 + i * 2.3, yy = y - j * (j > 1 ? 1.5 : 0) + s * 4.6 * Math.sin(i * .62 + r * 1.9); i ? c.lineTo(x, yy) : c.moveTo(x, yy); } c.stroke(); }); } }
    };
    const SKIN = [-17, 70, -17, 92, -30, 102, -62, 108, -104, 114, -140, 120, -146, 160, -150, 210, -128, 262, -122, 300, -120, 340, -134, 384, -130, 432, -60, 440, 60, 440, 130, 432, 134, 384, 120, 340, 122, 300, 128, 262, 150, 210, 146, 160, 140, 120, 104, 114, 62, 108, 30, 102, 17, 92, 17, 70], HALF = [0, 108, 56, 104, 98, 116, 104, 150, 110, 220, 88, 290, 98, 350, 99, 400, 50, 413, 0, 413];
    function flatBody(c, w, h, dt) {
      const S0 = Math.min(w / 340, h / 462), want = !mode && meal < 0 && ORGANS[organ] ? organ : null; if (want) near = want; close2 = kit.calm ? +!!want : clamp(close2 + (want ? 1 : -1) * dt / .9, 0, 1);
      const z = close2 * close2 * (3 - 2 * close2), S = S0 * (1 + 1.15 * z), [nx, ny] = near ? HOME2[near] : [0, 0], y00 = (h - 446 * S0) / 2 + 3 * S0, cx = w / 2 + nx * S0 * (1 - z) - nx * S, oy = (y00 + ny * S0) * (1 - z) + h * .45 * z - ny * S, X = x => cx + x * S, Y = y => oy + y * S, L = mode ? top() : null, loosen = mode && free(), seen1 = k => mode || !lit() || parts().includes(k); G = { S, cx, oy };
      if (auto) { cutTo(cut + dt * 1.3); spent = false; }
      LAY.forEach(k => opened[k] = clamp(opened[k] + (mode && layers[k] ? -1 : 1) * dt * (kit.calm ? 9 : 1.7), 0, 1)); KEYS.forEach(k => { if (!mode || !(lift && lift.k === k) && !out.has(k)) off2[k] = off2[k].map(v => Math.abs(v) < .3 ? 0 : v * Math.max(0, 1 - dt * 9)); });
      // the skin of the whole body, then the space inside it
      const tone = shade(c, X(-140), 0, X(140), 0, '#a8724b', '#bd8a62'), skull = opened.bone; c.fillStyle = tone; [-1, 1].forEach(s => { c.beginPath(); c.ellipse(X(s * 33), Y(42), 5 * S, 9 * S, 0, 0, 7); c.fill(); }); c.beginPath(); c.ellipse(X(0), Y(38), 33 * S, 42 * S, 0, 0, 7); c.fill(); curve(c, SKIN, X, Y); c.fill(); rim(c, '#7d5232', 2 * S);
      if (skull < 1) { c.globalAlpha = 1 - skull; c.fillStyle = '#2a1c16'; c.beginPath(); c.ellipse(X(0), Y(32), 35 * S, 38 * S, 0, Math.PI, 0); c.quadraticCurveTo(X(0), Y(6), X(-35), Y(32)); c.fill(); c.globalAlpha = 1; }
      if (skull > 0) { c.globalAlpha = skull; c.fillStyle = '#eee3cc'; c.beginPath(); c.ellipse(X(0), Y(33), 34 * S, 34 * S, 0, 0, 7); c.fill(); rim(c, '#b9a98a', 1.5 * S); c.fillStyle = '#4b2023'; c.beginPath(); c.ellipse(X(0), Y(33), 29.5 * S, 28 * S, 0, 0, 7); c.fill(); c.globalAlpha = 1; }
      [-1, 1].forEach(s => { curve(c, HALF, x => X(x * s), Y); c.fillStyle = '#4b1f1f'; c.fill(); });
      for (let y = 122; y < 396; y += 13) { c.fillStyle = '#d8cbb0'; c.fillRect(X(-8), Y(y), 16 * S, 9 * S); c.fillStyle = '#b8a888'; c.fillRect(X(-15), Y(y + 2.5), 6 * S, 4 * S); c.fillRect(X(9), Y(y + 2.5), 6 * S, 4 * S); }
      [[-5, '#4c68b4'], [6, '#c0392f']].forEach(([x, col]) => { c.strokeStyle = col; c.lineWidth = 8 * S; c.lineCap = 'butt'; c.beginPath(); c.moveTo(X(x), Y(236)); c.lineTo(X(x), Y(388)); c.moveTo(X(x), Y(384)); c.lineTo(X(x * 4), Y(400)); c.stroke(); });
      const over = loosen && hand.over && hand.over !== 'knife' ? hand.over.slice(0, -1) : hover, name = lift ? lift.k : over || (ORGANS[organ] ? organ : sign && ORGANS[SIGNS[sign][3]] ? SIGNS[sign][3] : null);
      const organ1 = k => { const [ox, y] = HOME2[k], up = lift && lift.k === k && lift.far > 6; c.save(); if (!seen1(k)) c.globalAlpha = .28; c.translate(X(ox + off2[k][0]), Y(y + off2[k][1])); c.scale(S * (up ? 1.12 : 1), S * (up ? 1.12 : 1)); if (up || out.has(k)) { c.shadowColor = 'rgba(0,0,0,.35)'; c.shadowBlur = 14; c.shadowOffsetY = 8; } else if (name === k) { c.shadowColor = '#ffd24a'; c.shadowBlur = 16; } PIC[k](c); c.restore(); };
      const loose = k => mode && (out.has(k) || (lift && lift.k === k && lift.far > 6));
      if (skull > .5 && !loose('brain')) organ1('brain');
      BACK.forEach(k => { if (!loose(k)) organ1(k); if (k === 'heart') { c.strokeStyle = '#8d302c'; c.lineWidth = 7 * S; c.lineCap = 'round'; c.beginPath(); c.moveTo(X(-84), Y(284)); c.bezierCurveTo(X(-52), Y(248), X(52), Y(248), X(84), Y(284)); c.stroke(); } });
      // the layers over it: each half folds back on its outer edge
      const fold = k => { const o = opened[k]; return 1 - 1.3 * o * o * (3 - 2 * o); }, gap = L ? cut : 0;
      LAY.slice().reverse().forEach(k => { const f = fold(k); if (k === 'bone' && f < -.28) return; [-1, 1].forEach(s => {
        const m = x => X(s * (104 + (x - 104) * f)), dim = f < 0;
        if (k === 'bone') {
          curve(c, [0, 108, 56, 104, 98, 116, 104, 150, 107, 206, 98, 250, 90, 288, 62, 268, 34, 256, 0, 264], m, Y); c.fillStyle = 'rgba(128,48,44,.72)'; c.fill(); c.lineCap = 'round';
          for (let i = 0; i < 9; i++) { const y = 126 + i * 15.5, far = 101 - Math.abs(i - 4) * 1.6; [['#a8977a', 9.5], ['#f1e8d4', 7]].forEach(([col, wd]) => { c.strokeStyle = col; c.lineWidth = wd * S; c.beginPath(); c.moveTo(m(i > 6 ? 24 + (i - 6) * 14 : 6), Y(y + 12 - i * .5)); c.quadraticCurveTo(m(62), Y(y - 6), m(far), Y(y + 22)); c.stroke(); }); }
          c.fillStyle = '#f1e8d4'; c.beginPath(); c.moveTo(m(0), Y(120)); c.lineTo(m(9), Y(122)); c.lineTo(m(6.5), Y(252)); c.lineTo(m(0), Y(264)); c.fill(); rim(c, '#a8977a', 1.2 * S); return;
        }
        curve(c, HALF, m, Y); c.fillStyle = k === 'skin' ? (dim ? '#e9bd9c' : tone) : dim ? '#d38a80' : '#a93c39'; c.fill(); if (opened.skin > .02) rim(c, k === 'skin' ? '#7d5232' : '#6d2022', 1.4 * S); if (dim) { if (opened[k] > .95) [128, 256, 396].forEach(y => { c.fillStyle = '#5f6d7c'; c.beginPath(); c.arc(m(k === 'skin' ? 9 : 16), Y(y), 3.6 * S, 0, 7); c.fill(); c.fillStyle = '#e8edf2'; c.beginPath(); c.arc(m(k === 'skin' ? 9 : 16) - S, Y(y) - S, 1.5 * S, 0, 7); c.fill(); }); return; }
        if (k === 'skin') { c.fillStyle = '#7f4f33'; c.beginPath(); c.ellipse(m(0), Y(330), 5 * S * f, 6 * S, 0, 0, 7); c.fill(); return; }
        curve(c, [3, 126, 44, 118, 90, 122, 99, 150, 102, 188, 62, 206, 4, 198], m, Y); c.fillStyle = '#c4524c'; c.fill(); rim(c, '#7a2526', 1.4 * S); c.strokeStyle = 'rgba(255,225,215,.4)'; c.lineWidth = 1.2 * S; for (let i = 0; i < 8; i++) { c.beginPath(); c.moveTo(m(8), Y(132 + i * 8.5)); c.quadraticCurveTo(m(56), Y(130 + i * 8), m(96), Y(144 + i * 4)); c.stroke(); }
        for (let i = 0; i < 7; i++) { c.beginPath(); c.moveTo(m(46), Y(216 + i * 24)); c.lineTo(m(96), Y(240 + i * 22)); c.stroke(); }
        for (let i = 0; i < 5; i++) { const a = 208 + i * 37; curve(c, [5, a + 3, 14, a, 32, a, 41, a + 4, 43, a + 14, 43, a + 24, 40, a + 31, 30, a + 34, 14, a + 34, 5, a + 31, 4, a + 22, 4, a + 12, 5, a + 3], m, Y); c.fillStyle = '#c95a52'; c.fill(); rim(c, '#7a2526', 1.2 * S); }
      }); });
      // the cut so far, the line still to cut, and the scalpel
      hand.off('knife'); if (L && opened[L] < .05) {
        const a = F0(), b = F1(), k = a + (b - a) * gap; if (gap > .01) { const q = (4 + 9 * gap) * (L === 'bone' ? .45 : 1); curve(c, [0, a, q, a + (k - a) * .3, q, a + (k - a) * .75, 0, k, -q, a + (k - a) * .75, -q, a + (k - a) * .3, 0, a], X, Y); c.fillStyle = L === 'skin' ? '#b4433f' : '#2e1010'; c.fill(); rim(c, L === 'skin' ? '#f0cdb0' : '#e79a90', 1.8 * S); }
        c.strokeStyle = '#fff'; c.lineWidth = 2 * S; c.setLineDash([5 * S, 5 * S]); c.beginPath(); c.moveTo(X(0), Y(k + 6)); c.lineTo(X(0), Y(b)); c.stroke(); c.setLineDash([]);
        c.save(); c.translate(X(0), Y(k)); c.scale(S, S); c.rotate(.55); c.fillStyle = '#e8edf2'; c.beginPath(); c.moveTo(0, 0); c.quadraticCurveTo(-7, -14, -4, -30); c.lineTo(4, -30); c.closePath(); c.fill(); rim(c, '#5f6d7c', 1.1); c.fillStyle = '#7c8a99'; c.fillRect(-4.5, -78, 9, 48); c.fillStyle = '#5f6d7c'; for (let i = 0; i < 5; i++) c.fillRect(-4.5, -50 + i * 4, 9, 1.4); c.restore(); if (!auto) hand.at('knife', X(0), Y(k), 11);
      }
      KEYS.forEach(k => { if (loose(k)) organ1(k); SPOT[k].forEach(([x, y, r], i) => { const hid = k === 'kidney' && !out.has('intestine') && !loose('kidney'); if (loosen && !hid) hand.at(k + i, X(HOME2[k][0] + off2[k][0] + x), Y(HOME2[k][1] + off2[k][1] + y), r * S, true); else if (!(lift && lift.k === k)) hand.off(k + i); }); });
      if (meal >= 0) { const [a, b] = foodAt(meal); c.fillStyle = 'rgba(255,214,110,.45)'; c.beginPath(); c.arc(X(a), Y(b), 13 * S, 0, 7); c.fill(); c.fillStyle = '#c9862b'; c.beginPath(); c.arc(X(a), Y(b), 6 * S, 0, 7); c.fill(); }
      const spot = k => ({ x: X(HOME2[k][0] + off2[k][0] + SPOT[k][0][0]), y: Y(HOME2[k][1] + off2[k][1] + SPOT[k][0][1]) });
      if (!mode && $('.labels', el).checked && meal < 0 && !organ) tags(c, w, h, KEYS.filter(seen1).map(k => ({ ...spot(k), txt: nameOf(k), hot: k === name })));
      else if (name) { const q = spot(name); plate(c, w, h, nameOf(name), X(HOME2[name][0] + off2[name][0]), Y(HOME2[name][1] + off2[name][1] - (name === 'lungs' ? 84 : name === 'brain' ? 40 : 50))); }
      if (!mode && (!organ || !small.matches)) monitor(c, w, h);
    }
    // ---------- organ / tissue / cell / molecule pictures
    function zoomed(c, w, h) {
      const cx = w / 2, cy = h / 2, R = Math.min(w, h) * .36, O = ORGANS[organ];
      ring = null;
      const D = DRAW[organ][level]; D(c, cx, cy, R, w, h);
      c.fillStyle = T.ink; c.font = 'bold 15px system-ui'; c.textAlign = 'left'; c.fillText(`${O.name} · ${LEVELS[level]}: ${O.L[level][0]}`, 12, 22);
    }
    // tidy coiled small intestine: back-and-forth loops
    function coil(c, cx, cy, rx, ry, col, lw) { const rows = 5, ph = Math.sin(t * 1.2) * .04; c.strokeStyle = col; c.lineWidth = lw; c.lineCap = 'round'; c.lineJoin = 'round'; c.beginPath();
      for (let i = 0; i < rows; i++) { const y = cy - ry + i * (2 * ry / (rows - 1)), dir = i % 2 ? -1 : 1; for (let k = 0; k <= 24; k++) { const f = k / 24, x = cx + dir * (-rx + 2 * rx * f), yy = y + Math.sin(f * Math.PI * 4 + i + ph * 10) * ry * .12; (i === 0 && k === 0) ? c.moveTo(x, yy) : c.lineTo(x, yy); } }
      c.stroke(); c.strokeStyle = 'rgba(255,255,255,.25)'; c.lineWidth = lw * .3; c.stroke(); c.lineCap = 'butt'; }
    const cellBody = (c, x, y, rx, ry, col, nuc = true) => { blob(c, x, y, rx, ry, col, .04, 1); c.strokeStyle = 'rgba(0,0,0,.25)'; c.lineWidth = 2; c.stroke(); if (nuc) { blob(c, x, y, rx * .28, ry * .3, '#6b4c9a', .05, 2); c.fillStyle = '#3c2a5a'; c.beginPath(); c.arc(x + rx * .05, y, rx * .08, 0, 7); c.fill(); } };
    const mito = (c, x, y, s, a) => { c.save(); c.translate(x, y); c.rotate(a); c.fillStyle = '#e8873a'; c.beginPath(); c.ellipse(0, 0, s, s * .45, 0, 0, 7); c.fill(); c.strokeStyle = '#8c3f0d'; c.lineWidth = 1; c.beginPath(); for (let k = -3; k <= 3; k++) { c.moveTo(k * s * .25, -s * .35); c.lineTo(k * s * .25 + s * .1, s * .35); } c.stroke(); c.restore(); };
    const DRAW = {
      heart: [
        (c, x, y, R) => { const b = 1 + .05 * pulse; c.save(); c.translate(x, y); c.scale(b, b);
          blob(c, 0, R * .1, R * .8, R * .9, '#c8323a', .06, 2); c.fillStyle = '#8f1d24'; c.fillRect(-R * .12, -R * 1.05, R * .25, R * .5); c.fillStyle = '#3d6fe6'; c.fillRect(-R * .45, -R * .95, R * .18, R * .45);
          c.strokeStyle = '#fff'; c.lineWidth = 3; c.beginPath(); c.moveTo(0, -R * .3); c.lineTo(0, R * .8); c.moveTo(-R * .7, -R * .05); c.lineTo(R * .7, -R * .05); c.stroke(); c.restore();
          label(c, x - R * .35, y - R * .3, 'right atrium', x - R * 1.2, y - R * .6); label(c, x + R * .35, y - R * .3, 'left atrium', x + R * 1.2, y - R * .6); label(c, x - R * .35, y + R * .4, 'right ventricle', x - R * 1.2, y + R * .6); label(c, x + R * .35, y + R * .4, 'left ventricle (thickest wall)', x + R * 1.05, y + R * .7); label(c, x, y - R * .95, 'aorta', x + R * .6, y - R * 1.15);
          glowRing(c, x + R * .4, y + R * .45, R * .2); },
        (c, x, y, R, w, h) => { const sq = .04 * pulse; for (let i = 0; i < 7; i++) { const yy = h * .14 + i * h * .12; c.fillStyle = i % 2 ? '#c94d55' : '#b83a44'; c.beginPath(); c.moveTo(w * .05, yy); for (let xx = w * .05; xx <= w * .95; xx += 20) c.lineTo(xx, yy + Math.sin(xx / 60 + i) * 8 * (1 - sq)); c.lineTo(w * .95, yy + h * .09); for (let xx = w * .95; xx >= w * .05; xx -= 20) c.lineTo(xx, yy + h * .09 + Math.sin(xx / 60 + i + 1) * 8); c.fill();
            c.strokeStyle = 'rgba(255,255,255,.35)'; c.lineWidth = 1; for (let xx = w * .06; xx < w * .95; xx += 7) { c.beginPath(); c.moveTo(xx, yy + 5); c.lineTo(xx, yy + h * .08); c.stroke(); } c.fillStyle = '#4a2a6a'; c.beginPath(); c.ellipse(w * (.2 + (i % 3) * .28), yy + h * .045, 10, 6, 0, 0, 7); c.fill(); c.fillStyle = '#2a1430'; c.fillRect(w * (.35 + (i % 2) * .3), yy, 4, h * .09); }
          label(c, w * .36, h * .2, 'intercalated disc', w * .55, h * .06); label(c, w * .2, h * .185, 'nucleus', w * .08, h * .06); glowRing(c, w * .6, h * .55, Math.min(w, h) * .09); },
        (c, x, y, R) => { c.save(); c.translate(x, y); const L = R * 1.6, H = R * .8; c.fillStyle = '#e8b4b8'; c.beginPath(); c.roundRect(-L, -H, L * 2, H * 2, 30); c.fill(); c.strokeStyle = '#a0505a'; c.lineWidth = 2; c.stroke();
          const sq = 1 - .08 * pulse; for (let r = -2; r <= 2; r++) for (let k = -6; k <= 6; k++) { const xx = k * L / 7 * sq, yy = r * H / 3; c.fillStyle = '#a63c48'; c.fillRect(xx - 3, yy - H / 8, 6, H / 4); c.strokeStyle = '#d07080'; c.beginPath(); c.moveTo(xx - L / 14 * sq, yy); c.lineTo(xx + L / 14 * sq, yy); c.stroke(); }
          for (let k = 0; k < 14; k++) mito(c, -L * .9 + (k % 7) * L * .28, (k < 7 ? -1 : 1) * H * .82, 10, .2); blob(c, 0, 0, R * .3, R * .18, '#6b4c9a', .03, 1); c.restore();
          label(c, x + R * .2, y - R * .55, 'sarcomeres (repeat units)', x + R * 1.1, y - R * 1.05); label(c, x - R * 1.3, y - R * .66, 'mitochondria', x - R * 1.5, y - R * 1.05); label(c, x, y, 'nucleus', x - R * .7, y + R * 1.05); glowRing(c, x + R * .55, y + R * .3, R * .22); },
        (c, x, y, R, w) => { const ph = (t * 1.2) % 1; c.fillStyle = '#d23f6f'; c.fillRect(x - R * 1.6, y - R * .55, R * 3.2, 14); c.fillRect(x - R * 1.6, y + R * .45, R * 3.2, 14);
          for (let k = 0; k < 22; k++) { c.fillStyle = '#ef7da3'; c.beginPath(); c.arc(x - R * 1.6 + k * R * .15 + (ph < .5 ? ph : 1 - ph) * 20, y - R * .48, 7, 0, 7); c.arc(x - R * 1.6 + k * R * .15 - (ph < .5 ? ph : 1 - ph) * 20, y + R * .52, 7, 0, 7); c.fill(); }
          c.fillStyle = '#3d6fe6'; c.fillRect(x - R * 1.1, y - 10, R * 2.2, 20); for (let k = 0; k < 8; k++) { const hx = x - R + k * R * .28, bend = ph < .5 ? ph * 1.4 : (1 - ph) * 1.4, s = k % 2 ? -1 : 1; c.strokeStyle = '#2c55c7'; c.lineWidth = 6; c.beginPath(); c.moveTo(hx, y + s * 10); c.lineTo(hx + 18 * bend, y + s * R * .4); c.stroke(); c.fillStyle = '#5b84f0'; c.beginPath(); c.arc(hx + 18 * bend, y + s * R * .42, 9, 0, 7); c.fill(); }
          if (ph > .45 && ph < .55) { c.fillStyle = '#f2b705'; c.font = 'bold 13px system-ui'; c.textAlign = 'center'; c.fillText('ATP → ADP + energy', x, y + R * .95); }
          label(c, x - R * 1.4, y - R * .5, 'actin (thin filament)', x - R * 1.4, y - R * .9); label(c, x + R * .9, y, 'myosin (thick filament)', x + R * 1.2, y + R * .9); label(c, x - R * .7, y - R * .35, 'myosin head pulls', x - R * .2, y - R * .85); }
      ],
      lungs: [
        (c, x, y, R) => { const br = 1 + .05 * Math.sin(t * 1.6); [-1, 1].forEach(s => blob(c, x + s * R * .55, y + R * .1, R * .5 * br, R * .9 * br, '#f1a7a0', .05, s)); c.strokeStyle = '#d4d4d4'; c.lineWidth = 9; c.beginPath(); c.moveTo(x, y - R * 1.1); c.lineTo(x, y - R * .5); c.stroke(); c.lineWidth = 3;
          const tree = (x0, y0, a, len, d) => { if (d > 5) return; const x1 = x0 + Math.cos(a) * len, y1 = y0 + Math.sin(a) * len; c.strokeStyle = '#e7e2e2'; c.lineWidth = 6 - d; c.beginPath(); c.moveTo(x0, y0); c.lineTo(x1, y1); c.stroke(); tree(x1, y1, a - .45, len * .72, d + 1); tree(x1, y1, a + .45, len * .72, d + 1); };
          tree(x, y - R * .5, Math.PI * .75, R * .35, 0); tree(x, y - R * .5, Math.PI * .25, R * .35, 0);
          c.fillStyle = '#c98b6b'; c.beginPath(); c.ellipse(x, y + R * 1.05, R * 1.2 * (2 - br), R * .12, 0, 0, 7); c.fill();
          label(c, x, y - R * .9, 'trachea', x + R * .5, y - R * 1.15); label(c, x - R * .3, y - R * .35, 'bronchus', x - R * 1.3, y - R * .95); label(c, x, y + R * 1.05, 'diaphragm', x + R * 1.1, y + R * 1.2); glowRing(c, x + R * .75, y + R * .5, R * .2); },
        (c, x, y, R, w, h) => { const br = 1 + .06 * Math.sin(t * 1.6); for (let i = 0; i < 9; i++) { const ax = w * (.18 + (i % 3) * .32), ay = h * (.22 + Math.floor(i / 3) * .28); c.strokeStyle = '#c43a3a'; c.lineWidth = 3; c.beginPath(); c.arc(ax, ay, R * .3 * br + 6, 0, 7); c.stroke(); blob(c, ax, ay, R * .3 * br, R * .3 * br, '#fbe3df', .03, i); c.strokeStyle = '#e8b5ae'; c.lineWidth = 1; c.stroke();
            for (let k = 0; k < 3; k++) { const a = t * .8 + k * 2 + i; c.fillStyle = '#3d6fe6'; c.font = 'bold 10px system-ui'; c.fillText('O₂', ax + Math.cos(a) * R * .15, ay + Math.sin(a) * R * .15); } }
          label(c, w * .18 + R * .3, h * .22, 'alveolus (air sac)', w * .02 + 10, h * .06); label(c, w * .5 + R * .33, h * .5, 'capillary', w * .7, h * .42); glowRing(c, w * .5, h * .5, R * .38); },
        (c, x, y, R) => { c.fillStyle = '#fbe3df'; c.fillRect(x - R * 1.6, y - R * 1.1, R * 3.2, R * .9); c.fillStyle = '#f0c2bc'; c.fillRect(x - R * 1.6, y - R * .2, R * 3.2, R * .1); c.fillStyle = '#ffd9d3'; c.fillRect(x - R * 1.6, y - R * .1, R * 3.2, R * 1.1);
          const off = (t * 40) % (R * 1.2); for (let k = -2; k < 4; k++) { const cx2 = x - R * 1.4 + k * R * .6 + off, oxy = clamp((cx2 - (x - R * 1.6)) / (R * 3.2), 0, 1); c.fillStyle = `rgb(${Math.round(150 + 80 * oxy)},${Math.round(20 + 20 * oxy)},${Math.round(40)})`; c.beginPath(); c.ellipse(cx2, y + R * .4, R * .22, R * .15, 0, 0, 7); c.fill(); c.fillStyle = 'rgba(0,0,0,.15)'; c.beginPath(); c.ellipse(cx2, y + R * .4, R * .1, R * .06, 0, 0, 7); c.fill(); }
          for (let k = 0; k < 8; k++) { const p = (t * .5 + k / 8) % 1, ox = x - R * 1.4 + k * R * .38; c.fillStyle = '#3d6fe6'; c.font = 'bold 11px system-ui'; c.textAlign = 'center'; c.fillText('O₂', ox, y - R * .8 + p * R * 1.1); c.fillStyle = '#7a7f8a'; c.fillText('CO₂', ox + R * .18, y + R * .2 - p * R * 1.1); }
          label(c, x - R * 1.5, y - R * .7, 'air in the alveolus', x - R * 1.5, y - R * 1.3); label(c, x + R * 1.2, y - R * .15, 'wall: one thin cell', x + R * 1.1, y - R * 1.3); label(c, x + R * .9, y + R * .4, 'red blood cell', x + R * 1.1, y + R * 1.25); glowRing(c, x + R * .2, y + R * .4, R * .3); },
        (c, x, y, R) => { [[-1, -1], [1, -1], [-1, 1], [1, 1]].forEach(([sx, sy], i) => { blob(c, x + sx * R * .45, y + sy * R * .4, R * .45, R * .4, i % 2 ? '#d84b5a' : '#c43a48', .08, i); c.fillStyle = '#7a1a22'; c.beginPath(); c.arc(x + sx * R * .45, y + sy * R * .4, R * .12, 0, 7); c.fill(); c.fillStyle = '#c99400'; c.font = 'bold 13px system-ui'; c.textAlign = 'center'; c.fillText('Fe', x + sx * R * .45, y + sy * R * .4 + 4);
          const bound = (Math.sin(t * 1.3 - i * .8) + 1) / 2 > .4, ox = x + sx * R * (bound ? .45 : 1.05), oy = y + sy * R * (bound ? .14 : .2) - (bound ? 0 : 20); c.fillStyle = '#3d6fe6'; c.beginPath(); c.arc(ox - 6, oy - 14, 7, 0, 7); c.arc(ox + 6, oy - 14, 7, 0, 7); c.fill(); c.fillStyle = '#fff'; c.font = 'bold 8px system-ui'; c.fillText('O', ox - 6, oy - 11); c.fillText('O', ox + 6, oy - 11); });
          label(c, x - R * .45, y - R * .4, 'haem group with iron', x - R * 1.4, y - R * 1.1); label(c, x + R * .9, y - R * .5, 'O₂ binds to the iron', x + R * 1.1, y - R * 1.1); label(c, x, y + R * .8, '4 protein chains', x + R * .9, y + R * 1.1); }
      ],
      brain: [
        (c, x, y, R) => { blob(c, x, y, R * 1.3, R * .95, '#e7a3b4', .05, 1); const lobes = [['frontal: thinking, planning', '#f0b7c4', -.6, -.2], ['parietal: touch', '#e595a8', .2, -.45], ['occipital: seeing', '#d98399', .95, .05], ['temporal: hearing, memory', '#ec9fb2', -.05, .4]];
          lobes.forEach(([n, col, dx, dy]) => { blob(c, x + dx * R, y + dy * R, R * .45, R * .35, col, .06, dx * 3); label(c, x + dx * R, y + dy * R, n, x + dx * R * 1.5 + (dx < 0 ? -R * .3 : R * .3), y + dy * R * 1.7 - R * .2); });
          blob(c, x + R * .75, y + R * .7, R * .35, R * .22, '#c97a8f', .1, 5); label(c, x + R * .75, y + R * .7, 'cerebellum: balance', x + R * 1.3, y + R * 1.1); c.fillStyle = '#b86a7e'; c.fillRect(x + R * .3, y + R * .7, R * .2, R * .5); label(c, x + R * .4, y + R * 1.1, 'brain stem: breathing, heartbeat', x - R * .4, y + R * 1.3); glowRing(c, x - R * .6, y - R * .2, R * .3); },
        (c, x, y, R, w, h) => { const pts = Array.from({ length: 14 }, (_, i) => [w * (.1 + ((i * 37) % 80) / 100), h * (.15 + ((i * 53) % 70) / 100)]);
          pts.forEach((p, i) => pts.forEach((q, j) => { if (j > i && Math.hypot(p[0] - q[0], p[1] - q[1]) < w * .3) { c.strokeStyle = 'rgba(120,80,160,.45)'; c.lineWidth = 1.5; c.beginPath(); c.moveTo(...p); c.quadraticCurveTo((p[0] + q[0]) / 2 + 20, (p[1] + q[1]) / 2 - 20, ...q); c.stroke(); const f = (t * .6 + i * .13) % 1; c.fillStyle = '#f2b705'; c.beginPath(); c.arc(p[0] + (q[0] - p[0]) * f, p[1] + (q[1] - p[1]) * f, 2.5, 0, 7); c.fill(); } }));
          pts.forEach(p => { blob(c, p[0], p[1], 12, 10, '#9a6cc9', .15, p[0]); });
          label(c, pts[0][0], pts[0][1], 'neuron cell body', pts[0][0] - 20, pts[0][1] - 30); c.fillStyle = T.mut; c.font = '12px system-ui'; c.textAlign = 'left'; c.fillText('● signals travelling between neurons', 12, h - 14); glowRing(c, pts[5][0], pts[5][1], 30); },
        (c, x, y, R) => { blob(c, x - R * .9, y, R * .38, R * .32, '#9a6cc9', .08, 1); blob(c, x - R * .9, y, R * .1, R * .09, '#4b2a7a', .05, 2);
          for (let k = 0; k < 7; k++) { const a = Math.PI * (.55 + k * .14); c.strokeStyle = '#9a6cc9'; c.lineWidth = 4; c.beginPath(); c.moveTo(x - R * .9, y); c.quadraticCurveTo(x - R * .9 + Math.cos(a) * R * .5, y + Math.sin(a) * R * .3, x - R * .9 + Math.cos(a) * R * .7, y + Math.sin(a) * R * .6); c.stroke(); }
          c.strokeStyle = '#9a6cc9'; c.lineWidth = 5; c.beginPath(); c.moveTo(x - R * .55, y); c.lineTo(x + R * 1.3, y); c.stroke(); for (let k = 0; k < 6; k++) { c.fillStyle = '#f4e6c8'; c.beginPath(); c.roundRect(x - R * .45 + k * R * .29, y - 9, R * .24, 18, 9); c.fill(); }
          for (let k = -1; k <= 1; k++) { c.beginPath(); c.moveTo(x + R * 1.3, y); c.lineTo(x + R * 1.55, y + k * R * .3); c.stroke(); c.fillStyle = '#7a4fd6'; c.beginPath(); c.arc(x + R * 1.58, y + k * R * .3, 7, 0, 7); c.fill(); }
          const ap = ((t * .7) % 1) * R * 1.8; c.fillStyle = '#f2b705'; c.shadowColor = '#f2b705'; c.shadowBlur = 14; c.beginPath(); c.arc(x - R * .5 + ap, y, 7, 0, 7); c.fill(); c.shadowBlur = 0;
          label(c, x - R * 1.2, y - R * .4, 'dendrites', x - R * 1.5, y - R * .8); label(c, x - R * .9, y, 'cell body + nucleus', x - R * 1.2, y + R * .9); label(c, x + R * .4, y - 9, 'axon with myelin sheath', x + R * .3, y - R * .7); label(c, x - R * .5 + ap, y, 'impulse', x - R * .1 + ap * .3, y + R * .6); glowRing(c, x + R * 1.55, y, R * .3); },
        (c, x, y, R) => { c.fillStyle = '#c9a5e8'; c.beginPath(); c.roundRect(x - R * 1.1, y - R * 1.2, R * 2.2, R * .9, 40); c.fill(); c.fillStyle = '#b28ad8'; c.fillRect(x - R * 1.3, y + R * .35, R * 2.6, R * .7);
          for (let k = 0; k < 5; k++) { blob(c, x - R * .7 + k * R * .35, y - R * .7, R * .13, R * .13, '#f4e6c8', .05, k); }
          for (let k = 0; k < 6; k++) { c.fillStyle = '#3d6fe6'; c.fillRect(x - R * 1 + k * R * .38, y + R * .3, 14, 10); c.fillRect(x - R * 1 + k * R * .38 + 4, y + R * .2, 6, 10); }
          for (let k = 0; k < 14; k++) { const p = (t * .5 + k / 14) % 1, xx = x - R * .9 + (k * 37 % 100) / 100 * R * 1.8; c.fillStyle = '#e5483a'; c.beginPath(); c.arc(xx, y - R * .3 + p * R * .6, 4.5, 0, 7); c.fill(); }
          label(c, x - R * .7, y - R * .7, 'vesicles full of neurotransmitter', x - R * 1.5, y - R * 1.4); label(c, x + R * .9, y, 'synaptic gap (20 nm)', x + R * 1.3, y - R * .2); label(c, x - R * 1, y + R * .3, 'receptors', x - R * 1.4, y + R * 1.2); label(c, x, y, 'neurotransmitter', x + R * .4, y + R * 1.3); }
      ],
      liver: [
        (c, x, y, R) => { blob(c, x - R * .3, y, R * 1.1, R * .7, '#8b3a2e', .06, 3); blob(c, x + R * .7, y - R * .05, R * .55, R * .45, '#9c4636', .08, 1); blob(c, x + R * .2, y + R * .55, R * .25, R * .18, '#3f8f3f', .1, 2);
          label(c, x - R * .6, y, 'right lobe', x - R * 1.6, y - R * .8); label(c, x + R * .8, y, 'left lobe', x + R * 1.3, y - R * .8); label(c, x + R * .2, y + R * .55, 'gall bladder (stores bile)', x + R * .9, y + R * 1.1); glowRing(c, x - R * .4, y - R * .1, R * .25); },
        (c, x, y, R, w, h) => { const hex = (cx, cy, r) => { c.beginPath(); for (let k = 0; k < 6; k++) { const a = k * Math.PI / 3; c.lineTo(cx + Math.cos(a) * r, cy + Math.sin(a) * r); } c.closePath(); };
          const r = Math.min(w, h) * .17; [[0, 0], [1.5, .87], [1.5, -.87], [-1.5, .87], [-1.5, -.87], [0, 1.73], [0, -1.73]].forEach(([a, b], i) => { const cx = x + a * r, cy = y + b * r; hex(cx, cy, r * .98); c.fillStyle = i ? '#a85a48' : '#b8604c'; c.fill(); c.strokeStyle = '#6e2c22'; c.lineWidth = 2; c.stroke();
            for (let k = 0; k < 6; k++) { const a = k * Math.PI / 3 + Math.PI / 6; c.strokeStyle = 'rgba(255,220,200,.5)'; c.lineWidth = 3; c.beginPath(); c.moveTo(cx, cy); c.lineTo(cx + Math.cos(a) * r * .85, cy + Math.sin(a) * r * .85); c.stroke(); const f = 1 - (t * .4 + k / 6) % 1; c.fillStyle = '#e5483a'; c.beginPath(); c.arc(cx + Math.cos(a) * r * .85 * f, cy + Math.sin(a) * r * .85 * f, 2.5, 0, 7); c.fill(); }
            c.fillStyle = '#3d6fe6'; c.beginPath(); c.arc(cx, cy, r * .14, 0, 7); c.fill(); });
          label(c, x, y, 'central vein', x + r * .6, y - r * .15); label(c, x + r * .75, y + r * .45, 'rows of liver cells; blood flows inwards', x + r * 1.2, y + r * 2.3); glowRing(c, x - r * .5, y + r * .3, r * .3); },
        (c, x, y, R) => { cellBody(c, x, y, R * 1.2, R * .95, '#e7b39f'); for (let k = 0; k < 8; k++) mito(c, x + Math.cos(k) * R * .75, y + Math.sin(k * 1.3) * R * .6, 13, k); for (let k = 0; k < 30; k++) { c.fillStyle = 'rgba(80,40,140,.6)'; c.beginPath(); c.arc(x - R * .9 + (k * 41 % 100) / 100 * R * 1.6, y + R * .2 + (k * 23 % 60) / 100 * R * .6, 3.5, 0, 7); c.fill(); }
          c.strokeStyle = '#3f8f8f'; c.lineWidth = 2; for (let k = 0; k < 4; k++) { c.beginPath(); c.arc(x + R * .1, y - R * .1, R * (.38 + k * .06), 3.5, 5.5); c.stroke(); }
          label(c, x, y, 'nucleus', x - R * 1.2, y - R * 1.05); label(c, x + R * .75, y + R * .2, 'mitochondria', x + R * 1.3, y + R * .9); label(c, x - R * .5, y + R * .5, 'glycogen granules', x - R * 1.4, y + R * 1.1); label(c, x + R * .4, y - R * .4, 'endoplasmic reticulum', x + R * 1.1, y - R * 1.05); glowRing(c, x - R * .4, y + R * .5, R * .25); },
        (c, x, y, R) => { const n = 26, store = (Math.sin(t * .6) + 1) / 2; const node = (cx, cy, depth, a) => { if (depth > 3) return; for (let k = 0; k < 4; k++) { const px = cx + Math.cos(a) * k * 22, py = cy + Math.sin(a) * k * 22; hexa(px, py, depth); } node(cx + Math.cos(a) * 66, cy + Math.sin(a) * 66, depth + 1, a - .6); node(cx + Math.cos(a) * 44, cy + Math.sin(a) * 44, depth + 1, a + .7); };
          const hexa = (px, py, d) => { if (d > store * 4) return; c.beginPath(); for (let k = 0; k < 6; k++) { const a = k * Math.PI / 3; c.lineTo(px + Math.cos(a) * 8, py + Math.sin(a) * 8); } c.closePath(); c.fillStyle = '#f2b705'; c.fill(); c.strokeStyle = '#8a6400'; c.lineWidth = 1; c.stroke(); };
          node(x - R * .8, y, 0, 0);
          for (let k = 0; k < 10; k++) { const a = t * .3 + k * .63, rr = R * (1.1 + .1 * Math.sin(k)); c.beginPath(); for (let q = 0; q < 6; q++) { const b = q * Math.PI / 3; c.lineTo(x + Math.cos(a) * rr + Math.cos(b) * 8, y + Math.sin(a) * rr * .7 + Math.sin(b) * 8); } c.closePath(); c.fillStyle = '#ffd86b'; c.globalAlpha = 1 - store; c.fill(); c.globalAlpha = 1; }
          c.fillStyle = T.ink; c.font = '13px system-ui'; c.textAlign = 'center'; c.fillText(store > .5 ? 'Insulin: glucose → glycogen (storing)' : 'Glucagon: glycogen → glucose (releasing)', x, y + R * 1.15);
          label(c, x - R * .8, y, 'branched glycogen chain', x - R * 1.4, y - R * 1.05); label(c, x + R * 1.1, y - R * .3, 'free glucose', x + R * 1.3, y - R * 1.05); }
      ],
      stomach: [
        (c, x, y, R) => { const ch = Math.sin(t * 2) * .04; c.save(); c.translate(x, y); c.rotate(.5); blob(c, 0, 0, R * 1.2 * (1 + ch), R * .75 * (1 - ch), '#d98c6a', .1, 4); c.restore(); c.fillStyle = '#c47b5a'; c.fillRect(x - R * .7, y - R * 1.2, R * .2, R * .6);
          c.strokeStyle = 'rgba(140,60,40,.5)'; c.lineWidth = 3; for (let k = 0; k < 5; k++) { c.beginPath(); c.arc(x + R * .1, y + R * .1, R * (.3 + k * .1), 2, 4.2); c.stroke(); }
          label(c, x - R * .6, y - R * 1, 'oesophagus', x - R * 1.4, y - R * 1.2); label(c, x + R * .9, y + R * .6, 'pyloric sphincter', x + R * 1.2, y + R * 1.1); label(c, x + R * .1, y + R * .2, 'muscle layers churn the food', x - R * 1.6, y + R * 1.2); glowRing(c, x + R * .2, y - R * .2, R * .25); },
        (c, x, y, R, w, h) => { c.fillStyle = '#e9a08a'; c.fillRect(0, h * .2, w, h * .7); for (let k = 0; k < 8; k++) { const px = w * (.08 + k * .12); c.fillStyle = '#c2675a'; c.beginPath(); c.moveTo(px - 14, h * .2); c.lineTo(px - 8, h * .75); c.lineTo(px + 8, h * .75); c.lineTo(px + 14, h * .2); c.fill();
            for (let q = 0; q < 4; q++) { c.fillStyle = q < 2 ? '#f4e6c8' : '#8fb3f0'; c.beginPath(); c.arc(px + (q % 2 ? 10 : -10), h * (.35 + q * .1), 6, 0, 7); c.fill(); } const f = (t * .5 + k * .2) % 1; c.fillStyle = '#e5483a'; c.font = 'bold 10px system-ui'; c.fillText('H⁺', px - 4, h * .7 - f * h * .55); }
          c.fillStyle = 'rgba(200,220,255,.35)'; c.fillRect(0, h * .12, w, h * .08); label(c, w * .2, h * .16, 'mucus protects the wall', w * .3, h * .07); label(c, w * .2 - 10, h * .35, 'mucus cells', w * .02 + 10, h * .45); label(c, w * .32 + 10, h * .55, 'parietal (acid) cells', w * .5, h * .9); glowRing(c, w * .44 + 10, h * .55, 24); },
        (c, x, y, R) => { cellBody(c, x, y, R * 1.1, R * .9, '#f0b8a8'); c.strokeStyle = '#9a4a3a'; c.lineWidth = 2; c.beginPath(); for (let k = 0; k <= 40; k++) { const a = Math.PI * 1.15 + k / 40 * Math.PI * .7; c.lineTo(x + Math.cos(a) * R * (.62 + .08 * Math.sin(k * 1.6)), y + Math.sin(a) * R * (.5 + .08 * Math.sin(k * 1.6))); } c.stroke();
          for (let k = 0; k < 6; k++) mito(c, x + R * (.6 - k * .22), y + R * .55, 12, .4 * k); for (let k = 0; k < 8; k++) { const p = (t * .6 + k / 8) % 1; c.fillStyle = '#e5483a'; c.font = 'bold 12px system-ui'; c.textAlign = 'center'; c.fillText('H⁺', x - R * .4 + k * R * .12, y - R * .4 - p * R * .7); c.fillStyle = '#2c9a59'; c.fillText('Cl⁻', x + R * .5 + (k % 3) * 12, y - R * .45 - p * R * .7); }
          label(c, x - R * .1, y - R * .5, 'folded membrane with proton pumps', x - R * 1.4, y - R * 1.2); label(c, x + R * .5, y + R * .55, 'mitochondria (energy for pumping)', x + R * .9, y + R * 1.15); c.fillStyle = T.ink; c.font = '13px system-ui'; c.textAlign = 'center'; c.fillText('Into the stomach: H⁺ + Cl⁻ → hydrochloric acid', x, y - R * 1.1); glowRing(c, x, y - R * .55, R * .22); },
        (c, x, y, R) => { const cut = (t * .4) % 1; const beads = 16; for (let k = 0; k < beads; k++) { const gap = cut > .5 && k >= beads / 2 ? R * .35 * (cut - .5) * 2 : 0, px = x - R * 1.5 + k * R * .2 + gap, py = y + Math.sin(k * .8) * R * .15; c.fillStyle = ['#e5483a', '#3d6fe6', '#2c9a59', '#e9a400'][k % 4]; c.beginPath(); c.arc(px, py, 10, 0, 7); c.fill(); if (k) { c.strokeStyle = T.mut; c.lineWidth = 2; } }
          c.save(); c.translate(x, y - R * .45 + (cut < .5 ? cut * 2 : 1) * R * .25); blob(c, 0, 0, R * .6, R * .38, '#7a4fd6', .08, 2); c.fillStyle = T.card; c.beginPath(); c.arc(0, R * .36, R * .14, 3.14, 0); c.fill(); c.restore();
          label(c, x, y - R * .5, 'pepsin (enzyme)', x + R * .9, y - R * 1.1); label(c, x - R * 1.3, y, 'protein chain of amino acids', x - R * 1.5, y + R * .9); c.fillStyle = T.ink; c.font = '13px system-ui'; c.textAlign = 'center'; c.fillText(cut > .5 ? 'Peptide bond broken: shorter pieces' : 'Active site fits the chain…', x, y + R * 1.2); }
      ],
      intestine: [
        (c, x, y, R) => { c.strokeStyle = '#c48a5e'; c.lineWidth = R * .26; c.lineJoin = 'round'; c.beginPath(); c.moveTo(x - R * 1.2, y + R * .95); c.lineTo(x - R * 1.2, y - R * .9); c.lineTo(x + R * 1.2, y - R * .9); c.lineTo(x + R * 1.2, y + R * .95); c.stroke();
          coil(c, x, y + R * .05, R * .95, R * .65, '#e6a77d', R * .14);
          label(c, x, y, 'small intestine (6 m, coiled)', x + R * .4, y + R * 1.25); label(c, x - R * 1.2, y - R * .5, 'large intestine', x - R * 1.65, y - R * 1.2); glowRing(c, x + R * .3, y - R * .1, R * .25); },
        (c, x, y, R, w, h) => { c.fillStyle = '#f0c3a5'; c.fillRect(0, h * .75, w, h * .25); for (let k = 0; k < 9; k++) { const px = w * (.07 + k * .11), sw = Math.sin(t * 1.5 + k) * 6; c.fillStyle = '#f4b38a'; c.beginPath(); c.moveTo(px - 18, h * .76); c.quadraticCurveTo(px - 22 + sw, h * .25, px + sw, h * .2); c.quadraticCurveTo(px + 22 + sw, h * .25, px + 18, h * .76); c.fill();
            c.strokeStyle = '#d6453a'; c.lineWidth = 1.5; c.beginPath(); c.moveTo(px - 10, h * .76); c.quadraticCurveTo(px - 12 + sw, h * .35, px + sw, h * .3); c.quadraticCurveTo(px + 12 + sw, h * .35, px + 10, h * .76); c.stroke(); c.strokeStyle = '#f2e4a0'; c.lineWidth = 3; c.beginPath(); c.moveTo(px + sw * .5, h * .74); c.lineTo(px + sw, h * .32); c.stroke(); }
          label(c, w * .18, h * .3, 'villus', w * .25, h * .1); label(c, w * .29, h * .5, 'capillaries (sugars, amino acids)', w * .45, h * .1); label(c, w * .4, h * .6, 'lacteal (fats)', w * .55, h * .92); glowRing(c, w * .51, h * .24, 26); },
        (c, x, y, R) => { c.fillStyle = '#f6c9a8'; c.beginPath(); c.roundRect(x - R * .7, y - R * .8, R * 1.4, R * 1.8, 18); c.fill(); c.strokeStyle = '#a0603a'; c.lineWidth = 2; c.stroke(); for (let k = 0; k < 18; k++) { c.fillStyle = '#f6c9a8'; c.beginPath(); c.roundRect(x - R * .68 + k * R * .077, y - R * 1.05, R * .05, R * .28, 4); c.fill(); c.stroke(); }
          blob(c, x, y + R * .35, R * .25, R * .2, '#6b4c9a', .05, 1); for (let k = 0; k < 5; k++) mito(c, x - R * .4 + k * R * .2, y - R * .2, 10, k); for (let k = 0; k < 6; k++) { const p = (t * .5 + k / 6) % 1; c.fillStyle = '#c99400'; c.beginPath(); c.arc(x - R * .5 + k * R * .2, y - R * 1.3 + p * R * 2.6, 5, 0, 7); c.fill(); }
          label(c, x, y - R * .95, 'microvilli (brush border)', x + R * .9, y - R * 1.3); label(c, x, y + R * .35, 'nucleus', x - R * 1.3, y + R * .6); label(c, x + R * .4, y - R * .2, 'mitochondria for active transport', x + R * .9, y + R * .3); c.fillStyle = T.ink; c.font = '12px system-ui'; c.textAlign = 'left'; c.fillText('● glucose: gut → cell → blood', x - R * 1.6, y + R * 1.25); glowRing(c, x - R * .3, y - R * .9, R * .2); },
        (c, x, y, R) => { c.fillStyle = '#f2d0a8'; c.fillRect(x - R * 1.6, y - 16, R * 3.2, 32); c.fillStyle = '#e9b98a'; for (let k = 0; k < 24; k++) { c.beginPath(); c.arc(x - R * 1.6 + k * R * .14, y - 16, 6, 0, 7); c.arc(x - R * 1.6 + k * R * .14, y + 16, 6, 0, 7); c.fill(); }
          [x - R * .6, x + R * .5].forEach((px, i) => { c.fillStyle = '#7a4fd6'; c.beginPath(); c.roundRect(px - 20, y - 30, 40, 60, 10); c.fill(); c.fillStyle = T.card; c.fillRect(px - 5, y - 30, 10, 60); const p = (t * .7 + i * .5) % 1; c.fillStyle = '#c99400'; c.beginPath(); c.arc(px, y - R * .9 + p * R * 1.8, 7, 0, 7); c.fill(); c.fillStyle = '#3d6fe6'; c.beginPath(); c.arc(px + 12, y - R * .9 + p * R * 1.8, 4, 0, 7); c.fill(); });
          const chain = (t * .3) % 1; for (let k = 0; k < 8; k++) { const sep = chain > .5 ? (k % 2) * 10 * (chain - .5) * 2 : 0; c.fillStyle = '#ffd86b'; c.beginPath(); c.arc(x - R * 1.4 + k * 18 + sep, y - R * 1.05, 7, 0, 7); c.fill(); }
          label(c, x - R * 1.3, y - R * 1.05, 'starch → glucose (amylase, maltase)', x - R * 1.5, y - R * 1.4); label(c, x - R * .6, y, 'carrier protein (glucose + Na⁺ together)', x - R * 1.5, y + R * 1.2); label(c, x + R * 1.5, y, 'cell membrane', x + R * 1.1, y + R * .7); }
      ],
      kidney: [
        (c, x, y, R) => { blob(c, x, y, R * .8, R * 1.15, '#9a3b4e', .06, 3); blob(c, x + R * .1, y, R * .55, R * .9, '#b8566a', .06, 3); for (let k = 0; k < 7; k++) { const a = -1.2 + k * .4; c.fillStyle = '#7a2a3a'; c.beginPath(); c.moveTo(x + R * .25, y); c.lineTo(x - R * .45 + Math.cos(a) * R * .1, y + Math.sin(a) * R * .8); c.lineTo(x - R * .35 + Math.cos(a) * R * .1, y + Math.sin(a) * R * .8 + 18); c.fill(); }
          c.fillStyle = '#f2e4a0'; c.fillRect(x + R * .55, y - 6, R * .8, 12); c.fillStyle = '#e5483a'; c.fillRect(x + R * .55, y - R * .3, R * .8, 9); c.fillStyle = '#3d6fe6'; c.fillRect(x + R * .55, y + R * .25, R * .8, 9);
          label(c, x - R * .7, y - R * .7, 'cortex', x - R * 1.4, y - R * 1.1); label(c, x - R * .3, y + R * .2, 'medulla', x - R * 1.5, y + R * .8); label(c, x + R * 1.2, y, 'ureter (to bladder)', x + R * 1.3, y + R * .7); label(c, x + R * 1.1, y - R * .27, 'renal artery', x + R * 1.3, y - R * .8); glowRing(c, x - R * .5, y - R * .4, R * .25); },
        (c, x, y, R) => { c.strokeStyle = '#e5483a'; c.lineWidth = 4; c.beginPath(); for (let k = 0; k < 30; k++) { const a = k * .7; c.lineTo(x - R * .9 + Math.cos(a) * R * .2, y - R * .7 + Math.sin(a) * R * .2); } c.stroke(); c.strokeStyle = '#d9c06a'; c.lineWidth = 3; c.beginPath(); c.arc(x - R * .9, y - R * .7, R * .3, 0, 7); c.stroke();
          c.strokeStyle = '#d9c06a'; c.lineWidth = 9; c.beginPath(); c.moveTo(x - R * .6, y - R * .7); c.bezierCurveTo(x - R * .1, y - R * 1.1, x + R * .2, y - R * .4, x - R * .1, y - R * .3); c.lineTo(x - R * .1, y + R * .9); c.quadraticCurveTo(x + R * .2, y + R * 1.2, x + R * .45, y + R * .9); c.lineTo(x + R * .45, y - R * .4); c.bezierCurveTo(x + R * .7, y - R * .8, x + R * 1.1, y - R * .4, x + R * 1.1, y + R * 1.2); c.stroke();
          const p = (t * .25) % 1; c.fillStyle = '#c99400'; c.beginPath(); c.arc(x - R * .1, y - R * .3 + p * R * 1.2, 5, 0, 7); c.fill(); c.fillStyle = '#3d6fe6'; c.font = 'bold 10px system-ui'; c.fillText('H₂O', x + R * .5, y + p * R * .8);
          label(c, x - R * .9, y - R * .7, 'glomerulus: filters blood', x - R * 1.6, y - R * 1.2); label(c, x - R * .1, y + R * .3, 'loop of Henle', x - R * 1.2, y + R * .9); label(c, x + R * 1.1, y + R * .8, 'collecting duct', x + R * 1.3, y + R * 1.2); glowRing(c, x + R * .45, y + R * .2, R * .2); },
        (c, x, y, R) => { cellBody(c, x, y, R * .9, R * 1, '#e6b0b8'); for (let k = 0; k < 16; k++) { c.fillStyle = '#e6b0b8'; c.beginPath(); c.roundRect(x - R * .7 + k * R * .09, y - R * 1.25, R * .06, R * .3, 4); c.fill(); }
          for (let k = 0; k < 10; k++) mito(c, x - R * .7 + (k % 5) * R * .35, y + R * (k < 5 ? .55 : .75), 11, 1.2); for (let k = 0; k < 6; k++) { c.fillStyle = '#7a4fd6'; c.fillRect(x - R * .85 + k * R * .3, y + R * .95, 10, 12); }
          label(c, x, y - R * 1.1, 'microvilli: bigger surface', x + R * .9, y - R * 1.3); label(c, x + R * .3, y + R * .6, 'many mitochondria (ATP)', x + R * 1, y + R * .5); label(c, x - R * .5, y + R * 1, 'pumps and channels', x - R * 1.5, y + R * 1.2); glowRing(c, x + R * .1, y - R * .3, R * .2); },
        (c, x, y, R) => { c.fillStyle = '#f2d0a8'; c.fillRect(x - R * 1.6, y - R * .35, R * 3.2, R * .7); c.fillStyle = '#e9b98a'; for (let k = 0; k < 24; k++) { c.beginPath(); c.arc(x - R * 1.6 + k * R * .14, y - R * .35, 7, 0, 7); c.arc(x - R * 1.6 + k * R * .14, y + R * .35, 7, 0, 7); c.fill(); }
          [-R * .7, R * .1, R * .9].forEach((dx, i) => { c.fillStyle = '#3d9ad6'; c.beginPath(); c.roundRect(x + dx - 22, y - R * .45, 44, R * .9, 12); c.fill(); c.fillStyle = T.card; c.beginPath(); c.roundRect(x + dx - 5, y - R * .45, 10, R * .9, 5); c.fill();
            for (let k = 0; k < 4; k++) { const p = (t * .8 + k / 4 + i * .3) % 1, wy = y - R * .8 + p * R * 1.6; c.fillStyle = '#e5483a'; c.beginPath(); c.arc(x + dx, wy, 5, 0, 7); c.fill(); c.fillStyle = '#fff'; c.beginPath(); c.arc(x + dx - 5, wy + 3, 3, 0, 7); c.arc(x + dx + 5, wy + 3, 3, 0, 7); c.fill(); } });
          label(c, x - R * .7, y, 'aquaporin channel', x - R * 1.5, y - R * 1); label(c, x + R * .9, y - R * .6, 'water molecules in single file', x + R * .6, y - R * 1.1); label(c, x + R * 1.5, y + R * .35, 'cell membrane', x + R * 1, y + R * .9); }
      ]
    };
    // the organ you tapped, close up: the same drawing as in the body, with its parts named and a ring where the next zoom goes
    const cutKidney = c => { const O = (a, b) => [38, -22, 52, -30, 70, -14, 66, 6, 62, 26, 44, 32, 37, 20, 33, 10, 43, 6, 42, -1, 42, -8, 32, -12, 38, -22].map((v, i) => i % 2 ? v * a : 53 + (v - 53) * a + b);
      wire(c, [36, -6, 28, -9, 20, -9, 14, -8], '#c0392f', 4.5); wire(c, [36, 2, 28, 1, 20, 1, 14, 2], '#4c68b4', 5); wire(c, [42, 3, 30, 8, 27, 22, 25, 44], '#e3c078', 5); curve(c, [38, -23, 42, -36, 56, -32, 60, -22, 52, -27, 44, -27, 38, -23]); c.fillStyle = '#e2b765'; c.fill(); rim(c, '#9a7630', .7);
      curve(c, O(1, 0)); c.fillStyle = '#8c343c'; c.fill(); rim(c, '#4d161c', .9); curve(c, O(.93, .4)); c.fillStyle = '#d98a80'; c.fill();
      for (let i = 0; i < 7; i++) { const a = -1.32 + i * .44, q = (r, d) => [45 + Math.cos(a + d) * r * .92, Math.sin(a + d) * r * 1.12]; c.beginPath(); c.moveTo(...q(7, 0)); c.lineTo(...q(18.5, -.17)); c.quadraticCurveTo(...q(20.5, 0), ...q(18.5, .17)); c.closePath(); c.fillStyle = '#a9434a'; c.fill(); }
      curve(c, [40, -6, 46, -13, 53, -7, 52, 0, 53, 7, 46, 13, 40, 6, 42, 3, 42, -3, 40, -6]); c.fillStyle = '#f0d9a2'; c.fill(); rim(c, '#b9974f', .6); };
    const CLOSE = {
      heart: { at: [2, -7], span: [76, 108], parts: [[13, -52, 'aorta: blood to the body', 1], [-14, -46, 'vena cava: blood from the body', -1], [-22, -8, 'right atrium', -1], [10, 8, 'coronary artery: feeds the heart itself', 1], [-6, 22, 'right ventricle', -1], [28, 22, 'left ventricle: the thickest wall', 1]], ring: [21, 16, 8] },
      lungs: { at: [0, -5], span: [190, 168], parts: [[0, -78, 'windpipe (trachea)', 1], [9, -53, 'bronchus', 1], [-66, -22, 'right lung: three lobes', -1], [72, 8, 'left lung: two lobes, with room for the heart', 1]], ring: [-46, 34, 13] },
      brain: { at: [0, -3], span: [62, 56], parts: [[-9, -20, 'front: thinking and planning', -1], [0, -12, 'groove between the two halves', 1], [15, 1, 'parietal: touch', 1], [-8, 17, 'back: seeing', -1]], ring: [13, -7, 4.5] },
      liver: { at: [0, -4], span: [170, 90], parts: [[-52, -12, 'right lobe', -1], [52, -20, 'left lobe', 1], [10, -14, 'ligament between the lobes', 1], [-23, 28, 'gall bladder: stores bile', -1]], ring: [-40, 2, 9] },
      stomach: { at: [2, -3], span: [120, 106], parts: [[-7, -46, 'from the food pipe', -1], [32, -30, 'top of the stomach', 1], [-48, 22, 'to the small intestine', -1], [40, 2, 'folded wall of muscle', 1]], ring: [16, 18, 9] },
      intestine: { at: [0, 13], span: [172, 106], parts: [[-72, -4, 'large intestine: takes water back', -1], [20, 14, 'small intestine: about 6 metres long', 1]], ring: [-14, 14, 9] },
      kidney: { at: [44, 3], span: [66, 84], draw: cutKidney, parts: [[49, -31, 'adrenal gland', 1], [20, -9, 'renal artery: blood in', -1], [20, 1, 'renal vein: blood out', -1], [58, -19, 'cortex: filters the blood', 1], [58, 2, 'medulla: saves water', 1], [26, 34, 'ureter: urine to the bladder', -1]], ring: [59, 12, 5] }
    };
    KEYS.forEach(k => { const q = CLOSE[k]; DRAW[k][0] = (c, x, y, R, w, h) => { const s = Math.min((h - 70) / q.span[1], w * .74 / q.span[0]), P = (a, b) => [x + (a - q.at[0]) * s, y + 12 + (b - q.at[1]) * s];
      c.save(); c.translate(...P(0, 0)); c.scale(s, s); (q.draw || PIC[k])(c); c.restore(); c.lineCap = 'butt'; c.lineJoin = 'miter'; glowRing(c, ...P(q.ring[0], q.ring[1]), q.ring[2] * s);
      q.parts.forEach(([a, b, txt, side]) => { const [px, py] = P(a, b); label(c, px, py, txt, side < 0 ? 10 : w - 10, clamp(py - (side > 0 ? 14 : 6), 44, h - 16)); }); }; });
    let was = 0, pace = 0, last = '';
    return { frame(dt) {
      const now = performance.now(), wait = (now - was) / 1000, real = clamp(wait, 0, .1); was = now; pace = wait > 6 ? 0 : wait;
      if (!asked) start();
      if (B && B.heavy && !window.SOFT3D) { B.free(); shown = B = null; flat = true; show(); }   // too much for this device: the flat drawing from here on
      t += dt; anim = Math.min(1, anim + real * 3); live(dt); if (!mode) numbers(dt); mis.check({});
      const { c, w, h } = fit(cv), solid3 = is3(), picture = level > 0 || (level === 0 && !solid3);
      if (level === 0 && !solid3 && flat && !ORGANS[organ]) { level = -1; show(); return; }
      solid.style.visibility = solid3 && !picture ? '' : 'hidden'; if (picture || !solid3) [...LIFT, 'knife'].forEach(k => hand.off(k)); if (picture || solid3) KEYS.forEach(k => SPOT[k].forEach((_, i) => hand.off(k + i)));
      if (!solid3 && !flat) { c.clearRect(0, 0, w, h); plate(c, w, h, 'Preparing the body…', w / 2, h / 2); return; }
      if (cross) last = ''; if (solid3 && !picture) { scene(c, w, h, real, dt); if (level < 0) ghost(c, w, h, real); hand.draw(c); return; }
      c.fillStyle = T.card; c.fillRect(0, 0, w, h); c.save(); if (picture && anim < 1) { const k = .6 + .4 * anim; c.globalAlpha = anim; c.translate(w / 2, h / 2); c.scale(k, k); c.translate(-w / 2, -h / 2); }
      ring = null; if (picture) zoomed(c, w, h); else flatBody(c, w, h, real); c.restore(); ghost(c, w, h, real); hand.draw(c);
    } };
  } });
})();
