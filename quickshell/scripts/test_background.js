// Execute the actual singleton's functions against a changing tray model.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const src=fs.readFileSync(path.join(__dirname,'../services/BackgroundApps.qml'),'utf8');
const names=['label','prime','reconcile','next','dismiss'];
let restarts=0,stops=0;
const prefs={backgroundNotices:true};
const hold={restart(){restarts++;},stop(){stops++;}};
const root={items:[],initialized:false,known:[],queue:[],noticeItem:null,noticeName:''};
Object.defineProperty(root,'announcing',{get(){return this.noticeName!=='';}});
for(let i=0;i<names.length;i++) {
  const start=src.indexOf('    function '+names[i]+'(');
  const end=i+1<names.length ? src.indexOf('    function '+names[i+1]+'(',start) : src.indexOf('    Connections {',start);
  root[names[i]]=new Function('root','hold','I18n','Prefs',src.slice(start,end)+';return '+names[i]+';')(root,hold,{t:()=> 'Application'},prefs);
}
const existing={id:'music',title:'Music'};
root.items=[existing]; root.reconcile();
assert.equal(root.announcing,false); // No activity before baseline initialization.
root.prime(); root.reconcile();
assert.equal(root.announcing,false); // Reload doesn't announce existing apps.
const tg={id:'Telegram',title:'Telegram'};
root.items=[existing,tg];root.reconcile();
assert.equal(root.noticeName,'Telegram');assert.equal(root.noticeItem,tg);assert.equal(restarts,1);
root.reconcile();assert.equal(restarts,1);assert.equal(root.queue.length,0); // No duplicate.
const second={id:'Telegram',title:'Telegram (second account)'};
root.items=[existing,tg,second];root.reconcile();
assert.equal(root.noticeName,'Telegram');assert.deepEqual(root.queue,[second]);
root.next();assert.equal(root.noticeName,'Telegram (second account)');
root.items=[existing,tg];root.reconcile();
assert.equal(root.announcing,false);assert.equal(root.noticeItem,null); // Removed active entry clears.
root.items=[existing];root.reconcile();
root.items=[existing,tg];root.reconcile();assert.equal(root.noticeName,'Telegram'); // Rejoin announces again.
root.dismiss();assert.equal(root.announcing,false);assert.deepEqual(root.queue,[]);
root.reconcile();assert.equal(root.announcing,false); // Click doesn't re-announce known apps.
const x={id:'x',title:''}, y={id:'y',tooltipTitle:'Y title'};
root.items=[existing,tg,x,y];root.reconcile();assert.equal(root.noticeName,'x');
root.items=[existing,tg];root.reconcile();assert.equal(root.announcing,false);assert.deepEqual(root.queue,[]);
assert.equal(root.label(y),'Y title');assert.equal(root.label(null),'');
root.dismiss();
prefs.backgroundNotices=false;
const silent={id:'silent',title:'Silent app'};
root.items=[existing,tg,silent];root.reconcile();
assert.equal(root.announcing,false);assert.deepEqual(root.queue,[]);
prefs.backgroundNotices=true;root.reconcile();assert.equal(root.announcing,false);
console.log('PASS: tray baseline, arrival, queue, duplicate IDs, removal, rejoin and dismissal');
