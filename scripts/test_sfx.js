const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const src=fs.readFileSync(path.join(__dirname,'../services/Sfx.qml'),'utf8');
const Prefs={sfxEnabled:true,uiSounds:true,notificationSounds:true,sfxVolume:.5,timerVolume:.8,timerRingSec:120},Dnd={active:false};
const uiVoice={running:false},alertVoice={running:false};
const root={dir:'/sounds/',alarmDir:'/sounds/',player:'/usr/bin/pw-play',lastPlayed:{},lastUi:0,handles:{},nextHandle:1,alertLevel:.6};
for(const match of src.matchAll(/    function (\w+)\(/g)) {
 let start=match.index,brace=src.indexOf('{',start),depth=1,end=brace+1;
 while(depth&&end<src.length){if(src[end]==='{')depth++;if(src[end]==='}')depth--;end++;}
 const name=match[1];root[name]=new Function('root','Prefs','Dnd','uiVoice','alertVoice',src.slice(start,end)+';return '+name)(root,Prefs,Dnd,uiVoice,alertVoice);
}
root.spawn('/sounds/tap.wav',.2,100,false);assert.equal(uiVoice.running,true);assert.deepEqual(uiVoice.command,['/usr/bin/pw-play','--volume=0.200','/sounds/tap.wav']);
uiVoice.running=false;root.spawn('/sounds/tap.wav',.2,100,false);assert.equal(uiVoice.running,false); // deduplicated
root.spawn('/outside.wav',.2,0,false);assert.equal(uiVoice.running,false);
Prefs.sfxEnabled=false;root.spawn('/sounds/open.wav',.2,0,false);assert.equal(uiVoice.running,false);Prefs.sfxEnabled=true;
Dnd.active=true;root.notify();assert.equal(alertVoice.running,false);Dnd.active=false;
Prefs.notificationSounds=false;root.notify();assert.equal(alertVoice.running,false);Prefs.notificationSounds=true;
Prefs.uiSounds=false;root.play('/sounds/open.wav',.4,0);assert.equal(uiVoice.running,false);Prefs.uiSounds=true;
root.timerPreview('bell');assert.equal(alertVoice.running,true);assert.equal(alertVoice.command[2],'/sounds/bell.wav');
alertVoice.running=false;const id=root.timerAlarmLoop('chime');assert.ok(root.handles[id]);root.stop(id);assert.equal(Object.keys(root.handles).length,0);assert.equal(alertVoice.running,false);
assert.equal(root.timerAlarmLoop('none'),-1);
root.player='/usr/bin/paplay';assert.equal(root.command('/sounds/tap.wav',.5)[1],'--volume=32768');
console.log('PASS: SFX mute, categories, DND, rate limit, bounded voices, preview, timer handles and player fallback');
