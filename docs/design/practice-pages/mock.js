// Draws the proposals for the Practice plan, Rhythm practice and the Theory page's ways in. Pictures only, not app code.
// render(DATA, page, options). Everything said on a page comes from content.json, which PianoCore wrote.
const P={play:'<path d="M7 4.500v15l12.500-7.500z" fill="currentColor"/>',stop:'<rect x="6" y="6" width="12" height="12" rx="1.500" fill="currentColor"/>',
 tick:'<path d="M5 12.500l4.500 4.500L19 7.500" stroke-width="3"/>',more:'<path d="M9 5l7 7-7 7"/>',back:'<path d="M15 5l-7 7 7 7"/>',updown:'<path d="M8 9.500l4-4 4 4M8 14.500l4 4 4-4"/>',
 again:'<path d="M5 12a7 7 0 1 0 2.200-5.100M5 3.500v4.200h4.200"/>',review:'<path d="M12 4a8 8 0 1 1-7.600 5.500M4 4.500v5h5M12 8v4.500l3 2"/>',warmUp:'<path d="M12 3c.5 4 5 5.500 5 10.500a5 5 0 0 1-10 0c0-2 1-3 2-4 .3 1.500 1 2 1.700 2.200C10.500 8.500 10.500 5.500 12 3z"/>',
 focus:'<circle cx="12" cy="12" r="7.500"/><circle cx="12" cy="12" r="2.500" fill="currentColor"/>',check:'<circle cx="12" cy="12" r="8.500"/><path d="M8 12.500l3 3 5-6"/>',
 speaker:'<path d="M4 9.500v5h3.500L12 18.500v-13L7.500 9.500zM15.500 9a4.200 4.200 0 0 1 0 6M18 6.500a8 8 0 0 1 0 11"/>',tap:'<path d="M9 11.500V5.800a1.600 1.600 0 0 1 3.200 0V11l4.900 1c1.200.3 1.900 1.300 1.700 2.500l-.7 3.700a3 3 0 0 1-3 2.500h-2.900a3.600 3.600 0 0 1-2.700-1.200L5.700 15.500c-1-1.200.6-2.700 1.800-1.800L9 14.800"/><path d="M6.500 7.500a4.300 4.300 0 0 1 8.300-1.700"/>',
 keys:'<rect x="3.500" y="5.500" width="17" height="13" rx="1.500"/><path d="M9.200 5.500v7.500M14.800 5.500v7.500M9.200 13v5.500M14.800 13v5.500"/>',ear:'<path d="M7 9.500a5 5 0 0 1 10 0c0 3.500-3.500 4-3.500 7a2.800 2.800 0 0 1-5 1.500M10 10a2 2 0 0 1 4 0c0 1.500-1.500 1.700-1.500 3"/>',
 metro:'<path d="M8.500 4.500h7l3.500 15H5zM6.200 14.500h11.600M12 14.500l5-8"/>',book:'<path d="M7 4h11v16H7a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2zM5 17.500a2 2 0 0 1 2-1.500h11"/>',hand:'<path d="M7 12V7a1.300 1.300 0 0 1 2.600 0v4V5a1.300 1.300 0 0 1 2.600 0v6V5.500a1.300 1.300 0 0 1 2.600 0V12V8a1.300 1.300 0 0 1 2.600 0v7a5.500 5.500 0 0 1-5.500 5.500c-3 0-4.300-1.500-5.500-3.500L4.500 13.500c-.6-1.200 1-2.300 2.500-.5z"/>',
 bars:'<path d="M5 14h3.500v5H5zM10.200 10h3.500v9h-3.500zM15.500 5H19v14h-3.500z" fill="currentColor"/>',notes:'<path d="M8 17V6l9-2v11"/><circle cx="6" cy="17" r="2.300" fill="currentColor"/><circle cx="15" cy="15" r="2.300" fill="currentColor"/>',arrow:'<path d="M4 12h16M15 7l5 5-5 5"/>'};
