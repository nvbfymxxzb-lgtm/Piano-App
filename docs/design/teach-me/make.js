// node docs/design/teach-me/make.js: draws the three pictures here, the music with the app's own page.
const {chromium}=require('playwright'),fs=require('fs'),path=require('path'),at=f=>path.join(__dirname,f),old=f=>at('../by-heart/'+f);
const notation='file://'+at('../../../App/PianoTutor/Resources/notation/notation.html'),xml=fs.readFileSync(old('ode-to-joy.musicxml'),'utf8');
(async()=>{const b=await chromium.launch();await Promise.all(['lessons','look','play'].map(async(s,i)=>{const p=await b.newPage({viewport:{width:820,height:s==='play'?1180:s==='look'?900:860},deviceScaleFactor:2}),f=at(`.${s}.html`);
 p.on('pageerror',e=>{console.error(s,e.message);process.exitCode=1});
 fs.writeFileSync(f,`<!doctype html><meta charset=utf8><style>@font-face{font-family:'Source Serif 4';font-weight:700;src:url(data:font/woff2;base64,${fs.readFileSync(at('../songs-page/source-serif-4-bold.woff2'),'base64')})}${fs.readFileSync(old('mock.css'))}</style><body><div id=app></div><script>window.MUSIC=${JSON.stringify(notation)}</script><script src="../by-heart/mock.js"></script><script src="mock.js"></script>`);
 await p.goto('file://'+f);await p.evaluate(s=>draw(s),s);await p.evaluate(()=>document.fonts.ready);
 if(s==='play'){const m=await(await p.waitForSelector('#music')).contentFrame();await m.waitForFunction(()=>window.notation);
  await m.evaluate(async x=>{const n=window.notation;await n.load(x,1.5,.75);n.setRange(0,3);const k=n.keys();n.mark(k.filter(a=>a.startsWith('0:')&&+a.split(':')[1]<60),'correct');n.setCurrent(k.filter(a=>a.startsWith('1:')&&+a.split(':')[1]<60),false)},xml);}
 await p.waitForTimeout(150);await p.screenshot({path:at(`${i+1}-${s}.jpg`),type:'jpeg',quality:86});await p.close();fs.unlinkSync(f);}));
 const p=await b.newPage({viewport:{width:2520,height:1220}}),pic=n=>`<img style="width:820px;border-radius:18px;box-shadow:0 2px 14px #0003" src="data:image/jpeg;base64,${fs.readFileSync(at(n),'base64')}">`;
 await p.setContent(`<body style="margin:20px;background:#cfcac0;display:flex;gap:20px;align-items:flex-start">${['1-lessons.jpg','2-look.jpg','3-play.jpg'].map(pic).join('')}`);await p.waitForTimeout(200);await p.screenshot({path:at('0-side-by-side.jpg'),type:'jpeg',quality:84});await b.close();})();
