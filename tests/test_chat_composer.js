const fs = require('node:fs');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const source = fs.readFileSync('modules/twitch/ChatComposer.qml','utf8');
let count = 0;
function eq(a,b) { assert.deepEqual(a,b); count++; }
function fn(name) {
 const start=source.indexOf('function '+name+'('), open=source.indexOf('{',start); let depth=1,end=open+1;
 while(depth && end<source.length){ if(source[end]==='{')depth++; if(source[end]==='}')depth--; end++; }
 return source.slice(start,end);
}
const Draft=vm.createContext({});
vm.runInContext(fs.readFileSync('modules/twitch/ChatDraft.js','utf8'),Draft);
const ctx=vm.createContext({available:true,senderId:'1234',sending:false,validDraft:true,channel:'first',replyId:'id',replySender:'Name',replyBody:'Body',contextRevision:0,draft:{text:'  Hi  '},senderProc:{running:false},gotResult:false});
for(const name of ['tr','clearReply','submit','acceptResult'])vm.runInContext(fn(name),ctx);
ctx.submit(); eq(ctx.sending,true); eq(ctx.senderProc.running,true); eq(JSON.stringify(ctx.request),JSON.stringify({channel:'first',message:'Hi',reply:'id',revision:0,expected_user_id:'1234'}));
ctx.channel='second'; ctx.contextRevision=1; ctx.draft.text='new'; ctx.acceptResult({ok:true,message:'sent'}); eq(ctx.draft.text,'new');
ctx.sending=false; ctx.submit(); ctx.acceptResult({ok:false,message:'refused'}); eq(ctx.draft.text,'new'); eq(ctx.feedback,'refused');
ctx.acceptResult({ok:true,message:'sent'}); eq(ctx.draft.text,''); eq(ctx.replyId,'');
ctx.sending=false; ctx.available=false; ctx.senderProc.running=false; ctx.submit(); eq(ctx.senderProc.running,false);
// Exercise editing and context reset on the actual controller functions.
const input={text:'a😀b',cursorPosition:3,selectionStart:3,selectionEnd:3,focus:true,
 remove(a,b){this.text=this.text.slice(0,a)+this.text.slice(b);this.cursorPosition=a;this.selectionStart=a;this.selectionEnd=a},
 insert(a,t){this.text=this.text.slice(0,a)+t+this.text.slice(a)},forceActiveFocus(){this.focus=true}};
Object.assign(ctx,{Draft,draft:input,available:true,sending:false,keyboard:true,capitals:true,symbols:true});
for(const name of ['insertText','erase','insertReaction','hideKeyboard','openFor','resetContext'])vm.runInContext(fn(name),ctx);
ctx.erase();eq(input.text,'ab');eq(input.cursorPosition,1);
// Emote reaction appends a space: first tap removes it, second the full emoji.
for (const emoji of ['👍','❤️','😂','🔥','👏','👍🏽','👩‍💻','🇫🇷','1️⃣','e\u0301']) {
 input.text='x'+emoji+' y';input.cursorPosition=input.selectionStart=input.selectionEnd=input.text.length-1;
 ctx.erase();eq(input.text,'x'+emoji+'y');
 ctx.erase();eq(input.text,'xy');eq(input.cursorPosition,1);
}
input.text='ab'; input.cursorPosition=input.selectionStart=input.selectionEnd=2;
input.selectionStart=0;input.selectionEnd=2;ctx.insertText('salut');eq(input.text,'salut');
ctx.hideKeyboard();eq(ctx.keyboard,false);eq(input.text,'salut');eq(input.focus,false);
ctx.openFor('message-id','Parent','body',true);eq(ctx.keyboard,true);eq(ctx.replyId,'message-id');eq(input.focus,true);
ctx.sending=true;ctx.insertText('!');eq(input.text,'salut');ctx.erase();eq(input.text,'salut');
ctx.sending=false;ctx.available=false;ctx.insertText('!');eq(input.text,'salut');
ctx.available=true;ctx.resetContext();eq(ctx.keyboard,false);eq(input.text,'');eq(ctx.replyId,'');eq(ctx.capitals,false);eq(ctx.symbols,false);
for(const token of ['stdinEnabled: true','onStarted: write(JSON.stringify(composer.request)', 'contextRevision++','Array.from(draft.text)','function insertText(text)']) eq(source.includes(token),true);
const bar=fs.readFileSync('modules/twitch/ChatComposerBar.qml','utf8');
for(const token of ['!footer.controller.sending && footer.controller.validDraft','Keys.onReturnPressed','readOnly: footer.controller.sending','TextField {','property alias editor: draft','footer.controller.submit()','footer.controller.hideKeyboard()'])eq(bar.includes(token),true);
eq(/\bPopup\s*\{|\bProcess\s*\{|\bButton\s*\{/.test(bar),false);
const keyboard=fs.readFileSync('modules/twitch/VirtualKeyboardOverlay.qml','utf8');
for(const token of ['required property var controller','keyboardPanel.controller.insertText(text)','keyboardPanel.controller.hideKeyboard()', 'Tokens.chatKeyboardOpacity','DeckButton {','Qt.NoFocus'])eq(keyboard.includes(token),true);
for(const token of ['parent: composer.page','width: composer.page.videoPaneWidth','anchors { left: parent.left; bottom: parent.bottom }','onAvailableChanged: if (!available) hideKeyboard()','ChatComposerBar {'])eq(source.includes(token),true);
eq(/\bPopup\s*\{/.test(source),false);eq(/\bProcess\s*\{/.test(keyboard),false);eq(/\bButton\s*\{/.test(keyboard),false);
const view=fs.readFileSync('modules/twitch/TwitchChat.qml','utf8');
for(const token of ['bottom: composer.top','replyEnabled: composer.available','onReplyRequested','messageId: msg.messageId','replySenderText: msg.replySender']) eq(view.includes(token),true);
console.log(`${count} checks chat compose, channel isolation, native reply wiring and failure preservation (no QML runtime)`);