const ic=(n,s=22)=>`<svg width="${s}" height="${s}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${P[n]}</svg>`;
const LOOK={classical:'#404790',folk:'#296E52',jazz:'#9E5714',rock:'#A32B33'};let gid=0;
function cover(s,h){ // SongCover.swift's drawing, as in docs/design/songs-page/mock.js
 const c=LOOK[s.style],id='g'+gid++,n=s.melody.slice(0,h>=90?8:7),lo=Math.min(...n),hi=Math.max(...n),span=Math.max(hi-lo,7),mid=(lo+hi)/2,st=.67*h/(n.length-1),pt=n.map((m,i)=>[.13*h+i*st,(.47-(m-mid)/span*.34)*h]),hw=Math.min(.11*h,st*.95),sw=Math.max(1,.014*h);let o='';
 for(let i=0;i<5;i++)o+=`<path d="M0 ${(.22+i*.12)*h}H${h}" stroke="#fff" stroke-opacity=".16"/>`;
 o+=`<polyline points="${pt.map(p=>p.join()).join(' ')}" fill="none" stroke="#fff" stroke-opacity=".4"/>`;
 for(const[x,y]of pt)o+=`<rect x="${x+hw*.45-sw}" y="${y-.22*h}" width="${sw}" height="${.22*h}" fill="#fff"/><ellipse cx="${x}" cy="${y}" rx="${hw/2}" ry="${hw*.36}" transform="rotate(-20 ${x} ${y})" fill="#fff"/>`;
 const d=.26*h,k=h-.05*h-d/2;
 return `<svg width="${h}" height="${h}" style="border-radius:${h*.22}px"><defs><linearGradient id="${id}" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#fff" stop-opacity=".14"/><stop offset=".5" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-opacity=".14"/></linearGradient></defs><rect width="${h}" height="${h}" fill="${c}"/><rect width="${h}" height="${h}" fill="url(#${id})"/>${o}<circle cx="${k}" cy="${k}" r="${d/2}" fill="#fff"/><text x="${k}" y="${k+d*.25}" text-anchor="middle" font-family="Inter" font-weight="800" font-size="${d*.7}" fill="${c}">${s.level}</text></svg>`;}

