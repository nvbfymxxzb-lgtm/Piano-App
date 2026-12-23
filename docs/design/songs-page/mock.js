// Draws the three proposals for the Songs page. Pictures only, not app code. `render(SONGS, design, options)`.
const LOOK={classical:['#404790','Classical'],folk:['#296E52','Folk & hymns'],jazz:['#9E5714','Ragtime & jazz'],rock:['#A32B33','Rock & blues']};
const LEVEL=['First pieces','Broken chords and dotted rhythms','Independent hands begin','Even running notes, melody on top','Leaps and faster passages','Early intermediate'];
const P={
 play:'<path d="M7 4.5v15l12.5-7.5z" fill="currentColor"/>',
 again:'<path d="M19 12a7 7 0 1 1-2.2-5.1M19 3.5v4.2h-4.2"/>',
 eye:'<path d="M2.5 12S6 5.8 12 5.8 21.500 12 21.500 12 18 18.200 12 18.200 2.500 12 2.500 12z"/><circle cx="12" cy="12" r="2.8"/>',
 swap:'<path d="M4 9h14l-3.500-3.500M20 15H6l3.500 3.500"/>',
 find:'<circle cx="10.500" cy="10.500" r="6.200"/><path d="M15.200 15.200 20.500 20.500"/>',
 filter:'<path d="M4 7h16M7 12h10M10 17h4"/>', imp:'<path d="M12 3.500v11M8 11l4 4 4-4M5 14.500v5h14v-5"/>',
 more:'<path d="M9 5l7 7-7 7"/>', back:'<path d="M15 5l-7 7 7 7"/>', tick:'<path d="M5 12.500l4.500 4.500L19 7.500"/>',
 songs:'<path d="M4 6h9M4 11h9M4 16h5M17 5v11"/><circle cx="14.700" cy="16.500" r="2.300" fill="currentColor"/>',
 book:'<path d="M12 6c-2-1.600-5-2-8-1.700V18c3-.3 6 .1 8 1.700 2-1.600 5-2 8-1.700V4.300C17 4 14 4.400 12 6zM12 6v13.500"/>',
 chart:'<path d="M4 4v16h16M7.500 15l4-4.500 3 2.500 5-6"/>', gear:'<circle cx="12" cy="12" r="3.200"/><path d="M12 3v3M12 18v3M3 12h3M18 12h3M5.600 5.600l2.200 2.200M16.200 16.200l2.200 2.200M18.400 5.600l-2.200 2.200M7.800 16.200l-2.200 2.200"/>',
 x:'<path d="M6 6l12 12M18 6L6 18"/>'};
const ic=(n,s=20)=>`<svg width="${s}" height="${s}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${P[n]}</svg>`;
let gid=0;
// The app's own cover (SongCover.swift, CoverDrawing), and the same drawing stretched to a wider picture.
function cover(s,h,w=h,edge=false){
 const c=LOOK[s.style][0],id='g'+gid++,n=s.melody.slice(0,h>=90||w>h?8:h>=50?7:6),lo=Math.min(...n),hi=Math.max(...n),span=Math.max(hi-lo,7),mid=(lo+hi)/2;
 const x0=w>h?.16*h:.13*h,x1=w>h?w-.42*h:.80*h,st=(x1-x0)/Math.max(1,n.length-1),pt=n.map((m,i)=>[x0+i*st,(.47-(m-mid)/span*.34)*h]);
 const hw=Math.min(.11*h,st*.95),hh=hw*.72,sw=Math.max(1,.014*h),r=w>h?Math.min(16,h*.22):h*.22;let o='';
 for(let i=0;i<5;i++)o+=`<path d="M0 ${(.22+i*.12)*h}H${w}" stroke="#fff" stroke-opacity=".16" stroke-width="${Math.max(.75,h/90)}"/>`;
 o+=`<polyline points="${pt.map(p=>p.join()).join(' ')}" fill="none" stroke="#fff" stroke-opacity=".4" stroke-width="${Math.max(1,h*.012)}"/>`;
 for(const[x,y]of pt)o+=`<rect x="${x+hw*.45-sw}" y="${y-.22*h}" width="${sw}" height="${.22*h}" fill="#fff"/><ellipse cx="${x}" cy="${y}" rx="${hw/2}" ry="${hh/2}" transform="rotate(-20 ${x} ${y})" fill="#fff"/>`;
 const d=w>h?.24*h:.26*h,cx=w-.05*h-d/2-(w>h?3:0),cy=h-.05*h-d/2-(w>h?3:0);
 return `<svg class="cover" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" style="border-radius:${r}px${edge?';box-shadow:0 0 0 2px rgba(255,255,255,.35)':''}"><defs><linearGradient id="${id}" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#fff" stop-opacity=".14"/><stop offset=".5" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-opacity=".14"/></linearGradient></defs><rect width="${w}" height="${h}" fill="${c}"/><rect width="${w}" height="${h}" fill="url(#${id})"/>${o}<circle cx="${cx}" cy="${cy}" r="${d/2}" fill="#fff"/><text x="${cx}" y="${cy+d*.25}" text-anchor="middle" font-family="Inter" font-weight="800" font-size="${d*.7}" fill="${c}">${s.level}</text></svg>`;}

