"""Run: python3 tests/test_pass.py   Talks to no machine but this one."""
import fcntl, importlib.machinery, importlib.util, io, json, ssl, subprocess, sys, tempfile, threading, time, unittest
from contextlib import redirect_stderr, redirect_stdout
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.dont_write_bytecode = True
TOKEN = '01234567-89ab-cdef-0123-456789abcdef'

BLENDER = r"""00:01.406  blend            | Read blend: "C:\Users\cook\jobs\film-abc123\film.blend"
00:02.188  render           | Rendering animation (frames 1..4)
00:02.188  render           | Rendering frame 1
00:03.891  render           | Fra: 1 | Mem: 1M | Synchronizing object | p.002
00:09.000  render           | Fra: 1 | Remaining: 00:00.47 | Mem: 619M | Sample 64/64
00:10.000  render           | Saved: 'C:\Users\cook\jobs\film-abc123\out\f_0001.png'
00:10.000  render           | Time: 00:10.00 (Saving: 00:00.18)
00:10.100  render           | Rendering frame 2
00:15.000  render           | Fra: 2 | Remaining: 00:05.00 | Mem: 619M | Sample 32/64
"""


class Base(unittest.TestCase):
    def setUp(self):
        loader = importlib.machinery.SourceFileLoader('cook_pass', str(ROOT / 'bin/cook-pass'))
        self.app = importlib.util.module_from_spec(importlib.util.spec_from_loader('cook_pass', loader))
        loader.exec_module(self.app)
        state = tempfile.TemporaryDirectory()
        self.addCleanup(state.cleanup)
        self.home = Path(state.name)
        self.app.grill.JOBS = self.home / 'jobs'
        self.app.grill.JOBS.mkdir()
        self.app.KITCHEN = self.home / 'kitchen.json'

    def main(self, *args):
        out = io.StringIO()
        with redirect_stdout(out), redirect_stderr(out):
            return self.app.main(list(args)), out.getvalue()


