// Four screens for docs/TEACHING-PLAN.md, with the by-heart and Teach me pictures' own parts. Pictures only, not app code.
(()=>{
const nav=(b,t,s)=>`<div class="nav"><div class="back">${ic('back')}<span>${b}</span></div><div class="t">${t}${s?`<small>${s}</small>`:''}</div><div class="sp"></div><div class="pill"><i></i>Piano connected</div></div>`;
const turn=(t,s,on,done)=>`<div style="flex:1;border-radius:16px;padding:12px 18px;${on?'background:var(--brand);color:#fff':'background:var(--deep);color:var(--ink)'}"><div class="row" style="gap:10px">${done?tick(24):''}<b style="font-size:21px">${t}</b></div><div style="font-size:16px;margin-top:2px;${on?'':'color:var(--ink2)'}">${s}</div></div>`;
const numbers=s=>{const f=[5,3,1];return s.replace(/>L</g,()=>`>${f.shift()}<`);};
const music=()=>`<div class="music fade"><iframe id="music" src="${window.MUSIC}"></iframe></div>`;
// Part 1: the app plays the line first.
function first(){return status()+nav('Ode to Joy','Lesson 1 · Bars 1–4','Left hand')
 +`<div class="row" style="gap:12px;padding:10px 20px 14px;align-items:stretch">${turn('My turn','Listen, and watch the keys',true)}${turn('Your turn','Then you play the same bars',false)}</div>${music()}<div class="prog"><i style="width:40%"></i></div>
 <div style="padding:12px 24px 4px;flex:none">${bars(1)}</div>
 <div class="say" style="min-height:92px"><b>Now G. The thumb stays, two fingers step left.</b><span>Then it’s your turn: play the first chord to begin.</span></div>
 <div class="kbd">${numbers(keyboard(innerWidth-12,128,{dots:{47:'L',50:'L',55:'L'}}))}</div><div class="ctl"><div class="btn p">${ic('stop')}Stop</div><div class="btn">Skip: I know these bars</div><div class="btn">Slower</div></div>`;}
// Part 1: help goes, bar by bar, where it went well.
function less(){const cell=(n,free)=>`<div style="flex:1;border-radius:14px;padding:11px 14px;${free?'background:#E7F0E7':'background:#EADFE5'}"><div class="row" style="gap:8px">${free?tick(22):`<span style="width:22px;height:22px;border-radius:22px;background:var(--lh);display:grid;place-items:center;color:#fff;font-weight:700;font-size:13px">5</span>`}<b style="font-size:18px">Bar ${n}</b></div><div style="font-size:15.5px;margin-top:3px;color:var(--ink2)">${free?'music only':'dots on the keys'}</div></div>`;
 return status()+nav('Ode to Joy','Lesson 1 · Bars 1–4','Left hand')
 +`<div class="row" style="gap:12px;padding:10px 20px 14px;align-items:stretch">${turn('My turn','Done. Tap to hear it again',false,true)}${turn('Your turn','Again, with less help',true)}</div>${music()}<div class="prog"><i style="width:26%"></i></div>
 <div class="row" style="padding:14px 24px 4px;gap:12px;flex:none">${cell(1,1)}${cell(2,1)}${cell(3,1)}${cell(4,0)}</div>
 <div class="say" style="min-height:92px"><b>Bars 1 to 3 are yours: no dots on the keys now.</b><span>Bar 4 keeps its dots until you have it. After a slip they come back.</span></div>
 <div class="kbd">${keyboard(innerWidth-12,128,{})}</div><div class="ctl"><div class="btn p">${ic('stop')}Stop</div><div class="btn">${ic('eye')}Show the dots</div></div>`;}
// Part 2: a picture of the sound. Block = [letter, start, length, loudness].
const sound=(L,fill,gaps)=>{const w=716,h=92;let o=`<line x1="0" x2="${w}" y1="${h-26}" y2="${h-26}" stroke="#cfcdc6" stroke-width="2"/>`;
 for(const [n,x,l,v] of L)o+=`<rect x="${x}" y="${h-27-v}" width="${l}" height="${v}" rx="7" fill="${fill}"/><text x="${x+l/2}" y="${h-27-v/2+7}" font-size="20" font-weight="700" fill="#fff" text-anchor="middle">${n}</text>`;
 for(const [a,b] of gaps)o+=`<rect x="${a}" y="${h-79}" width="${b-a}" height="52" fill="none" stroke="#9A5B13" stroke-width="2.500" stroke-dasharray="5 4" rx="5"/><text x="${(a+b)/2}" y="${h-4}" font-size="17" font-weight="700" fill="#7A4508" text-anchor="middle">gap</text>`;
 return `<svg width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">${o}</svg>`;};
function touch(){const step=(n,t,k)=>`<div class="row" style="gap:8px;font-size:16px;font-weight:${k==='now'?700:500};color:${k==='later'?'var(--ink2)':'var(--ink)'}"><div style="width:30px;height:30px;border-radius:30px;display:grid;place-items:center;font-weight:700;font-size:15px;${k==='done'?'background:var(--ok);color:#fff':k==='now'?'background:var(--brand);color:#fff':'border:2px solid #C9C9CC'}">${k==='done'?'✓':n}</div>${t}</div>`;
 return status()+nav('Touch','Joined notes','About 3 minutes')+`<div class="page" style="flex:1;padding-top:14px;gap:18px"><div class="row" style="gap:20px;padding:0 4px">${step(1,'Hear two','done')}${step(2,'How','done')}${step(3,'Five notes','now')}${step(4,'In your song','later')}</div>
 <div class="box" style="display:flex;flex-direction:column;gap:18px;padding:28px"><div class="serif" style="font-size:36px">Two small gaps</div>
 <div style="font-size:21px;line-height:1.36">Let one key up only when the next one is down. It is like walking: one foot stays on the floor until the other has landed.</div>
 <div><div style="font-size:18px;font-weight:700;margin-bottom:4px">The sound to aim for</div>${sound([['C',0,144,46],['D',143,144,46],['E',286,144,46],['F',429,144,46],['G',572,144,46]],'#005F5B',[])}</div>
 <div><div style="font-size:18px;font-weight:700;margin-bottom:4px">Yours</div>${sound([['C',0,144,42],['D',143,144,48],['E',286,104,44],['F',429,100,34],['G',572,144,50]],'#4B8F8B',[[390,429],[529,572]])}</div>
 <div class="g" style="font-size:16px;margin-top:-6px">Long block: long note. Tall block: loud note.</div>
 <div class="row" style="gap:14px;background:var(--paper);border-radius:14px;padding:15px 18px"><b style="font-size:20px">One goal: no gaps, twice in a row</b><div class="sp"></div>${ring}${ring}</div>
 <div class="row" style="gap:14px;background:var(--brand);color:#fff;border-radius:16px;padding:17px 22px">${ic('keys',30)}<b style="font-size:23px">Play C to begin</b><div class="sp"></div><span style="font-size:17px;opacity:.9">no need to touch the screen</span></div>
 <div class="row" style="gap:12px"><div class="btn">${ic('ear')}Hear both again</div><div class="sp"></div><span class="g" style="font-size:17px">Next: this touch in bars 1–2 of your song</span></div></div>
 <div class="g" style="font-size:16px;padding:0 6px">The app hears your keys. It cannot see your hands.</div></div>`;}
// Part 3: today's lesson and the warm-ups that grow.
function today(){const part=(i,t,s,m,k)=>`<div class="row" style="gap:16px;padding:13px 0;${i>1?'border-top:1px solid var(--line)':''}"><div style="width:44px;height:44px;border-radius:44px;display:grid;place-items:center;font-weight:700;font-size:19px;${k==='done'?'background:var(--ok);color:#fff':k==='now'?'background:var(--brand);color:#fff':'border:2.500px solid #C9C9CC;color:var(--ink2)'}">${k==='done'?'✓':i}</div><div style="flex:1"><b style="font-size:21px">${t}</b><div class="g" style="font-size:17px;margin-top:2px">${s}</div></div><b style="font-size:18px;white-space:nowrap">${m} min</b></div>`;
 const rung=(n,t,s,k)=>`<div class="row" style="gap:12px;flex:0 0 calc(50% - 8px);padding:7px 0"><div style="width:32px;height:32px;border-radius:32px;display:grid;place-items:center;font-weight:700;font-size:15px;flex:none;${k==='done'?'background:var(--ok);color:#fff':k==='now'?'background:var(--brand);color:#fff':'border:2px solid #C9C9CC;color:var(--ink2)'}">${k==='done'?'✓':n}</div><div><b style="font-size:17px">${t}</b><div class="g" style="font-size:15px">${s}</div></div></div>`;
 return status()+nav('Songs','Today’s lesson')+`<div class="page" style="flex:1;gap:18px"><div class="box" style="padding:22px 26px 12px"><div class="serif" style="font-size:36px">20 minutes, one thing after another</div><div style="height:10px"></div>
 ${part(1,'Warm up','Five keys in G, then the chord',2,'done')}${part(2,'What stayed from yesterday?','Bars 1–4 of Ode to Joy, before any practice',2,'done')}${part(3,'Something new: the app leads','Bars 5–8. Bars 1–4 again, only the last bar is new',10,'now')}${part(4,'A minute of rhythm','Another day by ear, another day reading',1)}${part(5,'Play something you know','Amazing Grace. Nothing is marked',5)}</div>
 <div class="btn p big" style="align-self:stretch;min-height:70px;font-size:25px">Go on: bars 5–8</div>
 <div class="box" style="padding:20px 26px"><b style="font-size:21px">Your warm-ups grow with you</b><div class="g" style="font-size:16.5px;margin-top:3px">In the order of a music-school syllabus. From memory, slowly first.</div>
 <div style="display:flex;flex-wrap:wrap;gap:4px 16px;margin-top:12px">${rung(1,'Five keys, joined','each hand','done')}${rung(2,'Five keys, short and light','each hand','done')}${rung(3,'Five keys, then the chord','now in G','now')}${rung(4,'C major scale, one hand','the thumb goes under')}${rung(5,'C major scale, both hands','in opposite directions')}${rung(6,'One chord, three places','and so on, 12 in all')}</div></div></div>`;}
window.drawPlan=s=>{document.getElementById('app').innerHTML={first,less,touch,today}[s]();};
})();
