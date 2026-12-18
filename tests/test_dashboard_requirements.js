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
const ctx = vm.createContext({store});
vm.runInContext(js, ctx);
function check(list, mask) {
    kinds = list;
    store.revision++;
    const active = ['System','Media','Twitch','Chat'].map(k => Number(ctx['needs'+k]())).join('');
    assert.equal(active, mask, list.join(','));
}
check([], '0000');
for (const k of ['system','monitor','summary']) check([k], '1000');
for (const k of ['previous','play','next','controls','info']) check(['media_'+k], '0100');
for (const k of ['viewers','peak','average','duration','streamtitle']) check([k], '0010');
check(['twitch'], '0011');
check(['favorites'], '0001');
check(['chat'], '0001');
check(['system','system','media_play','twitch'], '1111');
store.currentPage = 'other';
check(['system','system','media_play','twitch'], '1111');
check(['system'], '1000');
check(['unknown'], '0000');
check([], '0000');
console.log('Dashboard requirements: simulated store, all four flags PASS');

// Drive both real collector handlers from changes in the configuration-wide flags.
const collectors = read('core/DashboardCollectors.qml');
function processDouble() {
    return {starts:0, stops:0, state:false, get running(){return this.state},
        set running(value){this.state=value; if(value)this.starts++; else this.stops++;}};
}
const workers=vm.createContext({sysProc:processDouble(),twitchProc:processDouble(),
    needsSystem:false,needsTwitch:false});
vm.runInContext(collectors.match(/function checkCollectors\(\) \{[\s\S]*?\n    \}/)[0],workers);
for (const [widgets,starts,stops] of [
    [[],0,0], [['system','peak'],1,0], [['system','peak','monitor','viewers'],1,0],
    [['monitor','viewers'],1,0], [[],1,1], [['summary','average'],2,1]
]) {
    kinds=widgets;
    store.revision++;
    for (const domain of ['System','Twitch']) {
        const flag='needs'+domain;
        const requested=ctx[flag]();
        if(requested!==workers[flag]) {
            workers[flag]=requested;
            const handler=collectors.match(new RegExp('onNeeds'+domain+'Changed: (.+)'))[1];
            vm.runInContext(handler,workers);
        }
    }
    workers.checkCollectors();
    for(const worker of [workers.sysProc,workers.twitchProc])
        assert.deepEqual([worker.starts,worker.stops],[starts,stops]);
}
