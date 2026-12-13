'use strict';
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const Tokens = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname, '../../design/Tokens.js'), 'utf8'), Tokens);
// For historical literal-based static checks only. Resolve actual numeric/color
// tokens, not arbitrary QML bindings. An unknown reference fails the check.
function expandDesign(source) {
    return source.replace(/\bTokens\.([A-Za-z][A-Za-z0-9_]*)\b/g, (ref, key) => {
        if (['js'].includes(key) || typeof Tokens[key] === 'function') return ref;
        if (!Object.hasOwn(Tokens, key) || !['number','string'].includes(typeof Tokens[key])) throw Error('Unknown design token: '+key);
        return typeof Tokens[key] === 'string' ? JSON.stringify(Tokens[key]) : String(Tokens[key]);
    });
}
module.exports = {Tokens, expandDesign};
