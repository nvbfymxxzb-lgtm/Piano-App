// node docs/design/teaching-plan/make.js: draws teaching-plan.jpg, the music with the app's own page.
const {chromium}=require('playwright'),fs=require('fs'),path=require('path'),at=f=>path.join(__dirname,f),old=f=>at('../by-heart/'+f);
const notation='file://'+at('../../../App/PianoTutor/Resources/notation/notation.html'),xml=fs.readFileSync(old('ode-to-joy.musicxml'),'utf8');
const serif=fs.readFileSync(at('../songs-page/source-serif-4-bold.woff2'),'base64'),face=n=>`@font-face{font-family:'${n}';font-weight:700;src:url(data:font/woff2;base64,${serif})}`;
const S=[['first','Part 1. It plays the line, then you do','You press one button. The app picks each next small thing.'],['less','Part 1. Help steps back when you have it','And it comes back after a slip, only where you slipped.'],
 ['touch','Part 2. Lessons in how to make the sound','You see your sound beside the one to aim for.'],['today','Part 3. A whole lesson, like at a music school','Most of it is in the app already, each part in its own place.']];
(async()=>{const b=await chromium.launch(),shot={};
 await Promise.all(S.map(async([s])=>{const p=await b.newPage({viewport:{width:820,height:1010},deviceScaleFactor:2}),f=at(`.${s}.html`);p.on('pageerror',e=>{console.error(s,e.message);process.exitCode=1});
  fs.writeFileSync(f,`<!doctype html><meta charset=utf8><style>${face('Source Serif 4')}${fs.readFileSync(old('mock.css'))}</style><body><div id=app></div><script>window.MUSIC=${JSON.stringify(notation)}</script><script src="../by-heart/mock.js"></script><script src="../teach-me/mock.js"></script><script src="mock.js"></script>`);
  await p.goto('file://'+f);await p.evaluate(s=>drawPlan(s),s);await p.evaluate(()=>document.fonts.ready);
  if(s==='first'||s==='less'){const m=await(await p.waitForSelector('#music')).contentFrame();await m.waitForFunction(()=>window.notation);
   await m.evaluate(async([x,s])=>{const n=window.notation;await n.load(x,1.5,.75);n.setRange(0,3);const left=b=>n.keys().filter(a=>a.startsWith(b+':')&&+a.split(':')[1]<60);if(s==='less')n.mark(left(0),'correct');n.setCurrent(left(1),false)},[xml,s]);}
  await p.waitForTimeout(150);const o=await p.evaluate(()=>[document.documentElement.scrollWidth-innerWidth,document.getElementById('app').scrollHeight-innerHeight]);if(o[0]>0||o[1]>0)console.log(s,'does not fit',o);
  shot[s]=await p.screenshot({type:'jpeg',quality:90});await p.close();fs.unlinkSync(f);}));
 const p=await b.newPage({viewport:{width:1300,height:1000},deviceScaleFactor:2});
 await p.setContent(`<style>${face('S4')}</style><body style="margin:26px;background:#d9d4c9;display:grid;grid-template-columns:612px 612px;gap:26px 24px">${S.map(([s,t,c])=>`<div><div style="font:700 26px 'S4',serif;color:#1B2233">${t}</div><div style="font:500 17.5px/1.3 Inter,sans-serif;color:#40434d;margin:4px 0 14px">${c}</div><img style="width:612px;display:block;border-radius:15px;box-shadow:0 3px 16px #0004" src="data:image/jpeg;base64,${shot[s].toString('base64')}"></div>`).join('')}<div style="grid-column:1/3;font:500 16px Inter,sans-serif;color:#40434d">Drawings of a plan, not app screens. The music is drawn by the app’s own music page.</div>`);
 await p.evaluate(()=>document.fonts.ready);await p.waitForTimeout(200);await p.screenshot({path:at('teaching-plan.jpg'),type:'jpeg',quality:84,fullPage:true});await b.close();})();
