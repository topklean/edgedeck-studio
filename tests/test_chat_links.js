'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const root = path.join(__dirname, '..');
const scope = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(root, 'core/ChatIcons.js'), 'utf8'), scope);
let count = 0;
function eq(a, b) { assert.equal(a, b); count++; }
function link(label, url=label) { return '<a href="'+scope.anchorFor(url)+'">'+scope.escapeText(label)+'</a>'; }
for (const url of ['https://example.org','http://example.org:8080/a','https://example.org/a?x=1&y=2','https://example.org/a_(b)','https://example.org/#section','https://[::1]:8080/','https://exemple.fr/\u00e9t\u00e9','https://xn--caf-dma.example','https://localhost/a','HTTPS://Example.org/path']) {
  eq(scope.webUrl(url), url);
  eq(scope.urlFromAnchor(scope.anchorFor(url)),url);
  eq(scope.linkify(url), link(url));
  eq(scope.linkify('('+url+').'), '('+link(url)+').');
  eq(scope.linkify('avant '+url+' apres'), 'avant '+link(url)+' apres');
}
for (const value of ['www.example.org','WWW.example.org/a?x=1&y=2']) {
  eq(scope.webUrl(value),'https://'+value);
  eq(scope.linkify(value),link(value,'https://'+value));
}
for (const value of ['javascript:alert(1)','file:///etc/passwd','data:text/html,test','ftp://example.org','mailto:x@example.org','https://user@example.org','https://user:pass@example.org','https://example.org\\evil','https://example.org:65536','https://example.org:0','https://','https://@evil.example','https://example.org\u202e','https://example.org%2fother','https://example.org\u0000','https://example.org a','https://example.org/"','https://'+ 'a'.repeat(4090)]) eq(scope.webUrl(value),'');
for (const value of ['javascript:alert(1)','file:///etc/passwd','ftp://www.example.org','data:text/html,test','user@www.example.org','https://user@example.org','https://example.org\\evil']) eq(scope.linkify(value),scope.escapeText(value));
eq(scope.linkify('A https://one.example, puis www.two.example!'), 'A '+link('https://one.example')+', puis '+link('www.two.example','https://www.two.example')+'!');
eq(scope.linkify('<script>alert(1)</script> https://example.org/?x=1&y=2'), '&lt;script&gt;alert(1)&lt;/script&gt; '+link('https://example.org/?x=1&y=2'));
eq(scope.linkify('a\nb https://example.org'), 'a<br/>b '+link('https://example.org'));
const emote='https://static-cdn.jtvnw.net/emoticons/v2/test/static/dark/2.0';
const fragments=[{text:'Salut '},{text:'Kappa',url:emote},{text:' https://exa'},{text:'mple.org?a=1&b=2'}];
eq(scope.render(fragments,'',{},20,300),'Salut Kappa '+link('https://example.org?a=1&b=2'));
eq(scope.render(fragments,'',{[emote]:{width:56,height:56}},20,300),'Salut <img src="'+emote+'" width="20" height="20"/> '+link('https://example.org?a=1&b=2'));
eq(scope.render([{text:'foo'},{}],'www.example.org',{},20,300),link('www.example.org','https://www.example.org'));
for (const name of ['widgets/ChatWidget.qml','modules/twitch/TwitchChat.qml','pages/TwitchPage.qml']) {
  const s=fs.readFileSync(path.join(root,name),'utf8');
  for(const token of ['property alias chatMessage:', 'ChatMessageContent {','ChatGesture {','linkColor:', 'interactive: false']) eq(s.includes(token),true);
}
const gesture=fs.readFileSync(path.join(root,'core/ChatGesture.qml'),'utf8');
for (const token of ['view.itemAt(p.x, p.y)','axis === 0 && pressedLink','pressedLink === linkAtPoint','Qt.openUrlExternally(tapLink)','onPressAndHold:', 'Qt.RightButton','selection.snapshot = message.bodyText','textFormat: TextEdit.PlainText','readOnly: true','editor.copy()','editor.selectAll()','editor.select(Math.min(anchorPosition, pos)', 'selection.visible || tailQueued','navigation.endSwipe()','scrollBy(previousY - mouse.y)']) eq(gesture.includes(token),true);
const content=fs.readFileSync(path.join(root,'core/ChatMessageContent.qml'),'utf8');
for(const token of ['linkColor: content.linkColor','Icons.urlFromAnchor(bodyLabel.linkAt(p.x, p.y))','Icons.render(content.pieces','Text.StyledText']) eq(content.includes(token),true);
for (const value of ['javascript:alert(1)','file:///etc/passwd','https://user@example.org','https://example.org\\evil']) eq(scope.urlFromAnchor(scope.anchorFor(value)),'');
eq(scope.urlFromAnchor('edgedeck-link:%ZZ'),'');
eq(scope.urlFromAnchor('https://example.org'),'');
eq(scope.urlFromAnchor(scope.anchorFor('https://example.org/?a=1&amp;b=2')),'https://example.org/?a=1&amp;b=2');
console.log(`${count} assertions passed (link parsing, emotes, safety, and static gesture/copy wiring)`);
