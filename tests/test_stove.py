"""Run: python3 tests/test_stove.py   Uses a throwaway local home and pretend Stove."""
import importlib.machinery, importlib.util, io, os, shutil, subprocess, sys, tempfile, time, unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.dont_write_bytecode = True


def load_stove():
    loader = importlib.machinery.SourceFileLoader('cook_stove', str(ROOT / 'bin/cook-stove'))
    mod = importlib.util.module_from_spec(importlib.util.spec_from_loader('cook_stove', loader))
    loader.exec_module(mod)
    return mod


class StoveUnit(unittest.TestCase):
    def setUp(self):
        self.stove = load_stove()
        self.tmp = Path(os.path.realpath(tempfile.mkdtemp()))
        self.addCleanup(shutil.rmtree, self.tmp)
        self.local_home = self.tmp / 'local'
        self.remote_home = self.tmp / 'remote'
        self.stubs = self.tmp / 'bin'
        for d in (self.local_home, self.remote_home, self.stubs):
            d.mkdir()

    def test_remote_rel_maps_developer_school_and_other_folders(self):
        dev = self.local_home / 'Developer/myapp'
        school = self.local_home / 'School/2027-spring/CS-3210/code/xv6'
        other = self.tmp / 'scratch/demo app'
        for d in (dev, school, other):
            d.mkdir(parents=True)
        self.assertEqual(self.stove.remote_rel(dev, self.local_home), 'Developer/myapp')
        self.assertEqual(self.stove.remote_rel(school, self.local_home), 'School/2027-spring/CS-3210/code/xv6')
        mapped = self.stove.remote_rel(other, self.local_home)
        self.assertRegex(mapped, r'^Stove/demo-app-[0-9a-f]{6}$')
        with self.assertRaises(self.stove.Stop):
            self.stove.remote_rel(self.local_home, self.local_home)

    def test_resolve_local_project_finds_developer_and_school(self):
        for rel in ('Developer/cookos', 'School/2027-spring/CS-3210', 'School/2027-spring/CS-3210/code/xv6'):
            (self.local_home / rel).mkdir(parents=True)
        self.assertEqual(self.stove.resolve_local_project('cookos', self.local_home), self.local_home / 'Developer/cookos')
        self.assertEqual(self.stove.resolve_local_project('cs-3210', self.local_home), self.local_home / 'School/2027-spring/CS-3210')
        self.assertEqual(self.stove.resolve_local_project('xv6', self.local_home), self.local_home / 'School/2027-spring/CS-3210/code/xv6')
        self.assertIsNone(self.stove.resolve_local_project('nope', self.local_home))

    def test_inside_tmux_launches_non_nested_ghostty_window(self):
        proj = self.local_home / 'Developer/cookos'
        proj.mkdir(parents=True)
        with mock.patch.object(self.stove, 'home_dir', return_value=self.local_home), \
             mock.patch.object(self.stove, 'in_local_tmux', return_value=True), \
             mock.patch.object(self.stove, 'can_open_ghostty', return_value=True), \
             mock.patch.object(self.stove, 'launch_ghostty', return_value=0) as launch, \
             mock.patch.object(self.stove, 'push') as push:
            self.assertEqual(self.stove.open_synced(proj, sync=True, here=False), 0)
            launch.assert_called_once_with([str(proj)])
            push.assert_not_called()

    def test_here_flag_syncs_and_attaches_directly(self):
        proj = self.local_home / 'Developer/cookos'
        proj.mkdir(parents=True)
        with mock.patch.object(self.stove, 'home_dir', return_value=self.local_home), \
             mock.patch.object(self.stove, 'in_local_tmux', return_value=True), \
             mock.patch.object(self.stove, 'can_open_ghostty', return_value=True), \
             mock.patch.object(self.stove, 'push') as push, \
             mock.patch.object(self.stove, 'open_remote_session', return_value=0) as attach:
            self.assertEqual(self.stove.open_synced(proj, sync=True, here=True), 0)
            push.assert_called_once_with(proj, 'Developer/cookos')
            attach.assert_called_once_with(rel='Developer/cookos', here=True)


