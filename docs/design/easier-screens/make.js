// node docs/design/easier-screens/make.js: draws every picture in this folder. Pictures only, not app code.
// The songs, lessons and warm-ups are the app's own; the progress shown is made up. Look and covers: ../songs-page.
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');
const S=path.join(__dirname,'../songs-page'),L=path.join(__dirname,'../../../PianoCore/Sources/Curriculum/Content/lessons');
const read=f=>fs.readFileSync(path.join(S,f));
const units=fs.readdirSync(L).filter(f=>f.endsWith('.json')).map(f=>JSON.parse(fs.readFileSync(path.join(L,f)))).sort((a,b)=>a.order-b.order)
 .map(u=>({id:u.id,title:u.title,lessons:u.lessons.map(l=>l.title)}));
const songs=JSON.parse(read('songs.json'));
// The cover drawing and the small signs come from the Songs page's own drawing code.
const mock=read('mock.js').toString(),shared=mock.slice(0,mock.indexOf('function render('));
function render(SONGS,UNITS,what){
 const W=innerWidth,side=W>1000,pad=24,by=id=>SONGS.find(s=>s.id===id);
 const tabsOf=(names,on)=>`<div class="status"><span>9:41</span><span>100%</span></div><div class="nav"><div class="pill"><i class="dot"></i>Connected</div><div class="tabs">${names.map(n=>`<span class="${n===on?'on':''}">${n}</span>`).join('')}</div></div>`;
 const title=(t,find)=>`<div class="head"><h1 class="serif">${t}</h1>${find?`<div class="search">${ic('find',18)}${find}</div>`:''}</div>`;
 const h=(t,sub='',right='')=>`<div class="h"><h3 class="serif">${t}</h3><span class="s15 g clamp1">${sub}</span><span class="sp"></span>${right?`<span class="s15 b6 blue row">${right}${ic('more',14)}</span>`:''}</div>`;
 const more=`<span class="blue">${ic('more',16)}</span>`,play=`<div class="play blue">${ic('play',19)}</div>`;
 const card=(rows,style='')=>`<div class="card" style="padding:4px 16px;${style}">${rows.map((r,i)=>`<div class="row" style="gap:12px;min-height:56px;${i?'border-top:1px solid var(--line)':''}">${r}</div>`).join('')}</div>`;
 const line=(a,b,end=more)=>`<div class="sp" style="min-width:0;padding:8px 0"><div class="b6">${a}</div><div class="s15 g">${b}</div></div>${end}`;
 const week=`<div class="week s13">Practised 4 of the last 7 days <span>${[1,0,1,1,1,0,0].map(d=>`<i class="${d?'on':''}"></i>`).join('')}</span></div>`;
 const today=`<div class="today">${cover(by('ode-to-joy'),112,112,true)}<div class="sp"><div class="row"><div class="eyebrow sp">Today’s lesson</div>${side&&what==='songs'?'':week}</div><h2 class="serif">Ode to Joy</h2><div class="s15 b6">Lesson 2: bars 5–8</div><div class="s15" style="opacity:.9;margin-top:2px">Warm up, see what stayed, then on with the song.</div><div class="row" style="gap:10px;margin-top:13px"><div class="btn w">${ic('play',17)}Open lesson · 10 min</div></div></div></div>`;
 const going=(id,l)=>`<div class="card row" style="gap:12px;padding:12px;min-width:0">${cover(by(id),56)}<div class="sp" style="min-width:0"><div class="serif clamp1">${by(id).title}</div><div class="s13 g" style="margin:2px 0 7px">${l}</div><div class="bar"><b style="width:22%"></b></div></div>${play}</div>`;
 const stand=n=>`<div class="picks" style="grid-template-columns:repeat(${n},minmax(0,1fr))">${going('when-the-saints','Lesson 1: bars 1–4')}${going('canon-in-d','Lesson 3: bars 9–13')}</div>`;
 const pick=`<div class="picks" style="grid-template-columns:repeat(${side?5:4},minmax(0,1fr))">${['canon-in-d','first-spark','velvet-hour','amazing-grace','hatikvah'].slice(0,side?5:4).map(by).map(s=>`<div>${cover(s,side?100:96,Math.floor((W-48-14*(side?4:3))/(side?5:4)))}<div class="serif clamp1" style="margin-top:8px">${s.title}</div><div class="s13 g">${LOOK[s.style][1]} · level ${s.level}</div></div>`).join('')}</div>`;
 const shelf=k=>{const l=SONGS.filter(s=>s.style===k);return h(LOOK[k][1],'',`See all ${l.length}`)+`<div class="shelf">${l.slice(0,side?10:7).map(s=>`<div class="tile" style="width:128px">${cover(s,114)}<div class="nm serif clamp2 s15">${s.title}</div><div class="s13 g">Level ${s.level}</div></div>`).join('')}</div>`};
 const review=line('Review Amazing Grace','Due today. Once through, full speed.'),sight=line('Sight-read 8 new bars','C major, made for your level.');
 let page;
 if(what==='learn'){
  // Every group is one row with its next lesson; a tap opens its lessons under it. One group is drawn open.
  const row=(u,i)=>{const done=i===0,n=u.lessons.length;return line(u.title,done?`All ${n} read`:i===1?`1 of ${n} · next: ${u.lessons[1]}`:`${n} lessons · first: ${u.lessons[0]}`,done?`<span class="done s15">${ic('tick',16)}</span>`:more)};
  const col=(t,l,o)=>`<div style="min-width:0">${h(t,`${l.reduce((a,u)=>a+u.lessons.length,0)} lessons`)}${card(l.map((u,i)=>row(u,i+o)))}</div>`;
  const p=UNITS.filter(u=>u.id[0]==='P'),m=UNITS.filter(u=>u.id[0]==='M');
  const next=`<div class="today" style="display:block"><div class="eyebrow">Next for you</div><div style="display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:12px;margin-top:12px">${[['Read',p[1].lessons[1],'6 min'],['Feel','Short and light','Touch lesson · 5 min'],['Warm up','Five keys, then their chord','Warm-up 3 · 2 min']].map(a=>`<div style="background:rgba(255,255,255,.12);border-radius:14px;padding:13px"><div class="s13 b6" style="opacity:.85">${a[0]}</div><div class="serif" style="font-size:19px;line-height:1.2;margin:3px 0 5px">${a[1]}</div><div class="s13" style="opacity:.9">${a[2]}</div></div>`).join('')}</div></div>`;
  const other=`<div style="min-width:0">${h('Touch and warm-ups')}${card([line('Touch lessons','1 of 7 · even, joined, short, louder'),line('Warm-ups','2 of 18 played · next: number 3')])}${h('Short exercises')}${card([line('Rhythm practice','Next: Quarters and halves'),line('Play by ear','Listen, then play it back'),line('Chord changes','Change chords on the beat')])}</div>`;
  page=tabsOf(['Songs','Learn','Progress','Settings'],'Learn')+`<div class="page">${title('Learn','Find a lesson')}${next}`+(side?`<div style="display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:22px">${col('At the piano',p,0)}${col('Music theory',m,2)}${other}</div>`:`<div style="display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:20px">${col('At the piano',p,0)}<div style="min-width:0">${col('Music theory',m,2)}${other}</div></div>`)+'</div>';
 }else if(what==='songs'){
  const also=`<div class="card row" style="margin-top:12px;padding:0 16px;min-height:52px;gap:12px"><span class="b6">Also today</span><span class="s15 g sp clamp1">A review and 8 bars to sight-read</span><span class="blue">${ic('more',16)}</span></div>`;
  const top=side?`<div style="display:grid;grid-template-columns:1fr 350px;gap:24px"><div>${today}</div><div><div class="picks">${stand(1)}</div></div></div>${also}`:`${today}${also}<div style="height:14px"></div>${stand(2)}`;
  page=tabsOf(['Songs','Theory','Progress','Settings'],'Songs')+`<div class="page">${title('Songs','Title or composer')}${top}${h('Good next pieces')}${pick}${['classical','jazz','folk'].map(shelf).join('')}</div>`;
 }else if(what==='today'){
  const also=h('Also today')+card([review,sight]),carry=h('Carry on')+stand(side?1:2),learn=h('Next to learn')+card([line('Steps, skips and the two staves','Lesson · 7 min'),line('Short and light','Touch lesson · 5 min')]);
  page=tabsOf(['Today','Songs','Theory','Progress','Settings'],'Today')+`<div class="page">${title('Today')}${today}`+(side?`<div style="display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:22px"><div>${carry}</div><div>${also}</div><div>${learn}</div></div>`:carry+also+learn)+'</div>';
 }else{
  page=tabsOf(['Today','Songs','Theory','Progress','Settings'],'Songs')+`<div class="page">${title('Songs','Title or composer')}${h('Good next pieces','New to you, near your level')}${pick}${['classical','rock','jazz','folk'].map(shelf).join('')}</div>`;
 }
 document.getElementById('app').innerHTML=page;
}
(async()=>{const b=await chromium.launch(),want=process.argv[2]||'';
 const shots=[['1-learn','learn'],['2a-songs-calmer','songs'],['2b-today','today'],['2b-songs-beside-today','songs2']].flatMap(([n,w])=>[[n+'-upright',w,820,1180],[n+'-sideways',w,1180,820]]);
 await Promise.all(shots.filter(s=>s[0].includes(want)).map(async([name,w,x,y])=>{
  const p=await b.newPage({viewport:{width:x,height:y},deviceScaleFactor:2});
  p.on('pageerror',e=>{console.error(name,e.message);process.exitCode=1});
  await p.setContent(`<meta charset=utf8><style>@font-face{font-family:'Source Serif 4';font-weight:700;src:url(data:font/woff2;base64,${read('source-serif-4-bold.woff2').toString('base64')})}${read('mock.css')}.tabs span{padding:0 13px}</style><body><div id=app></div><script>${shared}${render}</script>`);
  await p.evaluate(([s,u,w])=>render(s,u,w),[songs,units,w]);await p.evaluate(()=>document.fonts.ready);
  await p.screenshot({path:path.join(__dirname,name+'.jpg'),type:'jpeg',quality:84});await p.close();}));
 await b.close();})();