// The rhythm picture: the notes on one line, a dot for every tap, a ring where you stay silent, and the count.
// Marks from a graded run take the dots' place. Meant for SwiftUI's Canvas: no web view.
function rhythm(ex,W,o={}){
 const s=o.s||1,bars=o.bar!=null?[o.bar]:[0,1],lines=o.two?2:1,H=(o.counts===false?80:164)*s,eighth=ex.notes.some(n=>n.len<.2);
 const pad=(o.sig===false?6:48)*s,out=[],perLine=o.two?1:bars.length;let k=0;
 bars.forEach((b,i)=>{const line=o.two?i:0,col=o.two?0:i,Y=line*H,y=(o.counts===false?50:58)*s,bw=(W-pad-8*s)/perLine,x0=pad+col*bw,inset=(bw>260*s?26:18)*s,st=(bw-inset-4*s)/8,X=on=>x0+inset+on*8*st+(st*.18);
  out.push(`<g transform="translate(0 ${Y})">`);
  if(col===0){out.push(`<path d="M${(o.sig===false?2:36)*s} ${y}H${pad+perLine*bw}" stroke="#1B2233" stroke-width="${1.4*s}"/>`);
   if(o.sig!==false)out.push(`<text x="${20*s}" y="${y-3*s}" text-anchor="middle" font-family="'Source Serif 4'" font-weight="700" font-size="${27*s}" fill="#1B2233">4</text><text x="${20*s}" y="${y+20*s}" text-anchor="middle" font-family="'Source Serif 4'" font-weight="700" font-size="${27*s}" fill="#1B2233">4</text>`);}
  out.push(`<path d="M${x0+bw} ${y-20*s}V${y+20*s}" stroke="#1B2233" stroke-width="${1.6*s}"/>`);
  const ns=ex.notes.filter(n=>n.bar===b),r=8.500*s,up=42*s,head=x=>`<ellipse cx="${x}" cy="${y}" rx="${r}" ry="${r*.72}" transform="rotate(-20 ${x} ${y})" fill="#1B2233"/>`;
  ns.forEach((n,j)=>{const x=X(n.on);out.push(head(x)+`<path d="M${x+r*.9} ${y-2*s}V${y-up}" stroke="#1B2233" stroke-width="${2*s}"/>`);
   if(n.len<.2&&ns[j+1]&&ns[j+1].len<.2&&Math.floor(n.on*4)===Math.floor(ns[j+1].on*4))out.push(`<path d="M${x+r*.9-s} ${y-up+3*s}H${X(ns[j+1].on)+r*.9+s}" stroke="#1B2233" stroke-width="${6*s}"/>`);
   if(n.tieIn){const a=X(ns[j-1].on);out.push(`<path d="M${a+3*s} ${y+11*s}Q${(a+x)/2} ${y+23*s} ${x-3*s} ${y+11*s}Q${(a+x)/2} ${y+18.500*s} ${a+3*s} ${y+11*s}z" fill="#1B2233"/>`)}});
  for(let q=0;q<4;q++)if(!ns.some(n=>n.on<=q/4+.001&&n.on+n.len>q/4+.001)){const x=X(q/4);out.push(`<path transform="translate(${x} ${y}) scale(${1.150*s})" d="M-4-17 5-6C1-1 1 2 7 9 1 6-4 8 0 16-10 10-8 2 0 4L-6-4C-1-8-1-12-4-17z" fill="#1B2233"/>`)}
  if(o.counts!==false){const dy=y+42*s,cy=y+72*s;
   for(let q=0;q<8;q++){const on=q/8,n=ns.find(n=>Math.abs(n.on-on)<.01),hit=n&&!n.tieIn,beat=q%2===0,x=X(on);if(!beat&&!eighth)continue;
    let m=hit&&o.marks?o.marks[k]:null;if(hit)k++;const c={onTime:'#2E7D32',early:'#B35A00',late:'#B35A00',missed:'#B35A00'}[m&&m.c];
    if(hit&&!m)out.push(`<circle cx="${x}" cy="${dy}" r="${8.500*s}" fill="#1B2233"/>`);
    else if(m&&m.c==='onTime')out.push(`<circle cx="${x}" cy="${dy}" r="${10.500*s}" fill="${c}"/><path d="M${x-4.500*s} ${dy+.3*s}l${3.200*s} ${3.200*s} ${6*s}-${6.500*s}" fill="none" stroke="#fff" stroke-width="${2.200*s}" stroke-linecap="round" stroke-linejoin="round"/>`);
    else if(m&&m.c==='missed')out.push(`<circle cx="${x}" cy="${dy}" r="${9.500*s}" fill="none" stroke="${c}" stroke-width="${2.500*s}" stroke-dasharray="${4*s} ${3.500*s}"/>`);
    else if(m){const d=(m.off<0?-1:1)*Math.min(.26*st,10*s);out.push(`<circle cx="${x}" cy="${dy}" r="${9.500*s}" fill="none" stroke="#1B2233" stroke-opacity=".3" stroke-width="${1.500*s}"/><circle cx="${x+d}" cy="${dy}" r="${9*s}" fill="${c}"/>`)}
    else if(beat)out.push(`<circle cx="${x}" cy="${dy}" r="${7.500*s}" fill="none" stroke="#1B2233" stroke-opacity=".38" stroke-width="${1.800*s}"/>`);
    out.push(`<text x="${x}" y="${cy}" text-anchor="middle" font-family="Inter" font-weight="${hit?700:500}" font-size="${(beat?17:14)*s}" fill="${hit?'#1B2233':'#77777C'}">${beat?q/2+1:'and'}</text>`);
    if(m&&m.c!=='onTime')out.push(`<text x="${x}" y="${cy+21*s}" text-anchor="middle" font-family="Inter" font-weight="700" font-size="${14*s}" fill="${c}">${m.c==='missed'?'no tap':m.c}</text>`);}}
  out.push('</g>');});
 return `<svg width="${W}" height="${H*lines}" viewBox="0 0 ${W} ${H*lines}">${out.join('')}</svg>`;}