@unittest.skipUnless(shutil.which('rsync') and shutil.which('tar'), 'needs rsync and tar')
class StoveEndToEnd(unittest.TestCase):
    """Real rsync + tar against a pretend Stove home via a local ssh shim."""

    def setUp(self):
        self.tmp = Path(os.path.realpath(tempfile.mkdtemp()))
        self.addCleanup(shutil.rmtree, self.tmp)
        self.local_home = self.tmp / 'local'
        self.remote_home = self.tmp / 'remote'
        self.stubs = self.tmp / 'bin'
        for d in (self.local_home, self.remote_home, self.stubs):
            d.mkdir()
        # Fake ssh: skip options and hostname, run the remote command with HOME=remote_home.
        (self.stubs / 'ssh').write_text(f'''#!/bin/sh
while [ "$#" -gt 0 ]; do
    case "$1" in
        -o|-l|-i|-p|-F) shift 2 ;;
        -*) shift ;;
        *) shift; break ;;
    esac
done
export HOME="{self.remote_home}"
cd "$HOME"
exec /bin/sh -c "$*"
''')
        (self.stubs / 'ssh').chmod(0o755)
        self.proj = self.local_home / 'Developer/demo'
        self.proj.mkdir(parents=True)

    def run_stove(self, *args, cwd=None):
        env = dict(os.environ, HOME=str(self.local_home),
                   PATH=f'{self.stubs}:{os.environ["PATH"]}')
        env.pop('TMUX', None)
        return subprocess.run([str(ROOT / 'bin/cook-stove'), *args],
                              cwd=str(cwd or self.proj), capture_output=True, text=True, env=env)

    def test_run_syncs_files_keeps_remote_deps_and_returns_outputs(self):
        # Local files: code + .env + macOS .venv + .git (skipped)
        (self.proj / 'app.py').write_text('print("ok")\n')
        (self.proj / '.env').write_text('MODE=test\n')
        (self.proj / '.venv').mkdir()
        (self.proj / '.venv/mac-only').write_text('arm64')
        (self.proj / '.git').mkdir()
        (self.proj / '.git/HEAD').write_text('ref: refs/heads/main\n')

        # Pre-existing Linux .venv and .git on Stove should survive sync untouched.
        remote_proj = self.remote_home / 'Developer/demo'
        (remote_proj / '.venv').mkdir(parents=True)
        (remote_proj / '.venv/linux-only').write_text('x86_64')
        (remote_proj / '.git').mkdir()
        (remote_proj / '.git/MARKER').write_text('stove-git')

        # Run a command on Stove that reads .env, writes an output file, and writes a skipped cache.
        cmd = 'sleep 0.05; cat .env; echo "result=42" > out.txt; mkdir -p __pycache__; echo x > __pycache__/a.pyc'
        res = self.run_stove(cmd)
        self.assertEqual(res.returncode, 0, res.stderr)
        self.assertIn('MODE=test', res.stdout)
        self.assertIn('1 file came back: out.txt', res.stderr)

        # Output came back locally, skipped cache did NOT.
        self.assertEqual((self.proj / 'out.txt').read_text(), 'result=42\n')
        self.assertFalse((self.proj / '__pycache__').exists())

        # Stove kept its own Linux .venv and .git, and did NOT get Mac's .venv.
        self.assertTrue((remote_proj / '.venv/linux-only').exists())
        self.assertFalse((remote_proj / '.venv/mac-only').exists())
        self.assertEqual((remote_proj / '.git/MARKER').read_text(), 'stove-git')

    def test_failed_command_preserves_exit_code_and_returns_logs(self):
        (self.proj / 'run.sh').write_text('echo fail\n')
        res = self.run_stove('sleep 0.05; echo "boom" > crash.log; exit 7')
        self.assertEqual(res.returncode, 7)
        self.assertEqual((self.proj / 'crash.log').read_text(), 'boom\n')

    def test_pull_brings_remote_files_without_deleting_local_ones(self):
        (self.proj / 'local-only.txt').write_text('keep me')
        remote_proj = self.remote_home / 'Developer/demo'
        remote_proj.mkdir(parents=True)
        (remote_proj / 'made-on-stove.txt').write_text('from stove')
        dry = self.run_stove('pull', '--dry-run')
        self.assertEqual(dry.returncode, 0, dry.stderr)
        self.assertFalse((self.proj / 'made-on-stove.txt').exists())
        res = self.run_stove('pull')
        self.assertEqual(res.returncode, 0, res.stderr)
        self.assertEqual((self.proj / 'made-on-stove.txt').read_text(), 'from stove')
        self.assertEqual((self.proj / 'local-only.txt').read_text(), 'keep me')


if __name__ == '__main__':
    unittest.main()
