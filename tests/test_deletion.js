'use strict';
const assert = require('node:assert/strict');
const vm = require('node:vm');
const {read} = require('./helpers/module_sources');
const L = require('./helpers/layout')();
const D = vm.createContext({});
vm.runInContext(read('core/Deletion.js'), D);
function extract(source, name) {
    const start = source.indexOf('function '+name+'(');
    assert.ok(start >= 0, name);
    let at = source.indexOf('{', start) + 1, depth = 1;
    while (depth && at < source.length) {
        const c = source[at++];
        if (c === '{') depth++;
        if (c === '}') depth--;
    }
    return source.slice(start, at);
}
function model(rows) {
    return {get count() {return rows.length}, get:i=>rows[i], remove:i=>rows.splice(i,1)};
}
function fixture() {
    const s = vm.createContext({
        ready:true, allowEmptyPages:false, L, currentPage:'p', selectedWidget:'a', selectedWidgets:['a'], selectionAnchor:'a', _syncingSelection:false, revision:1, saves:0,
        pages:model([{pid:'p',name:'Page A'}, {pid:'q',name:'Page B'}]),
        widgets:model([{wid:'a',pid:'p',kind:'clock'}, {wid:'b',pid:'q',kind:'text',label:'B'}]),
        globalSettings:L.globalOptions({}), save(){s.saves++}
    });
    const src = read('core/DashboardStore.qml');
    for (const f of ['spec','pageIndex','items','widget','widgetIndex','isWidgetSelected','selectWidget','setWidgetSelection','clearSelection','deletePage','removeWidget','setGlobal','resetGlobals'])
        vm.runInContext(extract(src,f),s);
    return s;
}
for (const value of [undefined,null,0,'false',true]) assert.equal(L.globalOption('confirmDeletion',value),true);
const legacy=L.defaultConfig();
delete legacy.globalSettings.confirmDeletion;
assert.equal(L.validate(legacy).globalSettings.confirmDeletion,true);
legacy.globalSettings.confirmDeletion=false;
assert.equal(L.validate(JSON.parse(JSON.stringify(legacy))).globalSettings.confirmDeletion,false);
const s=fixture();
assert.equal(D.capture(s,'page','q',false),null);
assert.equal(D.capture(s,'widget','b',false),null);
assert.equal(D.capture(s,'file','a',false),null);
const target=D.capture(s,'widget','a',false);
s.selectedWidget='b';
assert.equal(D.apply(s,target),false);
s.selectedWidget='a';
s.revision++;
assert.equal(D.apply(s,target),false);
assert.equal(s.saves,0);
const removePage=D.capture(s,'page','q',true);
assert.equal(D.apply(s,removePage),true);
assert.equal(s.currentPage,'p');
assert.equal(s.selectedWidget,'a');
assert.equal(s.widgets.count,1);
assert.equal(D.apply(s,removePage),false);
assert.equal(D.capture(s,'page','p',true),null);
assert.equal(s.saves,1);
const other=fixture();
assert.ok(D.apply(other,D.capture(other,'widget','b',true)));
assert.equal(other.selectedWidget,'a');
assert.equal(other.currentPage,'p');
assert.equal(other.widget('b'),null);
const oldPage=fixture(), current=D.capture(oldPage,'page','p',false);
oldPage.currentPage='q';
assert.equal(D.apply(oldPage,current),false);
oldPage.currentPage='p';
assert.equal(D.apply(oldPage,current),true);
assert.equal(oldPage.currentPage,'q');
assert.equal(oldPage.widget('a'),null);
assert.ok(oldPage.widget('b'));
const dialog=vm.createContext({
    store:s,Deletion:D,pending:null,visible:false,skip:{checked:false},favoriteOwner:null,
    open(){dialog.visible=true},close(){dialog.visible=false}
});
for (const f of ['request','present','commit','favorite'])
    vm.runInContext(extract(read('core/DeletionDialog.qml'),f),dialog);
dialog.request('widget','a',false);
assert.ok(dialog.visible);
dialog.skip.checked=true;
dialog.commit();
assert.equal(s.widgets.count,0);
assert.equal(s.globalSettings.confirmDeletion,false);
dialog.commit();
assert.equal(s.saves,3);
s.resetGlobals();
assert.equal(s.globalSettings.confirmDeletion,true);
dialog.store=fixture();
dialog.store.setGlobal('confirmDeletion',false);
dialog.request('widget','a',false);
assert.equal(dialog.visible,false);
assert.equal(dialog.store.widgets.count,1);
let calls=0;
const owner={canRemoveFavorite:()=>true,removeFavorite(){calls++}};
dialog.store.resetGlobals();
dialog.favorite(owner,'channel');
owner.canRemoveFavorite=()=>false;
dialog.skip.checked=true;
dialog.commit();
assert.equal(calls,0);
assert.equal(dialog.store.globalSettings.confirmDeletion,true);
const keys=vm.createContext({Qt:{Key_Delete:42,NoModifier:0},store:{selectedWidgets:['a']},requestDeletion(){calls++},requestMultiDeletion(){calls++}});
vm.runInContext(extract(read('studio/StudioWindow.qml'),'deleteKey'),keys);
for (const [key,modifiers,isAutoRepeat] of [[41,0,false],[42,1,false],[42,0,true],[42,0,false]])
    keys.deleteKey({key,modifiers,isAutoRepeat},'widget','a');
assert.equal(calls,1);
for (const path of ['studio/StudioWindow.qml','shell.qml','pages/FavoritesPage.qml'])
    assert.doesNotMatch(read(path),/Shortcut\s*\{[^}]*Delete/);
assert.match(read('modules/twitch/TwitchFavorites.qml'),/Qt.Key_Delete && keyboardTarget/);
assert.match(read('modules/twitch/TwitchSettings.qml'),/!page.chatKeyboardVisible && activeFocus/);
assert.match(read('modules/twitch/TwitchFavoritesController.qml'),/updateState\("remove", channel\)/);
assert.match(read('pages/FavoritesPage.qml'),/favorites[.]removeFavorite[(]channel, remember[)]/);
assert.match(read('studio/AccountSettings.qml'),/disconnectDialog.open\(\)/);
assert.match(read('studio/StudioWindow.qml'),/onAccepted:\s*win\.store\.resetBroken\(\)/);
console.log('Deletion: stored settings, guarded targets, shortcuts, protected actions PASS');
