/* Math: Unit Circle — one simulation. Copy this file to make a new one. */
(()=>{
const {$,clamp,lerp,fit,slider,markTried,SIMS,T,kit}=STEM;
SIMS.push({id:'unit-circle',subject:'math',title:'Unit circle and the sine wave',level:'Grade 10–12',blurb:'A point goes round a circle of radius 1. Its height traces the sine wave, its sideways position is cosine.',mount(el){
 el.innerHTML=`<div class="split"><div class="fig"><canvas aria-label="Unit circle drawing a sine wave"></canvas></div><div class="panel">
 <div class="stats"><div class="stat"><small>Angle θ</small><b class="th"></b></div><div class="stat"><small>θ in radians</small><b class="rd"></b></div><div class="stat"><small>sin θ (height)</small><b class="sn" style="color:#e5483a"></b></div><div class="stat"><small>cos θ (sideways)</small><b class="cs" style="color:#3d6fe6"></b></div></div>
 ${slider('sp','Speed',0,3,.1,1)}<div class="row"><button class="btn pz">Pause</button><button class="btn ghost st">Step 15°</button></div>
 <p class="note">Check: sin² θ + cos² θ always equals 1, because the point stays on a circle of radius 1.</p></div></div>`;
 let th=0,run=true,trail=[],geo={cx:0,cy:0};const hand=kit.grab($('canvas',el),{point:{down(){run=false;$('.pz',el).textContent='Play';markTried('unit-circle')},move(x,y){th=Math.atan2(geo.cy-y,x-geo.cx)}}});$('.pz',el).onclick=e=>{run=!run;e.target.textContent=run?'Pause':'Play'};$('.st',el).onclick=()=>{th+=Math.PI/12;markTried('unit-circle')};
 // an angle counts when the point is held still there, not when it passes by
 let d=0,rest=0;const near=(...a)=>rest>.4&&a.some(q=>Math.abs(d-q)<=1.5);
 const mis=kit.missions(el,[{id:'second',title:'Stop at the other angle whose sine is 0.5',hint:'sin 30° = 0.5. Which angle between 90° and 180° has the same height?',check:()=>near(150)},
  {id:'equal',title:'Stop where the sine and the cosine are equal',hint:'The point is as high as it is far to the side. There are two such angles.',check:()=>near(45,225)},
  {id:'third',title:'Stop where the cosine is −0.5 and the sine is negative',hint:'Left of the middle and below it: the third quarter of the circle.',check:()=>near(240)}],'unit-circle');
 $('.sp',el).oninput=e=>{$('.spv',el).textContent=e.target.value;markTried('unit-circle')};
 return{frame(dt){if(run&&+$('.sp',el).value){th+=dt*+$('.sp',el).value;rest=0}const was=d;d=((th*180/Math.PI)%360+360)%360;rest=Math.abs(d-was)<.2?rest+dt:0;mis.check();
  $('.th',el).textContent=d.toFixed(0)+'°';$('.rd',el).textContent=(d*Math.PI/180).toFixed(2);$('.sn',el).textContent=Math.sin(th).toFixed(3);$('.cs',el).textContent=Math.cos(th).toFixed(3);
  const cv=$('canvas',el),{c,w,h}=fit(cv);c.clearRect(0,0,w,h);const R=Math.min(h*.36,w*.2),cx=R+24,cy=h/2,x0=cx+R+30;
  trail.unshift(Math.sin(th));const tl=Math.max(10,Math.floor((w-x0-10)/1.2));if(trail.length>tl)trail.length=tl;
  c.strokeStyle=T.ink;c.globalAlpha=.25;c.lineWidth=1;c.beginPath();c.moveTo(cx-R-10,cy);c.lineTo(w-8,cy);c.moveTo(cx,cy-R-10);c.lineTo(cx,cy+R+10);c.stroke();c.globalAlpha=1;
  c.lineWidth=2.5;c.beginPath();c.arc(cx,cy,R,0,7);c.stroke();
  const px=cx+Math.cos(th)*R,py=cy-Math.sin(th)*R;geo={cx,cy};hand.at('point',px,py,8);
  c.strokeStyle='#e9a400';c.beginPath();c.moveTo(cx+18,cy);c.arc(cx,cy,18,0,-((th%(2*Math.PI))+2*Math.PI)%(2*Math.PI),true);c.stroke();
  c.strokeStyle=T.ink;c.beginPath();c.moveTo(cx,cy);c.lineTo(px,py);c.stroke();
  c.strokeStyle='#3d6fe6';c.lineWidth=4;c.beginPath();c.moveTo(cx,cy);c.lineTo(px,cy);c.stroke();
  c.strokeStyle='#e5483a';c.beginPath();c.moveTo(px,cy);c.lineTo(px,py);c.stroke();
  c.setLineDash([4,4]);c.lineWidth=1.5;c.strokeStyle=T.mut;c.beginPath();c.moveTo(px,py);c.lineTo(x0,py);c.stroke();c.setLineDash([]);
  c.strokeStyle='#e5483a';c.lineWidth=3;c.beginPath();trail.forEach((v,i)=>{const X=x0+i*1.2,Y=cy-v*R;i?c.lineTo(X,Y):c.moveTo(X,Y)});c.stroke();
  c.fillStyle=T.ink;c.beginPath();c.arc(px,py,7,0,7);c.fill();c.fillStyle='#e5483a';c.beginPath();c.arc(x0,py,6,0,7);c.fill();
  c.fillStyle=T.mut;c.font='12px system-ui,sans-serif';c.textAlign='left';c.fillText('y = sin θ',x0+6,cy-R-6);hand.draw(c)}}}});
})();
