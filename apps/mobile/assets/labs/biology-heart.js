/* Biology: the heart, cut open. Four chambers with walls that really squeeze, four valves with flaps, and blood that waits
   at a closed valve. The strip below is one heartbeat: its electrical signal (ECG) and the pressure in the left ventricle.
   Take hold of the marker to move through the beat by hand. Times and pressures are typical for a resting adult. */
(()=>{
const {$,clamp,lerp,fit,slider,markTried,SIMS,T,kit}=STEM;
const PARTS={
 RA:['Right atrium','Receives blood low in oxygen from the body through the vena cava.'],
 RV:['Right ventricle','Pumps blood to the lungs through the pulmonary artery to pick up oxygen.'],
 LA:['Left atrium','Receives oxygen-rich blood from the lungs through the pulmonary veins.'],
 LV:['Left ventricle','The strongest chamber: pumps oxygen-rich blood to the whole body through the aorta. Its wall is the thickest.']
};
const PHASES=[['Atria fill','Both atria fill with blood. The valves between atria and ventricles are open, so most of the blood runs straight down into the ventricles.'],['Atria squeeze','The atria contract and push the last blood down into the ventricles. On the ECG this is the small P wave.'],['Ventricles squeeze','The ventricles contract. The tricuspid and mitral valves snap shut (the “lub” sound). Blood is pushed into the pulmonary artery and the aorta. On the ECG this starts at the tall spike.'],['Relax','The ventricles relax. The pulmonary and aortic valves close (the “dub” sound) so blood cannot flow back.']];
const ss=(a,b,x)=>{const u=clamp((x-a)/(b-a),0,1);return u*u*(3-2*u)};
// one beat, from 0 to 1: volume of a ventricle and an atrium (mL), pressure in the left ventricle (mmHg), the ECG, and how open the valves are
const vent=p=>p<.45?lerp(68,100,Math.sqrt(p/.45)):p<.6?lerp(100,120,ss(.45,.6,p)):p<.64?120:p<.85?lerp(120,50,ss(.64,.85,p)):p<.9?50:lerp(50,68,(p-.9)/.1);
const atri=p=>p<.45?lerp(56,46,p/.45):p<.6?lerp(46,24,ss(.45,.6,p)):p<.9?lerp(24,64,(p-.6)/.3):lerp(64,56,(p-.9)/.1);
const pres=p=>p<.45?6:p<.6?lerp(6,11,Math.sin((p-.45)/.15*Math.PI)):p<.64?lerp(6,80,(p-.6)/.04):p<.85?80+40*Math.sin((p-.64)/.21*2.45):p<.9?lerp(105,6,(p-.85)/.05):6;
const bump=(p,m,s,a)=>a*Math.exp(-(((p-m)/s)**2)),ecg=p=>bump(p,.47,.024,.13)+bump(p,.584,.008,-.12)+bump(p,.6,.0095,1)+bump(p,.618,.0095,-.24)+bump(p,.8,.036,.27);
const avOpen=p=>p>.6&&p<.9?0:p<=.6?1-ss(.58,.6,p):ss(.9,.93,p),slOpen=p=>ss(.64,.66,p)*(1-ss(.83,.85,p));
SIMS.push({id:'heart-detail',subject:'biology',title:'Inside the heart',level:'Grade 10–12',blurb:'Watch the four chambers, valves and blood flow through one heartbeat. Slow it down to see each step.',mount(el){
 el.innerHTML=`<div class="split"><div><div class="fig" style="aspect-ratio:1/1;max-height:640px"><canvas aria-label="Cross-section of the beating heart with blood flow, above a strip showing the ECG and the pressure of one beat"></canvas></div><div class="legend" style="margin-top:8px"><span><i style="background:#3d6fe6"></i>Blood low in oxygen</span><span><i style="background:#e5483a"></i>Blood rich in oxygen</span></div></div><div class="panel">
 <div class="stats"><div class="stat"><small>Blood pumped in one beat</small><b class="o-sv"></b></div><div class="stat"><small>Blood pumped in a minute</small><b class="o-co"></b></div><div class="stat"><small>Pressure, left ventricle</small><b class="o-p"></b></div></div>
 ${slider('bpm','Heart rate',30,150,1,60,' beats/min')}<label class="check"><input type="checkbox" class="slow"> Slow motion (one beat every 6 seconds)</label><label class="check"><input type="checkbox" class="lab" checked> Show labels</label><div class="row"><button type="button" class="btn ghost sm soundbtn" aria-label="Heart sounds" aria-pressed="${STEM.sound&&STEM.sound.on}">${STEM.sound&&STEM.sound.on?'🔊':'🔈'}</button><span class="note">Hear the valves close: lub, dub</span></div>
 <div class="out phase" aria-live="polite"></div><div class="out part"><p class="eq">Click a chamber</p><p>Remember: the diagram is drawn as if you are facing the person, so their left side is on your right.</p></div></div></div>`;
 const g=k=>+$('.'+k,el).value,cv=$('canvas',el);let ph=.1,phaseShown=-1,sel=null,geo=null,strip={x:0,w:1};
 const met=new Set();const mis=kit.missions(el,[{id:'four',title:'Open all four chambers and read what each one does',hint:'Click each chamber in the picture. Which wall is the thickest, and why?',check:()=>met.size===4},
  {id:'peak',title:'Hold the beat at the moment of highest pressure',hint:'Drag the marker on the strip along the red line. Look at which valves are open there.',check:()=>hand.held==='beat'&&pres(ph)>=117},
  {id:'ten',title:'Make the heart pump 10 litres in a minute',hint:'Blood in a minute = blood in one beat × beats per minute. This is what exercise does.',check:()=>sv()*g('bpm')>=10000}],'heart-detail');
 const sv=()=>70+Math.max(0,g('bpm')-60)*.25;
 $('.bpm',el).oninput=()=>{$('.bpmv',el).textContent=g('bpm')+' beats/min';markTried('heart-detail')};
 const cell=()=>{const f=Math.random();return{f,z:Math.floor(f*3),a:Math.random()*7,r:Math.sqrt(Math.random())}},cells=[Array.from({length:44},cell),Array.from({length:44},cell)];
 const hand=kit.grab(cv,{beat:{down(){markTried('heart-detail')},move(x){const p=clamp((x-strip.x)/strip.w,0,.999);flow(p-ph);step(p)}},'*'(x,y){if(!geo)return;for(const k of Object.keys(geo)){const q=geo[k];if(Math.hypot((x-q[0])/q[2],(y-q[1])/q[3])<1){sel=k;met.add(k);$('.part',el).innerHTML=`<p class="eq">${PARTS[k][0]}</p><p>${PARTS[k][1]}</p>`;markTried('heart-detail')}}}},'Drag through the beat');
 // blood waits in the atrium until its valve opens, then in the ventricle until the artery's valve opens (z: which of the three stages)
 const flow=d=>{if(d<=0||d>.6)return;const av=avOpen(ph)>.4?d/.7:0,sl=slOpen(ph)>.3?d/.2:0;cells.forEach(q=>q.forEach(b=>{const end=b.z===0?1/3-b.r*.07:b.z===1?2/3-b.r*.18:1;b.f=Math.min(end,b.f+(b.z===0?d*.45:b.z===1?av*.45:sl*.5+d*.08));
  if(b.f>=end){if(b.z===0&&av)b.z=1;else if(b.z===1&&sl)b.z=2;else if(b.z===2){b.z=0;b.f=0;b.a=Math.random()*7}}}))};
 const step=p=>{const o=ph;ph=p;const phase=p<.45||p>=.9?0:p<.6?1:p<.85?2:3;if(phase!==phaseShown){if(p>o&&STEM.sound&&(phase===2||phase===3))STEM.sound.play(phase===2?'thud':'pop');phaseShown=phase;$('.phase',el).innerHTML=`<p class="eq">${phase+1}. ${PHASES[phase][0]}</p><p>${PHASES[phase][1]}</p>`}};
 const at=(pts,f)=>{let s=clamp(f,0,1)*(pts.length-1),i=Math.min(pts.length-2,Math.floor(s));s-=i;return[lerp(pts[i][0],pts[i+1][0],s),lerp(pts[i][1],pts[i+1][1],s)]};
 // each path has seven stops: vein, vein, atrium | valve, ventricle | outflow, artery, artery (thirds end at the valves)
 const BLUE=[[104,18],[118,70],[140,142],[146,184],[166,232],[190,204],[196,146],[194,84],[128,52],[60,44]],RED=[[414,122],[366,128],[300,136],[290,176],[288,236],[264,204],[250,152],[246,88],[284,40],[366,64]];
 return{frame(dt){if(hand.held!=='beat'){const d=Math.min(dt,.1)/($('.slow',el).checked?6:60/g('bpm'));flow(d);step((ph+d)%1)}
  const {c,w,h}=fit(cv);c.clearRect(0,0,w,h);const H=h*.76,S=Math.min(w/440,H/352),ox=(w-440*S)/2+6*S,oy=(H-352*S)/2+4*S,X=x=>ox+x*S,Y=y=>oy+y*S;
  const V=vent(ph),A=atri(ph),k=.955+.045*(V-50)/70;c.lineCap='round';c.lineJoin='round';
  // a closed curve from a list of points, scaled round its own middle
  const shape=(p,m,s,sy=s)=>{const Q=p.map(q=>[X(m[0]+(q[0]-m[0])*s),Y(m[1]+(q[1]-m[1])*sy)]);c.beginPath();c.moveTo(...Q[0]);for(let i=1;i+2<Q.length+1;i+=3)c.bezierCurveTo(...Q[i],...Q[i+1],...(Q[i+2]||Q[0]));c.closePath()};
  const tube=(pts,col,wid,edge)=>{[[edge,wid+5],[col,wid]].forEach(([st,wd])=>{c.strokeStyle=st;c.lineWidth=wd*S;c.lineCap='butt';c.beginPath();c.moveTo(X(pts[0][0]),Y(pts[0][1]));for(let i=1;i+2<pts.length+1;i+=3)c.bezierCurveTo(X(pts[i][0]),Y(pts[i][1]),X(pts[i+1][0]),Y(pts[i+1][1]),X(pts[i+2][0]),Y(pts[i+2][1]));c.stroke()});c.lineCap='round'};
  const wide=1+.07*slOpen(ph),bl=['#7f9be0','#4c68b4'],rd=['#ee7d75','#a92431'];
  // the vessels behind the heart
  tube([[104,6],[104,50],[112,80],[126,124]],bl[0],27,bl[1]);tube([[92,352],[92,300],[100,220],[116,168]],bl[0],27,bl[1]);
  tube([[424,112],[390,116],[360,122],[318,128]],rd[0],15,rd[1]);tube([[424,146],[390,146],[360,146],[318,142]],rd[0],15,rd[1]);
  tube([[198,120],[200,78],[250,72],[322,74]],bl[0],18*wide,bl[1]);
  tube([[250,170],[246,110],[232,70],[262,44],[300,20],[356,38],[366,92]],rd[0],29*wide,rd[1]);[[262,34,254,2],[290,26,292,0],[320,28,334,2]].forEach(([a,b,x,y])=>tube([[a,b],[a,b-8],[x,y+10],[x,y]],rd[0],9,rd[1]));
  tube([[196,164],[196,120],[200,86],[168,66],[130,48],[90,46],[48,44]],bl[0],26*wide,bl[1]);
  // the muscle
  const mid=[222,214];shape([[118,104],[70,116],[66,192],[92,240],[122,292],[204,334],[268,340],[336,328],[372,262],[364,194],[360,142],[338,102],[300,98],[258,92],[168,90],[118,104]],mid,k);
  const M=c.createLinearGradient(X(90),Y(100),X(350),Y(330));M.addColorStop(0,'#c65a4e');M.addColorStop(1,'#8d2a2a');c.fillStyle=M;c.fill();c.strokeStyle='#5e1a1d';c.lineWidth=2.5*S;c.stroke();
  c.strokeStyle='rgba(255,214,190,.22)';c.lineWidth=1.6*S;[[330,190,352,262,284,322],[314,196,338,258,276,314],[100,216,118,272,196,314]].forEach(q=>{c.beginPath();c.moveTo(X(q[0]),Y(q[1]));c.quadraticCurveTo(X(q[2]),Y(q[3]),X(q[4]),Y(q[5]));c.stroke()});
  // the chambers: smaller when they squeeze, so the wall looks thicker
  const va=Math.sqrt(V/120),aa=Math.sqrt(A/64),ch={
   RA:[[[110,112],[152,96],[180,120],[172,154],[170,176],[146,186],[124,182],[92,170],[88,126],[110,112]],[134,142],lerp(.62,1,aa),'#a9bdf0'],
   LA:[[[262,112],[300,98],[340,110],[340,138],[338,164],[306,176],[280,172],[254,162],[248,126],[262,112]],[296,138],lerp(.62,1,aa),'#f7aea6'],
   RV:[[[112,196],[104,240],[152,288],[224,304],[212,262],[210,220],[212,166],[204,158],[190,158],[182,166],[172,188],[140,194],[112,196]],[172,216],lerp(.42,1,va),'#a9bdf0'],
   LV:[[[240,168],[250,164],[262,166],[266,176],[290,178],[312,182],[322,190],[330,238],[306,284],[272,308],[250,270],[250,222],[240,168]],[284,222],lerp(.42,1,va),'#f7aea6']};
  geo={};Object.entries(ch).forEach(([n,[p,m,s,col]])=>{shape(p,m,s,lerp(1,s,.7));c.fillStyle=col;c.fill();c.strokeStyle=sel===n?'#ffc533':'#6d2023';c.lineWidth=(sel===n?4:1.8)*S;c.stroke();geo[n]=[X(m[0]),Y(m[1]),(n[1]==='A'?44:n==='RV'?52:40)*S,(n[1]==='A'?40:66)*S]});
  // openings from ventricle to artery
  [[196,152,'#a9bdf0',19],[250,158,'#f7aea6',20]].forEach(([x,y,col,wd])=>{c.strokeStyle=col;c.lineWidth=wd*S;c.lineCap='butt';c.beginPath();c.moveTo(X(x),Y(y+22));c.lineTo(X(x),Y(y-14));c.stroke()});c.lineCap='round';
  [[146,186,'#a9bdf0',40],[290,176,'#f7aea6',38]].forEach(([x,y,col,wd])=>{c.strokeStyle=col;c.lineWidth=wd*S;c.lineCap='butt';c.beginPath();c.moveTo(X(x),Y(y-9));c.lineTo(X(x),Y(y+12));c.stroke()});c.lineCap='round';
  // the blood
  [[BLUE,'#2f55b8'],[RED,'#c01f2c']].forEach(([path,col],j)=>{c.fillStyle=col;cells[j].forEach(b=>{const p=at(path,b.f),room=b.f>.2&&b.f<1/3?16*aa:b.f>.42&&b.f<2/3?(20*va):7;c.beginPath();c.arc(X(p[0]+Math.cos(b.a)*b.r*room),Y(p[1]+Math.sin(b.a)*b.r*room*(b.f>.42&&b.f<2/3?1.5:1)),3.5*S,0,7);c.fill()})});
  // the valves: two flaps each, hinged at the sides
  const flap=(x1,x2,y,o,up,len)=>{const m=(x1+x2)/2,d=up?-1:1;c.strokeStyle='#fff6e6';c.lineWidth=4.6*S;[[x1,1],[x2,-1]].forEach(([x,s])=>{const tx=lerp(m,x+s*4,o),ty=lerp(y+d*5,y+d*len,o);c.beginPath();c.moveTo(X(x),Y(y));c.quadraticCurveTo(X(lerp(x,tx,.5)),Y(lerp(y,ty,.5)+(1-o)*d*4),X(tx),Y(ty));c.stroke()})};
  const ao=avOpen(ph),so=slOpen(ph);flap(125,167,182,ao,false,24);flap(270,310,174,ao,false,24);flap(186,206,148,so,true,14);flap(240,260,154,so,true,14);
  if($('.lab',el).checked){const fs=Math.max(11.5,12.5*S);c.textBaseline='middle';const tag=(n,x,y,al,big)=>{c.font=`${big?600:500} ${fs}px system-ui,sans-serif`;const tw=c.measureText(n).width,L=clamp(al==='r'?X(x)-tw:al==='l'?X(x):X(x)-tw/2,4,w-tw-4);c.fillStyle=T.bg;c.globalAlpha=.86;c.fillRect(L-4,Y(y)-fs*.72,tw+8,fs*1.44);c.globalAlpha=1;c.fillStyle=T.ink;c.textAlign='left';c.fillText(n,L,Y(y))};
   tag('Right atrium',62,146,'c',1);tag('Left atrium',392,172,'c',1);tag('Right ventricle',74,262,'c',1);tag('Left ventricle',384,250,'c',1);
   tag('From the body',58,86,'c');tag('To the lungs',42,22,'l');tag('From the lungs',398,94,'c');tag('Aorta: to the body',398,30,'c')}
  // the strip: ECG and pressure through one beat
  const x0=14,x1=w-14,y0=H+20,y1=h-10;strip={x:x0,w:x1-x0};const XX=p=>x0+p*strip.w,E=v=>y1-10-(v+.24)/1.24*(y1-y0-14),Pp=v=>y1-4-v/125*(y1-y0-8);
  c.fillStyle=T.bg;c.fillRect(0,H+2,w,h-H);c.strokeStyle=T.mut;c.globalAlpha=.3;c.lineWidth=1;c.beginPath();c.moveTo(0,H+2);c.lineTo(w,H+2);[.45,.6,.85,.9].forEach(p=>{c.moveTo(XX(p),y0);c.lineTo(XX(p),y1)});c.stroke();c.globalAlpha=1;
  const curve=(fn,map,col,wd)=>{c.strokeStyle=col;c.lineWidth=wd;c.beginPath();for(let i=0;i<=400;i++){const p=i/400;i?c.lineTo(XX(p),map(fn(p))):c.moveTo(XX(p),map(fn(p)))}c.stroke()};curve(pres,Pp,'#d1402f',2);curve(ecg,E,T.ink,2.2);
  c.font='600 12px system-ui,sans-serif';c.textBaseline='middle';c.textAlign='left';c.fillStyle=T.ink;c.fillText('ECG',x0+2,H+13);c.fillStyle='#d1402f';c.fillText('Pressure in the left ventricle',x0+38,H+13);
  c.strokeStyle='#1f5fd0';c.lineWidth=2;c.beginPath();c.moveTo(XX(ph),y0);c.lineTo(XX(ph),y1);c.stroke();c.fillStyle='#1f5fd0';c.beginPath();c.arc(XX(ph),(y0+y1)/2,8,0,7);c.fill();hand.at('beat',XX(ph),(y0+y1)/2,9,false,[strip.x,y0,strip.x+strip.w,y1]);hand.draw(c);
  $('.o-sv',el).textContent=Math.round(sv())+' mL';$('.o-co',el).textContent=(sv()*g('bpm')/1000).toFixed(1)+' L';$('.o-p',el).textContent=Math.round(pres(ph))+' mmHg';mis.check();
 }}}});
})();
