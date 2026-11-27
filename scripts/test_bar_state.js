// Execute the original BarConfig QML functions against user-created state.
// This specifically catches silent loss of custom modules and bar style on reload.
const fs = require('node:fs');
const assert = require('node:assert/strict');
const text = fs.readFileSync(require('node:path').join(__dirname, '..', 'services', 'BarConfig.qml'), 'utf8');
function extract(name, next) {
  const from = text.indexOf(`    function ${name}(raw) {`);
  const to = text.indexOf(`    ${next}`, from);
  if (from === -1 || to === -1) throw Error(`Cannot find ${name}`);
  return text.slice(from, to).trim();
}
const root = {
  readIslands: x => (x || []).map(e => structuredClone(e)),
  defaults: () => { throw Error('Customization unexpectedly reset'); },
  styleSpec: {barStyle: {type:'pick', values:['modular','solid','bar']},
              barHeight: {type:'int',min:20,max:80},
              shadow: {type:'bool'}}
};
const readZones = new Function('root', extract('readZones','function readStyle') + '\nreturn readZones;')(root);
const readStyle = new Function('root',extract('readStyle','FileView')+'\nreturn readStyle;')(root);
const source = {
 left:[{key:1,items:[{key:2,type:'cpu',opts:{label:true}}]}],
 center:[{key:3,items:[{key:4,type:'clock',opts:{format:'HH:mm'}}]}],
 right:[{key:5,items:[{key:6,type:'tray',opts:{size:17}}]}]
};
assert.deepEqual(readZones(source),source);
assert.deepEqual(readStyle({barStyle:'solid',barHeight:44,shadow:false}),
  {barStyle:'solid',barHeight:44,shadow:false});
assert.deepEqual(readStyle({barHeight:10000,shadow:'oops',unknown:true}),{barHeight:80});
console.log('PASS: customized bar zones persist, solid style persists, invalid values rejected');
