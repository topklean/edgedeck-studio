'use strict';
// Exercise the real DashboardStore functions with JS models and a temporary file.
// Qt ListModel and atomic FileView are qualified separately.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const vm = require('node:vm');
const source = fs.readFileSync(path.join(__dirname,'../core/DashboardStore.qml'),'utf8');
const fixture = fs.readFileSync(path.join(__dirname,'fixtures/dashboard-m04.json'),'utf8');
const contract = {kind:'twitch_favorites',version:1,rules:{
    density: x => Number.isInteger(x) && x >= 1 && x <= 4 ? x : undefined,
    caption: x => typeof x === 'string' ? x.trim() : undefined
}};
function model() {
    const rows = [];
    return {get count(){return rows.length}, get:i=>rows[i], append:x=>rows.push(x),
        clear:()=>{rows.length=0}, remove:i=>rows.splice(i,1),
        setProperty:(i,k,v)=>{rows[i][k]=v}};
}
const dir=fs.mkdtempSync(path.join(os.tmpdir(),'edge-store-'));
const file=path.join(dir,'dashboard.json');
let writes=0;
const H = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,'../core/UndoHistory.js'),'utf8').replace(/^\.pragma library\s*/m,''), H);
function store() {
    const context=vm.createContext({L:require('./helpers/layout')(), H, pages:model(), widgets:model(),
        ready:false, allowEmptyPages:false, canvasCols:64, canvasRows:18, configPath:'',
        historyState:H.create('',H.MAX_STEPS), _historyByPath:{}, _applyingHistory:false,
        saveState:'saved', saveSettleTimer:{restart(){},stop(){}},
        revision:0, preservedJson:'{}', selectedWidget:'', selectedWidgets:[], selectionAnchor:'', _syncingSelection:false, status:'', console:{warn:()=>{}},
        disk:{text:()=>fs.readFileSync(file,'utf8'),setText:text=>{writes++;fs.writeFileSync(file,text)}}
    });
    for (const [start,end] of [['function _tr(', 'property bool allowEmptyPages:'],
        ['function isWidgetSelected(', 'function clearSelection('],
        ['function clearSelection(', 'property string status:'],
        ['function widgetIndex(', 'function spec('],
        ['function snapshot(', 'Component.onCompleted: if (configPath) load()'],
        ['function resetBroken(', 'function choosePage('],
        ['function setOption(', 'function setTheme(']]) {
        const part=source.slice(source.indexOf(start),source.indexOf(end));
        assert.ok(part.startsWith(start));
        vm.runInContext(part,context);
    }
    context.load();
    return context;
}
try {
    fs.writeFileSync(file,fixture);
    const s=store();
    assert.equal(s.ready,true);
    assert.equal(s.pluginSetting('a',contract,'density'),2);
    assert.equal(s.pluginSetting('b',contract,'density'),undefined);
    assert.equal(s.widgets.get(0).pluginSettings,undefined);
    const start=s.revision;
    assert.equal(s.setPluginSetting('a',contract,'density',2),true);
    for(const args of [['a',contract,'density',0],['missing',contract,'density',2],
        ['a',null,'density',2],['a',contract,'label',1],['c',contract,'density',3],
        ['c',{...contract,kind:'video'},'density',3]])
        assert.equal(s.setPluginSetting(...args),false);
    s.ready=false;
    assert.equal(s.setPluginSetting('a',contract,'density',4),false);
    assert.equal(s.pluginSetting('a',contract,'density'),undefined);
    s.ready=true;
    assert.equal(s.revision,start);
    assert.equal(writes,0);
    assert.equal(s.disk.text(),fixture);
    assert.equal(s.setPluginSetting('b',contract,'caption','  titre  '),true);
    assert.equal(s.setPluginSetting('a',contract,'density',4),true);
    assert.equal(s.revision,start+2);
    assert.equal(writes,2);
    s.setOption('a','favoritePrefs','{"fontSize":25}');
    const reload=store();
    assert.equal(reload.pluginSetting('a',contract,'density'),4);
    assert.equal(reload.pluginSetting('b',contract,'caption'),'titre');
    assert.equal(reload.pluginSetting('b',contract,'density'),undefined);
    const doc=JSON.parse(reload.disk.text());
    assert.equal(JSON.parse(doc.widgets[0].favoritePrefs).fontSize,25);
    assert.equal(JSON.parse(doc.widgets[0].favoritePrefs).futurePref,true);
    assert.deepEqual(doc.widgets[0].pluginSettings.values.opaque,{list:[1,2]});
    assert.deepEqual(doc.widgets[2].pluginSettings,JSON.parse(fixture).widgets[2].pluginSettings);
    assert.deepEqual(doc.futureRoot,JSON.parse(fixture).futureRoot);
    // Validation must not publish stale results, even under reentrant callbacks.
    for(const change of [t=>t.revision++,t=>{t.ready=false},t=>t.widgets.remove(0),
        t=>t.widgets.setProperty(0,'kind','video')]) {
        const t=store(), old=t.preservedJson, count=writes;
        const rule={...contract,rules:{caption:x=>{change(t);return x}}};
        assert.equal(t.setPluginSetting('a',rule,'caption','x'),false);
        assert.equal(t.preservedJson,old);
        assert.equal(writes,count);
    }
    reload.removeWidget('a');
    assert.equal(reload.setPluginSetting('a',contract,'density',2),false);
    assert.deepEqual(JSON.parse(reload.disk.text()).widgets.map(w=>w.wid),['b','c']);
    for(const broken of ['{',fixture.replace('"video"','"absent"'),
        fixture.replace('"futurePage":1','"futurePage":9007199254740993')]) {
        const count=writes;
        fs.writeFileSync(file,broken);
        reload.load();
        assert.equal(reload.ready,false);
        assert.equal(reload.setPluginSetting('b',contract,'caption','x'),false);
        reload.save();
        assert.equal(writes,count);
        assert.equal(reload.disk.text(),broken);
    }
    reload.resetBroken();
    assert.equal(reload.ready,true);
    assert.deepEqual(JSON.parse(reload.disk.text()).widgets,[]);
    assert.ok(!('futureRoot' in JSON.parse(reload.disk.text())));
    const fresh={...JSON.parse(fixture).widgets[1],wid:'new',pid:'page-1'};
    reload.widgets.append(reload.L.validate({...reload.L.defaultConfig(),widgets:[fresh]}).widgets[0]);
    assert.equal(reload.setPluginSetting('new',contract,'density',3),true);
    assert.equal(store().pluginSetting('new',contract,'density'),3);
} finally { fs.rmSync(dir,{recursive:true,force:true}); }
console.log('M04: DashboardStore functions, isolated disk, refusals and reload PASS (JS)');
