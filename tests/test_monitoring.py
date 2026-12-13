import collections
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'backend'))
import monitoring as m

class MonitoringTests(unittest.TestCase):
    def test_numeric(self):
        self.assertIsNone(m.number('N/A'))
        self.assertIsNone(m.number('nan'))
        self.assertIsNone(m.number('inf'))
        self.assertEqual(m.number('0'),0)
        self.assertIsNone(m.scaled(None))
        self.assertIsNone(m.ratio(0,0))
        self.assertEqual(m.ratio(0,100),0)
    def test_counter_reset(self):
        self.assertIsNone(m.delta(20,10))
        self.assertEqual(m.delta(20,20),0)
        self.assertIsNone(m.delta(None,20))
    def test_cpu(self):
        old=(100,0,20,800,80,0,0,0);new=(120,0,30,850,100,0,0,0)
        self.assertEqual(m.cpu_delta(old,new),(30,20))
        self.assertEqual(m.cpu_delta(old,old),(None,None))
        self.assertEqual(m.cpu_delta(new,old),(None,None))
    def test_target_validation(self):
        for host in ['1.1.1.1','2001:db8::1','router.local','example.org.','a']:
            self.assertTrue(m.valid_target(host),host)
        for host in [None,'','-n','a b','a;id','https://example.org','@evil','a..b','a'*64,'foo/bar','foo\nbar','fe80::1%eth0']:
            self.assertFalse(m.valid_target(host),host)
    def test_request_opt_in(self):
        with tempfile.TemporaryDirectory() as t,patch.dict(os.environ,{'EDGE_STUDIO_CONFIG':t}):
            self.assertEqual(m.selected_requests(),(set(),set(),set()))
            p=Path(t)/'dashboard.json';p.write_text(json.dumps({'widgets':[{'kind':'ping','monitorSource':'192.0.2.1'},{'kind':'dns_latency','monitorSource':'example.org'},{'kind':'cpu','monitorSource':'1.1.1.1'},{'kind':'ping','monitorSource':'-x'}]}))
            self.assertEqual(m.selected_requests(),({'ping','dns_latency','cpu'},{'192.0.2.1'},{'example.org'}))
    def test_request_limits(self):
        with tempfile.TemporaryDirectory() as t,patch.dict(os.environ,{'EDGE_STUDIO_CONFIG':t}):
            Path(t,'dashboard.json').write_text(json.dumps({'widgets':[{'kind':'ping','monitorSource':f'h{i}.local'} for i in range(32)]}))
            self.assertEqual(len(m.selected_requests()[1]),8)
    def test_ping_no_command_for_invalid(self):
        with patch.object(m.subprocess,'run') as run:
            self.assertEqual(m.ping_once('-x'),(None,None));run.assert_not_called()
    def test_probe_history(self):
        history={}
        def r(ok,t):return m.probe_records({('ping','test'):(ok,t)},history)
        self.assertEqual(r(True,10)['ping'][0]['value'],10)
        self.assertIsNone(r(False,None)['jitter'][0]['value'])
        self.assertEqual(r(True,20)['packet_loss'][0]['value'],33.33)
        self.assertEqual(r(True,25)['jitter'][0]['value'],5)
        self.assertIsNone(r(None,None)['packet_loss'][0]['value'])
        self.assertEqual(len(history['test']),4)
        for i in range(30):r(True,i)
        self.assertEqual(len(history['test']),20)
    def test_record_null_vs_zero(self):
        self.assertIsNone(m.record(None)['value'])
        self.assertEqual(m.record(0)['value'],0)
        json.dumps(m.record(float('nan')),allow_nan=False)
    def test_network_missing_tcp(self):
        with patch.object(m,'read',return_value=''),patch.object(m,'command',return_value=None):
            self.assertIsNone(m.network_details()['tcp_connections'][0]['value'])
    def test_gpu_nvidia(self):
        with patch.object(m,'command',return_value='GPU-X, Example GPU, 40, 1024, 4096, 60, 75.5, 1200, 5000, 35, 20, N/A\n'):
            result=m.gpu_metrics();i=[x for x in result['vram_pct'] if x['id']=='GPU-X'][0]
            self.assertEqual(i['value'],25)
            self.assertIsNone([x for x in result['gpu_decoder'] if x['id']=='GPU-X'][0]['value'])
    def test_disk_delta_units(self):
        c=m.Collector()
        try:
            old=(0,0,0,0,0,0,0,0,0,0,0);new=(2,0,2048,10,3,0,4096,15,0,50,0)
            c.t=100;c.disk={'testdisk':old}
            with patch.object(m.time,'monotonic',return_value=102),patch.object(m,'disk_snapshot',return_value={'testdisk':new}),patch.object(m,'selected_requests',return_value=(set(),set(),set())),patch.object(c,'cached',return_value={}):
                out=c.sample()['monitor']
            self.assertEqual(out['disk_iops'][0]['value'],2.5)
            self.assertEqual(out['disk_read'][0]['value'],.52)
            self.assertEqual(out['disk_write'][0]['value'],1.05)
            self.assertEqual(out['disk_latency'][0]['value'],5)
            self.assertEqual(out['disk_busy'][0]['value'],2.5)
        finally:c.pool.shutdown(wait=True,cancel_futures=True)
    def test_network_summary_collector_and_missing_interfaces(self):
        c=m.Collector()
        try:
            old=[0]*16; new=[0]*16; new[0]=4_000_000; new[8]=2_000_000
            c.t=100;c.net={'eth0':tuple(old)}
            with patch.object(m.time,'monotonic',return_value=102),patch.object(m,'net_snapshot',return_value={'eth0':tuple(new)}),patch.object(m,'selected_requests',return_value=({'monitor_network'},set(),set())),patch.object(c,'cached',return_value={}):
                out=c.sample()['monitor']
            self.assertEqual(out['rx'][0]['id'],'default')
            self.assertEqual(out['rx'][0]['value'],2)
            self.assertEqual(out['tx'][0]['value'],1)
            with patch.object(m.time,'monotonic',return_value=104),patch.object(m,'net_snapshot',return_value={}),patch.object(m,'selected_requests',return_value=({'monitor_network'},set(),set())),patch.object(c,'cached',return_value={}):
                out=c.sample()['monitor']
            self.assertIsNone(out['rx'][0]['value'])
            self.assertIsNone(out['tx'][0]['value'])
        finally:c.pool.shutdown(wait=True,cancel_futures=True)
    def test_temperature_summary_requests_gpu(self):
        c=m.Collector()
        try:
            with patch.object(m,'selected_requests',return_value=({'monitor_temperatures'},set(),set())),patch.object(c,'cached',return_value={}) as cached:
                c.sample()
                self.assertIn('gpu',[call.args[0] for call in cached.call_args_list])
        finally:c.pool.shutdown(wait=True,cancel_futures=True)
    def test_smoke_real_linux(self):
        c=m.Collector()
        try:
            with patch.object(m,'selected_requests',return_value=(set(),set(),set())):
                a=c.sample();b=c.sample()
            self.assertIn('cpu',b['monitor']);self.assertIn('ram',b['monitor'])
            self.assertIn('monitor',a);json.dumps(b,allow_nan=False)
        finally:c.pool.shutdown(wait=True,cancel_futures=True)
    def test_manifest(self):
        data=json.loads(Path(__file__).resolve().parents[1].joinpath('backend/monitor_catalog.json').read_text())
        self.assertEqual(len(data),94);self.assertEqual(len(set(x['kind'] for x in data)),94)
        self.assertTrue(all(x['monitor'] for x in data))

if __name__=='__main__':unittest.main()