class Jobs(Base):
    def job(self, command, log, stage='running', id='20261223-010203-000001-1', **more):
        about = {'id': id, 'name': 'film', 'folder': str(self.home), 'there': r'%USERPROFILE%\jobs\film-abc123',
                 'command': command, 'pid': 1, 'started': time.time() - 20, 'ran': time.time() - 15, 'stage': stage, **more}
        (self.app.grill.JOBS / f'{id}.json').write_text(json.dumps(about))
        path = self.app.grill.JOBS / f'{id}.log'
        path.write_text(log)
        return path

    def held(self, *args, **more):
        file = open(self.job(*args, **more), 'ab')
        self.addCleanup(file.close)
        fcntl.flock(file, fcntl.LOCK_EX)

    def one(self):
        [job] = self.app.jobs()['jobs']
        return job

    def test_blender_frames(self):
        self.held(['blender', '-b', 'film.blend', '-a'], BLENDER)
        job = self.one()
        self.assertEqual((job['kind'], job['stage'], job['label'], job['detail'], job['image']),
                         ('render', 'running', 'Frame 2 of 4', '10 s a frame', 'f_0001.png'))
        self.assertAlmostEqual(job['fraction'], 1.5 / 4)
        self.assertAlmostEqual(job['left'], 25)

    def test_blender_range_and_step(self):
        log = BLENDER.replace('1..4', '100..108').replace('frame 1\n', 'frame 100\n').replace('frame 2\n', 'frame 104\n').replace('Fra: 2', 'Fra: 104')
        self.held(['blender', '-j', '4', '-a'], log)
        job = self.one()
        self.assertEqual(job['label'], 'Frame 104, 100 to 108')
        self.assertAlmostEqual(job['fraction'], 1.5 / 3)

    def test_blender_still(self):
        self.held(['blender', '-f', '7'], 'x | Rendering frame 7\nx | Fra: 7 | Mem: 1M | Sample 16/64\n')
        job = self.one()
        self.assertEqual((job['label'], job['detail'], job['fraction']), ('Frame 7', 'Sample 16 of 64', .25))

    def test_ffmpeg(self):
        self.held(['ffmpeg', '-i', 'in.mov', 'out.mp4'], '  Duration: 00:02:00.00, start: 0\nframe=1 time=00:00:10.00 speed=4x\rframe=9 time=00:00:30.00 bitrate=1 speed=2.5x\r')
        job = self.one()
        self.assertEqual((job['label'], job['detail'], job['fraction']), ('0:30 of 2:00', '2.5× real time', .25))

    def test_training(self):
        self.held(['uv', 'run', 'train.py'], 'Epoch 3/10\n 50%|#####     | 5/10 [00:05<00:05, 1.0it/s]')
        job = self.one()
        self.assertEqual(job['label'], 'Epoch 3 of 10')
        self.assertAlmostEqual(job['fraction'], .25)

    def test_script_that_renders_pictures(self):
        self.held(['blender', '--python', 'r.py'], "x | Saved: 'C:\\Users\\cook\\jobs\\film-abc123\\a.png'\nx | Saved: 'C:\\Users\\cook\\jobs\\film-abc123\\b.png'\n")
        job = self.one()
        self.assertEqual((job['label'], job['image']), ('2 pictures so far', 'b.png'))

    def test_silent_script(self):
        self.held(['python', 'x.py'], '')
        job = self.one()
        self.assertEqual((job['stage'], job['last']), ('running', ''))
        self.assertNotIn('fraction', job)

    def test_job_that_died_is_lost(self):
        self.job(['python', 'x.py'], 'hello\n')
        self.assertEqual(self.one()['stage'], 'lost')
        self.assertEqual(self.main('stop', '20261223-010203-000001-1'), (1, 'That job is not running.\n'))

    def test_broken_record_hides_nothing_else(self):
        self.job(['python', 'x.py'], '', stage='done', ended=1)
        (self.app.grill.JOBS / '20990101-000000-000000-9.json').write_text('{')
        self.assertEqual(self.one()['stage'], 'done')

    def test_pictures_stay_inside_the_job(self):
        job = {'there': r'%USERPROFILE%\jobs\film-abc123'}
        base = 'C:\\Users\\cook\\jobs\\film-abc123\\'
        self.assertEqual(self.app.within(job, base + r'out\f 1.png'), ['out', 'f 1.png'])
        for path in [base + r'..\other\a.png', base + 'a"&del.png', base + '%X%.png', r'C:\Windows\a.png', '']:
            self.assertIsNone(self.app.within(job, path), path)

    def test_ids_cannot_leave_the_folder(self):
        self.assertEqual(self.main('stop', '../../x')[0], 1)

    def test_a_real_job_shows_and_stops(self):
        """cook grill run, with sh standing in for the Grill."""
        script = f"""
import importlib.machinery, importlib.util, pathlib, sys
loader = importlib.machinery.SourceFileLoader('g', {str(ROOT / 'bin/cook-grill')!r})
g = importlib.util.module_from_spec(importlib.util.spec_from_loader('g', loader)); loader.exec_module(g)
g.JOBS = pathlib.Path({str(self.app.grill.JOBS)!r}); g.BATCH_SSH = ['sh', '-c', 'printf R; echo 40%\\\\|; exec sleep 30', 'sh']
g.check = g.send = g.tell = lambda *a, **k: None
sys.exit(g.main(['run', 'python', 'x.py']))"""
        proc = subprocess.Popen([sys.executable, '-B', '-c', script], cwd=self.home, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.addCleanup(proc.kill)
        end = time.time() + 10
        while time.time() < end and not (self.app.jobs()['jobs'] and 'fraction' in self.one()):
            time.sleep(.05)
        job = self.one()
        self.assertEqual((job['stage'], job['fraction']), ('running', .4))
        self.assertEqual(self.main('stop', job['id'])[0], 0)
        self.assertEqual(proc.wait(10), 130)
        self.assertEqual(self.one()['stage'], 'stopped')


class Grill(Base):
    def test_off_is_left_asleep(self):
        self.app.tailnet, self.app.remote = lambda: {'grill': False}, mock.Mock()
        self.assertEqual(self.app.the_grill(), {'state': 'off'})
        self.app.remote.assert_not_called()

    def test_reading(self):
        said = {'gpu': 'NVIDIA GeForce RTX 3060, 9000, 12288, 97, 71, 164.2, 170.00, [N/A]\n', 'apps': 'C:\\Program Files\\Blender 5.3\\blender.exe\n[Insufficient Permissions]\n', 'cpu': .1, 'memory': [1, 2], 'disk': [1, 2], 'up': 5}
        self.app.tailnet = lambda: None
        self.app.remote = mock.Mock(return_value=SimpleNamespace(returncode=0, stdout=json.dumps(said), stderr=''))
        out = self.app.the_grill()
        self.assertEqual((out['state'], out['gpu']['name'], out['gpu']['busy'], out['gpu']['free'], out['gpu']['fan']),
                         ('on', 'RTX 3060', .97, False, None))
        self.assertEqual(out['apps'], ['blender'])

    def test_no_answer(self):
        self.app.tailnet = lambda: {'grill': True}
        self.app.remote = mock.Mock(return_value=SimpleNamespace(returncode=255, stdout='', stderr='banner\ntimed out\n'))
        self.assertEqual(self.app.the_grill(), {'state': 'silent', 'note': 'timed out'})


RESOURCES = [
    {'type': 'node', 'node': 'kitchen', 'status': 'online', 'cpu': .1, 'maxcpu': 16, 'mem': 5, 'maxmem': 32, 'uptime': 99},
    {'type': 'qemu', 'vmid': 101, 'name': 'oven', 'status': 'stopped', 'maxcpu': 2, 'mem': 0, 'maxmem': 4, 'maxdisk': 40, 'template': 0},
    {'type': 'qemu', 'vmid': 100, 'name': 'stove', 'status': 'running', 'cpu': .3, 'maxcpu': 8, 'mem': 9, 'maxmem': 16, 'maxdisk': 200, 'uptime': 50},
    {'type': 'qemu', 'vmid': 900, 'name': 'ubuntu-base', 'status': 'stopped', 'template': 1},
    {'type': 'storage', 'storage': 'local-lvm', 'node': 'kitchen', 'disk': 10, 'maxdisk': 100},
    {'type': 'sdn', 'sdn': 'localnetwork'}]


class Kitchen(Base):
    def setUp(self):
        super().setUp()
        seen = self.seen = []
        now = time.time()
        tasks = [{'upid': 'a', 'type': 'vzdump', 'id': '100', 'starttime': now - 60},
                 {'upid': 'b', 'type': 'vzdump', 'id': '101', 'starttime': now - 900, 'endtime': now - 800, 'status': 'no space left'},
                 {'upid': 'c', 'type': 'qmstart', 'id': '100', 'starttime': now - 900, 'endtime': now - 899, 'status': 'OK'},
                 {'upid': 'd', 'type': 'vzdump', 'id': '', 'starttime': now - 2e5, 'endtime': now - 19e4, 'status': 'old'}]

        class Proxmox(BaseHTTPRequestHandler):
            def do_GET(self):
                seen.append((self.path, self.headers['Authorization']))
                good = self.headers['Authorization'] == f'PVEAPIToken=pass@pve!counter={TOKEN}'
                body = json.dumps({'data': tasks if self.path.endswith('tasks') else RESOURCES}).encode()
                self.send_response(200 if good else 401)
                self.end_headers()
                self.wfile.write(body if good else b'')

            def log_message(self, *_):
                pass

        pem = self.home / 'pve.pem'
        subprocess.run(['openssl', 'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-subj', '/CN=kitchen', '-days', '1',
                        '-keyout', pem, '-out', self.home / 'cert.pem'], check=True, capture_output=True)
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(self.home / 'cert.pem', pem)
        self.server = HTTPServer(('127.0.0.1', 0), Proxmox)
        self.server.handle_error = lambda *_: None
        self.server.socket = context.wrap_socket(self.server.socket, server_side=True)
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)
        self.port = self.server.server_port
        self.app.tailnet = lambda: {}

    def known(self, token=TOKEN, mark=None):
        line, real = self.app.certificate('127.0.0.1', self.port)
        line.close()
        self.app.KITCHEN.write_text(json.dumps({'host': '127.0.0.1', 'port': self.port, 'user': 'pass@pve!counter', 'certificate': mark or real}))
        self.app.secret = lambda: token

    def test_not_set_up(self):
        self.assertEqual(self.app.the_kitchen(), {'state': 'unset'})

    def test_vms(self):
        self.known()
        out = self.app.the_kitchen()
        self.assertEqual(out['state'], 'on')
        self.assertEqual([(g['name'], g['state'], g['memory']) for g in out['guests']], [('stove', 'running', [9, 16]), ('oven', 'stopped', [0, 4])])
        self.assertEqual([(t['name'], t['state']) for t in out['tasks']], [('Backup stove', 'running'), ('Backup oven', 'failed')])
        self.assertEqual(out['stores'], [{'name': 'local-lvm', 'disk': [10, 100]}])

    def test_token_is_never_sent_to_a_stranger(self):
        self.known(mark='0' * 64)
        out = self.app.the_kitchen()
        self.assertEqual(out['state'], 'silent')
        self.assertIn('different certificate', out['note'])
        self.assertEqual(self.seen, [])

    def test_refused_token(self):
        self.known(token='wrong')
        self.assertIn('refused the token', self.app.the_kitchen()['note'])

    def test_unreachable(self):
        self.known()
        about = json.loads(self.app.KITCHEN.read_text())
        self.app.KITCHEN.write_text(json.dumps({**about, 'port': 1}))
        self.assertEqual(self.app.the_kitchen(), {'state': 'silent', 'note': 'It did not answer'})
        self.app.tailnet = lambda: {'127': False}
        self.assertEqual(self.app.the_kitchen()['state'], 'off')

    def test_connect_saves_the_token_out_of_sight(self):
        real, saved = subprocess.run, []
        def fake(args, **how):
            if args[0] != 'security':
                return real(args, **how)
            saved.append((args, how.get('input')))
            return SimpleNamespace(returncode=0, stdout='')
        with mock.patch('builtins.input', side_effect=[f'https://127.0.0.1:{self.port}/', 'y']), \
             mock.patch.object(self.app.getpass, 'getpass', return_value=TOKEN), mock.patch.object(self.app.subprocess, 'run', fake):
            code, text = self.main('kitchen')
        self.assertEqual(code, 0, text)
        self.assertIn('2 VMs: stove, oven', text)
        [(args, typed)] = saved
        self.assertNotIn(TOKEN, ' '.join(args))
        self.assertIn(TOKEN, typed)
        self.assertNotIn(TOKEN, self.app.KITCHEN.read_text())

    def test_connect_stops_at_a_wrong_fingerprint(self):
        with mock.patch('builtins.input', side_effect=[f'127.0.0.1:{self.port}', 'n']):
            self.assertEqual(self.main('kitchen')[0], 1)
        self.assertFalse(self.app.KITCHEN.exists())


