const assert = require('node:assert/strict');
const vm = require('node:vm');
const {read}=require('./helpers/module_sources');
const src=read('modules/twitch/TwitchChatController.qml');
const page=read('pages/FavoritesPage.qml');
assert.equal((page.match(/Twitch\.TwitchChatController\s*{/g)||[]).length,1);
assert.doesNotMatch(page,/chatProc|chatSync|backend\/chat\.py/);
for (const name of ['activePage','wantPlayback','ownChatChannel','accountChanging'])
    assert.ok(page.includes(name+': page.'+name));
assert.match(page,/selected: page.chatChannel/);
assert.match(read("modules/twitch/ChatComposer.qml"),/channel: page.chatChannel/);
assert.match(read("modules/twitch/TwitchChat.qml"),/page\.chatMessages/);
assert.match(read("modules/twitch/TwitchChat.qml"),/ChatComposer\s*\{\s*id:\s*composer;\s*page:\s*chatPane\.page/);
assert.match(src,/interval: 300\s+onTriggered: controller.reconcileChat/);
const rows=[];
const c=vm.createContext({
    selected:'alpha',ownChatChannel:'SELF',ownChatAccountId:'',accountId:'',activePage:false,wantPlayback:false,
    accountChanging:false,visited:false,chatFor:'',chatForKey:'',fallbackColor:'#abc',
    Quickshell:{shellDir:'/mock'},chatProc:{running:false},chatSync:{calls:0,restart(){this.calls++}},
    messages:{clear(){rows.length=0},append(m){rows.push(m)},remove(i){rows.splice(i,1)},get count(){return rows.length}}
});
for (const key of ['sameChatAccount','ownChannel','desiredChat','desiredKey']) {
    const expr=src.match(new RegExp('property \\w+ '+key+': (.*)'))[1];
    Object.defineProperty(c,key,{get:()=>vm.runInContext(expr,c)});
}
vm.runInContext([...src.matchAll(/^    function \w+\([^)]*\) \{[\s\S]*?^    \}/gm)].map(m=>m[0]).join('\n'),c);
assert.equal(c.desiredChat,'');
c.wantPlayback=true;
assert.equal(c.desiredChat,'alpha');
c.wantPlayback=false;
c.visited=true;
c.reconcileChat();
assert.deepEqual([...c.chatProc.command],['python3','-u','/mock/backend/chat.py','--channel','alpha']);
c.acceptLine('invalid');
assert.equal(c.chatStatus,'Message invalide.');
c.acceptLine('{"type":"status","message":"ready"}');
assert.equal(c.chatStatus,'ready');
const msg=i=>JSON.stringify({type:'message',message_id:String(i),sender:'a',reply_sender:'b',
    body:'text',stamp:'now',fragments:[{text:'text'}],badges:['vip']});
for(let i=0;i<105;i++) c.acceptLine(msg(i));
assert.equal(rows.length,100);
assert.deepEqual(JSON.parse(JSON.stringify(rows[0])),{messageId:'5',replySender:'b',sender:'a',
    body:'text',stamp:'now',nameColor:'#abc',noticeType:'',systemMessage:'',noticeColor:'',
    fragmentsJson:'[{"text":"text"}]',badgesJson:'["vip"]'});
c.acceptLine(JSON.stringify({type:'message',message_id:'n1',sender:'subber',reply_sender:'',
    body:'GG!',stamp:'now',notice_type:'resub',system_message:'subber subscribed for 6 months',
    notice_color:'#9146ff',fragments:[{text:'GG!'}],badges:[]}));
assert.equal(rows.at(-1).noticeType,'resub');
assert.equal(rows.at(-1).systemMessage,'subber subscribed for 6 months');
assert.equal(rows.at(-1).noticeColor,'#9146ff');
c.selected='beta'; c.changeChannel();
c.selected='alpha'; c.changeChannel();
c.acceptLine(msg(106));
assert.equal(rows.length,0);
c.chatExited(); c.reconcileChat();
assert.equal(c.chatProc.running,true);
c.accountChanging=true; c.changeChannel(); c.chatExited(); c.reconcileChat();
assert.equal(c.chatProc.running,false);
c.accountChanging=false; c.selected='self'; c.reconcileChat();
assert.equal(c.ownChannel,true);
assert.equal(c.chatProc.running,false);
c.selected='beta'; c.changeChannel(); c.reconcileChat();
assert.equal(c.chatProc.command.at(-1),'beta');
const calls=c.chatSync.calls;
c.chatProc.running=false; c.chatExited();
assert.match(c.chatStatus,/Chat arrêté/);
assert.equal(c.chatSync.calls,calls);
console.log('Chat controller: routing, history, late messages and exit PASS');
