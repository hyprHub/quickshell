#!/usr/bin/env python3
"""Optional Qt runtime regression. Requires PySide6; runs offscreen.
Uses actual design QML with temporary Quickshell/service stubs. This does not
start Hyprland, register D-Bus services, or validate the full desktop shell.
"""
import os,sys,tempfile,shutil
os.environ['QT_QPA_PLATFORM']='offscreen'
os.environ['QT_QUICK_BACKEND']='software'
from pathlib import Path
from PySide6.QtGui import QGuiApplication, QColor
from PySide6.QtQuick import QQuickView
from PySide6.QtCore import QUrl, QMetaObject,Q_ARG
from PySide6.QtTest import QTest
base=Path(__file__).resolve().parent.parent
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as temp:
 root=Path(temp)
 shutil.copytree(base/'assets',root/'assets')
 def write(name,text):
  f=root/name;f.parent.mkdir(parents=True,exist_ok=True);f.write_text(text)
 write('Quickshell/qmldir','module Quickshell\nSingleton 1.0 Singleton.qml\nsingleton Quickshell 1.0 Quickshell.qml\n')
 write('Quickshell/Quickshell.qml','pragma Singleton\nimport QtQuick\nQtObject { property string stateDir: \"'+str(root)+'/state\"; property string shellDir: \"'+str(root)+'\"; function env(k){return \"'+str(root)+'\"} function statePath(p){return stateDir+\"/\"+p} function shellPath(p){return shellDir+\"/\"+p} function reload(hard){} }')
 write('Quickshell/Singleton.qml','import QtQuick\nItem {}\n')
 write('Quickshell/Io/qmldir','module Quickshell.Io\nFileView 1.0 FileView.qml\nJsonAdapter 1.0 JsonAdapter.qml\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n')
 write('Quickshell/Io/FileView.qml','import QtQuick\nItem {property string path; property bool watchChanges; property bool preload; property bool printErrors; signal fileChanged();signal loaded();signal loadFailed(var error);function reload(){} function writeAdapter(){} function text(){return ""} Component.onCompleted: Qt.callLater(()=>loaded())}')
 write('Quickshell/Io/JsonAdapter.qml','import QtQuick\nQtObject{}')
 write('Quickshell/Io/Process.qml','import QtQuick\nItem { property var command; property bool running:false; property QtObject stdout; signal exited(int code) }')
 write('Quickshell/Io/StdioCollector.qml','import QtQuick\nQtObject { property string text:""; signal streamFinished() }')
 write('services/qmldir','singleton Prefs Prefs.qml\nsingleton Scaler Scaler.qml\nsingleton Sfx Sfx.qml\nsingleton Focus Focus.qml\nsingleton BarConfig BarConfig.qml\nsingleton IslandConfig IslandConfig.qml\nsingleton I18n I18n.qml\nsingleton BackgroundApps BackgroundApps.qml\n')
 write('services/Focus.qml','pragma Singleton\nimport QtQuick\nQtObject{property var screen:null}')
 write('services/BarConfig.qml','pragma Singleton\nimport QtQuick\nQtObject{function s(k,n){return 36}}')
 write('services/IslandConfig.qml','pragma Singleton\nimport QtQuick\nQtObject{function s(k){return 36}}')
 write('Quickshell/Widgets/qmldir','module Quickshell.Widgets\nDummy 1.0 Dummy.qml\n')
 write('Quickshell/Widgets/Dummy.qml','import QtQuick\nItem{}')
 pref=(base/'services/Prefs.qml').read_text().replace('import "root:/services"','import "."')
 write('services/Prefs.qml',pref)
 write('services/I18n.qml','pragma Singleton\nimport QtQuick\nQtObject{ property var labels: '+(base/'lang/en.json').read_text()+'; function t(key){return labels[key] || key} }')
 write('services/BackgroundApps.qml','pragma Singleton\nimport QtQuick\nQtObject { property var items: [{title:"Telegram",icon:"",hasMenu:false,onlyMenu:false},{title:"Music",icon:"",hasMenu:false,onlyMenu:false}]; readonly property int count:items.length; function label(item){return item.title} }')
 write('services/Scaler.qml','pragma Singleton\nimport QtQuick\nQtObject {function s(v){return v} function f(v){return v}}')
 write('services/Sfx.qml',(base/'services/Sfx.qml').read_text().replace('import "root:/services"','import "."'))
 write('services/Privacy.qml',(base/'services/Privacy.qml').read_text())
 write('services/Dnd.qml','pragma Singleton\nimport QtQuick\nQtObject {property bool active:false}')
 with (root/'services/qmldir').open('a') as out: out.write('singleton Dnd Dnd.qml\nsingleton Privacy Privacy.qml\n')
 names=['Colors','Appearance','Motion','Shape','Fonts','Icons','Glass','Spring','Grain','Emerge','MorphSpring','PhaseHold','Phase','Emergence']
 entries=[]
 for name in names:
  s=(base/'design'/f'{name}.qml').read_text().replace('import "root:/services"','import "../services"').replace('import "root:/design"','import "."')
  # Colors only uses Quickshell for locating an optional palette file.
  s=s.replace('Quickshell.env("HOME")','"'+str(root)+'"')
  write(f'design/{name}.qml',s)
  entries.append(('singleton ' if 'pragma Singleton' in s else '')+name+' '+name+'.qml')
 write('design/qmldir','\n'.join(entries)+'\n')
 for name in ['Slider','Switch','Segment','OutlineIcon','BatteryStatusIcon','ActivityIndicator']:
  s=(base/'reusables'/f'{name}.qml').read_text().replace('import "root:/services"','import "../services"').replace('import "root:/design"','import "../design"')
  write(f'reusables/{name}.qml',s.replace('root:/assets/',(root/'assets').as_uri()+'/'))
 write('reusables/qmldir','Slider Slider.qml\nSwitch Switch.qml\nSegment Segment.qml\nOutlineIcon OutlineIcon.qml\nBatteryStatusIcon BatteryStatusIcon.qml\nActivityIndicator ActivityIndicator.qml\n')
 for name in ['SettingsMaintenance','SettingsAction','SettingsChoice','SettingsToggle','BackgroundAppsList','PrivacyList']:
  source=(base/'panels'/f'{name}.qml').read_text().replace('import "root:/services"','import "../services"').replace('import "root:/design"','import "../design"').replace('import "root:/reusables"','import "../reusables"')
  write(f'panels/{name}.qml',source)
 write('panels/qmldir','SettingsMaintenance SettingsMaintenance.qml\nSettingsAction SettingsAction.qml\nSettingsChoice SettingsChoice.qml\nSettingsToggle SettingsToggle.qml\nBackgroundAppsList BackgroundAppsList.qml\nPrivacyList PrivacyList.qml\n')
 # Exercise the actual Hub action tile, including its foreground bindings.
 hub=(base/'panels/HubPanel.qml').read_text()
 start=hub.index('    component ActionTile: Rectangle {')
 end=hub.index('    component ',start+20)
 tile=hub[start:end].replace('component ActionTile: Rectangle','Rectangle',1)
 write('panels/ActionTile.qml','import QtQuick\nimport "../design"\nimport "../services"\nimport "../reusables"\n'+tile)
 with (root/'panels/qmldir').open('a') as out: out.write('ActionTile ActionTile.qml\n')
 write('Harness.qml','''import QtQuick
import "design"
import "services"
import "reusables"
import "panels"
Rectangle {
 width: 720; height: 360; color: Colors.bg
 Row { x:40; y:310; spacing:10
  Repeater { model:["#0a84ff","#30d158","#bf5af2","#ff9f0a","#ff453a"]
   ActionTile { objectName:"contrastTile"+index; width:110; height:40; active:true; tint:modelData; iconName:index===1 ? "bluetooth" : "wifi" }
  }
 }
 ActivityIndicator { id:activity; x:40; y:270 }
 PrivacyList { id:privacyMenu; width:318; visible:false }
 property real activityWidth:activity.width
 property color activityColor:activity.dotColor
 property real privacyHeight:privacyMenu.implicitHeight
 property bool privacyMic:Privacy.mic
 property bool privacyCamera:Privacy.camera
 property bool privacyLocation:Privacy.location
 function setPrivacy(sample:string) { Privacy.apply(sample); }
 property string observedAudio: Sfx.player
 property color observedBg: Colors.bg
 property color observedSurface: Colors.surface1
 property real observedAlpha: Appearance.panelFill.a
 property int observedRadius: Appearance.panelRadius
 property int observedFast: Motion.fast
 property real observedDamping: Motion.tapDamping
 property bool fontsReady: Fonts.ready
 property string observedFont: Fonts.display
 property string symbolsFamily: Fonts.glyph
 property string monoFamily: Fonts.mono
 property real observedBattery: battery.fraction
 property color observedBatteryInk: battery.ink
 function setBattery(level:real, charge:bool) { battery.level=level; battery.charging=charge; }
 BatteryStatusIcon { id:battery; level:0.45; visible:false }
 property bool opened: false
 property real revealed: motion.cardOpacity
 property int liveAnimationHolders: Phase.slowHolders
 function setApple(on:bool) { Prefs.set("design",on ? "apple" : "native"); }
 function setGrid(on:bool) { Prefs.set("backgroundGrid",on); }
 function setReduced(on:bool) { Prefs.set("reducedMotion",on); }
 property bool ready: Prefs.loaded
 property real gridHeight: apps.implicitHeight
 property real settingsHeight: maintenance.implicitHeight
 SettingsMaintenance { id:maintenance; width:400; visible:false }
 BackgroundAppsList { id:apps; width:318; visible:false }
 function setOpened(on:bool) { opened=on; }
 Item { id:windowProxy; property int exclusiveZone:-1; property var screen:null }
 Emerge { id:motion; card:sample; win:windowProxy; open:opened; cache:false }

 Glass { id:sample; x:40;y:40;width:300;height:260;radius:Shape.card;elevation:0;specular:false;grain:false
  Text{x:24;y:24;text:"System hub";color:Colors.fg;font.pixelSize:20}
  Slider {x:24;y:100;width:250;value:.65}
  Switch {x:24;y:140;checked:true}
 }
 Glass { x:370;y:40;width:300;height:260;radius:Shape.card;elevation:0;specular:false;grain:false
  Text{x:24;y:24;text:"Quick controls";color:Colors.fg;font.pixelSize:20}
  Slider{x:24;y:100;width:250;value:.35}
  Switch{x:24;y:140;checked:false}
 }
}''')
 write('activity-preview.qml','''import QtQuick
import "design"
import "services"
import "reusables"
import "panels"
Rectangle {
 width:420; height:660; color:"#09090b"
 ActivityIndicator { x:310; y:18 }
 Rectangle {
  x:25; y:64; width:370; height:content.implicitHeight+32
  radius:Appearance.panelRadius; color:Appearance.panelFill
  border.width:1; border.color:Appearance.panelEdge
  Column {
   id:content; x:16; y:16; width:parent.width-32; spacing:12
   Text {text:"Activity & privacy";color:Colors.fg;font.family:Fonts.display;font.pixelSize:18;font.weight:Font.DemiBold}
   PrivacyList {width:parent.width}
   Rectangle {width:parent.width;height:1;color:Colors.alpha(Colors.outline,.25)}
   Text {text:"Background apps";color:Colors.fg;font.family:Fonts.display;font.pixelSize:14}
   BackgroundAppsList {width:parent.width}
  }
 }
}''')
 view=QQuickView();view.engine().addImportPath(str(root));view.setSource(QUrl.fromLocalFile(str(root/'Harness.qml')))
 if view.errors():
  raise RuntimeError('\n'.join(str(e) for e in view.errors()))
 view.show();QTest.qWait(800)
 obj=view.rootObject(); assert obj is not None
 assert obj.property('fontsReady') is True
 from PySide6.QtGui import QRawFont,QFont
 import json
 codes=json.loads((base/'assets/icons/registry.json').read_text())['glyphs']
 for family in [obj.property('observedFont'),obj.property('symbolsFamily'),obj.property('monoFamily')]:
  raw=QRawFont.fromFont(QFont(family))
  assert raw.isValid(),family
  for code in codes:
   assert raw.supportsCharacter(int(code,16)),(family,code)
 def check_icon_pixels():
  picture=view.grabWindow()
  assert not picture.isNull()
  for i in range(5):
   x=40+i*120
   fill=picture.pixelColor(x+65,330)
   ink=0
   for px in range(x+11,x+29):
    for py in range(321,339):
     c=picture.pixelColor(px,py)
     if max(abs(c.red()-fill.red()),abs(c.green()-fill.green()),abs(c.blue()-fill.blue()))>65: ink+=1
   assert ink>=12,('missing/low-contrast icon',i,ink)
 check_icon_pixels()
 native=obj.property('observedBg').name(); assert native=='#0c0f16',native
 assert obj.property('observedFast')==140
 assert obj.property('ready') is True
 assert obj.property('gridHeight')>0
 grid_height=obj.property('gridHeight')
 QMetaObject.invokeMethod(obj,'setGrid',Q_ARG(bool,False));QTest.qWait(150)
 assert obj.property('gridHeight')>grid_height
 QMetaObject.invokeMethod(obj,'setGrid',Q_ARG(bool,True));QTest.qWait(150)
 assert obj.property('settingsHeight')>0
 QMetaObject.invokeMethod(obj,'setApple',Q_ARG(bool,True));QTest.qWait(1000)
 check_icon_pixels()
 assert obj.property('observedBg').name()=='#000000'
 assert obj.property('observedSurface').name()=='#1c1c1e'
 assert abs(obj.property('observedAlpha')-.94)<.01
 assert obj.property('observedRadius')==28
 assert obj.property('observedFast')==160
 assert abs(obj.property('observedDamping')-.82)<.0001
 assert obj.property('observedFont')=='HyprHub Sans'
 QMetaObject.invokeMethod(obj,'setOpened',Q_ARG(bool,True));QTest.qWait(1600)
 assert obj.property('revealed')>.98,obj.property('revealed')
 assert obj.property('liveAnimationHolders')==0
 if os.environ.get('HYPRHUB_PREVIEW_OUT'):
  view.grabWindow().save(os.environ['HYPRHUB_PREVIEW_OUT'])
 QMetaObject.invokeMethod(obj,'setApple',Q_ARG(bool,False));QTest.qWait(1000)
 assert obj.property('observedBg').name()==native
 assert obj.property('observedFast')==140
 assert obj.property('revealed')>.98
 QMetaObject.invokeMethod(obj,'setApple',Q_ARG(bool,True));QTest.qWait(800)
 assert obj.property('revealed')>.98
 QMetaObject.invokeMethod(obj,'setOpened',Q_ARG(bool,False));QTest.qWait(1400)
 assert obj.property('revealed')<.02
 QMetaObject.invokeMethod(obj,'setOpened',Q_ARG(bool,True));QTest.qWait(1600)
 assert obj.property('revealed')>.98
 QMetaObject.invokeMethod(obj,'setReduced',Q_ARG(bool,True));QTest.qWait(300)
 assert obj.property('observedFast')==80
 assert obj.property('liveAnimationHolders')==0
 QMetaObject.invokeMethod(obj,'setReduced',Q_ARG(bool,False));QTest.qWait(300)
 assert obj.property('observedFast')==160
 QMetaObject.invokeMethod(obj,'setBattery',Q_ARG(float,-1.0),Q_ARG(bool,False));QTest.qWait(100)
 assert obj.property('observedBattery')==0
 assert obj.property('observedBatteryInk').name()=='#ff453a'
 QMetaObject.invokeMethod(obj,'setBattery',Q_ARG(float,2.0),Q_ARG(bool,False));QTest.qWait(100)
 assert obj.property('observedBattery')==1
 QMetaObject.invokeMethod(obj,'setBattery',Q_ARG(float,.45),Q_ARG(bool,True));QTest.qWait(100)
 assert obj.property('observedBatteryInk').name()=='#30d158'
 QMetaObject.invokeMethod(obj,'setPrivacy',Q_ARG(str,json.dumps({'schema':1,'entries':[],'status':{'mic':'ok','camera':'ok','location':'ok'},'sampledAt':__import__('time').time()*1000})));QTest.qWait(200)
 idle_width=obj.property('activityWidth');idle_height=obj.property('privacyHeight')
 QMetaObject.invokeMethod(obj,'setPrivacy',Q_ARG(str,json.dumps({'schema':1,'entries':[{'kind':'mic','app':'Browser','pid':'123','source':'pipewire'},{'kind':'camera','app':'OBS','pid':'456','source':'pipewire'},{'kind':'location','app':'Maps','pid':'','source':'geoclue'}],'status':{'mic':'ok','camera':'ok','location':'ok'},'sampledAt':__import__('time').time()*1000})));QTest.qWait(250)
 assert obj.property('privacyMic') and obj.property('privacyCamera') and obj.property('privacyLocation')
 assert obj.property('activityWidth')==idle_width
 assert obj.property('activityColor').name()=='#30d158'
 assert obj.property('privacyHeight')>idle_height
 active_width=obj.property('activityWidth')
 if os.environ.get('HYPRHUB_PRIVACY_PREVIEW_OUT'):
  preview=QQuickView(view.engine(),None);preview.setSource(QUrl.fromLocalFile(str(root/'activity-preview.qml')))
  assert not preview.errors(),preview.errors()
  preview.show();QTest.qWait(300);preview.grabWindow().save(os.environ['HYPRHUB_PRIVACY_PREVIEW_OUT'])
  preview.hide()
 QMetaObject.invokeMethod(obj,'setPrivacy',Q_ARG(str,json.dumps({'schema':1,'entries':[],'status':{'mic':'unavailable','camera':'partial','location':'not-running'},'sampledAt':__import__('time').time()*1000})));QTest.qWait(250)
 assert not obj.property('privacyMic') and not obj.property('privacyCamera') and not obj.property('privacyLocation')
 assert obj.property('activityWidth')==idle_width
 assert obj.property('activityColor').name()=='#ff9f0a'
 print('PASS: Qt privacy mic/camera/location, dot color, constant hit area, menu height and removal')
 print('PASS: Qt actual Hub Apple/native icon pixels, bundled fonts/196-symbol coverage, Prefs, maintenance, tray and theme components: theme/reduced-motion/open-close lifecycle (Quickshell IO/desktop stubs).')
