/* Electricity: Ohm'S Law Graph — one simulation. Copy this file to make a new one. */
(()=>{
const {$,clamp,lerp,fit,slider,markTried,SIMS,T,kit}=STEM;
SIMS.push({id:'ohms-law',subject:'physics',title:'Ohm’s law lab',level:'Grade 9',blurb:'Take readings like a real experiment and plot current against voltage to find resistance.',mount(el){
 el.innerHTML=`<div class="split"><div><div class="fig small"><canvas class="cir" aria-label="The circuit: battery, ammeter and resistor, with charge moving round"></canvas></div><div class="fig"><canvas class="gr" aria-label="Current against voltage graph"></canvas></div></div><div class="panel">
 ${slider('r','Mystery resistor',2,40,1,12,' Ω')}${slider('v','Voltage',0,12,.5,4,' V')}
 <div class="stats"><div class="stat"><small>Ammeter reading</small><b class="i"></b></div><div class="stat"><small>Points taken</small><b class="n">0</b></div></div>
 <div class="row"><button class="btn rec">Record reading</button><button class="btn ghost clr">Clear</button><button class="btn ghost hide">Mystery resistor</button></div>
 <form class="row guess" hidden><label><b>Your answer (Ω)</b><input type="number" class="ans" min="1" max="60" step="0.1" required></label><button class="btn">Check</button><span class="note said" aria-live="polite"></span></form>
 <div class="out res" aria-live="polite"><p>Record at least 3 readings at different voltages.</p></div></div></div>`;
 let pts=[],hidden=false,found=false,go=0,geo=null;const hand=kit.grab($('.gr',el),{point:{move(x){if(geo)kit.put(el,'v',(x-geo.L)/geo.Wd*12)}}});const R=()=>+$('.r',el).value,V=()=>+$('.v',el).value;
 const upd=()=>{$('.rv',el).textContent=hidden?'?':R()+' Ω';$('.vv',el).textContent=V()+' V';$('.i',el).textContent=(V()/R()).toFixed(3)+' A';$('.n',el).textContent=pts.length;
  if(pts.length>=3){const sxy=pts.reduce((s,p)=>s+p[0]*p[1],0),sxx=pts.reduce((s,p)=>s+p[0]*p[0],0);const m=sxy/sxx;$('.res',el).innerHTML=`<p class="eq">Gradient = ${m.toFixed(3)} A/V</p><p>Resistance = 1 ÷ gradient${hidden?'. Work it out and type your answer':` = <b>${(1/m).toFixed(1)} Ω</b>`}. A straight line through zero means current is proportional to voltage: that is Ohm’s law.</p>`}else $('.res',el).innerHTML='<p>Record at least 3 readings at different voltages.</p>'};
 el.querySelectorAll('input[type=range]').forEach(i=>i.oninput=()=>{if(i.classList.contains('r'))pts=[];upd()});
 const mis=kit.missions(el,[{id:'five',title:'Take readings at five different voltages',hint:'Change the voltage, then press Record reading. Spread the points from low to high.',check:()=>new Set(pts.map(p=>p[0])).size>=5},
  {id:'three',title:'Make a current of 3 A',hint:'I = V ÷ R. Which voltage and resistance give 3?',check:()=>Math.abs(V()/R()-3)<.05},
  {id:'mystery',title:'Find the mystery resistor to within 5%',hint:'Press Mystery resistor, record at least 3 readings, then use the gradient of your graph.',check:()=>found}],'ohms-law');
 $('.rec',el).onclick=()=>{const noise=1+(Math.random()-.5)*.04;pts.push([V(),V()/R()*noise]);markTried('ohms-law');upd();mis.check()};
 $('.clr',el).onclick=()=>{pts=[];upd()};$('.hide',el).onclick=e=>{hidden=!hidden;e.target.textContent=hidden?'Show the resistor':'Mystery resistor';if(hidden){$('.r',el).value=3+Math.floor(Math.random()*37);pts=[];$('.said',el).textContent='';$('.ans',el).value=''}$('.r',el).closest('label').hidden=hidden;$('.guess',el).hidden=!hidden;upd()};
 $('.guess',el).onsubmit=e=>{e.preventDefault();const a=+$('.ans',el).value,ok=Math.abs(a-R())<=R()*.05;$('.said',el).textContent=pts.length<3?'Record at least 3 readings first.':ok?`Right: it is ${R()} Ω.`:'Not yet. Take more readings, spread out, and use 1 ÷ gradient.';if(ok&&pts.length>=3){found=true;mis.check()}};upd();
 const circuit=dt=>{const {c,w,h}=fit($('.cir',el)),v=V(),i=v/R(),L=34,Rr=w-34,Tp=30,Bt=h-26;c.clearRect(0,0,w,h);c.strokeStyle=T.ink;c.lineWidth=2.5;c.strokeRect(L,Tp,Rr-L,Bt-Tp);
  // charge drifting round the loop: the faster it goes, the bigger the current
  const long=2*(Rr-L+Bt-Tp);go=(go+dt*Math.min(260,i*130))%40;c.fillStyle='#2457c5';
  for(let d=go;d<long;d+=40){let x,y,q=d;if(q<Rr-L){x=L+q;y=Tp}else if((q-=Rr-L)<Bt-Tp){x=Rr;y=Tp+q}else if((q-=Bt-Tp)<Rr-L){x=Rr-q;y=Bt}else{x=L;y=Bt-(q-(Rr-L))}if(i>0){c.beginPath();c.arc(x,y,3.5,0,7);c.fill()}}
  const box=(x,y,bw,bh,fill)=>{c.fillStyle=fill;c.fillRect(x-bw/2,y-bh/2,bw,bh);c.strokeRect(x-bw/2,y-bh/2,bw,bh)};
  c.font='600 13px system-ui,sans-serif';c.textAlign='center';c.textBaseline='middle';
  const my=(Tp+Bt)/2;box(L,my,44,34,T.bg);c.fillStyle=T.ink;c.fillText(v+' V',L,my);
  // the resistor warms as it takes more power
  const hot=Math.min(1,v*i/12);box((L+Rr)/2,Bt,86,28,T.bg);c.fillStyle=`rgba(232,89,12,${hot*.8})`;c.fillRect((L+Rr)/2-42,Bt-13,84,26);c.fillStyle=T.ink;c.fillText(hidden?'? Ω':R()+' Ω',(L+Rr)/2,Bt);
  c.fillStyle=T.bg;c.beginPath();c.arc((L+Rr)/2,Tp,24,0,7);c.fill();c.stroke();c.fillStyle=T.ink;c.fillText('A',(L+Rr)/2,Tp-7);c.font='11px system-ui,sans-serif';c.fillText(i.toFixed(2),(L+Rr)/2,Tp+9);c.textBaseline='alphabetic'};
 return{frame(dt){circuit(dt);mis.check();const cv=$('.gr',el),{c,w,h}=fit(cv);c.clearRect(0,0,w,h);const L=52,B=h-40,Wd=w-L-20,Ht=B-20,raw=12/R()*1.15,st=raw>4?1:raw>1.6?.5:raw>.8?.2:.1,imax=Math.ceil(raw/st)*st;
  const px=v=>L+v/12*Wd,py=i=>B-i/imax*Ht;c.strokeStyle=T.ink;c.lineWidth=1;c.globalAlpha=.15;for(let v=0;v<=12;v+=2){c.beginPath();c.moveTo(px(v),B);c.lineTo(px(v),20);c.stroke()}for(let i=0;i<=imax+1e-9;i+=st){c.beginPath();c.moveTo(L,py(i));c.lineTo(L+Wd,py(i));c.stroke()}c.globalAlpha=1;
  c.lineWidth=2;c.beginPath();c.moveTo(L,20);c.lineTo(L,B);c.lineTo(L+Wd,B);c.stroke();c.fillStyle=T.mut;c.font='12px system-ui,sans-serif';c.textAlign='center';for(let v=0;v<=12;v+=w<520?4:2)c.fillText(v,px(v),B+16);c.fillText('Voltage (V)',L+Wd/2,B+32);
  c.textAlign='right';for(let i=0;i<=imax+1e-9;i+=st)c.fillText(+i.toFixed(2),L-6,py(i)+4);c.save();c.translate(14,20+Ht/2);c.rotate(-Math.PI/2);c.textAlign='center';c.fillText('Current (A)',0,0);c.restore();
  if(pts.length>=3){const m=pts.reduce((s,p)=>s+p[0]*p[1],0)/pts.reduce((s,p)=>s+p[0]*p[0],0);c.strokeStyle='#e9a400';c.lineWidth=3;c.beginPath();c.moveTo(px(0),py(0));c.lineTo(px(12),py(Math.min(imax,12*m)));c.stroke()}
  c.fillStyle='#e5483a';pts.forEach(p=>{c.beginPath();c.arc(px(p[0]),py(Math.min(p[1],imax)),6,0,7);c.fill()});
  const v=V(),i=v/R();c.strokeStyle='#3d6fe6';c.setLineDash([4,4]);c.lineWidth=1.5;c.beginPath();c.moveTo(px(v),B);c.lineTo(px(v),py(Math.min(i,imax)));c.stroke();c.setLineDash([]);geo={L,Wd};const hy=py(Math.min(i,imax));c.fillStyle='#3d6fe6';c.beginPath();c.arc(px(v),hy,8,0,7);c.fill();hand.at('point',px(v),hy,8);hand.draw(c)}}}});
})();
