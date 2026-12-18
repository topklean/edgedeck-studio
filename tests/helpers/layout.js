'use strict';
// Evaluate the actual Qt JS import graph in isolated contexts for Node tests.
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
module.exports = function loadLayout(target = vm.createContext({})) {
    const loaded = new Map();
    function load(file, context) {
        if (loaded.has(file)) return loaded.get(file);
        loaded.set(file, context);
        const code = fs.readFileSync(path.join(__dirname, '../../core', file), 'utf8')
            .replace(/^\.import "(Layout\w+\.js|\.\.\/modules\/twitch\/TwitchPreferences\.js)" as (\w+)$/gm, (_, dependency, alias) => {
                context[alias] = load(dependency, vm.createContext({}));
                return '';
            });
        vm.runInContext(code, context, {filename: file});
        return context;
    }
    return load('Layout.js', target);
};
