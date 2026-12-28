/* Physics: pendulum and energy — period, kinetic and potential energy, damping. */
(()=>{
const {$,fit,slider,markTried,SIMS,T,kit}=STEM;
// each world: g, its sky from top to horizon, and the ink that reads on it
const PLANETS=[['Earth',9.8,'#bfe0fb','#eef7ec','#14233a'],['Moon',1.6,'#060a16','#262d40','#eef2fa'],['Mars',3.7,'#edc7a3','#d8966b','#35140a'],['Jupiter',24.8,'#efe0c8','#d0aa7e','#2e1d0c']];
const hills=(c,w,h,near,far)=>[[far,.9,20,.011],[near,.96,12,.017]].forEach(([col,y,k,f])=>{c.fillStyle=col;c.beginPath();c.moveTo(0,h);for(let x=0;x<=w+8;x+=8)c.lineTo(x,h*y-Math.sin(x*f+y*40)*k);c.lineTo(w,h);c.fill()});
const scene=(c,w,h,[n,,top,low])=>{const q=c.createLinearGradient(0,0,0,h);q.addColorStop(0,top);q.addColorStop(1,low);c.fillStyle=q;c.fillRect(0,0,w,h);const ball=(x,y,r,col)=>{c.fillStyle=col;c.beginPath();c.arc(x,y,r,0,7);c.fill()};
 if(n==='Earth'){ball(w*.09,h*.17,18,'#ffd75e');hills(c,w,h,'#8fbe86','#b3d6a8')}
 if(n==='Moon'){for(let i=0;i<70;i++)ball((i*97%101)/101*w,(i*57%89)/89*h*.8,i%9?.8:1.5,'rgba(255,255,255,.8)');ball(w*.1,h*.2,17,'#3f7fd6');ball(w*.1-5,h*.2-4,7,'#7fc08a');hills(c,w,h,'#6a7184','#4a5060')}
 if(n==='Mars'){ball(w*.09,h*.17,10,'#fff4e0');hills(c,w,h,'#c4784d','#cf8b61')}
 if(n==='Jupiter'){for(let i=0;i<8;i++){c.fillStyle=i%2?'rgba(170,110,60,.22)':'rgba(255,246,228,.4)';c.fillRect(0,h*i/8,w,h/8)}c.fillStyle='rgba(178,84,48,.55)';c.beginPath();c.ellipse(w*.16,h*.68,34,17,0,0,7);c.fill()}};
SIMS.push({id:'pendulum-energy',subject:'physics',title:'Pendulum and energy',level:'Grade 10–12',blurb:'Watch energy change between kinetic and potential as a pendulum swings. What changes the time of one swing?',mount(el){
 el.innerHTML=`<div class="split"><div class="fig"><canvas aria-label="Swinging pendulum with energy bars"></canvas></div><div class="panel">
 ${slider('len','String length',0.2,3,0.1,1,' m')}${slider('amp','Release angle',5,80,1,30,'°')}${slider('mass','Mass of the bob',0.1,5,0.1,1,' kg')}
 <label><b>Planet</b><select class="pl">${PLANETS.map(([n,g])=>`<option value="${g}">${n} (g = ${g} m/s²)</option>`).join('')}</select></label>
 <label class="check"><input type="checkbox" class="damp"> Air resistance (the swing slowly dies away)</label>
 <div class="row"><button class="btn y rel">Release</button></div>
 <div class="stats"><div class="stat"><small>Measured period</small><b class="pm">–</b></div><div class="stat"><small>Formula T = 2π√(L/g)</small><b class="pf">–</b></div></div>
 <p class="note">Try: does a heavier bob swing faster? Does a longer string? Change one thing at a time.</p></div></div>`;
 const g=k=>+$('.'+k,el).value,G=()=>+$('.pl',el).value;let th=0,om=0,lastCross=null,period=null,t=0,prevSign=0,side=1,hold=false,runs=[],geo={px:0,py:0},tail=[];
 const pair=f=>runs.some((a,i)=>runs.some((b,j)=>j>i&&f(a,b))),same=(a,b,...k)=>k.every(q=>a[q]===b[q]);
 const mis=kit.missions(el,[{id:'mass',title:'Test whether a heavier bob swings faster',hint:'Measure the period with two masses at least 1 kg apart. Keep the string, the angle and the planet the same.',check:()=>pair((a,b)=>same(a,b,'len','amp','G','damp')&&Math.abs(a.mass-b.mass)>=1)},
  {id:'three',title:'Build a pendulum that takes 3 seconds for one swing on Earth',hint:'Use T = 2π√(L/g) to find the length, then measure it.',check:()=>runs.some(r=>r.G===9.8&&!r.damp&&Math.abs(r.T-3)<=.06)},
  {id:'worlds',title:'Measure the same pendulum on three worlds',hint:'Keep the length and the angle the same and change only the planet.',check:()=>runs.some(a=>new Set(runs.filter(b=>same(a,b,'len','amp')).map(b=>b.G)).size>=3)}],'pendulum-energy');
 const release=()=>{th=side*g('amp')*Math.PI/180;om=0;t=0;lastCross=null;period=null;prevSign=0;$('.pm',el).textContent='measuring…';markTried('pendulum-energy')};
 const upd=()=>{$('.lenv',el).textContent=g('len')+' m';$('.ampv',el).textContent=g('amp')+'°';$('.massv',el).textContent=g('mass')+' kg';$('.pf',el).textContent=(2*Math.PI*Math.sqrt(g('len')/G())).toFixed(2)+' s'};
 el.querySelectorAll('input[type=range]').forEach(i=>i.oninput=()=>{upd();release()});$('.pl',el).onchange=()=>{upd();release()};$('.rel',el).onclick=release;upd();release();
 // take the bob, pull it aside and let go
 const hand=kit.grab($('canvas',el),{bob:{down(){hold=true;tail=[]},move(x,y){const a=Math.atan2(x-geo.px,Math.max(3,y-geo.py))*180/Math.PI;side=a<0?-1:1;kit.put(el,'amp',Math.max(5,Math.min(80,Math.abs(a))));th=side*g('amp')*Math.PI/180;om=0},up(){hold=false;release();if(STEM.sound)STEM.sound.play('whoosh')}}});
 const acc=(a,w)=>-(G()/g('len'))*Math.sin(a)-($('.damp',el).checked?0.25:0)*w;
 return{frame(dt){const steps=8,hh=dt/steps;if(!hold)for(let i=0;i<steps;i++){const k1a=om,k1w=acc(th,om),k2a=om+hh/2*k1w,k2w=acc(th+hh/2*k1a,om+hh/2*k1w),k3a=om+hh/2*k2w,k3w=acc(th+hh/2*k2a,om+hh/2*k2w),k4a=om+hh*k3w,k4w=acc(th+hh*k3a,om+hh*k3w);
   th+=hh/6*(k1a+2*k2a+2*k3a+k4a);om+=hh/6*(k1w+2*k2w+2*k3w+k4w);t+=hh;const s=Math.sign(th);if(prevSign<0&&s>0){if(lastCross!=null){period=t-lastCross;$('.pm',el).textContent=period.toFixed(2)+' s';runs.push({len:g('len'),amp:g('amp'),mass:g('mass'),G:G(),damp:$('.damp',el).checked,T:period});if(runs.length>40)runs.shift();mis.check()}lastCross=t}if(s)prevSign=s}
  const cv=$('canvas',el),{c,w,h}=fit(cv),L=g('len'),m=g('mass'),Gv=G(),P=PLANETS.find(p=>p[1]===Gv)||PLANETS[0],ink=P[4];scene(c,w,h,P);
  const bw=Math.min(150,w*.3),px=(w-bw)/2,py=24,len=(h-70)*(.45+.55*Math.sqrt((L-.2)/2.8)),bx=px+Math.sin(th)*len,by=py+Math.cos(th)*len;geo={px,py};
  c.strokeStyle=ink;c.lineWidth=4;c.beginPath();c.moveTo(px-50,py);c.lineTo(px+50,py);c.stroke();
  c.setLineDash([3,4]);c.lineWidth=1;c.beginPath();c.moveTo(px,py);c.lineTo(px,py+len+20);c.stroke();c.setLineDash([]);
  const lowest=py+len;c.strokeStyle=ink;c.beginPath();c.moveTo(px-40,lowest+18);c.lineTo(px+40,lowest+18);c.stroke();
  if(dt)tail.push([bx,by]);if(tail.length>16)tail.shift();tail.forEach(([x,y],i)=>{c.fillStyle=`rgba(233,164,0,${i/70})`;c.beginPath();c.arc(x,y,6+i/3,0,7);c.fill()});
  c.strokeStyle=ink;c.lineWidth=2;c.beginPath();c.moveTo(px,py);c.lineTo(bx,by);c.stroke();
  const r=8+Math.cbrt(m)*7,gr=c.createRadialGradient(bx-r/3,by-r/3,2,bx,by,r);gr.addColorStop(0,'#ffd36b');gr.addColorStop(1,'#c98a00');c.fillStyle=gr;c.beginPath();c.arc(bx,by,r,0,7);c.fill();hand.at('bob',bx,by,r);
  // energy bars
  const hgt=L*(1-Math.cos(th)),PE=m*Gv*hgt,KE=.5*m*(om*L)**2,TOT=m*Gv*L*(1-Math.cos(g('amp')*Math.PI/180))||1;
  const bars=[['KE',KE,'#e5483a'],['PE',PE,'#3d6fe6'],['Total',KE+PE,'#2c9a59']],x0=w-bw-10,bh=h-80;
  c.fillStyle='rgba(255,255,255,.86)';c.beginPath();c.roundRect(x0-4,6,bw+8,h-14,10);c.fill();
  c.font='12px system-ui,sans-serif';c.textAlign='center';
  bars.forEach(([n,v,col],i)=>{const x=x0+i*(bw/3)+6,bwid=bw/3-12,H=Math.min(1,v/TOT)*bh;c.fillStyle='#e4e9f2';c.fillRect(x,30,bwid,bh);c.fillStyle=col;c.fillRect(x,30+bh-H,bwid,H);c.fillStyle='#14233a';c.fillText(n,x+bwid/2,h-34);c.fillText(v.toFixed(2)+' J',x+bwid/2,h-18)});
  c.textAlign='left';c.fillStyle='#4a5872';c.fillText('Energy',x0+6,22);c.fillStyle=ink;c.fillText(P[0]+', g = '+Gv+' m/s²',12,h-12);hand.draw(c)
 }}}});
})();
