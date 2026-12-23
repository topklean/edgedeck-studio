'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const src = fs.readFileSync(path.join(__dirname, '..', 'widgets', 'ObsMacro.js'), 'utf8');
const M = vm.createContext({});
vm.runInContext(src, M);

const plain = x => JSON.parse(JSON.stringify(x));

// Step normalization & clamping
const steps = M.normalizeSteps([
    {type: 'scene', scene: 'Intro'},
    {type: 'delay', ms: 2500},
    {type: 'delay', ms: 10},          // clamped to MIN_DELAY_MS (100)
    {type: 'delay', ms: 9999999},     // clamped to MAX_DELAY_MS (600000)
    {type: 'source_show', scene: 'Jeu', source: 'Webcam'},
    {type: 'source_hide', scene: 'Jeu', source: 'Overlay'},
    {type: 'source_toggle', scene: 'Jeu', source: 'Micro'},
    {type: 'unknown', scene: 'Ignored'},
    {type: 'scene', scene: 'bad\nname'},
]);
assert.deepEqual(plain(steps), [
    {type: 'scene', scene: 'Intro'},
    {type: 'delay', ms: 2500},
    {type: 'delay', ms: 100},
    {type: 'delay', ms: 600000},
    {type: 'source_show', scene: 'Jeu', source: 'Webcam'},
    {type: 'source_hide', scene: 'Jeu', source: 'Overlay'},
    {type: 'source_toggle', scene: 'Jeu', source: 'Micro'},
    {type: 'scene', scene: ''},
]);

// Runnable filtering drops incomplete scene/source steps
const runnable = M.runnableSteps([
    {type: 'scene', scene: ''},
    {type: 'source_show', scene: 'Jeu', source: ''},
    {type: 'source_pulse', scene: 'Jeu', source: '', ms: 2000},
    {type: 'scene', scene: 'Jeu'},
    {type: 'delay', ms: 1500},
    {type: 'source_toggle', scene: 'Jeu', source: 'Webcam'},
    {type: 'source_pulse', scene: 'Jeu', source: 'Alerte', ms: 3000},
]);
assert.equal(runnable.length, 4);
assert.equal(M.totalDelayMs(runnable), 4500);

// source_pulse expands into toggle -> delay -> toggle
const expanded = M.expandSteps([{type: 'source_pulse', scene: 'Jeu', source: 'Alerte', ms: 2500}]);
assert.deepEqual(plain(expanded), [
    {type: 'source_toggle', scene: 'Jeu', source: 'Alerte'},
    {type: 'delay', ms: 2500},
    {type: 'source_toggle', scene: 'Jeu', source: 'Alerte'},
]);

// M04 scalar contract validation
const encoded = M.contract.rules.stepsJson(JSON.stringify([{type: 'delay', ms: 1500}]));
assert.equal(encoded, '[{"type":"delay","ms":1500}]');
assert.equal(M.contract.rules.stepsJson('not-json'), undefined);
assert.equal(M.contract.rules.stepsJson('{}'), undefined);
assert.equal(M.contract.rules.icon('macro'), 'macro');
assert.equal(M.contract.rules.icon('timer'), 'timer');
assert.equal(M.contract.rules.icon('invalid'), undefined);
assert.equal(M.contract.rules.imagePath(''), '');
assert.equal(M.contract.rules.imagePath('/home/u/pic.jpg'), '/home/u/pic.jpg');
assert.equal(M.contract.rules.imagePath('file:///home/u/PIC.JPEG'), '/home/u/PIC.JPEG');
assert.equal(M.contract.rules.imagePath('/home/u/pic.png'), '/home/u/pic.png');
assert.equal(M.contract.rules.imagePath('/home/u/pic.gif'), undefined);
assert.equal(M.contract.rules.imagePath('relative.jpg'), undefined);
assert.equal(M.imageUrl('/home/u/pic.jpg'), 'file:///home/u/pic.jpg');
assert.equal(M.contract.rules.showTitle(false), false);
assert.equal(M.contract.rules.showTitle(true), true);
assert.equal(M.contract.rules.showTitle('yes'), undefined);

// Seconds parsing & formatting (tenths of a second)
assert.equal(M.parseSecondsInput('0,1'), 100);
assert.equal(M.parseSecondsInput('0,2'), 200);
assert.equal(M.parseSecondsInput('1.5'), 1500);
assert.equal(M.parseSecondsInput('2,5'), 2500);
assert.equal(M.parseSecondsInput('0.01'), 100);
assert.equal(M.parseSecondsInput('999'), 600000);
assert.equal(M.parseSecondsInput('abc'), null);
assert.equal(M.formatSecondsInput(100), '0,1');
assert.equal(M.formatSecondsInput(200), '0,2');
assert.equal(M.formatSecondsInput(2000), '2');
assert.equal(M.formatDuration(100), '0,1 s');
assert.equal(M.formatDuration(200), '0,2 s');
assert.equal(M.formatDuration(500), '0,5 s');
assert.equal(M.formatDuration(2000), '2 s');
assert.equal(M.formatDuration(1500), '1,5 s');
assert.equal(M.formatDuration(75000), '1m 15s');
assert.equal(M.formatCountdown(2400), '2,4 s');
assert.equal(M.formatCountdown(65000), '1m 05s');

console.log('OBS Macro contract, steps and timer formatting PASS');
