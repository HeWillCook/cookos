"""Run: python3 tests/test_update.py   Uses throwaway Git repositories, a throwaway home and a pretend ssh."""
import importlib.machinery, importlib.util, io, json, os, shutil, subprocess, sys, tempfile, unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.dont_write_bytecode = True          # Keep bin/ clean.
SSH = """#!/bin/sh
for a; do host=$name; name=$last; last=$a; done         # ssh <options> <name> 'sh -s'
case "$name" in
    off) echo 'ssh: connect to host off port 22: Operation timed out' >&2; exit 255 ;;
    *) HOME="$HOMES/$name" exec sh -s ;;
esac
"""


class Update(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)
        (self.tmp / 'tools').mkdir()
        (self.tmp / 'tools/ssh').write_text(SSH)
        (self.tmp / 'tools/ssh').chmod(0o755)
        env = {'HOME': str(self.tmp), 'HOMES': str(self.tmp / 'homes'), 'PATH': f'{self.tmp}/tools:{os.environ["PATH"]}',
               'GIT_CONFIG_NOSYSTEM': '1', **{f'GIT_{who}_{what}': 'x@example.com' for who in ('AUTHOR', 'COMMITTER') for what in ('NAME', 'EMAIL')}}
        patch = mock.patch.dict(os.environ, env)
        patch.start()
        self.addCleanup(patch.stop)
        self.work = self.tmp / 'work'
        self.git('init', '-q', '-b', 'main', str(self.work), at=self.tmp)
        self.commit('One')
        self.git('clone', '-q', '--bare', str(self.work), str(self.tmp / 'hub.git'), at=self.tmp)
        self.git('remote', 'add', 'origin', str(self.tmp / 'hub.git'))
        loader = importlib.machinery.SourceFileLoader('cook_update', str(ROOT / 'bin/cook-update'))
        self.update = importlib.util.module_from_spec(importlib.util.spec_from_loader('cook_update', loader))
        loader.exec_module(self.update)
        self.update.ROOT = self.clone('homes/here/Developer/cookos')
        self.update.MACHINES = ()
        self.update.context = lambda: None
        self.update.link = lambda: None
        self.update.apps = lambda: []

    def git(self, *args, at=None):
        return subprocess.run(['git', *args], cwd=at or self.work, check=True, capture_output=True, text=True).stdout.strip()

    def commit(self, title, name='file'):
        (self.work / name).write_text(title)
        self.git('add', '.')
        self.git('commit', '-qm', title)

    def push(self, *titles):
        for title in titles:
            self.commit(title)
        self.git('push', '-q', 'origin', 'main')

    def clone(self, to):
        self.git('clone', '-q', str(self.tmp / 'hub.git'), str(self.tmp / to), at=self.tmp)
        return self.tmp / to

    def head(self, at):
        return self.git('log', '-1', '--format=%s', at=at)

    def cook(self, *args, code=0):
        out = io.StringIO()
        with redirect_stdout(out), redirect_stderr(out):
            self.assertEqual(self.update.main(list(args)), code, out.getvalue())
        return out.getvalue()

    def test_pulls_and_says_what_is_new(self):
        self.assertIn('already up to date', self.cook())
        self.git('switch', '-qc', 'idea')
        self.commit('Small step', 'other')
        self.git('switch', '-q', 'main')
        self.git('merge', '-q', '--no-ff', 'idea', '-m', 'Merge pull request #1 from me/idea', '-m', 'A better idea')
        self.push('Two')
        out = self.cook()
        self.assertIn('3 new commits', out)
        self.assertIn('- Two\n           - A better idea\n', out)
        self.assertNotIn('Merge pull', out)
        self.assertEqual(self.head(self.update.ROOT), 'Two')

    def test_leaves_other_branches_and_changed_files_alone(self):
        self.push('Two')
        (self.update.ROOT / 'file').write_text('mine')
        self.assertIn('Nothing was changed', self.cook(code=1))
        self.assertEqual((self.update.ROOT / 'file').read_text(), 'mine')
        self.git('checkout', '-q', 'file', at=self.update.ROOT)
        self.git('switch', '-qc', 'idea', at=self.update.ROOT)
        self.assertIn('is on idea, not main', self.cook(code=1))
        self.assertEqual(self.head(self.update.ROOT), 'One')

    def test_other_machines(self):
        stove, oven, busy = (self.clone(f'homes/{to}/cookos') for to in ('stove/Developer', 'oven/Code', 'busy/Code'))
        self.git('switch', '-qc', 'idea', at=busy)
        (self.tmp / 'homes/pantry').mkdir()
        self.push('Two')
        self.update.MACHINES = ('stove', 'oven', 'busy', 'pantry', 'off')
        out = self.cook()
        for line in ('stove    updated, 1 new commit\n', 'oven     updated, 1 new commit\n', 'busy     left alone, it is on the branch idea',
                     'pantry   no CookOS checkout there', 'off      skipped, no answer (ssh: connect to host off port 22: Operation timed out)'):
            self.assertIn(line, out)
        self.assertEqual([self.head(at) for at in (stove, oven, busy)], ['Two', 'Two', 'One'])
        self.assertIn('stove    already up to date', self.cook())

    def test_other_machines_rewrite_their_agent_instructions(self):
        stove = self.clone('homes/stove/Developer/cookos')
        (self.work / 'bin').mkdir()
        (self.work / 'bin/cook-context').write_text('#!/bin/sh\ntouch "$HOME/told"\n')
        (self.work / 'bin/cook-context').chmod(0o755)
        self.push('Two')
        self.update.MACHINES = ('stove',)
        self.assertIn('stove    updated, 1 new commit', self.cook())
        self.assertTrue((self.tmp / 'homes/stove/told').exists())
        (stove / 'bin/cook-context').write_text('#!/bin/sh\nexit 1\n')
        self.assertIn('agent instructions were not updated', self.cook(code=1))

    def test_a_machine_that_cannot_pull_counts_as_wrong(self):
        stove = self.clone('homes/stove/Developer/cookos')
        self.push('Two')
        (stove / 'file').write_text('mine')
        self.update.MACHINES = ('stove',)
        self.assertIn('stove    not updated:', self.cook(code=1))
        known = lambda: json.loads((self.update.STATE / 'update.json').read_text())
        self.assertEqual(list(known()), ['stove'])
        self.assertNotIn('stove', self.cook('--here'))
        self.assertEqual(list(known()), ['stove'])              # It was not looked at, so it is still behind.
        self.git('checkout', '-q', 'file', at=stove)
        self.cook()
        self.assertEqual(known(), {})

    def test_settings(self):
        loader = importlib.machinery.SourceFileLoader('again', str(ROOT / 'bin/cook-update'))
        link = importlib.util.module_from_spec(importlib.util.spec_from_loader('again', loader))
        loader.exec_module(link)
        link.ROOT = self.tmp / 'fake'
        (link.ROOT / 'bin').mkdir(parents=True)
        setup = link.ROOT / 'bin/cook-setup'

        def says(*states):
            lines = '\n'.join(f'  {state}  thing' for state in states)
            setup.write_text(f'#!/bin/sh\n[ "$1" = --check ] || {{ touch "{self.tmp}/ran"; exit 0; }}\ncat <<X\nCookOS\n\n{lines}\nX\nexit 1\n')
            setup.chmod(0o755)
            return link.link()
        self.assertIsNone(says('ok'))
        self.assertIn('differ', says('ok', 'missing', 'drift'))
        self.assertFalse((self.tmp / 'ran').exists())       # A setting changed on purpose is never replaced.
        self.assertIn('Linked', says('ok', 'missing'))
        self.assertTrue((self.tmp / 'ran').exists())


if __name__ == '__main__':
    unittest.main()
