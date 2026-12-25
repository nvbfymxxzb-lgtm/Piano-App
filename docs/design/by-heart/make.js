// node docs/design/by-heart/make.js [part of a name]: draws the pictures in this folder, the music with the app's own page.
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');
const at=f=>path.join(__dirname,f),notation='file://'+path.resolve(__dirname,'../../../App/PianoTutor/Resources/notation/notation.html');
const sizes={sideways:[1180,820],upright:[820,1180],narrow:[400,1180]},shots=[];
for(const s in sizes)for(const [i,state] of ['half','stuck','known'].entries())shots.push([`${i+1}-${{half:'half-hidden',stuck:'stuck',known:'known'}[state]}-${s}`,'practice',state,s]);
for(const s in sizes)shots.push([`4-song-page-${s}`,'song','new',s]);shots.push(['4b-song-page-begun-upright','song','begun','upright']);
// Bars 7 and 15 are the same music as bar 3, so they go when it goes: otherwise it could be read lower down the page.
const xml=fs.readFileSync(at('ode-to-joy.musicxml'),'utf8'),keys=(m,ks)=>ks.map(k=>m+':'+k);
(async()=>{const b=await chromium.launch(),want=process.argv[2]||'';
 const draw=async([name,screen,state,size])=>{const [w,h]=sizes[size],p=await b.newPage({viewport:{width:w,height:h},deviceScaleFactor:2});
  p.on('pageerror',e=>{console.error(name,e.message);process.exitCode=1});
  fs.writeFileSync(at(`.${name}.html`),`<!doctype html><meta charset=utf8><style>@font-face{font-family:'Source Serif 4';font-weight:700;src:url(data:font/woff2;base64,${fs.readFileSync(at('../songs-page/source-serif-4-bold.woff2'),'base64')})}${fs.readFileSync(at('mock.css'))}</style><body><div id=app></div><script>window.MUSIC=${JSON.stringify(notation)}</script><script src="mock.js"></script>`);
  await p.goto('file://'+at(`.${name}.html`));await p.evaluate(([a,o])=>render(a,o),[screen,state]);await p.evaluate(()=>document.fonts.ready);
  if(screen==='practice'){const f=await(await p.waitForSelector('#music')).contentFrame();await f.waitForFunction(()=>window.notation);
   await f.evaluate(async([xml,z])=>{await window.notation.load(xml,z,.75);window.notation.setRange(0,3)},[xml,1.5]);await f.addScriptTag({path:at('hide.js')});
   const all=await f.evaluate(()=>window.notation.keys()),of=(...ms)=>all.filter(k=>ms.includes(parseInt(k,10)));
   const first=of(2).filter(k=>k.endsWith(':0/1'));
   await f.evaluate(([done,now])=>{window.notation.mark(done,'correct');window.notation.setCurrent(now,false)},[state==='known'?of(0,1,2,3):of(0,1),state==='stuck'?first:[]]);
   await f.evaluate(([hid,here])=>{window.hideBars(hid,here);if(here!==null)window.notation.scrollToMeasure(here)},[state==='half'?[2,3,6,14]:state==='stuck'?[3]:[],state==='known'?null:2]);}
  await p.waitForTimeout(150);const over=await p.evaluate(()=>[document.documentElement.scrollWidth,innerWidth,document.getElementById('app').scrollHeight,innerHeight]);
  if(over[0]>over[1])console.log(name,'wider than the screen',over);
  await p.screenshot({path:at(name+'.jpg'),type:'jpeg',quality:86});await p.close();fs.unlinkSync(at(`.${name}.html`));};
 await Promise.all(shots.filter(s=>s[0].includes(want)).map(draw));await b.close();})();
