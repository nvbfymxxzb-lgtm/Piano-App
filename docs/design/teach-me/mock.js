// Draws three Teach me screens for Ode to Joy with the by-heart pictures' own parts. Pictures only, not app code.
const LH='var(--lh)',C=[48,52,55],G=[47,50,55];
// A few keys, F2 to C4, with a chord's fingers on them.
function keys(notes,w,h){const lo=41,hi=60,black=m=>[1,3,6,8,10].includes(m%12),wh=[];for(let m=lo;m<=hi;m++)if(!black(m))wh.push(m);
 const u=w/wh.length,x=m=>wh.indexOf(m)*u;let o='';wh.forEach(m=>{const on=notes.indexOf(m);o+=`<rect x="${x(m)+.5}" y=".5" width="${u-1}" height="${h-1}" rx="4" fill="${on>=0?'#EADFE5':'#fff'}" stroke="#8b8b90"/>`;
  if(on>=0)o+=`<circle cx="${x(m)+u/2}" cy="${h-20}" r="13" fill="${LH}"/><text x="${x(m)+u/2}" y="${h-14.500}" font-size="16" font-weight="700" fill="#fff" text-anchor="middle">${[5,3,1][on]}</text>`;});
 for(let m=lo;m<=hi;m++)if(black(m))o+=`<rect x="${x(m-1)+u*.7}" y="0" width="${u*.6}" height="${h*.58}" rx="2" fill="#111"/>`;return `<svg width="${w}" height="${h}">${o}</svg>`;}
const chip=(t,now)=>`<span style="display:inline-grid;place-items:center;min-width:46px;height:40px;padding:0 10px;border-radius:12px;font-weight:700;font-size:20px;${now?`background:${LH};color:#fff`:`background:#EADFE5;color:${LH}`}">${t}</span>`;
const bars=(now=-1)=>`<div class="row" style="gap:12px">${[['C'],['G'],['C'],['C','G']].map((b,i)=>`<div style="flex:1;text-align:center"><div class="row" style="justify-content:center;gap:6px">${b.map(c=>chip(c,i===now)).join('')}</div><div class="g" style="font-size:14px;margin-top:5px">bar ${i+1}</div></div>`).join('')}</div>`;
const lesson=(n,t,s,state)=>`<div class="row" style="gap:14px;padding:13px 0;border-top:1px solid var(--line)"><div class="ring" style="width:36px;height:36px;border-width:3px;border-color:${state?'var(--brand)':'#C9C9CC'};color:${state?'var(--brand)':'var(--ink2)'}">${n}</div><div><b style="font-size:18px">${t}</b><div class="g" style="font-size:16px">${s}</div></div></div>`;
function song(){return status()+`<div class="nav"><div class="back">${ic('back')}<span>Ode to Joy</span></div><div class="t">Teach me</div><div class="sp"></div><div class="pill"><i></i>Piano connected</div></div>
 <div class="page"><div class="box" style="display:flex;flex-direction:column;gap:14px"><div class="serif" style="font-size:34px">Ode to Joy, in 4 lessons</div>
 <div style="font-size:20px">It is 16 bars long, but there is less to learn than that:</div>
 <div style="font-size:19px;display:flex;flex-direction:column;gap:9px"><div>• <span class="lh">Left hand:</span> only two chords, C and G, back and forth.</div><div>• <span class="rh">Right hand:</span> five keys side by side, one finger each, nearly all the way.</div><div>• Bars 5–8 are bars 1–4 again with a new ending. They come back once more at the end.</div></div>
 <div class="row" style="gap:12px;margin-top:4px"><div class="btn p big">Start lesson 1</div><div class="btn big" style="font-weight:600;font-size:19px">${ic('ear')}Hear the song</div></div></div>
 <div class="box" style="padding-bottom:6px"><b style="font-size:20px">Lessons</b><div style="height:10px"></div>
 ${lesson(1,'Bars 1–4','Two chords in the left hand, and a tune that walks up and down · about 8 min',true)}${lesson(2,'Bars 5–8','You know this: only the last bar is new · about 3 min')}${lesson(3,'Bars 9–12','The new part: two chords in every bar · about 8 min')}${lesson(4,'Bars 13–16, then the whole song','The same as bars 5–8, then everything joined · about 5 min')}</div></div>`;}
function look(){return status()+`<div class="nav"><div class="back">${ic('back')}<span>Lessons</span></div><div class="t">Lesson 1 · Bars 1–4<small>Step 1 of 8</small></div><div class="sp"></div><div class="pill"><i></i>Piano connected</div></div>
 <div class="prog"><i style="width:12%"></i></div><div class="page" style="flex:1"><div class="box" style="display:flex;flex-direction:column;gap:20px;padding:26px">
 <div class="lh" style="font-size:17px">Left hand</div><div class="serif" style="font-size:34px;margin-top:-12px">Two chords, back and forth</div>
 <div style="font-size:21px">C, then G, then C again. In bar 4 both come in one bar.</div>${bars()}
 <div class="row" style="gap:26px;justify-content:center;margin-top:6px">${[['C',C],['G',G]].map(([n,k])=>`<div style="text-align:center"><b class="lh" style="font-size:22px">${n}</b><div style="height:8px"></div>${keys(k,322,150)}</div>`).join('')}</div>
 <div style="font-size:21px;background:var(--paper);border-radius:14px;padding:16px 18px"><b>The trick:</b> your thumb stays on G. The other two fingers step one key to the left, and then back.</div>
 <div class="row" style="gap:12px"><div class="btn big" style="font-weight:600;font-size:19px">${ic('ear')}Hear it</div><div class="sp"></div><div class="btn p big">Next: find the two chords</div></div></div>
 <div class="g" style="font-size:15px;padding:0 8px">Worked out by the app from the notes. Not checked by a teacher.</div></div>`;}
function play(){return status()+`<div class="nav"><div class="back">${ic('back')}<span>Lesson 1</span></div><div class="t">Ode to Joy<small>Bars 1–4 · left hand</small></div><div class="sp"></div><div class="pill"><i></i>Piano connected</div></div>
 <div class="strip"><b>Step 3 of 8 · Left hand, as written</b></div><div class="music fade"><iframe id="music" src="${window.MUSIC}"></iframe></div><div class="prog"><i style="width:30%"></i></div>
 <div style="padding:12px 24px 4px;flex:none">${bars(1)}</div>
 <div class="say" style="min-height:84px"><b>Now G. Thumb stays, two fingers step left.</b><span><span class="lh">Left hand:</span> fingers 5, 3 and 1 on B, D and G.</span></div>
 <div class="kbd">${keyboard(innerWidth-12,128,{dots:{47:'L',50:'L',55:'L'}})}</div><div class="ctl"><div class="btn p">${ic('stop')}Stop</div><b style="font-size:15px;font-weight:600">Left hand · Wait for me</b></div>`;}
function draw(s){document.getElementById('app').innerHTML={lessons:song,look,play}[s]();}
