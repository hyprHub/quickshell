// Exercise actual QML JavaScript functions, not a reimplementation.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const base = path.join(__dirname, '..');
const prefs = fs.readFileSync(path.join(base,'services/Prefs.qml'),'utf8');
const start = prefs.indexOf('    function set(key, value) {');
const end = prefs.indexOf('    function toggle(key)',start);
const adapter = {uiScale:1,sfxVolume:1,timerVolume:0,cornerRadius:16,design:'native',barPosition:'top',sfxEnabled:true};
let writes=0;
const set = new Function('adapter','view', prefs.slice(start,end)+'; return set;')(adapter,{writeAdapter(){writes++;}});
assert.equal(set('uiScale',1.25),true);
assert.equal(adapter.uiScale,1.25); // Integer default must not turn this into an integer.
set('sfxVolume',.65); assert.equal(adapter.sfxVolume,.65);
set('timerVolume',.35); assert.equal(adapter.timerVolume,.35);
set('cornerRadius',15.6); assert.equal(adapter.cornerRadius,16);
set('uiScale',999); assert.equal(adapter.uiScale,2.5);
assert.equal(set('design','bad-theme'),false);
assert.equal(set('uiScale',NaN),false);
assert.equal(set('sfxEnabled','false'),false);
assert.equal(set('missing',true),false);
assert.equal(writes,4);

const slider = fs.readFileSync(path.join(base,'reusables/Slider.qml'),'utf8');
const from = slider.indexOf('        function apply(mouse) {');
const to = slider.indexOf('        onPressed:',from);
let moved=[];
const control={width:100,step:.05,value:.5,draggedValue:.5,silent:true,moved:v=>moved.push(v)};
// The enlarged MouseArea begins 10px before the track.
const area={mapToItem:(item,x,y)=>({x:x-10,y})};
const apply=new Function('area','control','Sfx',slider.slice(from,to)+';return apply;')(area,control,{});
apply({x:10,y:0}); assert.equal(control.draggedValue,0);
apply({x:110,y:0}); assert.equal(control.draggedValue,1);
apply({x:60,y:0}); assert.equal(control.draggedValue,.5);
apply({x:60,y:0}); assert.equal(moved.length,3);
control.width=0; control.step=0;
apply({x:999,y:0}); assert.ok(Number.isFinite(control.draggedValue));
console.log('PASS: preference fractions, validation, slider endpoints, centre and drag deduplication');
