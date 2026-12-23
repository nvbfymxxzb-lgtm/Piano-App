// node docs/design/songs-page/make.js [name part]: draws every picture in this folder.
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');
const at=f=>path.join(__dirname,f),songs=JSON.parse(fs.readFileSync(at('songs.json')));
const U=[820,1180],S=[1180,820],N=[400,1180],shots=[];
for(const d of 'ABC'){const o=d==='B'?{order:'title'}:{};
 shots.push([`${d}1-upright`,d,U,{}],[`${d}2-upright-whole-page`,d,U,{full:1}],[`${d}3-sideways`,d,S,o],[`${d}4-narrow`,d,N,{}],[`${d}5-first-day`,d,U,{first:1}]);}
shots.push(['A6-see-all','A',U,{kind:'classical'}],['A7-search','A',[820,480],{q:'moon'}],['A8-large-text','A',U,{t:1.6,full:1}]);
async function board(b,name,pics,w,width){
 const p=await b.newPage({viewport:{width,height:600},deviceScaleFactor:2});
 await p.setContent(`<body style="margin:0;padding:20px;background:#CFCCC4;display:flex;gap:20px;font:600 20px Inter">${pics.map(([t,i])=>`<div>${t}<img style="display:block;margin-top:10px;width:${w}px;border-radius:14px" src="data:image/jpeg;base64,${i.toString('base64')}"></div>`).join('')}`);
 await p.waitForFunction(()=>[...document.images].every(i=>i.complete));
 await p.screenshot({path:at(name+'.jpg'),type:'jpeg',quality:86,fullPage:true});await p.close();}
(async()=>{const b=await chromium.launch(),want=process.argv[2]||'';
 await Promise.all(shots.filter(s=>s[0].includes(want)).map(async([name,d,[w,h],o])=>{
  const p=await b.newPage({viewport:{width:w,height:h},deviceScaleFactor:2});
  p.on('pageerror',e=>{console.error(name,e.message);process.exitCode=1});
  await p.setContent(`<meta charset=utf8><style>@font-face{font-family:'Source Serif 4';font-weight:700;src:url(data:font/woff2;base64,${fs.readFileSync(at('source-serif-4-bold.woff2'),'base64')})}${fs.readFileSync(at('mock.css'))}</style><body><div id=app></div><script>${fs.readFileSync(at('mock.js'))}</script>`);
  await p.evaluate(([s,d,o])=>render(s,d,o),[songs,d,o]);await p.evaluate(()=>document.fonts.ready);
  console.log(name,await p.evaluate(()=>[document.body.scrollHeight,document.documentElement.scrollWidth]));
  const jpg={type:'jpeg',quality:86},shot=x=>p.screenshot({...jpg,...x});
  if(w!==400)await shot({path:at(name+'.jpg'),fullPage:!!o.full});
  else{ // Narrow: the top of the page, and the same page scrolled down.
   const a=await shot({});await p.evaluate(()=>scrollTo(0,860));const b2=await shot({});
   await board(b,name,[['Opening the page',a],['Scrolled down',b2]],400,860);}
  await p.close();}));
 if(!want)await board(b,'0-side-by-side',[['A','A1-upright','Shelves'],['B','B1-upright','Songbook'],['C','C1-upright','One level at a time']].map(([l,f,n])=>[l+'. '+n,fs.readFileSync(at(f+'.jpg'))]),560,1760);
 await b.close();})();
