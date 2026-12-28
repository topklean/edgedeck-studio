const fs=require('node:fs'),assert=require('node:assert/strict'),vm=require('node:vm');
const read=f=>fs.readFileSync(f,'utf8');
const source=read('core/TwitchAccount.qml');
let count=0;
function ok(v){assert.ok(v);count++;} function eq(a,b){assert.equal(a,b);count++;}
function fn(name){const start=source.indexOf('function '+name+'('),open=source.indexOf('{',start);let d=1,end=open+1;while(d){if(source[end]==='{')d++;else if(source[end]==='}')d--;end++;}return source.slice(start,end);}
const c=vm.createContext({info:{connected:true,user_id:'1',login:'old',write:true},accounts:[{connected:true,user_id:'1',login:'old',write:true}],operation:'',targetAccountId:'',changing:false,gotResult:false,deviceCode:'',feedback:'',revision:0,worker:{running:false},Quickshell:{shellDir:'/test'}});
Object.defineProperty(c,'busy',{get:()=>c.operation!==''});
for(const name of ['tr','accountById','effectiveAccountId','effectiveAccount','updateInfo','start','refresh','cancel','receive','finish'])vm.runInContext(fn(name),c);
eq(c.effectiveAccountId(''), '1');
c.start('authorize');eq(c.changing,true);eq(c.operation,'authorize');eq(c.revision,1);eq(c.worker.running,true);
c.receive({type:'device',code:'ABCD1234'});eq(c.deviceCode,'ABCD1234');c.refresh();eq(c.operation,'authorize');
c.receive({type:'device',code:'bad code'});eq(c.deviceCode,'ABCD1234');c.cancel();eq(c.worker.running,false);c.finish();eq(c.operation,'status');eq(c.changing,true);eq(c.deviceCode,'');
c.receive({type:'account',connected:true,user_id:'1',login:'old',write:true});c.finish();eq(c.changing,false);eq(c.operation,'');eq(c.info.login,'old');
c.start('add');eq(c.operation,'add');eq(c.worker.command[3],'add');
c.receive({type:'account',connected:true,user_id:'1',login:'old',write:true,accounts:[{connected:true,user_id:'1',login:'old',write:true},{connected:true,user_id:'2',login:'new',write:true}]});c.finish();eq(c.changing,true);eq(c.operation,'status');
c.receive({type:'account',connected:true,user_id:'1',login:'old',write:true,accounts:[{connected:true,user_id:'1',login:'old',write:true},{connected:true,user_id:'2',login:'new',write:true}]});c.finish();eq(c.changing,false);eq(c.accounts.length,2);
eq(c.effectiveAccountId(''), '');
eq(c.effectiveAccountId('2'), '2');
c.start('disconnect','2');eq(c.worker.command[4],'2');c.receive({type:'account',connected:true,user_id:'1',login:'old',write:true,accounts:[{connected:true,user_id:'1',login:'old',write:true}]});c.finish();c.receive({type:'account',connected:true,user_id:'1',login:'old',write:true,accounts:[{connected:true,user_id:'1',login:'old',write:true}]});c.finish();eq(c.accounts.length,1);eq(c.effectiveAccountId(''),'1');
c.start('disconnect');c.receive({type:'account',connected:false,user_id:'',login:'',write:false,accounts:[]});c.finish();c.receive({type:'account',connected:false,user_id:'',login:'',write:false,accounts:[]});c.finish();eq(c.info.connected,false);eq(c.changing,false);eq(c.accounts.length,0);
c.refresh();c.finish();eq(c.info.connected,false);eq(c.info.user_id,'');
for(const [file,tokens] of [['studio/StudioWindow.qml',['accountsTab: studioHeader.currentId === "accounts"','AccountSettings {','account:win.service.twitchAccount','onManageFavoritesRequested: accountId => win.openFavoriteManager(accountId)']],['studio/AccountSettings.qml',['"Twitch", "YouTube"','"OBS Studio", "Autres outils"','panel.account.start("add")','panel.account.start("authorize", accountCard.modelData.user_id)','panel.account.start("disconnect", targetId)','https://www.twitch.tv/activate','panel.manageFavoritesRequested(accountCard.modelData.user_id)']],['shell.qml',['property alias twitchAccount: twitchAccountService','if (twitchAccount.changing) { chatProc.running = false','onChangingChanged() { root.syncOwnChat() }']],['modules/twitch/TwitchChatController.qml',['&& !ownChannel && !accountChanging']],['widgets/WidgetHost.qml',['twitchAccount:host.service.twitchAccount','twitchAccountId:host.twitchAccountId']],['modules/twitch/ChatComposer.qml',['expected_user_id: senderId','onAccountRevisionChanged: resetContext()','senderId.length > 0 &&','readonly property string senderLogin']]])for(const t of tokens)ok(read(file).includes(t));
// Regression v0.5.10: Text implicit dimensions are read-only in Qt Quick.
// This is a targeted source check, not a QML load test.
const disconnectDialog=read('studio/AccountSettings.qml').split(/\bid:\s*disconnectDialog\b/)[1];
ok(!!disconnectDialog);
ok(/\bimplicitWidth:\s*350\s*\+\s*leftPadding\s*\+\s*rightPadding\b/.test(disconnectDialog));
const disconnectText=disconnectDialog.match(/contentItem:\s*Text\s*\{([^}]*)\}/);
ok(!!disconnectText);
ok(!/\bimplicit(?:Width|Height)\s*:/.test(disconnectText[1]));
ok(/\bwrapMode:\s*Text\.WordWrap\b/.test(disconnectText[1]));
ok(/panel\.account\.start\("disconnect"/.test(disconnectDialog));
console.log(count+' assertions account state transitions, cancellation, identity and static wiring (no QML runtime)');