function render(SONGS,design,o){
 const W=innerWidth,narrow=W<600,side=W>1000,big=o.t>1.3,first=!!o.first,by=id=>SONGS.find(s=>s.id===id);
 document.documentElement.style.setProperty('--t',o.t||1); if(big)document.body.classList.add('t-large');
 // Example progress, the same in every picture.
 const prog=first?{}:{'first-spark':1,'amazing-grace':1,'ode-to-joy':1,'ember-hymn':1,'when-the-saints':[7,'Phrase 2, left hand'],'canon-in-d':[5,'Phrase 1, nearly full speed'],'night-drive':[3,'Phrase 1, hands together']};
 const goal=by(first?'first-spark':'when-the-saints'),lv=first?1:2;
 const comp=s=>s.composer.replace(/, (arr\.|easy piano|simplified)$/,'').replace(/, BWV \d+, simplified/,'');
 const pad=narrow?16:24;
 const state=s=>{const p=prog[s.id];return p===1?`<div class="done s13">${ic('tick',15)}Finished</div>`:p?`<div class="row s13 b6 blue" style="gap:7px;white-space:nowrap"><div class="bar" style="width:40px"><b style="width:${p[0]/s.steps*100}%"></b></div>${p[0]} of ${s.steps}</div>`:''};

 const chrome=()=>`<div class="status"><span>9:41</span><span>100%</span></div><div class="nav"><div class="pill"><i class="dot"></i>Connected</div>${narrow?'':`<div class="tabs"><span class="on">Songs</span><span>Theory</span><span>Progress</span><span>Settings</span></div>`}<div class="sp"></div><div class="btn" style="padding:0 4px">${ic('imp')}${narrow?'':'Import'}</div></div>`;
 const bottom=()=>narrow?`<div style="height:64px"></div><div class="btab">${[['songs','Songs',1],['book','Theory'],['chart','Progress'],['gear','Settings']].map(a=>`<div class="${a[2]?'on':''}">${ic(a[0],24)}${a[1]}</div>`).join('')}</div>`:'';
 const head=(q)=>narrow||big?`<div class="head" style="margin-bottom:8px"><h1 class="serif">Songs</h1></div><div class="row" style="gap:6px;margin-bottom:14px"><div class="search" style="flex:1;width:auto">${ic('find')}${q||'Title or composer'}</div><div class="btn" style="padding:0 8px">${ic('filter')}${big?'Filter':''}</div></div>`
  :`<div class="head"><h1 class="serif">Songs</h1><div class="search" style="${q?'color:var(--ink)':''}">${ic('find')}<span style="flex:1">${q||'Title or composer'}</span>${q?ic('x',16):''}</div><div class="btn" style="padding:0 6px">${ic('filter')}Filter</div></div>`;
 const week=()=>{const w=first?[0,0,0,0,0,0,0]:[1,0,1,1,1,0,0];return `<div class="week"><div class="s13 b6" style="opacity:.9;white-space:nowrap">Practised ${first?0:4} of the last 7 days</div><div style="white-space:nowrap;line-height:0">${w.map(x=>`<i class="${x?'on':''}"></i>`).join('')}</div></div>`};
 const today=(stack)=>{stack=stack||narrow||big;
  const words=`<div class="s15 b6">${first?'Bars 1–4, right hand':'Bars 9–10, both hands'}</div><div class="s15" style="opacity:.9;margin-top:2px">${first?'The easiest piece, and a good place to begin.':'Starts with a quick review of Ode to Joy.'}</div>`;
  const btns=`<div class="row" style="gap:10px;margin-top:13px;flex-wrap:wrap"><div class="btn w">${ic('play',17)}Open lesson · 10 min</div>${first?'':`<div class="btn o">Just carry on: ${prog[goal.id][1].replace('Phrase','phrase')}</div>`}</div>`;
  return stack?`<div class="today" style="display:block;padding:18px"><div class="eyebrow">Today’s lesson</div><div class="row" style="gap:13px;margin:7px 0 9px">${cover(goal,big?76:56,undefined,true)}<h2 class="serif" style="font-size:calc(${big?28:24}px*var(--t));margin:0">${goal.title}</h2></div>${words}${btns}<div style="margin-top:14px">${week()}</div></div>`
  :`<div class="today">${cover(goal,112,112,true)}<div class="sp"><div class="row"><div class="eyebrow sp">Today’s lesson</div>${week()}</div><h2 class="serif">${goal.title}</h2>${words}${btns}</div></div>`};
 const also=(stack)=>{stack=stack||narrow||big;const a=[];
  if(!first)a.push(`<div>${ic('again',22).replace('<svg','<svg style="color:var(--brand)"')}<div class="sp"><div class="b6 s15">Review Ode to Joy</div><div class="s13 g">Due today. Once through, full speed.</div></div><span class="blue">${ic('more',16)}</span></div>`);
  a.push(`<div>${ic('eye',22).replace('<svg','<svg style="color:var(--brand)"')}<div class="sp"><div class="b6 s15">Sight-read 8 new bars</div><div class="s13 g">C major, made for your level.</div></div><div class="btn s15" style="padding:0 4px">${ic('swap',17)}Another</div></div>`);
  return `<div class="also" style="${stack?'display:block':''}">${a.join('')}</div>`+(stack?'<style>.also>div+div{border-left:0;border-top:1px solid var(--line);padding-left:6px}</style>':'')};
 const h=(t,sub='',right='')=>`<div class="h"><h3 class="serif">${t}</h3><span class="s15 g clamp1">${sub}</span><span class="sp"></span>${right?`<span class="s15 b6 blue row" style="gap:3px;white-space:nowrap">${right}${ic('more',14)}</span>`:''}</div>`;
 const doing=['canon-in-d','night-drive'].map(by),finished=['first-spark','amazing-grace','ode-to-joy','ember-hymn'].map(by);
 const going=s=>`<div class="card row" style="gap:12px;padding:12px;min-width:0">${cover(s,56)}<div class="sp" style="min-width:0"><div class="serif ${big?'':'clamp1'}" style="font-size:calc(17px*var(--t))">${s.title}</div><div class="s13 g ${big?'':'clamp1'}" style="margin:2px 0 7px">Next: ${prog[s.id][1].replace('Phrase','phrase')}</div><div class="bar"><b style="width:${prog[s.id][0]/s.steps*100}%"></b></div></div><div class="play blue">${ic('play',19)}</div></div>`;
 const FIN=`${finished.length} finished`,goings=one=>`<div class="picks" style="grid-template-columns:${one?'minmax(0,1fr)':'repeat(2,minmax(0,1fr))'}">${doing.map(going).join('')}</div>`;
 const lead=mine=>side&&mine?`<div style="display:grid;grid-template-columns:1fr 350px;gap:26px"><div>${today()+also()}</div><div class="mine">${mine.replace(/repeat\(2,minmax\(0,1fr\)\)/,'minmax(0,1fr)')}</div></div>`:today()+also()+mine;

 // ---------- A: shelves by kind of music
 const kinds=['classical','rock','jazz','folk'];
 function A(){
  const picks=(first?['first-spark','when-the-saints','amazing-grace','ode-to-joy']:['schumann-foreign-lands','auld-lang-syne','piston-row','penny-rag']).map(by);
  const n=big||narrow?2:4,inner=W-2*pad,pw=Math.floor((inner-14*(n-1))/n);
  const stand=first?'':h('On your music stand','',FIN)+goings(narrow||big);
  const next=h(first?'Good first pieces':'Good next pieces',narrow||big?'':first?'All four at level 1':'New to you, at your level, one of each kind')+`<div class="picks" style="grid-template-columns:repeat(${n},minmax(0,1fr))">${picks.map(s=>`<div>${cover(s,narrow?92:side?116:108,pw)}<div class="serif clamp2" style="font-size:calc(17px*var(--t));line-height:1.18;margin-top:9px">${s.title}</div><div class="s13 g" style="margin-top:3px">${LOOK[s.style][1]} · ${s.bars} bars</div></div>`).join('')}</div>`;
  const tw=big?230:narrow?112:132,cw=tw-14;
  const shelf=k=>{const l=SONGS.filter(s=>s.style===k);let last=0;return h(LOOK[k][1],'',`See all ${l.length}`)+`<div class="shelf" style="margin-right:-${pad}px">${l.slice(0,side?10:8).map(s=>{const nw=s.level!==last;last=s.level;return `<div class="tile" style="width:${tw}px"><div class="lv s13">${nw?'Level '+s.level:''}</div>${cover(s,cw)}<div class="nm serif clamp2" data-three style="font-size:calc(15px*var(--t))">${s.title}</div><div style="margin-top:4px">${state(s)}</div></div>`}).join('')}</div>`};
  return lead(stand)+next+kinds.map(shelf).join('')+`<div class="s13 g" style="margin-top:22px">Levels are the app’s own estimate, not a teacher’s.</div>`;}
 const row=s=>`<div class="row" style="gap:12px;min-height:62px;border-top:1px solid var(--line)">${cover(s,46)}<div class="sp" style="min-width:0"><div class="serif clamp1" style="font-size:calc(17px*var(--t))">${s.title}</div><div class="s13 g clamp1">${comp(s)}</div></div>${state(s)}</div>`;
 const cols=(l,n,f)=>{const m=Math.ceil(l.length/n);return `<div style="display:grid;grid-template-columns:repeat(${n},minmax(0,1fr));column-gap:32px">${Array.from({length:n},(_,i)=>`<div>${l.slice(i*m,i*m+m).map(f).join('')}</div>`).join('')}</div>`};
 function seeAll(k){const l=SONGS.filter(s=>s.style===k);return `<div class="row blue b6" style="gap:2px;margin:2px 0 6px -6px">${ic('back',20)}Songs</div><div class="head" style="margin-bottom:12px"><h1 class="serif">${LOOK[k][1]}</h1><div class="btn" style="padding:0">Sort: easiest first</div></div><div class="chips">${kinds.map(x=>`<div class="chip ${x===k?'on':''}">${LOOK[x][1]}</div>`).join('')}<div class="chip">All 61</div></div>`+[1,2,3,4,5,6].map(v=>{const m=l.filter(s=>s.level===v);return m.length?h('Level '+v,LEVEL[v-1])+cols(m,narrow?1:2,row):''}).join('')}
 function results(q){const l=SONGS.filter(s=>(s.title+' '+s.composer).toLowerCase().includes(q.toLowerCase()));return h(`${l.length} songs`,'by title or composer')+cols(l,1,row)}

 // ---------- B: the songbook's contents page
 function B(){
  const az=o.order==='title';
  const strip=(one)=>first?'':h('Your bookmarks','',FIN)+goings(one);
  const ent=s=>`<div class="ent">${cover(s,38)}<div style="min-width:0;flex:0 1 auto"><div class="serif clamp1" style="font-size:16.500px">${s.title}</div><div class="s13 g clamp1">${comp(s)}</div></div><div class="lead"></div>${prog[s.id]?state(s):`<div class="s13 g" style="white-space:nowrap">${az?'Level '+s.level:s.bars+' bars'}</div>`}</div>`;
  const key=s=>s.title.replace(/^The /,'');
  const groups=az?Object.entries([...SONGS].sort((a,b)=>key(a).localeCompare(key(b))).reduce((g,s)=>{const c=key(s)[0];(g[c]=g[c]||[]).push(s);return g},{})):[1,2,3,4,5,6].map(v=>['Level '+v,SONGS.filter(s=>s.level===v),LEVEL[v-1]]);
  const seg=`<div class="seg">${['Level','Title','Composer','Kind'].map((t,i)=>`<span class="${(az?1:0)===i?'on':''}" style="${narrow?'padding:0 11px':''}">${t}</span>`).join('')}</div>`;
  const flat=az?groups.flatMap(([g,l])=>[{g},...l]):null;
  const cell=x=>x.g?`<div class="serif blue" style="font-size:20px;height:38px;padding-top:10px;border-bottom:1px solid var(--line)">${x.g}</div>`:ent(x);
  let cut=0,run=0;if(az)for(const[,g]of groups){if(run>=flat.length/2)break;run+=g.length+1;cut=run}
  const body=az?(narrow?cols(flat,1,cell):`<div class="two"><div style="min-width:0">${flat.slice(0,cut).map(cell).join('')}</div><div style="min-width:0">${flat.slice(cut).map(cell).join('')}</div></div>`):groups.map(([g,l,n])=>`<div class="row" style="gap:10px;align-items:baseline;border-bottom:1px solid var(--line);padding:14px 0 7px;margin-bottom:4px"><span class="serif" style="font-size:20px">${g}</span><span class="s13 g">${n}</span></div>`+cols(l,narrow?1:2,ent)).join('');
  const thumbs=`<div class="thumbs" style="right:-${pad+ (narrow?0:0)}px">${(az?groups.filter((_,i)=>i%2===0).slice(0,11).map(g=>g[0]):[1,2,3,4,5,6]).map((x,i)=>`<span class="${i===0?'on':''}" style="width:${pad}px${narrow?';font-size:12px':''}">${x}</span>`).join('')}</div>`;
  const sheet=`<div class="sheet" style="${narrow?'padding:14px 14px 8px':''}"><div class="row" style="gap:12px;flex-wrap:wrap"><span class="serif sp" style="font-size:24px">Contents</span>${seg}</div>${body}${thumbs}</div>`;
  if(side)return {left:today(true)+also(true)+strip(true),right:sheet};
  return today()+also()+strip(narrow)+`<div style="height:20px"></div>`+sheet;}

 // ---------- C: one level at a time
 function C(){
  const pip=s=>`<i class="${prog[s.id]===1?'f':prog[s.id]?'p':''}"></i>`;
  const step=v=>{const l=SONGS.filter(s=>s.level===v),f=l.filter(s=>prog[s.id]===1).length;return `<div class="step ${v===lv?'on':''}"><div class="row" style="gap:8px;align-items:baseline"><span class="serif" style="font-size:26px;line-height:1">${v}</span><span class="s13 b6 ${side?'':'clamp1'}">${side?LEVEL[v-1]:v===lv&&!narrow?'Your level':''}</span></div><div class="s13" style="margin-top:5px;opacity:.85;white-space:nowrap">${side||!f?l.length+' songs'+(f?`, ${f} finished`:''):`${f} of ${l.length} finished`}</div><div class="pips">${l.map(pip).join('')}</div></div>`};
  const l=SONGS.filter(s=>s.level===lv),cnt=k=>l.filter(s=>s.style===k).length;
  const cellC=s=>`<div class="big">${cover(s,64)}<div class="sp" style="min-width:0"><div class="serif" style="font-size:18px;line-height:1.2">${s.title}</div><div class="s13 g clamp1" style="margin:2px 0 4px">${comp(s)} · ${s.bars} bars</div><div class="s15 clamp2" style="line-height:1.32">${s.line}</div><div style="margin-top:5px">${state(s)}</div></div></div>`;
  const carry=first?'':h('Carry on','',FIN)+goings(narrow);
  const list=`<div class="h" style="margin-top:${side?0:22}px"><h3 class="serif">Level ${lv}</h3><span class="s15 g">${LEVEL[lv-1]}</span></div><div class="chips"><div class="chip on">All ${l.length}</div>${kinds.filter(cnt).map(k=>`<div class="chip">${LOOK[k][1]} <span class="g">${cnt(k)}</span></div>`).join('')}</div><div style="height:12px"></div>`+`<div class="${narrow?'one':'two'}" style="${narrow?'':'grid-template-columns:repeat(2,minmax(0,1fr))'}">${l.map(cellC).join('')}</div>`+(lv<6?`<div class="btn pale" style="margin-top:12px">Next: level ${lv+1}, ${LEVEL[lv].toLowerCase()} ${ic('more',15)}</div>`:'');
  if(side)return lead(carry)+`<div style="display:grid;grid-template-columns:270px 1fr;gap:28px;margin-top:22px"><div class="col" style="gap:8px">${[1,2,3,4,5,6].map(step).join('')}</div><div>${list}</div></div>`;
  return today()+also()+carry+h('Choose a level')+`<div style="display:grid;grid-template-columns:repeat(${narrow?3:6},minmax(0,1fr));gap:8px">${[1,2,3,4,5,6].map(step).join('')}</div>`+list;}

 const c=o.kind?seeAll(o.kind):o.q?results(o.q):{A,B,C}[design]();
 const top=o.kind?'':head(o.q);
 document.getElementById('app').innerHTML=chrome()+`<div class="page" style="padding:0 ${pad}px 28px">${top}${c.left?`<div style="display:grid;grid-template-columns:350px 1fr;gap:26px"><div>${c.left}</div><div style="min-width:0">${c.right}</div></div>`:c}</div>`+bottom();
}
