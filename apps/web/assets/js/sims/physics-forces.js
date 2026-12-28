/* Physics: forces and motion — Newton's second law with friction. */
(()=>{
const {$,clamp,fit,slider,markTried,SIMS,T,kit}=STEM;
const SURF=[['Ice',0.03,'#bfe3f5'],['Wooden floor',0.3,'#c99a6b'],['Rough road',0.6,'#8a8f99']];
SIMS.push({id:'forces-motion',subject:'physics',title:'Forces and motion: F = m × a',level:'Grade 9–10',blurb:'Push a box with different forces, masses and surfaces. See how friction and net force decide the acceleration.',mount(el){
 el.innerHTML=`<div class="split"><div><div class="fig"><canvas aria-label="Box being pushed with force arrows"></canvas></div><div class="fig small"><canvas class="gr" aria-label="Velocity against time"></canvas></div></div><div class="panel">
 ${slider('f','Your push (negative = pull back)',-200,200,5,60,' N')}${slider('m','Mass of the box',1,50,1,10,' kg')}
 <label><b>Surface</b><select class="sf">${SURF.map(([n,mu],i)=>`<option value="${i}" ${i===1?'selected':''}>${n} (μ = ${mu})</option>`).join('')}</select></label>
 <div class="row"><button class="btn ghost stop">Stop the box</button></div>
 <div class="stats"><div class="stat"><small>Friction</small><b class="fr">–</b></div><div class="stat"><small>Net force</small><b class="fn">–</b></div><div class="stat"><small>Acceleration</small><b class="ac">–</b></div><div class="stat"><small>Velocity</small><b class="ve">–</b></div></div>
 <div class="out ex" aria-live="polite"></div></div></div>`;
 const g=k=>+$('.'+k,el).value;let v=0,x=0,hist=[],acc=0,tick=0,geo={mid:0,half:0,k:1};
 const hand=kit.grab($('canvas',el),{push:{move(px){const d=px-geo.mid;kit.put(el,'f',Math.sign(d)*Math.max(0,Math.abs(d)-geo.half-8)/geo.k)}}});
 el.querySelectorAll('input').forEach(i=>i.oninput=()=>{$('.fv',el).textContent=g('f')+' N';$('.mv',el).textContent=g('m')+' kg';markTried('forces-motion')});
 $('.stop',el).onclick=()=>{v=0;$('.f',el).value=0;$('.fv',el).textContent='0 N'};
 let now={};const mis=kit.missions(el,[{id:'still',title:'Push the box without moving it',hint:'Friction can match your push up to μ × m × g. Try a heavier box or a rougher surface.',check:()=>now.F&&Math.abs(now.F)>=20&&now.v===0},
  {id:'two',title:'Give the box an acceleration of 2 m/s²',hint:'a = net force ÷ mass, and the net force is your push minus friction.',check:()=>now.v&&now.F&&Math.abs(Math.abs(now.a)-2)<=.1&&now.v*now.a>0},
  {id:'steady',title:'Keep the box moving at a steady speed',hint:'Get it moving, then make your push just balance the friction. A net force of zero means no acceleration, not no movement.',check:()=>now.F&&Math.abs(now.v)>1&&Math.abs(now.v)<39&&Math.abs(now.a)<.1}],'forces-motion');
 return{frame(dt){const F=g('f'),m=g('m'),s=SURF[+$('.sf',el).value],mu=s[1],N=m*9.8,fmax=mu*N;let fr=0;
  if(Math.abs(v)<0.02&&Math.abs(F)<=fmax){fr=-F;v=0}else{fr=-Math.sign(v||F)*fmax}
  const net=F+fr;acc=net/m;const nv=v+acc*dt;if(v!==0&&Math.sign(nv)!==Math.sign(v)&&Math.abs(F)<=fmax)v=0;else v=nv;v=Math.max(-40,Math.min(40,v));x+=v*dt;now={F,v,a:acc};
  if((tick+=dt)>0.05){tick=0;hist.push(v);if(hist.length>240)hist.shift();mis.check();
   $('.fr',el).textContent=Math.abs(fr).toFixed(0)+' N';$('.fn',el).textContent=net.toFixed(0)+' N';$('.ac',el).textContent=acc.toFixed(2)+' m/s²';$('.ve',el).textContent=v.toFixed(1)+' m/s';
   $('.ex',el).innerHTML=Math.abs(v)<0.02&&Math.abs(F)<=fmax&&F!==0?`<p>The box does not move: friction can push back up to μ × m × g = ${fmax.toFixed(0)} N, which is more than your ${Math.abs(F)} N push.</p>`:F===0&&Math.abs(v)>0.02?'<p>No push, but the box is still moving: friction is the only force, so it slows down.</p>':`<p>Net force = push − friction = ${F} − ${Math.abs(fr).toFixed(0)} = ${net.toFixed(0)} N. a = F ÷ m = ${net.toFixed(0)} ÷ ${m} = <b>${acc.toFixed(2)} m/s²</b>.</p>`}
  const cv=$('canvas',el),{c,w,h}=fit(cv);c.clearRect(0,0,w,h);const gy=h*.7;
  c.fillStyle=s[2];c.fillRect(0,gy,w,h-gy);c.strokeStyle=T.ink;c.globalAlpha=.25;const off=((x*30)%60+60)%60;for(let i=-60;i<w+60;i+=60){c.beginPath();c.moveTo(i-off,gy);c.lineTo(i-off-14,h);c.stroke()}c.globalAlpha=1;
  const bs=58+Math.sqrt(m)*9,bx=w/2-bs/2,by=gy-bs;c.fillStyle='#c98a00';c.fillRect(bx,by,bs,bs);c.strokeStyle='#7a5200';c.lineWidth=2;c.strokeRect(bx,by,bs,bs);c.beginPath();c.moveTo(bx,by);c.lineTo(bx+bs,by+bs);c.moveTo(bx+bs,by);c.lineTo(bx,by+bs);c.globalAlpha=.3;c.stroke();c.globalAlpha=1;
  // someone pushing (or pulling back), on the side the force comes from
  if(F){const d=F>0?-1:1,hx=F>0?bx:bx+bs,sx=hx+d*26,lean=d*Math.min(14,Math.abs(F)/12),step=Math.abs(v)>0.05?Math.sin(x*9)*9:6;c.strokeStyle=T.ink;c.lineWidth=4;c.lineCap='round';
   c.beginPath();c.moveTo(hx,by+bs*.45);c.lineTo(sx,by+bs*.35);c.lineTo(sx+lean,gy-34);c.lineTo(sx+lean-9-step,gy);c.moveTo(sx+lean,gy-34);c.lineTo(sx+lean+9+step,gy);c.stroke();
   c.beginPath();c.arc(sx-lean*.4,by+bs*.35-14,10,0,7);c.stroke();c.lineCap='butt'}
  // each arrow starts at the middle of the box or its floor, and its name sits clear of it on a plain label
  const tag=(text,X,Y,col)=>{c.font='600 12px system-ui,sans-serif';const tw=c.measureText(text).width+12,xx=clamp(X,tw/2+2,w-tw/2-2),yy=clamp(Y,12,h-12);c.fillStyle=T.bg;c.fillRect(xx-tw/2,yy-10,tw,20);c.strokeStyle=col;c.lineWidth=1.5;c.strokeRect(xx-tw/2,yy-10,tw,20);c.fillStyle=col;c.textAlign='center';c.textBaseline='middle';c.fillText(text,xx,yy+.5);c.textBaseline='alphabetic'};
  const arrow=(x0,y0,dx,dy,col)=>{c.strokeStyle=col;c.fillStyle=col;c.lineWidth=5;c.beginPath();c.moveTo(x0,y0);c.lineTo(x0+dx,y0+dy);c.stroke();const a=Math.atan2(dy,dx);c.beginPath();c.moveTo(x0+dx+5*Math.cos(a),y0+dy+5*Math.sin(a));c.lineTo(x0+dx-9*Math.cos(a-.5),y0+dy-9*Math.sin(a-.5));c.lineTo(x0+dx-9*Math.cos(a+.5),y0+dy-9*Math.sin(a+.5));c.fill()};
  const k=(w*.42-bs/2)/Math.max(200,N),len=f=>Math.sign(f)*(bs/2+Math.abs(f)*k),cy=by+bs/2,up=Math.min(by-26,bs/2+22+N*k*.3);
  geo={mid:w/2,half:bs/2,k};hand.at('push',w/2+(F?len(F)+Math.sign(F)*8:bs/2+8),cy,9);if(!F){c.fillStyle='#d9372b';c.beginPath();c.arc(w/2+bs/2+8,cy,8,0,7);c.fill()}
  if(F){arrow(w/2,cy,len(F),0,'#d9372b');tag('Push '+Math.abs(F)+' N',w/2+len(F)+Math.sign(F)*40,cy-18,'#d9372b')}
  if(Math.abs(fr)>=1){arrow(w/2,gy+9,len(fr),0,'#2457c5');tag('Friction '+Math.abs(fr).toFixed(0)+' N',w/2+len(fr)+Math.sign(fr)*48,gy+28,'#2457c5')}
  arrow(w/2,cy,0,-up,'#1f7a46');tag('Normal '+N.toFixed(0)+' N',w/2,cy-up-16,'#1f7a46');
  const down=Math.min(h-gy-30,30+N*k*.3);arrow(w/2,cy,0,bs/2+down,'#6b3fb5');tag('Weight '+N.toFixed(0)+' N',w/2,gy+down+16,'#6b3fb5');hand.draw(c);
  const gc=$('.gr',el),G2=fit(gc),c2=G2.c;c2.clearRect(0,0,G2.w,G2.h);const mid=G2.h/2;c2.strokeStyle=T.mut;c2.lineWidth=1;c2.beginPath();c2.moveTo(0,mid);c2.lineTo(G2.w,mid);c2.stroke();
  c2.strokeStyle='#e9a400';c2.lineWidth=2.5;c2.beginPath();hist.forEach((q,i)=>{const X=i*G2.w/240,Y=mid-q/40*(mid-8);i?c2.lineTo(X,Y):c2.moveTo(X,Y)});c2.stroke();c2.fillStyle=T.mut;c2.font='11px system-ui,sans-serif';c2.textAlign='left';c2.fillText('velocity over time',6,14)
 }}}});
})();
