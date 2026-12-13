const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const assert = require('node:assert/strict');
const root = path.join(__dirname,'..');
const scope = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(root,'core/ChatIcons.js'),'utf8'),scope);
let count = 0;
function eq(a,b) { assert.equal(a,b); count++ }
const emote = 'https://static-cdn.jtvnw.net/emoticons/v2/emotesv2_abc/static/dark/2.0';
const badge = 'https://static-cdn.jtvnw.net/badges/v1/some-id/2';
const pieces = [{text:'Hello <img src="evil"> '},{text:'Kappa',url:emote},{text:' & bye'}];
eq(scope.emoteUrl(emote),true); eq(scope.badgeUrl(badge),true);
eq(scope.render(pieces,'fallback',{},20,300),'Hello &lt;img src=&quot;evil&quot;&gt; Kappa &amp; bye');
eq(scope.render(pieces,'fallback',{[emote]:{width:56,height:56}},20,300),'Hello &lt;img src=&quot;evil&quot;&gt; <img src="'+emote+'" width="20" height="20"/> &amp; bye');
eq(scope.render([],'<b>hi</b>',{},20,300),'&lt;b&gt;hi&lt;/b&gt;');
eq(scope.render([{text:'<b>hi</b>',url:'file:///etc/passwd'}],'fallback',{'file:///etc/passwd':{width:56,height:56}},20,300),'&lt;b&gt;hi&lt;/b&gt;');
eq(scope.emoteUrls([pieces[1],pieces[1]]).length,1);
for (const u of ['file:///tmp/image','http://static-cdn.jtvnw.net/x','https://static-cdn.jtvnw.net.evil.test/x',emote+'?a=1',emote+'\"']) {eq(scope.emoteUrl(u),false);eq(scope.badgeUrl(u),false)}
eq(scope.parseList('garbage').length,0);
for (const name of ['widgets/ChatWidget.qml','modules/twitch/TwitchChat.qml','pages/TwitchPage.qml']) {
 const s=fs.readFileSync(path.join(root,name),'utf8');
 for (const token of ['ChatMessageContent {','required property string fragmentsJson','required property string badgesJson','ChatGesture {','onContentHeightChanged: if (chatGestures) chatGestures.scheduleTail()']) eq(s.includes(token),true);
}
for (const name of ['shell.qml','modules/twitch/TwitchChatController.qml']) {
 const s=fs.readFileSync(path.join(root,name),'utf8');
 eq(/fragmentsJson:\s*JSON[.]stringify[(]/.test(s),true);eq(/badgesJson:\s*JSON[.]stringify[(]/.test(s),true);
}
console.log(`${count} assertions passed (chat icon rendering and static wiring)`);
