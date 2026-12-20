"""Fake compositor and hardware only; never executes a system command."""
import copy
import importlib.util
from pathlib import Path
import sys
import unittest

PATH = Path(__file__).resolve().parents[1] / 'plugins/devices'
sys.path.insert(0,str(PATH))
SPEC = importlib.util.spec_from_file_location('device_apply', PATH/'device_apply.py')
A = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(A)


class TransactionTests(unittest.TestCase):
    def setUp(self):
        self.target = {'name':'DP-3','model':'XENEON EDGE','serial':'FIXTURE',
                       'display':{'backend':'Niri','transform':'Normal','scale':1.0,
                                  'currentMode':'2560x720@60266','modes':[
                                      {'id':'2560x720@60266','width':2560,'height':720,'refreshMilliHz':60266},
                                      {'id':'1920x1080@59939','width':1920,'height':1080,'refreshMilliHz':59939}]},
                       'ddc':{'model':'XENEON EDGE','serial':'FIXTURE','connector':'card1-DP-3','features':[
                           {'code':'10','kind':'continuous','current':50,'maximum':100,'declared':True},
                           {'code':'60','kind':'choice','current':'01','choices':['01','02'],'declared':True}]}}
        self.req={'name':'DP-3','serial':'FIXTURE','backend':'Niri','kind':'rotation','value':-90}
        self.calls=[]
        self.events=[]
        self.keep=True

    def snapshot(self, features):
        return {'status':'resolved','target':copy.deepcopy(self.target)}

    def fake_run(self, cmd, timeout):
        self.calls.append(cmd)
        self.assertEqual(timeout,12)
        if cmd[0]=='niri':
            self.assertEqual(cmd[:4],['niri','msg','output','DP-3'])
            if cmd[4]=='transform':
                self.target['display']['transform']=cmd[5]
        elif cmd[0]=='ddcutil':
            self.assertEqual(cmd[:5],['ddcutil','--model=XENEON EDGE','--sn=FIXTURE','setvcp','10'])
            self.target['ddc']['features'][0]['current']=int(cmd[5])
        return 'ok',''

    def execute(self):
        return A.transaction(self.req,self.snapshot,self.fake_run,self.events.append,lambda:self.keep)

    def test_real_rotation_and_confirmation(self):
        self.assertEqual(self.execute(),'applied')
        self.assertEqual(self.calls,[['niri','msg','output','DP-3','transform','270']])
        self.assertEqual(self.events,['confirm'])

    def test_unconfirmed_rolls_back(self):
        self.keep=False
        self.assertEqual(self.execute(),'rolled_back')
        self.assertEqual(self.calls[-1],['niri','msg','output','DP-3','transform','normal'])
        self.assertEqual(self.events,['confirm','restoring'])

    def test_wrong_identity_and_unsupported_backend_refused(self):
        self.req['serial']='OTHER'
        self.assertEqual(self.execute(),'refused')
        self.req['serial']='FIXTURE'
        self.target['display']['backend']='Hyprland'
        self.assertEqual(self.execute(),'refused')
        self.assertEqual(self.calls,[])

    def test_ddc_value_and_input_guard(self):
        self.req.update(kind='vcp',code='10',value=80)
        self.assertEqual(self.execute(),'applied')
        self.assertEqual(self.target['ddc']['features'][0]['current'],80)
        self.req.update(code='60',value='02')
        self.assertEqual(self.execute(),'refused')
        self.req.update(code='10',value=101)
        self.assertEqual(self.execute(),'refused')
        self.assertEqual(len(self.calls),1)

    def test_reused_connector_never_rolled_back(self):
        def confirm():
            self.target['serial']='OTHER'
            return False
        self.assertEqual(A.transaction(self.req,self.snapshot,self.fake_run,self.events.append,confirm),'rollback_failed')
        self.assertEqual(len(self.calls),1)

    def test_backend_command_plans(self):
        native=self.target['display']
        for backend,expected in [('Niri',['niri','msg','output','DP-3','transform','90']),
                                 ('wlr-randr',['wlr-randr','--output','DP-3','--transform','90']),
                                 ('XRandR',['xrandr','--output','DP-3','--rotate','left']),
                                 ('KScreen',['kscreen-doctor','output.DP-3.rotation.left'])]:
            self.assertEqual(A.display_commands({**native,'backend':backend},'DP-3','rotation',90)[3],expected)
        self.assertIsNone(A.display_commands(native,'DP-3','mode','unknown'))
        kde={**native,'backend':'KScreen','modes':[dict(m,nativeId=str(i+1)) for i,m in enumerate(native['modes'])]}
        self.assertEqual(A.display_commands(kde,'DP-3','mode','1920x1080@59939')[3],['kscreen-doctor','output.DP-3.mode.2'])
        self.assertEqual(A.display_commands(native,'DP-3','mode','1920x1080@59939')[3][-1],'1920x1080@59.939')


if __name__ == '__main__':
    unittest.main()
