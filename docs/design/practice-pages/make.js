// node docs/design/practice-pages/make.js [name part] [folder]: draws the pictures in this folder (or only those whose name matches).
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');
const at=f=>path.join(__dirname,f),to=f=>path.join(process.argv[3]||__dirname,f),data=JSON.parse(fs.readFileSync(at('content.json')));
const U=[820,1180],S=[1180,820],N=[400,860],shots=[],boards=[['0-plan-side-by-side',['plan-A1-upright','A. Today’s piece'],['plan-B1-upright','B. One step at a time'],['plan-C1-upright','C. The timeline']],
 ...[['A','A. Today’s piece'],['B','B. One step at a time'],['C','C. The timeline']].map(([d,n])=>[`plan-${d}4-later`,[`plan-${d}4-half`,n+': half finished'],[`plan-${d}4-done`,'Finished'],[`plan-${d}4-first`,'A first day']]),
 ['0-rhythm-side-by-side',['rhythm-1-list-upright','Rhythm practice'],['rhythm-5-exercise','An exercise'],['rhythm-5-result','After tapping it']]];
for(const d of 'ABC'){const p=`plan-${d}`;
 shots.push([p+'1-upright','plan',U,{d}],[p+'2-sideways','plan',S,{d}],[p+'3-narrow','plan',N,{d}],[p+'4-half','plan',U,{d,state:'half'}],[p+'4-done','plan',U,{d,state:'done'}],[p+'4-first','plan',U,{d,state:'first'}],[p+'5-large-text','plan',U,{d,t:1.5,full:1}]);}
shots.push(['rhythm-1-list-upright','list',U,{}],['rhythm-2-list-sideways','list',S,{}],['rhythm-3-list-narrow','list',N,{}],['rhythm-4-list-first','list',U,{first:1}],
 ['rhythm-5-exercise','ex',U,{run:'ready'}],['rhythm-5-playing','ex',U,{run:'playing'}],['rhythm-5-result','ex',U,{run:'late'}],['rhythm-6-exercise-sideways','ex',S,{run:'playing'}],['rhythm-6-result-sideways','ex',S,{run:'clean'}],
 ['rhythm-7-exercise-narrow','ex',N,{run:'ready'}],['rhythm-7-result-narrow','ex',N,{run:'late'}],['rhythm-8-large-text','list',U,{t:1.5,full:1}],['rhythm-8-exercise-large','ex',U,{t:1.5,run:'ready',full:1}],['rhythm-9-piano','ex',U,{run:'ready',piano:1}],
 ['theory-1-upright','theory',U,{}],['theory-2-sideways','theory',S,{}],['theory-3-narrow','theory',N,{}],['theory-4-large-text','theory',U,{t:1.5}],['theory-5-first','theory',U,{first:1}]);
(async()=>{const b=await chromium.launch(),want=process.argv[2]||'';
 await Promise.all(shots.filter(s=>s[0].includes(want)).map(async([name,page,[w,h],o])=>{
  const p=await b.newPage({viewport:{width:w,height:h},deviceScaleFactor:2});
  p.on('pageerror',e=>{console.error(name,e.message);process.exitCode=1});
  await p.setContent(`<meta charset=utf8><style>@font-face{font-family:'Source Serif 4';font-weight:700;src:url(data:font/woff2;base64,${fs.readFileSync(at('../songs-page/source-serif-4-bold.woff2'),'base64')})}${fs.readFileSync(at('mock.css'))}</style><body><div id=app></div>`);
  for(const f of ['mock.js','mock2.js'])if(fs.existsSync(at(f)))await p.addScriptTag({content:fs.readFileSync(at(f),'utf8')});
  await p.evaluate(([d,a,o])=>render(d,a,o),[data,page,o]);await p.evaluate(()=>document.fonts.ready);
  console.log(name,await p.evaluate(()=>[document.body.scrollHeight,document.documentElement.scrollWidth]));
  await p.screenshot({path:to(name+'.jpg'),type:'jpeg',quality:86,fullPage:!!o.full||w===400});await p.close();}));
 for(const [name,...ps] of boards.filter(x=>x[0].includes(want))){const p=await b.newPage({viewport:{width:1800,height:940},deviceScaleFactor:1.5});
  await p.setContent(`<body style="margin:0;background:#C9C6BE;display:inline-flex;gap:24px;padding:24px;font:600 22px Inter,sans-serif">${ps.map(([f,t])=>`<div>${t}<img style="display:block;width:568px;margin-top:12px" src="data:image/jpeg;base64,${fs.readFileSync(to(f+'.jpg'),'base64')}"></div>`).join('')}`);
  await p.locator('body').screenshot({path:to(name+'.jpg'),type:'jpeg',quality:86});await p.close();}
 await b.close();})();
