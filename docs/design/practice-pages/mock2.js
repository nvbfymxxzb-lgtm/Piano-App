// Rhythm practice (its list, an exercise, a result) and the Theory page's ways in.
window.more=({D,page,o,W,narrow,side,big,pad,inner,chrome,put,title,tickC})=>{
 const R=D.rhythm,NEW={steady:'Quarter notes',eighths:'Adds eighth notes',rests:'Adds rests',ties:'Adds tied notes'};
 // Made-up results in the shape a saved record would have: the best run at each speed.
 const saved=o.first?{}:{steady:{60:'clean',80:'clean'},eighths:{60:'clean',80:'late80'}};
 const nowId=o.first?'steady':'eighths';
 function list(){
  const speed=(e,b)=>{const r=(saved[e.id]||{})[b],c=r==='clean';return `<div class="row f17" style="gap:8px;min-height:32px">${c?tickC(24):`<span style="width:24px;height:24px;border-radius:24px;box-shadow:inset 0 0 0 2px ${r?'var(--timing)':'#BDB9AF'};flex:none"></span>`}<span class="b6 nw">${b} BPM</span><span class="${c?'ok':r?'tim':'g'}">${c?'Every tap in time':r?e[r].line.replace(' taps on time.',' on time'):'Not tried yet'}</span></div>`};
  const card=(e,j,w)=>{const now=e.id===nowId,cw=w-(narrow?28:40)-2;
   return `<div class="card col" style="padding:${narrow?14:20}px;${now?'box-shadow:0 0 0 2.5px var(--brand);border-color:transparent':''}"><div class="row" style="gap:14px;align-items:flex-start"><div class="sp"><div class="serif f22">${e.title}</div><div class="f17 g" style="margin-top:2px">${NEW[e.id]} · ${e.taps} taps</div></div>${now?'':`<div class="go">${ic('more',22)}</div>`}</div>
    <div style="margin:4px 0 2px">${rhythm(e,cw,{counts:false,s:narrow?.8:big?1.15:1})}</div>
    ${o.first?'':`<div class="row" style="gap:${narrow?2:28}px;flex-wrap:wrap;${narrow?'flex-direction:column;align-items:flex-start':''}">${speed(e,60)}${speed(e,80)}</div>`}
    ${now?`<div class="btn p" style="margin-top:14px;min-height:60px">${ic('play',22)}${o.first?'Start here':'Carry on at 80 BPM'}</div>`:''}</div>`};
  const two=side,w=two?(inner-20)/2:inner;
  put(chrome(ic('back',22)+'Theory'),title('Rhythm practice')+`<div class="f19 g" style="margin:-6px 0 18px">Hear the pattern, then tap it in time with the clicks.</div><div style="display:grid;grid-template-columns:${two?'1fr 1fr':'1fr'};gap:16px">${R.map((e,j)=>card(e,j,w)).join('')}</div>`);}

 function ex(){
  const e=R[1],run=o.run,res=run==='late'?e.late80:run==='clean'?e.clean80:null,playing=run==='playing',piano=o.piano;
  const cw=inner-(narrow?20:40)-2,sc=narrow?1.05:side?1.35:big?1.2:1.2;
  const pic=`<div class="card" style="padding:${narrow?10:20}px">${rhythm(e,cw,{s:sc,two:narrow,marks:res&&res.marks})}</div>`;
  const tell=res?'':`<div class="f22" style="margin:18px 2px ${side?14:18}px;line-height:1.35">${e.instruction}</div>`;
  const seg=(label,a,on)=>`<div class="sp" style="min-width:${narrow?'100%':'220px'}"><div class="f15 b6 g" style="margin:0 0 6px 4px">${label}</div><div class="seg ${playing?'off':''}">${a.map((x,i)=>`<span class="${i===on?'on':''}">${x}</span>`).join('')}</div></div>`;
  const sets=`<div class="row" style="gap:${narrow?12:16}px;flex-wrap:wrap">${seg('Tap on',['iPad','Piano'],piano?1:0)}${seg('Speed',['60 BPM','80 BPM'],1)}</div>`;
  const hear=`<div class="btn ${playing?'off':''} sp" style="min-height:64px;${narrow||big?'flex:1 1 100%':''}">${ic('speaker',24)}Hear the pattern</div>`;
  const go=`<div class="btn p sp" style="min-height:64px;font-size:calc(21px*var(--t));${narrow||big?'flex:1 1 100%':''}">${ic(playing?'stop':'play',24)}${playing?'Stop':'Start'}</div>`;
  const btns=`<div class="row" style="gap:12px;margin-top:16px;flex-wrap:wrap">${hear}${go}</div>`;
  const ph=side?394:narrow?190:big?360:568;
  const padBox=playing?`<div class="pad" style="height:${ph}px">${ic('tap',64)}<div class="f26 b6">Tap here</div><div class="f22" style="color:var(--ink)">5 taps</div></div>`
   :piano?`<div class="pad idle" style="height:${ph}px">${ic('keys',56)}<div class="f22 b6" style="color:var(--ink)">Tap any key on the piano</div><div class="f17">Four clicks count you in.</div><div class="f17 row" style="gap:8px"><i style="width:10px;height:10px;border-radius:9px;background:var(--ok)"></i>Piano connected</div></div>`
   :`<div class="pad idle" style="height:${ph}px">${ic('tap',56)}<div class="f22 b6" style="color:var(--ink)">You tap here</div><div class="f17">Press Start. Four clicks count you in.</div></div>`;
  const clean=run==='clean',nx=R[2];
  const card=res?`<div class="card" style="padding:${narrow?18:24}px;margin:18px 0 20px"><div class="row" style="gap:16px;align-items:flex-start">${tickC(52)}<div class="sp"><div class="serif ${narrow?'f26':'f34'}">${res.headline}</div><div class="f22 g" style="margin-top:6px">${res.line}</div></div></div>
    ${clean?'':`<div class="f19" style="margin-top:16px;line-height:1.5">${res.remarks.join('<br>')}</div>`}
    <div class="row" style="gap:12px;margin-top:20px;flex-wrap:wrap">${clean?`<div class="btn p" style="flex:1 1 300px;min-height:64px">Next: ${nx.title}${ic('arrow',22)}</div>`:''}<div class="btn ${clean?'':'p'}" style="flex:1 1 ${clean?160:300}px;min-height:64px">${ic('again',22)}Try again</div>${clean?'':`<div class="btn" style="flex:1 1 200px;min-height:64px">${ic('speaker',24)}Hear the pattern</div>`}</div></div>`:'';
  const nav=chrome(ic('back',22)+(narrow?'':'Rhythm practice'),e.title,narrow?'':'<span class="g">2 of 4</span>');
  if(res)return put(nav,pic+(side?`<div style="display:grid;grid-template-columns:1fr 380px;gap:24px;align-items:start"><div>${card}</div><div style="margin-top:18px">${sets}<div class="btn" style="width:100%;margin-top:16px;min-height:64px">${ic('speaker',24)}Hear the pattern</div></div></div>`:card+sets+(narrow||clean?'':`<div class="card" style="margin-top:28px"><div class="row"><div class="sp"><div class="f17 g">Next exercise</div><div class="serif f22" style="margin-top:2px">${nx.title}</div></div><div class="go">${ic('more',22)}</div></div>${rhythm(nx,cw,{counts:false})}</div>`)));
  put(nav,pic+(side?`<div style="display:grid;grid-template-columns:1fr 1fr;gap:24px;margin-top:4px"><div>${tell}${sets}${btns}</div><div style="margin-top:18px">${padBox}</div></div>`:tell+sets+btns+`<div style="height:18px"></div>`+padBox));}

 function theory(){
  const units=D.units.filter(u=>u.track==='pianoTechnique'),SYM=['notes','hand','arrow','bars','keys','tap','book'];
  // Small pictures: two beats of a rhythm; a tune with its last notes still to find; the keys of C and F/C.
  const w3=narrow?inner:(Math.min(inner,1000)-32)/3;
  const ear=(()=>{const y=[48,38,28,38,28,18];return `<svg width="230" height="64" viewBox="0 0 270 64" style="max-width:100%">${y.map((v,i)=>{const x=30+i*42;return i<1?`<circle cx="${x}" cy="${v}" r="9" fill="#1B2233"/>`:`<circle cx="${x}" cy="${v}" r="8.500" fill="none" stroke="#1B2233" stroke-opacity=".45" stroke-width="2" stroke-dasharray="4 3.500"/>`}).join('')}</svg>`})();
  const kb=(()=>{const on=[[0,2,4],[0,3,5]];return `<svg width="190" height="60" viewBox="0 0 252 64" style="max-width:100%">${on.map((k,g)=>{const x0=3+g*146;let s='';for(let i=0;i<7;i++)s+=`<rect x="${x0+i*14}" y="4" width="14" height="56" fill="#fff" stroke="#1B2233" stroke-width="1.300"/>`;for(const i of[0,1,3,4,5])s+=`<rect x="${x0+i*14+10}" y="4" width="8" height="30" fill="#1B2233"/>`;for(const i of k)s+=`<circle cx="${x0+i*14+7}" cy="47" r="5" fill="#1B2233"/>`;return s}).join('')}<path d="M114 32h22M129 25l7 7-7 7" fill="none" stroke="#1B2233" stroke-width="2.500" stroke-linecap="round" stroke-linejoin="round"/></svg>`})();
  const items=[['metro','Rhythm practice','Tap short patterns in time',o.first?'4 patterns':'Next: Between the beats',rhythm(R[1],w3-34,{counts:false,s:.66,bar:1,sig:false})],
   ['ear','Play by ear','Listen, then play it back',o.first?'5 minutes a day · Steps':'Today: 2 of 5 minutes',ear],
   ['keys','Chord changes','Change chords on the beat',o.first?'Starts with C ↔ F/C':'C ↔ F/C, best 70 BPM',kb]];
  const pic=x=>`<div style="background:#F3F1EB;border-radius:14px;height:82px;display:grid;place-items:center;overflow:hidden">${x}</div>`;
  const rows=narrow||big;
  const ways=rows?`<div class="card" style="padding:4px 16px">${items.map(([s,t,l,n],i)=>`<div class="row ${i?'rule':''}" style="gap:14px;padding:12px 0"><span class="sq" style="width:${big?56:46}px;height:${big?56:46}px">${ic(s,big?32:26)}</span><div class="sp"><div class="f19 b6">${t}</div><div class="f17 g">${o.first?l:n}</div></div><span class="blue">${ic('more',20)}</span></div>`).join('')}</div>`
   :`<div style="display:grid;grid-template-columns:repeat(3,1fr);gap:16px">${items.map(([s,t,l,n,p])=>`<div class="card" style="padding:16px">${pic(p)}<div class="row" style="margin-top:12px;justify-content:space-between"><span class="f19 b6">${t}</span><span class="blue">${ic('more',20)}</span></div><div class="f17 g" style="margin-top:3px">${o.first?l:n}</div></div>`).join('')}</div>`;
  const track=(n,s,c,on)=>`<div class="row sp" style="gap:12px;min-height:62px;padding:0 12px;border-radius:14px;${on?`background:${c};color:#fff`:'background:#fff;box-shadow:inset 0 0 0 1px var(--line)'}"><span class="sq" style="width:38px;height:38px;background:${on?'#fff':c};color:${on?c:'#fff'}">${ic(s,23)}</span><span class="b6 f17 sp">${n}</span>${on?ic('tick',18):''}</div>`;
  const unit=(u,k)=>`<div class="card" style="padding:16px"><div class="row" style="gap:14px"><span class="sq" style="width:52px;height:52px;background:var(--piano)">${ic(SYM[k],30)}</span><div class="sp"><div style="font-size:calc(20px*var(--t));font-weight:700;line-height:1.2">${u.title}</div><div class="f15 g">${u.lessons.length} lessons · not started</div></div></div><div class="thin" style="margin:12px 0"></div><div class="f15 g">${u.summary}</div>${u.lessons.map((l,i)=>`<div class="row ${i?'rule':''}" style="gap:12px;padding:10px 0;align-items:flex-start">${k===0&&i===0?`<span class="blue"><svg width="22" height="22"><circle cx="11" cy="11" r="11" fill="currentColor"/><path d="M6 11h9M11.500 7l4 4-4 4" stroke="#fff" stroke-width="2" fill="none"/></svg></span>`:'<span style="width:22px;height:22px;border-radius:22px;box-shadow:inset 0 0 0 1.500px #8A8A8E;flex:none"></span>'}<div class="sp">${k===0&&i===0?'<div class="f13 b6 blue">Next</div>':''}<div class="f17 b6">${l.title}</div><div class="f15 g">${l.summary}</div></div><span class="f15 g nw">${l.minutes} min</span><span class="g" style="opacity:.6">${ic('more',16)}</span></div>`).join('')}</div>`;
  const cols=narrow||big?1:2,mx=side?'max-width:1000px;margin:0 auto':'';
  const nav=`<div class="status"><span>9:41</span><span>100%</span></div><div class="nav" style="justify-content:flex-end;padding:0 ${pad}px"><span class="row b6 f15" style="background:var(--deep);border-radius:99px;padding:0 14px;height:36px;gap:8px;color:var(--ink)"><i style="width:9px;height:9px;border-radius:9px;background:var(--ok)"></i>Piano connected</span></div>`;
  put(nav,title('Theory')+`<div style="${mx}"><div class="hd" style="margin-top:4px"><h2 class="serif f22">Short exercises</h2></div>${ways}<div class="hd"><h2 class="serif f22">Lessons</h2></div><div class="${narrow||big?'col':'row'}" style="gap:10px">${track('At the piano','keys','var(--piano)',1)}${track('Music theory','book','var(--theory)',0)}</div><div class="f17 g" style="margin:14px 0 16px">Skills at the keyboard: scales and fingering, chords under the hand, touch, balance and pedal.</div><div style="display:grid;grid-template-columns:repeat(${cols},minmax(0,1fr));gap:16px;align-items:start">${units.slice(0,4).map(unit).join('')}</div></div>`);}
 ({list,ex,theory})[page]();
};
