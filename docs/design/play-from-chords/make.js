// node docs/design/play-from-chords/make.js [name part]: draws the pictures in this folder, the music with the app's own display.
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');
const at=f=>path.join(__dirname,f),osmd=at('../../../App/PianoTutor/Resources/notation/opensheetmusicdisplay.min.js');
const U=[820,1180],S=[1180,820],shots=[['1-empty','empty',U,{}],['2-half-filled','half',U,{}],['3-finished-whole-page','done',U,{full:1}],['4-sideways-keyboard','sideways',S,{kb:1}],['5-sideways','sidefull',S,{full:1}],['6-song-page','song',U,{full:1}],['7-add','add',[820,430],{}]];
(async()=>{const b=await chromium.launch(),want=process.argv[2]||'';
 for(const [name,page,[w,h],o] of shots.filter(s=>s[0].includes(want))){
  const p=await b.newPage({viewport:{width:w,height:h},deviceScaleFactor:2});
  p.on('pageerror',e=>{console.error(name,e.message);process.exitCode=1});
  await p.setContent(`<meta charset=utf8><style>@font-face{font-family:'Source Serif 4';font-weight:700;src:url(data:font/woff2;base64,${fs.readFileSync(at('../songs-page/source-serif-4-bold.woff2'),'base64')})}${fs.readFileSync(at('mock.css'))}</style><body><div id=app></div>`);
  await p.addScriptTag({path:osmd});await p.addScriptTag({path:at('mock.js')});
  await p.evaluate(([a,o])=>render(a,o),[page,o]);await p.evaluate(()=>document.fonts.ready);
  await p.evaluate(async()=>{const el=document.getElementById('score');if(!el)return;const d=new opensheetmusicdisplay.OpenSheetMusicDisplay(el,{autoResize:false,drawTitle:false,drawPartNames:false,backend:'svg'});await d.load(xml());d.zoom=1.05;d.render();for(const t of el.querySelectorAll('text'))if(t.textContent==='C(9)')t.textContent='Cadd9';});
  console.log(name,await p.evaluate(()=>[document.body.scrollHeight,document.documentElement.scrollWidth]));
  await p.screenshot({path:at(name+'.jpg'),type:'jpeg',quality:86,fullPage:!!o.full});await p.close();}
 await b.close();})();
