"""Run: python3 tests/test_wake.py   Sends nothing to the network and uses a throwaway home."""
import importlib.machinery, importlib.util, io, json, os, shutil, subprocess, sys, tempfile, unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAC = '02:00:00:aa:bb:cc'
sys.dont_write_bytecode = True          # Keep bin/ clean.


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.config = self.tmp / '.config/cookos/sometimes'

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def configure(self, text):
        self.config.parent.mkdir(parents=True, exist_ok=True)
        self.config.write_text(text)


class Wake(Base):
    def setUp(self):
        super().setUp()
        loader = importlib.machinery.SourceFileLoader('cook_wake', str(ROOT / 'bin/cook-wake'))
        self.wake = importlib.util.module_from_spec(importlib.util.spec_from_loader('cook_wake', loader))
        loader.exec_module(self.wake)
        self.wake.CONFIG = self.config
        self.sent, self.answers = [], []
        self.wake.send = self.sent.append
        self.wake.answers = lambda name: self.answers.pop(0) if self.answers else False
        self.wake.time.sleep = lambda s: None

    def cook(self, *args, code=0):
        out = io.StringIO()
        with redirect_stdout(out), redirect_stderr(out):
            self.assertEqual(self.wake.main(list(args)), code, out.getvalue())
        return out.getvalue()

    def test_add_then_wake(self):
        self.cook('--add', 'Grill', '02-00-00-AA-BB-CC')
        self.assertIn(f'grill {MAC}', self.config.read_text())
        self.answers = [False, False, True]
        self.assertIn('grill is on', self.cook())
        self.assertEqual(self.sent[0], bytes.fromhex('ff' * 6 + '020000aabbcc' * 16))

    def test_already_on_sends_nothing(self):
        self.configure(f'grill {MAC}\n')
        self.answers = [True]
        self.assertIn('already on', self.cook('GRILL'))
        self.assertEqual(self.sent, [])

    def test_no_answer_fails(self):
        self.configure(f'grill {MAC}\n')
        self.wake.WAIT = 0
        self.assertIn('did not answer', self.cook('grill', code=1))
        self.assertTrue(self.sent)

    def test_add_replaces_and_keeps_the_rest(self):
        self.configure(f'# mine\nother 02:00:00:00:00:01\ngrill 02:00:00:00:00:02\n')
        self.cook('--add', 'grill', MAC)
        self.assertEqual(self.config.read_text(), f'# mine\nother 02:00:00:00:00:01\ngrill {MAC}\n')

    def test_refuses_what_it_cannot_do(self):
        self.assertIn('--add', self.cook(code=1))
        self.cook('--add', 'grill', 'nonsense', code=1)
        self.cook('--add', 'two words', MAC, code=1)
        self.assertFalse(self.config.exists())
        self.configure(f'grill {MAC}\nother 02:00:00:00:00:01\n')
        self.assertIn('grill, other', self.cook(code=1))
        self.assertIn('stove', self.cook('stove', code=1))
        self.assertEqual(self.sent, [])


@unittest.skipUnless(shutil.which('sh'), 'needs sh')
class Status(Base):
    PEERS = ('100.64.0.1 counter me@ macOS -\n'
             '100.64.0.2 grill me@ windows offline, last seen 2h ago\n'
             '100.64.0.3 stove me@ linux offline, last seen 1d ago\n')

    def status(self, *args):
        stubs = self.tmp / 'bin'
        stubs.mkdir(exist_ok=True)
        for name, text in {'tailscale': self.PEERS, 'uptime': '10:00 up 1 day, load average: 0.10, 0.10, 0.10\n'}.items():
            (stubs / name).write_bytes(f"#!/bin/sh\ncat <<'X'\n{text}X\n".encode())
            (stubs / name).chmod(0o755)
        env = dict(os.environ, HOME=self.tmp.as_posix(), COOK_HOST='counter', NO_COLOR='1', LC_ALL='C.UTF-8',
                   PATH=str(stubs) + os.pathsep + os.environ['PATH'])
        r = subprocess.run(['sh', (ROOT / 'bin/cook-status').as_posix(), *args], capture_output=True, env=env)
        self.assertEqual(r.returncode, 0, r.stderr.decode())
        return r.stdout.decode()

    def test_only_listed_machines_may_be_off(self):
        self.configure(f'# comment\nGrill {MAC}\n')
        text = self.status()
        self.assertRegex(text, r'grill +windows, off until needed')
        self.assertRegex(text, r'stove +linux, offline')
        peers = {p['name']: p for p in json.loads(self.status('--json'))['tailscale']}
        self.assertEqual([peers[n]['sometimes_on'] for n in ('counter', 'grill', 'stove')], [False, True, False])
        self.assertEqual(peers['grill']['state'], 'offline')

    def test_works_without_the_list(self):
        self.assertRegex(self.status(), r'grill +windows, offline')
        self.assertEqual(len(json.loads(self.status('--json'))['tailscale']), 3)


if __name__ == '__main__':
    unittest.main()
