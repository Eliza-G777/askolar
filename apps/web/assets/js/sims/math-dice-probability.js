/* Math: Dice Probability — one simulation. Copy this file to make a new one. */
(()=>{
const {$,clamp,lerp,fit,slider,markTried,SIMS,T,kit}=STEM;
SIMS.push({id:'dice-probability',subject:'math',title:'Two dice: probability',level:'Grade 9–11',blurb:'Roll two dice many times. Why is 7 the most common total? Compare results with the theory.',mount(el){
 el.innerHTML=`<div class="split"><div><div class="fig" style="height:400px;padding:16px;display:flex;flex-direction:column"><div class="dicepair" style="display:flex;justify-content:center;gap:16px;margin:0 0 12px;cursor:pointer" aria-hidden="true"></div><div class="bars" style="flex:1;height:auto;min-height:0"></div><div class="barlab">${[...Array(11)].map((_,i)=>`<span>${i+2}</span>`).join('')}</div></div></div>
 <div class="panel"><div class="row"><button class="btn" data-n="1">Roll once</button><button class="btn" data-n="100">Roll 100</button><button class="btn" data-n="1000">Roll 1,000</button><button class="btn ghost rs">Reset</button></div><div class="out res" aria-live="polite"></div>
 <p class="note">Tap the dice to throw them. Bars are your results. Dashed lines are the theory: there are 6 ways out of 36 to make 7, but only 1 way to make 2 or 12.</p></div></div>`;
 let cnt=Array(13).fill(0),N=0,last=null,one=false;
 const mis=kit.missions(el,[{id:'seven',title:'Throw the dice one at a time until you get a 7',hint:'Count your throws. On average it takes 6. Why?',check:()=>one&&last&&last[0]+last[1]===7},
  {id:'every',title:'See every total from 2 to 12 at least once',hint:'Which totals keep you waiting the longest?',check:()=>cnt.slice(2).every(k=>k>0)},
  {id:'law',title:'Get within half a percent of the theory for 7',hint:'Roll at least 5,000 times. The theory is 16.7%. Is a small number of rolls ever this close by luck?',check:()=>N>=5000&&Math.abs(cnt[7]/N-1/6)<=.005}],'dice-probability');const bars=$('.bars',el);bars.innerHTML=[...Array(11)].map(()=>'<div><span class="b"></span><span class="x"></span></div>').join('');
 // the last throw, drawn as two real dice
 const PIPS={1:[4],2:[0,8],3:[0,4,8],4:[0,2,6,8],5:[0,2,4,6,8],6:[0,2,3,5,6,8]};
 const die=n=>`<span style="display:grid;grid-template-columns:repeat(3,12px);grid-auto-rows:12px;gap:4px;padding:10px;border:2px solid var(--ink,#22304a);border-radius:12px;background:var(--card,#fff)">${[...Array(9)].map((_,i)=>`<i style="border-radius:50%;background:${n&&PIPS[n].includes(i)?'currentColor':'transparent'}"></i>`).join('')}</span>`;
 const throwDice=()=>{const box=$('.dicepair',el);box.innerHTML=die(last?last[0]:6)+die(last?last[1]:1);if(last&&!matchMedia('(prefers-reduced-motion: reduce)').matches&&box.animate)[...box.children].forEach((d,i)=>d.animate([{transform:`rotate(${i?140:-140}deg) translateY(-14px)`},{transform:'none'}],{duration:320,easing:'ease-out'}))};
 const upd=()=>{throwDice();const cols=bars.children;for(let s=2;s<=12;s++){const e=(6-Math.abs(s-7))/36,o=N?cnt[s]/N:0;cols[s-2].querySelector('.b').style.height=Math.min(100,o/(8/36)*100)+'%';cols[s-2].querySelector('.x').style.bottom=e/(8/36)*100+'%'}
  $('.res',el).innerHTML=`<p class="eq">${N.toLocaleString()} rolls</p>${last?`<p>Last roll: ${last[0]} + ${last[1]} = <b>${last[0]+last[1]}</b></p>`:''}<p>Sevens: ${N?(cnt[7]/N*100).toFixed(1):0}% (theory 16.7%)</p><p>The more you roll, the closer the bars get to the dashed lines. This is the <b>law of large numbers</b>.</p>`};
 el.querySelectorAll('[data-n]').forEach(b=>b.onclick=()=>{for(let i=0;i<+b.dataset.n;i++){const d1=1+Math.floor(Math.random()*6),d2=1+Math.floor(Math.random()*6);cnt[d1+d2]++;N++;last=[d1,d2]}one=b.dataset.n==='1';markTried('dice-probability');upd();mis.check()});
 $('.dicepair',el).onclick=()=>$('[data-n="1"]',el).click();   // pick the dice up and throw them
 $('.rs',el).onclick=()=>{cnt.fill(0);N=0;last=null;upd()};upd();return{}}});
})();
