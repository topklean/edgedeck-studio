// Run the actual QML status and refresh functions with mocked process/time.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const source = fs.readFileSync(path.join(__dirname, '../modules/twitch/TwitchFavoritesState.qml'), 'utf8');
const assembled = require('./helpers/design_tokens').expandDesign(require('./helpers/module_sources').twitchSources());
let checks = 0;
function check(actual, expected) { assert.equal(actual, expected); checks++; }
function has(fragment) { assert.ok(assembled.includes(fragment), fragment); checks++; }
function extract(name) {
    const start = source.indexOf('    function ' + name + '(');
    assert.ok(start >= 0, name);
    const end = source.indexOf('\n    }', start);
    return source.slice(start, end + 6);
}
let time = 100000;
const context = vm.createContext({profiles: {}, profileStatusValid: false,
    activePage: true, channels: ['alice'], profileWorker: {running: false},
    channelsRevision: 0, profileRequestRevision: -1, lastProfileKey: '', lastProfileAttempt: 0, receivedProfiles: true,
    profileScript: '/test/backend/favorite_profiles.py', Date: {now: () => time}});
vm.runInContext(extract('profileOffline') + '\n' + extract('refreshProfiles'), context);
check(context.profileOffline('alice'), false);
context.profiles = {alice: {live: false}, bob: {live: true}, carol: {}, david: {live: null}, eve: {live: 'false'}};
check(context.profileOffline('alice'), false);
context.profileStatusValid = true;
check(context.profileOffline('alice'), true);
for (const name of ['bob', 'carol', 'david', 'eve', 'missing', 'constructor', '__proto__'])
    check(context.profileOffline(name), false);
context.profiles = {alice: {live: true}};
check(context.profileOffline('alice'), false);
context.profiles = {alice: {live: false}};
check(context.profileOffline('alice'), true);
context.profileStatusValid = false;
check(context.profileOffline('alice'), false);
context.refreshProfiles();
check(context.profileWorker.running, true);
check(context.receivedProfiles, false);
check(context.profileWorker.command.join(' '), 'python3 -u /test/backend/favorite_profiles.py alice');
context.profileWorker.running = false;
time += 1000;
context.refreshProfiles();
check(context.profileWorker.running, false);
context.channels = ['alice', 'bob'];
context.refreshProfiles();
check(context.profileWorker.running, true);
check(context.lastProfileKey, 'alice,bob');
context.channels = ['bob'];
context.refreshProfiles(true);
check(context.lastProfileKey, 'alice,bob'); // no overlapping worker
context.profileWorker.running = false;
context.activePage = false;
context.refreshProfiles(true);
check(context.profileWorker.running, false);
context.activePage = true;
context.refreshProfiles();
check(context.lastProfileKey, 'bob');
context.profileWorker.running = false;
time += 60000;
context.refreshProfiles(true);
check(context.profileWorker.running, true);
context.profileWorker.running = false;
context.channels = [];
context.refreshProfiles(true);
check(context.profileWorker.running, false);
// Static wiring: the UI remains selectable, and failures reset status and disarm the pending startup.
for (const fragment of ['interval: 60000; repeat: true; running: controller.activePage',
    'onTriggered: controller.refreshProfiles(true)', 'Qt.callLater(refreshProfiles)',
    'if (current && (code !== 0 || !receivedProfiles)) profileStatusValid = false', 'if (!valid) controller.cancelResume()',
    'catch (e) {\n            profileStatusValid = false',
    'readonly property bool offline: page.profileOffline(channel)', 'layer.enabled: avatar.offline',
    'layer.effect: MultiEffect { saturation: -1.0; autoPaddingEnabled: false }',
    'color: favoriteRow.offline ? page.shade("#9baec8","muted")',
    'color: page.profileOffline(page.selected) ? page.shade("#9baec8","muted")',
    'enabled: page.canUpdateFavorites\n            padding: 6; highlighted: modelData === page.selected',
    'page.updateState("select", modelData)']) has(fragment);
// Exercise the actual diagnostic function with the same mixed/unknown data.
const logs = [];
context.controller = {channels: ['alice', 'bob', 'carol', 'missing']};
context.console = {log: line => logs.push(line)};
vm.runInContext(extract('logProfileStatus'), context);
context.logProfileStatus({profiles: {alice: {live: true}, bob: {live: false}, carol: {}}, status_error: 'HTTP 429'});
check(logs[0], '[EdgeDeck favorites] live=1 offline=1 unknown=2 status_error=HTTP 429');
for (const fragment of ['logProfileStatus(data)', 'opacity: offline ? 0.5 : 1',
    'opacity: favoriteRow.offline ? 0.65 : 1', 'opacity: page.profileOffline(page.selected) ? 0.65 : 1']) has(fragment);
console.log(`${checks} assertions favorites status, refresh and static QML wiring OK (no QML runtime)`);