function render(D,page,o={}){
 const W=innerWidth,narrow=W<600,side=W>1000,big=(o.t||1)>1.3,app=document.getElementById('app'),pad=narrow?16:24,inner=W-2*pad;
 document.documentElement.style.setProperty('--t',o.t||1);
 const music=(k,w,h)=>{const m=D.music[k],z=Math.min(w/m.w,h/m.h);return `<div class="music" style="width:${m.w*z}px;height:${m.h*z}px;margin:0 auto">${m.svg}</div>`};
 const chrome=(left,mid='',right='')=>`<div class="status"><span>9:41</span><span>100%</span></div><div class="nav" style="padding:0 ${pad}px"><span class="row" style="gap:3px">${left}</span><span class="mid">${mid}</span><span>${right}</span></div>`;
 const put=(nav,body)=>app.innerHTML=nav+`<div class="page" style="padding:0 ${pad}px 28px">${body}</div>`;
 const tickC=s=>`<span class="tick" style="width:${s}px;height:${s}px">${ic('tick',s*.62)}</span>`;

 // ---------------------------------------------------------------- Practice plan
 const state=o.state||'start',plan=(state==='first'?D.first:D['ode'+(o.min||10)]).filter(i=>i.kind!=='reflect'),goal=D.songs[state==='first'?'first-spark':'ode-to-joy'];
 const nowI=state==='half'?plan.findIndex(i=>i.kind==='focus'):0,doneAll=state==='done',focus=plan.find(i=>i.kind==='focus'),total=o.min||10;
 const bars=i=>i.bars?`Bars ${i.bars[0]}–${i.bars[1]}`:"",how=i=>i.mode==='wait'?'at your own pace':`in time at ${i.tempo}%`;
 const left=plan.slice(nowI).reduce((a,i)=>a+i.minutes,0);
 const say=i=>({review:{n:'Review',h:i.song,l:`${bars(i)}, ${i.hand}, ${how(i)}`,d:'Play it once with note names and hand cues hidden.'},
  warmUp:{n:'Warm up',h:'C major',l:`The scale, then ${(i.chords||[]).filter((c,j,a)=>a.indexOf(c)===j).join(', ').replace(/, ([^,]*)$/,' and $1')} chords`,d:'The scale, then the chords the piece uses most. Nothing is saved to the song.'},
  focus:{n:'Focus',h:i.bars&&bars(i),l:`${(i.hand||'').replace(/^./,c=>c.toUpperCase())}, ${how(i)}`,d:i.detail},
  check:{n:'Check',h:'The same bars, without help',l:'Hand guide and note names hidden',d:i.detail}})[i.kind];
 const st=j=>doneAll||j<nowI?'done':j===nowI?'now':'todo';
 const lens=(w)=>`<div class="seg" style="${w?`width:${w}px`:''}">${[5,10,20].map(m=>`<span class="${m===total?'on':''}">${m} min</span>`).join('')}</div>`;
 const startWord=state==='half'?'Continue':'Start';
 const lookBack=state==='start'?'Begins with a short review of When the Saints Go Marching In.':'';
 const ask=(stack)=>`<div class="row" style="gap:18px;align-items:center">${tickC(big?72:60)}<div class="sp"><div class="serif f34">You passed the check without help.</div><div class="f19 g" style="margin-top:6px">${goal.title} · ${bars(focus)}, ${focus.hand}</div></div></div>
  <div class="rule" style="margin:20px 0 16px"></div><div class="f22 b6">How did it go?</div><div style="display:grid;grid-template-columns:${stack||narrow||big?'1fr':'repeat(3,1fr)'};gap:12px;margin-top:12px">${['Easy','About right','Hard'].map(x=>`<div class="btn" style="min-height:64px">${x}</div>`).join('')}</div><div class="f19" style="margin-top:18px">${D.next[3]}</div>`;
 const planNav=chrome(doneAll?'Done':'Leave');
 const title=(t,r='')=>`<div class="row" style="margin:0 0 14px;gap:14px;flex-wrap:wrap"><h1 class="serif f34 sp">${t}</h1>${r}</div>`;
 const change=`<span class="txt">Change song ${ic('updown',18)}</span>`;
 const musicKey=state==='first'?(narrow||big||side?'spark2':'spark'):'ode';

 function planA(){
  const why=`<div class="f17 g" style="margin-top:4px">${state==='first'?D.firstToday.reason:'The spot that has caught you most lately.'}</div>`;
  const facts=`<div class="sp"><div class="serif f34">${goal.title}</div><div class="f22 b6" style="margin-top:6px">${bars(focus)}, ${focus.hand}</div>${narrow||big?'':why}</div>`;
  const cw=(side?620:inner)-40-2,mh=narrow?170:side?220:big?230:236;
  const firstUp={review:`First, a ${plan[0].minutes}-minute review`,warmUp:`First, a ${plan[0].minutes}-minute warm-up`}[plan[0].kind];
  const btn=`<div class="btn p" style="width:100%;min-height:76px;gap:16px">${ic('play',28)}<div style="text-align:left"><div style="font-size:calc(22px*var(--t));line-height:1.2">${state==='half'?'Continue':'Start the lesson'}</div><div class="f17" style="font-weight:500;opacity:.92">${state==='half'?`Step ${nowI+1}: focus on these bars`:firstUp}</div></div></div>`;
  const len=state==='half'?`<div class="row g f17" style="margin-top:14px;justify-content:center">About ${left} minutes left</div>`:`<div class="row" style="gap:14px;margin-top:14px;flex-wrap:wrap"><span class="f17 g ${narrow?'':'nw'}">Time you have</span><div class="sp" style="min-width:${big?420:240}px">${lens()}</div></div>`;
  const hero=`<div class="card" style="padding:${narrow?16:20}px">${doneAll?ask(side):`<div class="row" style="gap:18px;align-items:${narrow||big?'flex-start':'center'};flex-wrap:${big?'wrap':'nowrap'}">${cover(goal,narrow?64:92)}${facts}${narrow||big?'':change}</div>${narrow||big?change:''}
   <div style="margin:${narrow?6:16}px 0 ${narrow?10:14}px;padding:14px 0;border-radius:14px;box-shadow:inset 0 0 0 1px var(--line)">${music(musicKey,cw-(narrow?16:60),mh)}</div>${narrow||big?why+'<div style="height:14px"></div>':''}${btn}${len}`}</div>`;
  const icon=(i,j,s)=>st(j)==='done'?tickC(s):`<span class="num" style="width:${s}px;height:${s}px;font-size:${s*.5}px;${st(j)==='now'?'background:var(--ink);color:#fff':''}">${j+1}</span>`;
  const word=j=>st(j)==='done'?'<span class="ok b6">Passed</span>':'';
  const tile=(i,j)=>{const w=say(i);return `<div class="card col" style="padding:16px;min-height:296px;${''}"><div class="row" style="justify-content:space-between">${icon(i,j,34)}<span class="f17 b6 g nw">${i.minutes} min</span></div><div class="f17 b6" style="margin-top:14px">${w.n}</div><div class="serif f19" style="margin-top:3px">${w.h}</div><div class="f17 g" style="margin:6px 0 12px;line-height:1.28">${w.l}</div><span class="sp"></span><div class="row" style="justify-content:space-between"><div class="go">${ic(st(j)==='done'?'again':'play',21)}</div>${word(j)}</div></div>`};
  const line=(i,j)=>{const w=say(i);return `<div class="row ${j?'rule':''}" style="gap:14px;padding:14px 0;align-items:${big?'flex-start':'center'}">${icon(i,j,big?44:36)}<div class="sp"><div class="f17"><span class="b6">${w.n}</span><span class="g"> · ${i.minutes} min</span>${st(j)==='done'?' <span class="ok b6">· Passed</span>':''}</div><div class="serif f19" style="margin-top:2px">${w.h}</div><div class="f17 g" style="margin-top:2px">${w.l}</div></div><div class="go">${ic(st(j)==='done'?'again':'play',21)}</div></div>`};
  const head=`<div class="hd" style="${side?'margin-top:0':''}"><h2 class="serif f26">${doneAll?'What you did':'The steps'}</h2><span class="f17 g">${doneAll?`${plan.length} of ${plan.length} practised`:state==='half'?`${nowI} of ${plan.length} practised`:`${total} minutes in all`}</span></div>`;
  const rows=narrow||big||side,list=rows?`<div class="card" style="padding:4px ${narrow?14:20}px">${plan.map(line).join('')}</div>`:`<div style="display:grid;grid-template-columns:repeat(${plan.length},1fr);gap:12px">${plan.map(tile).join('')}</div>`;
  const foot=doneAll?'':`<div class="f17 g" style="margin:16px 4px 0">Play at your own pace. Tap any step to start there. For hands-free repeats, choose In time and open Loop during Focus.</div>`;
  put(planNav,title(doneAll?'Lesson recap':'Today’s lesson')+(side?`<div style="display:grid;grid-template-columns:620px 1fr;gap:24px;align-items:start"><div>${hero}</div><div>${head}${list}${foot}</div></div>`:hero+head+list+foot));}

 function planB(){
  const i=plan[Math.min(nowI,plan.length-1)],w=say(i),key=i.kind==='review'?(side?'saints':'saints2'):i.kind==='focus'?musicKey:null;
  const strip=`<div class="row" style="gap:6px;margin-bottom:18px">${plan.map((p,j)=>`<div style="flex:${narrow||big?1:Math.max(1.900,p.minutes)} 1 0;min-width:0"><div style="height:10px;border-radius:10px;background:${st(j)==='done'?'var(--ok)':st(j)==='now'?'var(--brand)':'#DAD7CF'}"></div><div class="row blue ${st(j)==='now'?'b6':''} ${narrow?'f13':'f17'}" style="min-height:44px;gap:5px;white-space:nowrap">${st(j)==='done'?`<span class="ok">${ic('tick',16)}</span>`:''}${say(p).n}${narrow||big||st(j)==='done'?'':`<span class="g" style="font-weight:400">${p.minutes} min</span>`}</div></div>`).join('')}</div>`;
  const sng=i.songId?D.songs[i.songId]:goal,cw=inner-(side?470:48)-2;
  const text=`<div class="f19 b6 g">Step ${nowI+1} of ${plan.length} · ${w.n} · ${i.minutes} min</div><div class="row" style="gap:18px;margin-top:14px;align-items:flex-start">${cover(sng,narrow?60:92)}<div class="sp"><div class="serif" style="font-size:calc(${narrow?28:38}px*var(--t))">${i.kind==='warmUp'?'Warm up in C major':sng.title}</div><div class="f22 b6" style="margin-top:8px">${i.kind==='warmUp'?w.l:`${bars(i)}, ${i.hand}`}</div></div></div>`;
  const pic=key?`<div style="padding:20px 0">${music(key,cw,side?300:narrow?210:big?300:360)}</div>`:`<div style="height:20px"></div>`;
  const tell=`<div class="f19" style="margin-bottom:18px">${w.d}</div>`,btn=`<div class="btn p" style="width:100%;min-height:84px;font-size:calc(26px*var(--t))">${ic('play',28)}${startWord}</div>`;
  const main=doneAll?`<div class="card" style="padding:28px">${ask()}</div><div class="hd"><h2 class="serif f26">Play a step again</h2></div><div class="card" style="padding:4px 20px">${plan.map((p,j)=>`<div class="row ${j?'rule':''}" style="gap:14px;padding:14px 0">${tickC(36)}<div class="sp"><div class="f17"><span class="b6">${say(p).n}</span><span class="g"> · ${p.minutes} min</span> <span class="ok b6">· Passed</span></div><div class="serif f19" style="margin-top:2px">${say(p).h}</div></div><div class="go">${ic('again',21)}</div></div>`).join('')}</div>`:`<div class="card" style="padding:${narrow?18:24}px">${side?`<div style="display:grid;grid-template-columns:1fr 380px;gap:32px;align-items:center"><div>${text}${pic}</div><div>${tell}${btn}</div></div>`:text+pic+tell+btn}</div>`;
  const nx=plan[nowI+1];
  const then=doneAll||!nx?'':`<div class="row" style="gap:12px;padding:16px 6px;min-height:64px"><span class="g f19">Then</span><span class="f19 b6 sp">${say(nx).n}: ${say(nx).h}</span><span class="g f17 nw">${nx.minutes} min</span></div>`;
  const foot=doneAll?'':`<div class="rule" style="padding-top:12px;${side?'display:grid;grid-template-columns:1fr 420px;gap:24px;align-items:center':''}"><div class="row" style="gap:14px;min-height:56px">${cover(goal,44)}<div class="sp"><div class="f15 g">Today’s song</div><div class="serif f19">${goal.title}</div></div>${change}</div>${state==='half'?'':`<div style="margin-top:${side?0:10}px">${lens()}</div>`}</div>`;
  put(planNav,title(doneAll?'Lesson recap':'Today’s lesson',doneAll||narrow?'':`<span class="f19 g">${state==='half'?`About ${left} minutes left`:`${total} minutes`}</span>`)+strip+main+then+foot);}

 function planC(){
  const head=`<div class="row" style="gap:16px;margin-bottom:18px;flex-wrap:wrap">${cover(goal,narrow?60:76)}<div class="sp"><div class="serif f34">${goal.title}</div><div class="f19 g">${bars(focus)}, ${focus.hand}</div></div>${narrow?'':change}</div>${narrow?change:''}`;
  const bar=doneAll?'':`<div class="row" style="gap:14px;margin-bottom:20px;flex-wrap:wrap">${state==='half'?`<span class="f19 b6 sp">About ${left} minutes left</span>`:`<div class="sp" style="min-width:260px">${lens()}</div>`}<div class="btn p" style="flex:1 1 ${narrow||big?'100%':'0'};min-height:64px;font-size:calc(22px*var(--t))">${ic('play',24)}${startWord}</div></div>`;
  let at=0;const px=narrow?46:big?60:76,floor=narrow?92:big?150:92;
  const cKey=state==='first'?'spark2':musicKey,block=(i,j,h)=>{const w=say(i),f=i.kind==='focus',d=st(j)==='done';return `<div class="card ${''}" style="padding:12px 16px;height:${h};min-height:${floor}px;${d?'background:#F0F4EC':''}"><div class="row" style="gap:14px;align-items:${side?'flex-start':'center'}">${d?tickC(32):`<span>${ic(i.kind,30)}</span>`}<div class="sp"><div class="f17"><span class="b6">${w.n}</span> <span class="g">· ${i.minutes} min</span></div><div class="serif f19">${w.h}</div>${narrow&&!f?'':`<div class="f17 g">${w.l}</div>`}</div>${side&&i.minutes<3?'':`<div class="go">${ic(d?'again':'play',20)}</div>`}</div>${f&&!d?`<div style="padding-top:14px">${music(cKey,side?470:inner-(narrow?90:130),side?230:narrow?120:state==='first'?360:250)}</div>`:''}${side&&i.minutes<3?`<div class="go" style="margin-top:12px">${ic(d?'again':'play',20)}</div>`:''}</div>`};
  const tall=(i,j)=>{const w=say(i),f=i.kind==='focus',d=st(j)==='done';return `<div class="card col" style="padding:18px;height:404px;${d?'background:#F0F4EC':''}"><div class="row" style="justify-content:space-between">${d?tickC(32):ic(i.kind,32)}<span class="f17 b6 g">${i.minutes} min</span></div><div class="f17 b6" style="margin-top:12px">${w.n}</div><div class="serif f22" style="margin-top:2px">${w.h}</div><div class="f17 g" style="margin-top:6px">${w.l}</div>${f&&!d?`<div class="sp" style="padding-top:8px">${music(musicKey,430,180)}</div>`:'<span class="sp"></span>'}<div class="go">${ic(d?'again':'play',21)}</div></div>`};
  const v=plan.map((i,j)=>{const t0=at;at+=i.minutes;const h=doneAll?floor:Math.max(floor,i.minutes*px);return `<div class="row" style="align-items:stretch;gap:14px;margin-bottom:8px"><div class="f17 b6 g" style="width:${big?64:44}px;text-align:right;border-right:3px solid ${st(j)==='done'?'var(--ok)':'#D3CFC5'};padding-right:10px">${t0}</div><div class="sp">${block(i,j,'auto').replace('min-height:'+floor,'min-height:'+h)}</div></div>`}).join('')+`<div class="row" style="gap:14px"><div class="f17 b6 g" style="width:${big?64:44}px;text-align:right;padding-right:13px">${total}</div><span class="f15 g">minutes</span></div>`;
  at=0;const hz=`<div class="row" style="align-items:stretch;gap:10px">${plan.map((i,j)=>{const t0=at;at+=i.minutes;return `<div class="col" style="flex:${Math.max(i.minutes,1.900)} 1 0;min-width:0"><div class="f17 b6 g" style="border-bottom:3px solid ${st(j)==='done'?'var(--ok)':'#D3CFC5'};padding-bottom:4px;margin-bottom:10px">${t0} min</div>${tall(i,j)}</div>`}).join('')}</div>`;
  put(planNav,title(doneAll?'Lesson recap':'Today’s lesson')+(doneAll?`<div class="card" style="padding:24px;margin-bottom:22px">${ask()}</div>`:head+bar)+(side?hz:v));}

 if(page==='plan')return({A:planA,B:planB,C:planC})[o.d]();
 if(window.more)return window.more({D,page,o,W,narrow,side,big,pad,inner,chrome,put,title,tickC});
}
