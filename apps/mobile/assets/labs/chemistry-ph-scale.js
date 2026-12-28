/* Chemistry: Ph — one simulation. Copy this file to make a new one. */
(()=>{
const {$,clamp,fit,slider,markTried,SIMS,T,kit}=STEM;
const hex=c=>[1,3,5].map(i=>parseInt(c.slice(i,i+2),16));
const PHC=['#e0261c','#ec4a20','#f47a22','#f9a825','#fcc729','#f2e130','#bfe03a','#5cbd4a','#2aa66a','#1f9d9a','#2a7fc9','#3c58b8','#5a3fa8','#6b2f98','#5c2184'];
const PHS=[['Stomach acid',1.5],['Lemon juice',2.2],['Vinegar',2.9],['Tomato',4.3],['Black coffee',5],['Milk',6.6],['Pure water',7],['Blood',7.4],['Baking soda',8.4],['Soap',10],['Ammonia cleaner',11.5],['Bleach',12.6]];
SIMS.push({id:'ph-scale',subject:'chemistry',title:'pH and indicators',level:'Grade 9',blurb:'Test everyday substances with universal indicator and see how acidic or alkaline they are.',mount(el){
 el.innerHTML=`<div class="split"><div><div class="fig"><canvas aria-label="A beaker of the solution with its hydrogen and hydroxide ions"></canvas></div>
 <div class="phscale">${PHC.map((c,i)=>`<span style="background:${c};color:${i>9?'#fff':'#141a2c'}">${i}</span>`).join('')}</div>
 <div class="ph-big"><span class="pv">7</span></div><div class="out pr" aria-live="polite"></div></div>
 <div class="panel">${slider('ph','pH value',0,14,.1,7)}<div class="chips">${PHS.map(s=>`<button data-v="${s[1]}">${s[0]}</button>`).join('')}</div>
 <p class="note">Red dots are hydrogen ions (H⁺), blue dots are hydroxide ions (OH⁻). Each step down the scale means 10 times more H⁺: far more than the picture can show.</p></div></div>`;
 const sl=$('.ph',el),seen=new Set();let from=null,saved=false;
 const mis=kit.missions(el,[{id:'colours',title:'Find a substance for each of the six indicator colours',hint:'Red, orange, yellow, green, blue and purple. Tap the substances below the slider.',check:()=>seen.size>=6},
  {id:'thousand',title:'Make a solution with 1,000 times more H⁺ than pure water',hint:'Every step of 1 down the pH scale is 10 times more H⁺.',check:()=>Math.abs(+sl.value-4)<.05},
  {id:'neutral',title:'Neutralise lemon juice with drops of alkali',hint:'Tap Lemon juice, then hold the blue dropper until the indicator turns green.',check:()=>saved}],'ph-scale');
 const show=v=>{v=+v;$('.pv',el).textContent='pH '+v.toFixed(1);$('.phv',el).textContent=v.toFixed(1);
  const k=v<6.5?'Acidic':v>7.5?'Alkaline (basic)':'Neutral',f=Math.pow(10,Math.abs(7-v));
  $('.pr',el).innerHTML=`<p class="eq">${k}</p><p>${v<6.5?`About ${f>=100?Math.round(f).toLocaleString():f.toFixed(1)} times more H⁺ ions than pure water.`:v>7.5?`About ${f>=100?Math.round(f).toLocaleString():f.toFixed(1)} times fewer H⁺ ions than pure water.`:'Hydrogen and hydroxide ions are balanced.'}</p><p>Universal indicator turns <b>${v<3?'red':v<5?'orange':v<6.5?'yellow':v<7.5?'green':v<10?'blue':'purple'}</b>.</p>`;
  el.querySelectorAll('.chips button').forEach(b=>b.classList.toggle('on',+b.dataset.v===v));mis.check()};
 // the picture: ions drifting in the beaker, and drops falling in when a substance is added
 const ions=Array.from({length:56},(_,i)=>({x:Math.random(),y:Math.random(),a:Math.random()*7,s:.05+Math.random()*.07,rank:(i*37%56)/56}));
 let drops=[],colour=hex(PHC[7]);
 const pour=()=>{drops=Array.from({length:5},(_,i)=>({y:-i*.16,x:(Math.random()-.5)*.08}))};
 // two droppers to hold: acid lowers the pH, alkali raises it, a tenth at a time
 let drip=0,wait=0;const start=d=>({down(){drip=d;wait=0},up(){drip=0}});
 const hand=kit.grab($('canvas',el),{acid:start(-1),alkali:start(1)},'Hold to drip');
 sl.oninput=()=>{show(sl.value);markTried('ph-scale')};
 el.querySelectorAll('.chips button').forEach(b=>b.onclick=()=>{const v=+b.dataset.v;sl.value=v;from=v;seen.add(v<3?'red':v<5?'orange':v<6.5?'yellow':v<7.5?'green':v<10?'blue':'purple');show(v);pour();markTried('ph-scale')});show(7);
 return{frame(dt){const cv=$('canvas',el),{c,w,h}=fit(cv);c.clearRect(0,0,w,h);
  const v=+sl.value,want=hex(PHC[clamp(Math.round(v),0,14)]),k=Math.min(1,dt*3);colour=colour.map((x,i)=>x+(want[i]-x)*k);
  const bw=Math.min(w*.62,300),x0=(w-bw)/2,top=h*.2,bot=h-16,surf=top+(bot-top)*.16;
  // the liquid
  c.fillStyle=`rgba(${colour.map(Math.round)},.42)`;c.beginPath();c.moveTo(x0,surf);c.lineTo(x0+bw,surf);c.lineTo(x0+bw,bot-18);c.quadraticCurveTo(x0+bw,bot,x0+bw-18,bot);c.lineTo(x0+18,bot);c.quadraticCurveTo(x0,bot,x0,bot-18);c.closePath();c.fill();
  c.fillStyle=`rgb(${colour.map(Math.round)})`;c.fillRect(x0,surf-2,bw,4);
  // the ions: the share of red falls smoothly as the pH rises (compressed, or one colour would vanish at once)
  const red=1/(1+Math.pow(10,(v-7)*.3));
  ions.forEach(n=>{n.a+=(Math.random()-.5)*dt*6;n.x+=Math.cos(n.a)*n.s*dt;n.y+=Math.sin(n.a)*n.s*dt;if(n.x<0||n.x>1){n.a=Math.PI-n.a;n.x=clamp(n.x,0,1)}if(n.y<0||n.y>1){n.a=-n.a;n.y=clamp(n.y,0,1)}
   const X=x0+12+n.x*(bw-24),Y=surf+14+n.y*(bot-surf-28),h1=n.rank<red;c.fillStyle=h1?'#d9372b':'#2457c5';c.beginPath();c.arc(X,Y,6,0,7);c.fill();
   c.fillStyle='#fff';c.font='700 9px system-ui,sans-serif';c.textAlign='center';c.textBaseline='middle';c.fillText(h1?'+':'−',X,Y+.5)});
  // the glass
  c.strokeStyle=T.ink;c.lineWidth=3;c.lineJoin='round';c.beginPath();c.moveTo(x0-10,top-8);c.lineTo(x0,top);c.lineTo(x0,bot-18);c.quadraticCurveTo(x0,bot,x0+18,bot);c.lineTo(x0+bw-18,bot);c.quadraticCurveTo(x0+bw,bot,x0+bw,bot-18);c.lineTo(x0+bw,top);c.lineTo(x0+bw+10,top-8);c.stroke();
  c.lineWidth=1.5;for(let i=1;i<=4;i++){const Y=bot-(bot-surf)*i/5;c.beginPath();c.moveTo(x0+bw-18,Y);c.lineTo(x0+bw,Y);c.stroke()}
  // the dropper and its drops
  c.fillStyle=T.mut;c.fillRect(w/2-6,0,12,top*.45);c.beginPath();c.moveTo(w/2-6,top*.45);c.lineTo(w/2+6,top*.45);c.lineTo(w/2,top*.66);c.fill();
  if(drip&&(wait-=dt)<=0){wait=.09;kit.put(el,'ph',+sl.value+drip*.1);if(from===2.2&&drip>0&&Math.abs(+sl.value-7)<.45){saved=true;mis.check()}drops.push({y:0,x:drip*.3,col:drip<0?[217,55,43]:[36,87,197]});if(STEM.sound)STEM.sound.play('drip',90)}
  [[-1,'acid','#d9372b'],[1,'alkali','#2457c5']].forEach(([d,name,col])=>{const X=w/2+d*bw*.3,on=drip===d,Y=26;c.fillStyle=col;c.beginPath();c.ellipse(X,Y,on?8:11,on?15:13,0,0,7);c.fill();c.fillStyle=T.mut;c.fillRect(X-4,Y+12,8,top*.22);c.beginPath();c.moveTo(X-4,Y+12+top*.22);c.lineTo(X+4,Y+12+top*.22);c.lineTo(X,Y+20+top*.22);c.fill();
   c.fillStyle=T.ink;c.font='600 13px system-ui,sans-serif';c.textBaseline='middle';c.textAlign=d<0?'right':'left';c.fillText('+ '+name,X+d*30,Y);hand.at(name,X,Y,13)});
  drops.forEach(d=>{d.y+=dt*1.6;if(d.y>0){const Y=top*.66+d.y*(surf-top*.66);if(Y<surf){c.fillStyle=`rgb(${(d.col||want).map(Math.round)})`;c.beginPath();c.arc(w/2+d.x*bw,Y,5,0,7);c.fill()}}});drops=drops.filter(d=>d.y<1);
  c.textBaseline='alphabetic';hand.draw(c)}}}});
})();