class Here(Base):
    def test_battery(self):
        for text, want in [
                ("Now drawing from 'AC Power'\n -InternalBattery-0 (id=1)\t100%; charged; 0:00 remaining present: true", (100, True, None)),
                ("Now drawing from 'Battery Power'\n -InternalBattery-0 (id=1)\t64%; discharging; 5:12 remaining present: true", (64, False, '5:12')),
                ("Now drawing from 'Battery Power'\n -InternalBattery-0 (id=1)\t64%; discharging; (no estimate) present: true", (64, False, None)),
                ("Now drawing from 'AC Power'\n", None)]:
            with mock.patch.object(self.app.subprocess, 'run', return_value=SimpleNamespace(stdout=text)):
                got = self.app.battery()
            self.assertEqual(got and (got['percent'], got['plugged'], got['left']), want)

    def test_last_good_backup(self):
        tasks = [{'type': 'vzdump', 'endtime': 5, 'status': 'OK'}, {'type': 'vzdump', 'endtime': 9, 'status': 'no space'},
                 {'type': 'qmstart', 'endtime': 8, 'status': 'OK'}, {'type': 'vzdump', 'starttime': 9}]
        self.assertEqual(self.app.backup(tasks), 5)
        self.assertIsNone(self.app.backup([]))

    def test_unsaved_leaves_out_what_is_safe(self):
        items = [{'path': '~/Developer/a', 'safe': True, 'state': 'on GitHub', 'used': 3},
                 {'path': '~/Developer/b', 'safe': False, 'state': '1 uncommitted file', 'used': 1},
                 {'path': '~/Developer/c', 'safe': False, 'state': 'only here', 'used': 2}]
        with mock.patch.object(self.app.subprocess, 'run', return_value=SimpleNamespace(returncode=0, stdout=json.dumps({'items': items}))):
            self.assertEqual([item['name'] for item in self.app.unsaved()['items']], ['c', 'b'])

    def test_sous_without_its_helpers(self):
        self.app.USAGE_DASH = 'http://127.0.0.1:1'
        with mock.patch.object(self.app.subprocess, 'run', side_effect=FileNotFoundError):
            self.assertEqual(self.app.sous(), {'limits': None, 'pulls': None})


class Usage(Base):
    def test_usage(self):
        self.assertEqual(self.main('--help')[0], 0)
        self.assertEqual(self.main('nonsense')[0], 2)
        self.assertEqual(self.main('--json', 'nonsense')[0], 2)


if __name__ == '__main__':
    unittest.main()
