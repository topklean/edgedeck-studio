import sys
import tempfile
import unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'backend'))
import favorites as f

class Groups(unittest.TestCase):
    def setUp(self):
        temp=tempfile.TemporaryDirectory(); self.addCleanup(temp.cleanup)
        self.path=Path(temp.name)/'favorites.json'
        for name in ('alice','bob','charlie','dave'):
            f.transact(self.path,'add',name)
        self.group=self.run_op('group_create',name='Gaming')['groups'][-1]['id']
    def run_op(self, action, **payload):
        return f.transact(self.path, action, payload, detailed=True)
    def test_move_delete_group_no_loss(self):
        self.run_op('move_many',group=self.group,logins=['charlie','alice'])
        state=self.run_op('group_delete',group=self.group)
        self.assertEqual(state['channels'],['bob','dave','alice','charlie'])
        self.assertTrue(all(r['groupId']=='ungrouped' for r in state['favorites']))
        self.assertEqual(f.read_model(self.path)['excludedIds'],[])
        self.assertEqual(state['selected'],'dave')
    def test_rename_reorder_and_empty(self):
        second=self.run_op('group_create',name='Music')['groups'][-1]['id']
        self.run_op('group_rename',group=second,name='Jazz')
        state=self.run_op('group_move',group=second,before=self.group)
        self.assertEqual([g['name'] for g in state['groups']],['Non classés','Jazz','Gaming'])
    def test_reorder_before(self):
        self.run_op('move_many',group=self.group,logins=['alice','charlie'])
        state=self.run_op('move_many',group=self.group,logins=['charlie'],before='alice')
        self.assertEqual(state['channels'],['bob','dave','charlie','alice'])
    def test_bulk_remove_exclude_and_manual_add(self):
        f.transact(self.path,'resolve_ids',{'alice':'1','dave':'2'})
        state=self.run_op('remove_many',logins=['alice','dave'])
        self.assertEqual(state['selected'],'bob')
        self.assertEqual(f.read_model(self.path)['excludedIds'],['1','2'])
        self.run_op('add_local',login='alice')
        self.assertEqual(f.read_model(self.path)['excludedIds'],['2'])
        self.assertEqual(f.load(self.path)['selected'],'bob')
    def test_invalid_is_atomic(self):
        before=self.path.read_bytes()
        for action,payload in [('group_delete',{'group':'ungrouped'}),('group_create',{'name':'gaming'}),('move_many',{'group':self.group,'logins':['alice','absent']}),('remove_many',{'logins':['bob','bob']}),('move_many',{'group':self.group,'logins':['alice'],'before':'bob'})]:
            with self.subTest(action=action),self.assertRaises(ValueError):
                self.run_op(action,**payload)
            self.assertEqual(self.path.read_bytes(),before)
