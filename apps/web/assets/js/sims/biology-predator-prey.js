/* Biology: Predator–Prey — one simulation. Copy this file to make a new one. */
(()=>{
const {$,clamp,lerp,fit,slider,markTried,SIMS,T,kit}=STEM;
const beast=(c,x,y,k,d,q,body,line)=>{c.save();c.translate(x,y);c.scale(d*k,k);c.strokeStyle=line;c.fillStyle=body;c.lineWidth=2.2;c.beginPath();[-8,-4,5,9].forEach((X,i)=>{c.moveTo(X,0);c.lineTo(X+(i%2?q:-q),10)});c.stroke()};
const antelope=(c,x,y,k,d,q)=>{beast(c,x,y,k,d,q,'#c98a3c','#7d5019');c.beginPath();c.ellipse(0,-2,11,5.5,0,0,7);c.fill();c.beginPath();c.moveTo(6,-4);c.lineTo(12,-15);c.lineTo(16,-13);c.lineTo(11,0);c.fill();c.beginPath();c.ellipse(15.5,-14,4.2,2.6,.35,0,7);c.fill();c.lineWidth=1.6;c.beginPath();c.moveTo(12,-16);c.quadraticCurveTo(8,-21,11,-27);c.moveTo(14.5,-16);c.quadraticCurveTo(11.5,-21,15,-27);c.stroke();c.restore()};
const lion=(c,x,y,k,d,q)=>{beast(c,x,y,k,d,q,'#e3a848','#8a4a16');c.beginPath();c.moveTo(-12,-4);c.quadraticCurveTo(-21,-6,-20,-15);c.stroke();c.beginPath();c.ellipse(0,-3,13,6.5,0,0,7);c.fill();c.fillStyle='#8a4a16';c.beginPath();c.arc(14,-8,8,0,7);c.arc(-20,-16,2.8,0,7);c.fill();c.fillStyle='#e3a848';c.beginPath();c.arc(16,-8,4.8,0,7);c.fill();c.restore()};
SIMS.push({id:'predator-prey',subject:'biology',title:'Predators and prey',level:'Grade 10–11',blurb:'Antelope eat grass and lions eat antelope. Change the rates and watch both populations rise and fall in cycles.',mount(el){
 el.innerHTML=`<div class="split"><div><div class="fig"><canvas aria-label="Antelope and lions on the savanna, above a graph of both populations"></canvas></div><div class="legend" style="margin-top:8px"><span><i style="background:#e9a400"></i>Antelope (prey)</span><span><i style="background:#e5483a"></i>Lions (predators)</span></div></div><div class="panel">
 ${slider('a','Antelope birth rate',.2,2,.05,1)}${slider('b','How often lions catch antelope',.02,.2,.01,.1)}${slider('cc','Lion death rate',.2,2,.05,1.5)}${slider('d','Food turned into new lions',.02,.2,.005,.075)}
 <div class="stats"><div class="stat"><small>Antelope</small><b class="x"></b></div><div class="stat"><small>Lions</small><b class="y"></b></div></div>
 <div class="row"><button type="button" class="btn y ax">+ 5 antelope</button><button type="button" class="btn y ay">+ 2 lions</button></div>
 <div class="row"><button class="btn pz">Pause</button><button class="btn ghost rs">Restart</button></div>
 <p class="note">Tap the grass to let five more antelope in. Notice that the lion peak always comes after the antelope peak. Why?</p></div></div>`;
 let x=40,y=9,t=0,hist=[],run=true,acc=0,peaks=0,since=0,prev=9,rising=false;const g=k=>+$('.'+k,el).value;
 const flat=j=>{const q=hist.slice(-250).map(p=>p[j]);return Math.max(...q)<Math.min(...q)*1.3};
 const mis=kit.missions(el,[{id:'peaks',title:'Watch three lion peaks and see what the antelope did just before each one',hint:'More antelope means more food, so more lions a little later. Then the lions eat the antelope down.',check:()=>peaks>=3},
  {id:'hundred',title:'Get more than 100 antelope at once',hint:'Change one rate at a time, or let more antelope in. What happens to the lions next?',check:()=>x>100},
  {id:'steady',title:'Find rates that keep both populations almost steady',hint:'They hold still when antelope = lion death ÷ food for new lions, and lions = antelope birth ÷ catching. Press Restart (40 antelope, 9 lions) after you set the rates.',check:()=>since>=250&&x>5&&y>2&&flat(0)&&flat(1)}],'predator-prey');
 el.querySelectorAll('input').forEach(i=>i.oninput=()=>{since=0;$('.'+i.className+'v',el).textContent=i.value;markTried('predator-prey')});
 const restart=()=>{peaks=0;since=0;prev=9;rising=false;x=40;y=9;t=0;hist=[]};$('.rs',el).onclick=restart;$('.pz',el).onclick=e=>{run=!run;e.target.textContent=run?'Pause':'Play'};
 // the savanna: the animals you see are the numbers, up to 60 antelope and 20 lions
 const herd=[[],[]],born=(j,at)=>({x:at?at[0]+(Math.random()-.5)*.08:Math.random(),y:at?at[1]+(Math.random()-.5)*.16:Math.random(),d:Math.random()<.5?-1:1,a:Math.random()*7,s:0});
 const add=(j,n,at)=>{if(j){y+=n;prev=y;rising=false}else x+=n;for(let i=0;i<n;i++)herd[j].push(born(j,at));markTried('predator-prey')};
 $('.ax',el).onclick=()=>add(0,5);$('.ay',el).onclick=()=>add(1,2);
 const hand=kit.grab($('canvas',el),{'*'(px,py){const cv=$('canvas',el),H=cv.clientHeight*.46;if(py<H)add(0,5,[px/cv.clientWidth,clamp((py/H-.36)/.58,0,1)])}},'Tap the grass');
 const roam=(dt,w,H)=>{[[x,60],[y,20]].forEach(([n,cap],j)=>{const want=Math.min(cap,Math.round(n)),q=herd[j];while(q.length<want)q.push(born(j));while(q.length>want){let out=0;if(!j&&herd[1].length)q.forEach((p,i)=>{const near=a=>Math.min(...herd[1].map(l=>Math.hypot(l.x-a.x,l.y-a.y)));if(near(p)<near(q[out]))out=i});q.splice(out,1)}});
  if(run)[0,1].forEach(j=>herd[j].forEach(p=>{let v=j?.05:.035;const foe=herd[1-j].reduce((b,o)=>{const d=Math.hypot(o.x-p.x,o.y-p.y);return d<b[1]?[o,d]:b},[null,j?.5:.14])[0];
   if(foe){const to=Math.atan2(foe.y-p.y,foe.x-p.x)+(j?0:Math.PI);p.a+=Math.atan2(Math.sin(to-p.a),Math.cos(to-p.a))*Math.min(1,dt*3);v=j?.085:.11}else p.a+=(Math.random()-.5)*dt*5;
   p.x+=Math.cos(p.a)*v*dt;p.y+=Math.sin(p.a)*v*dt*1.5;if(p.x<.02||p.x>.98){p.a=Math.PI-p.a;p.x=clamp(p.x,.02,.98)}if(p.y<0||p.y>1){p.a=-p.a;p.y=clamp(p.y,0,1)}if(Math.abs(Math.cos(p.a))>.2)p.d=Math.cos(p.a)<0?-1:1;p.s+=dt*v*160}))};
 const f=(x,y)=>[g('a')*x-g('b')*x*y,g('d')*x*y-g('cc')*y];
 return{frame(dt){if(run){const H=.005;for(let k=0;k<Math.round(dt*1.2/H);k++){const k1=f(x,y),k2=f(x+H/2*k1[0],y+H/2*k1[1]),k3=f(x+H/2*k2[0],y+H/2*k2[1]),k4=f(x+H*k3[0],y+H*k3[1]);x=Math.max(.01,x+H/6*(k1[0]+2*k2[0]+2*k3[0]+k4[0]));y=Math.max(.01,y+H/6*(k1[1]+2*k2[1]+2*k3[1]+k4[1]));t+=H;acc+=H;if(acc>.04){acc=0;hist.push([x,y]);since++;if(y<prev&&rising)peaks++;rising=y>prev;prev=y;if(hist.length>700)hist.shift()}}}
  $('.x',el).textContent=Math.round(x);$('.y',el).textContent=Math.round(y);mis.check();
  const cv=$('canvas',el),{c,w,h}=fit(cv);c.clearRect(0,0,w,h);const H=h*.46;roam(Math.min(dt,.05),w,H);
  const sky=c.createLinearGradient(0,0,0,H*.3);sky.addColorStop(0,'#f7d9a0');sky.addColorStop(1,'#fdf1d6');c.fillStyle=sky;c.fillRect(0,0,w,H*.32);c.fillStyle='#f3b63f';c.beginPath();c.arc(w*.84,H*.2,15,0,7);c.fill();
  const land=c.createLinearGradient(0,H*.3,0,H);land.addColorStop(0,'#d9c77a');land.addColorStop(1,'#a9b35a');c.fillStyle=land;c.fillRect(0,H*.3,w,H*.7);
  [.12,.55,.93].forEach((q,i)=>{const X=w*q,Y=H*.33,k=.8+i*.12;c.strokeStyle='#6b4a22';c.lineWidth=4*k;c.beginPath();c.moveTo(X,Y);c.lineTo(X,Y-24*k);c.stroke();c.fillStyle='#5d7a35';c.beginPath();c.ellipse(X,Y-28*k,30*k,8*k,0,0,7);c.fill()});
  herd[0].map(p=>[p,0]).concat(herd[1].map(p=>[p,1])).sort((a,b)=>a[0].y-b[0].y).forEach(([p,j])=>(j?lion:antelope)(c,p.x*w,H*(.42+p.y*.5),.62+p.y*.38,p.d,run?Math.sin(p.s)*4:2));
  const L=40,B=h-26,G0=H+16,mx=Math.max(20,...hist.map(p=>Math.max(p[0],p[1])))*1.1;
  c.strokeStyle=T.ink;c.globalAlpha=.15;c.lineWidth=1;for(let k=0;k<=4;k++){const yy=B-(B-G0)*k/4;c.beginPath();c.moveTo(L,yy);c.lineTo(w-10,yy);c.stroke()}c.globalAlpha=1;
  c.fillStyle=T.mut;c.font='12px system-ui,sans-serif';c.textAlign='right';for(let k=0;k<=4;k++)c.fillText(Math.round(mx*k/4),L-6,B-(B-G0)*k/4+4);c.textAlign='center';c.fillText('time →',w/2,h-6);
  const sx=(w-L-10)/700;[[0,'#e9a400'],[1,'#e5483a']].forEach(([j,col])=>{c.strokeStyle=col;c.lineWidth=3;c.beginPath();hist.forEach((p,i)=>{const X=L+i*sx,Y=B-(B-G0)*p[j]/mx;i?c.lineTo(X,Y):c.moveTo(X,Y)});c.stroke()});hand.draw(c,w*.4,H*.62)}}}});
})();
