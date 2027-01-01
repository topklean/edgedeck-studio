'use strict';
const assert = require('node:assert/strict');
const vm = require('node:vm');
const {read} = require('./helpers/module_sources');
const source = read('core/DashboardRequirements.qml');
const js = source.slice(source.indexOf('function needs'), source.lastIndexOf('}'))
    .replace(/readonly property bool (\w+): \{([\s\S]*?)\n    \}/, 'function $1() {$2\n}')
    .replace(/readonly property bool (\w+): (.*)/g, 'function $1() {return $2}');
let kinds = [];
const store = {
    revision: 0, has: k => kinds.includes(k),
    widgets: {get count() {return kinds.length}, get: i => ({kind:kinds[i]})},
    isMonitor: k => k === 'monitor', isSummary: k => k === 'summary'
};
const ctx = vm.createContext({store, extraStores: [], extraRevision: 0});
vm.runInContext(js, ctx);
function check(list, mask) {
    kinds = list;
    store.revision++;
    const active = ['System','Media','Twitch','Obs','Chat'].map(k => Number(ctx['needs'+k]())).join('');
    assert.equal(active, mask, list.join(','));
}
check([], '00000');
for (const k of ['system','monitor','summary']) check([k], '10000');
for (const k of ['previous','play','next','controls','info']) check(['media_'+k], '01000');
for (const k of ['viewers','peak','average','duration','streamtitle']) check([k], '00100');
for (const k of ['stream_status','obs_scene','obs_scene_grid','obs_source','obs_source_show','obs_source_hide','obs_filter_show','obs_filter_hide','obs_filter_toggle','obs_macro']) check([k], '00010');
check(['twitch'], '00101');
check(['favorites'], '00001');
check(['chat'], '00001');
check(['system','system','media_play','twitch','stream_status'], '11111');
store.currentPage = 'other';
check(['system','system','media_play','twitch','stream_status'], '11111');
check(['system'], '10000');
check(['unknown'], '00000');
check([], '00000');
console.log('Dashboard requirements: simulated store, all five flags PASS');

// Drive all real collector handlers from changes in the configuration-wide flags.
const collectors = read('core/DashboardCollectors.qml');
function processDouble() {
    return {starts:0, stops:0, state:false, get running(){return this.state},
        set running(value){this.state=value; if(value)this.starts++; else this.stops++;}};
}
const workers=vm.createContext({sysProc:processDouble(),twitchProc:processDouble(),obsProc:processDouble(),
    needsSystem:false,needsTwitch:false,needsObs:false,useCoreMonitor:false,useCoreObs:false,coreDaemon:null});
vm.runInContext(collectors.match(/function checkCollectors\(\) \{[\s\S]*?\n    \}/)[0],workers);
for (const [widgets,starts,stops] of [
    [[],0,0], [['system','peak','stream_status'],1,0], [['system','peak','monitor','viewers','stream_status'],1,0],
    [['monitor','viewers','stream_status'],1,0], [[],1,1], [['summary','average','stream_status'],2,1]
]) {
    kinds=widgets;
    store.revision++;
    for (const domain of ['System','Twitch','Obs']) {
        const flag='needs'+domain;
        const requested=ctx[flag]();
        if(requested!==workers[flag]) {
            workers[flag]=requested;
            const handler=collectors.match(new RegExp('onNeeds'+domain+'Changed: (\\{[\\s\\S]*?\\n    \\}|.+)'))[1];
            vm.runInContext(handler,workers);
        }
    }
    workers.checkCollectors();
    for(const worker of [workers.sysProc,workers.twitchProc,workers.obsProc])
        assert.deepEqual([worker.starts,worker.stops],[starts,stops]);
}
