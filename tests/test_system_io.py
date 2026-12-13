import sys, tempfile, unittest
from pathlib import Path
from unittest.mock import patch
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'backend'))
import collector, monitoring, system_io, backend_protocol

class SystemIOTests(unittest.TestCase):
    def test_read_policies(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / 'sample'
            for read in (collector.read, monitoring.read):
                self.assertEqual(read(p), '')
            p.write_bytes(b'  42\n')
            self.assertEqual(collector.read(p), '42')
            self.assertEqual(monitoring.read(p), '42')
            p.write_bytes(b'\xff')
            with self.assertRaises(UnicodeDecodeError):
                collector.read(p)
            self.assertEqual(monitoring.read(p), '\ufffd')
    def test_shared_protocol(self):
        self.assertIs(monitoring.emit, backend_protocol.emit)
        self.assertIs(collector.emit, backend_protocol.emit)
    def test_monitoring_error_and_shutdown(self):
        with patch.object(monitoring, 'Collector') as factory, patch.object(monitoring, 'emit') as emit, patch.object(monitoring.time, 'sleep', side_effect=KeyboardInterrupt):
            c = factory.return_value
            c.sample.side_effect = ValueError('private')
            monitoring.main()
            emit.assert_called_once_with({'monitor': {}, 'error': 'Collecte système indisponible'})
            c.pool.shutdown.assert_called_once_with(wait=False, cancel_futures=True)
