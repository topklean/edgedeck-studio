import sys
import unittest
from pathlib import Path
from unittest.mock import Mock, patch
from urllib.error import HTTPError, URLError
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'backend'))
from chat_icons import BadgeCache, badge_catalog, message_icons

BASE = 'https://static-cdn.jtvnw.net/'
GLOBAL = BASE + 'badges/v1/global-id/2'
LOCAL = BASE + 'badges/v1/local-id/2'
EMOTE = BASE + 'emoticons/v2/emotesv2_abc/static/dark/2.0'

def data(url):
    return {'data':[{'set_id':'subscriber','versions':[{'id':'3','image_url_2x':url}]}]}

def event():
    return {'message': {'text':'Salut Kappa ! <b>', 'fragments':[
        {'type':'text','text':'Salut '}, {'type':'emote','text':'Kappa','emote':{'id':'emotesv2_abc','format':['static','animated']}},
        {'type':'text','text':' ! <b>'}]}, 'badges':[{'set_id':'subscriber','id':'3'}]}

class IconTests(unittest.TestCase):
    def test_fragment_order(self):
        pieces,badges = message_icons(event(), {('subscriber','3'):LOCAL})
        self.assertEqual(pieces,[{'text':'Salut '},{'text':'Kappa','url':EMOTE},{'text':' ! <b>'}])
        self.assertEqual(badges,[LOCAL])
    def test_emote_name_not_guessed(self):
        e=event(); e['message']['fragments'][1]['type']='text'
        self.assertNotIn('url',message_icons(e,{})[0][1])
    def test_invalid_emote_id(self):
        e=event(); e['message']['fragments'][1]['emote']['id']='../../bad?token=bad'
        self.assertEqual(message_icons(e,{})[0][1],{'text':'Kappa'})
    def test_invalid_badge_url(self):
        for url in ['https://evil.test/image','file:///etc/passwd',GLOBAL+'?q=x',GLOBAL.replace('jtvnw.net','jtvnw.net.evil.test')]:
            self.assertEqual(badge_catalog(data(url)),{})
            self.assertEqual(message_icons(event(),{('subscriber','3'):url})[1],[])
    def test_unknown_badge(self):
        self.assertEqual(message_icons(event(),{})[1],[])
    def test_badges_per_message(self):
        e=event(); e['badges']=[]
        self.assertEqual(message_icons(e,{('subscriber','3'):LOCAL})[1],[])
    def test_shared_chat(self):
        e=event(); e['source_badges']=[{'set_id':'other','id':'1'}]
        self.assertEqual(message_icons(e,{('subscriber','3'):LOCAL,('other','1'):GLOBAL})[1],[LOCAL])
    def test_incomplete_fragments(self):
        e=event(); e['message']['fragments'].pop()
        self.assertEqual(message_icons(e,{})[0],[{'text':e['message']['text']}])
    def test_missing_fragments(self):
        e=event(); del e['message']['fragments']
        self.assertEqual(message_icons(e,{})[0],[{'text':e['message']['text']}])
    def test_action(self):
        e=event(); e['message']['text']='\x01ACTION '+e['message']['text']+'\x01'
        self.assertEqual(message_icons(e,{})[0][1]['url'],EMOTE)
    def test_limits(self):
        e=event(); e['message']['fragments']=[{'type':'emote','text':'X','emote':{'id':'123'}}]*100; e['message']['text']='X'*100
        self.assertEqual(sum('url' in p for p in message_icons(e,{})[0]),40)
        e['message']={'text':'x'*2100,'fragments':[{'type':'text','text':'x'*2100}]}
        self.assertEqual(len(message_icons(e,{})[0][0]['text']),2000)
    def test_catalog_cache(self):
        cache=BadgeCache(); http=Mock(side_effect=[data(GLOBAL),data(LOCAL),{'data':[]}]); args=(http,'https://api.twitch.tv/helix/',{},'111','client')
        self.assertEqual(cache.load(*args)[('subscriber','3')],LOCAL)
        self.assertEqual(cache.load(*args)[('subscriber','3')],LOCAL)
        self.assertEqual(http.call_count,2)
        self.assertEqual(cache.load(http,args[1],{},'222','client')[('subscriber','3')],GLOBAL)
        self.assertEqual(http.call_count,3)
        self.assertTrue(http.call_args_list[0].args[0].endswith('chat/badges/global'))
        self.assertTrue(http.call_args_list[1].args[0].endswith('chat/badges?broadcaster_id=111'))
        self.assertEqual(http.call_args_list[0].kwargs['timeout'],3)
    def test_cache_error_and_retry(self):
        cache=BadgeCache(); http=Mock(side_effect=[data(GLOBAL),URLError('network'),data(LOCAL)])
        with patch('chat_icons.time.monotonic',return_value=100):
            self.assertEqual(cache.load(http,'helix/',{},'111','client')[('subscriber','3')],GLOBAL)
        with patch('chat_icons.time.monotonic',return_value=120):
            self.assertEqual(cache.load(http,'helix/',{},'111','client')[('subscriber','3')],GLOBAL)
        with patch('chat_icons.time.monotonic',return_value=161):
            self.assertEqual(cache.load(http,'helix/',{},'111','client')[('subscriber','3')],LOCAL)
        self.assertEqual(http.call_count,3)

    def test_badge_http_response_closed(self):
        error = HTTPError('https://api.twitch.tv', 429, 'private', {}, None)
        self.addCleanup(error.close)
        cache = BadgeCache()
        http = Mock(side_effect=[data(GLOBAL), error])
        with patch('chat_icons.time.monotonic',return_value=100):
            self.assertEqual(cache.load(http,'helix/',{},'111','client')[('subscriber','3')],GLOBAL)
        self.assertTrue(error.fp.closed)
