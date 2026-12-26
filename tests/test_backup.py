"""Run: python3 tests/test_backup.py   Uses a throwaway home and a folder in place of Pantry."""
import fcntl, json, os, shutil, subprocess, tempfile, time, unittest
from pathlib import Path
from unittest import mock

TOOL = Path(__file__).resolve().parent.parent / 'bin/cook-backup'


class Backup(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(os.path.realpath(tempfile.mkdtemp()))
        self.home, self.to = self.tmp / 'home', self.tmp / 'Counter'
        self.home.mkdir()

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def cook(self, *args, ok=True, to=None):
        env = dict(os.environ, HOME=str(self.home), COOK_BACKUP_TO=str(to or self.to))
        r = subprocess.run([str(TOOL), *args], capture_output=True, text=True, env=env, stdin=subprocess.DEVNULL)
        self.assertEqual(r.returncode == 0, ok, r.stdout + r.stderr)
        return r.stdout + r.stderr

    def write(self, name, text='x'):
        path = self.home / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
        return path

    def said(self):
        return json.loads((self.home / '.local/state/cookos/backup.json').read_text())

    def kept(self):
        return sorted(str(p.relative_to(self.to)) for p in self.to.rglob('*') if p.is_file())

    def test_what_goes_and_what_stays_home(self):
        self.write('Developer/app/main.py')
        self.write('Developer/app/.env', 'KEY=1')
        self.write('Developer/app/.git/HEAD')
        self.write('Developer/app/package.json')
        self.write('Developer/app/node_modules/x/index.js')
        self.write('Developer/odd [1]/package.json')
        self.write('Developer/odd [1]/node_modules/y.js')
        self.write('Developer/swift/Package.swift')
        self.write('Developer/swift/.build/out.o')
        self.write('Developer/swift/DerivedData/index')
        self.write('Developer/promo/.auth/chrome/Local State')
        self.write('Developer/promo/.auth/chrome/Default/Cookies')
        self.write('School/2027-spring/CS-3210/work/hw.md')
        self.write('Documents/Brain/wiki/note.md')
        self.write('Documents/taxes.pdf')
        self.cook()
        self.assertEqual(self.kept(), [
            'Brain/wiki/note.md', 'Developer/app/.env', 'Developer/app/.git/HEAD', 'Developer/app/main.py',
            'Developer/app/package.json', 'Developer/odd [1]/package.json', 'Developer/swift/Package.swift',
            'School/2027-spring/CS-3210/work/hw.md'])
        self.assertEqual(self.to.stat().st_mode & 0o777, 0o700)
        self.assertIsNone(self.said()['error'])
        self.assertLess(time.time() - self.said()['at'], 60)

    def test_settings_without_keys_or_sign_ins(self):
        for name in ('.zshrc', '.ssh/config', '.ssh/config.d/cookos.conf', '.claude/CLAUDE.md', '.claude/skills/a/SKILL.md',
                     '.claude/projects/p/memory/note.md', '.codex/config.toml',
                     # None of these go.
                     '.ssh/id_ed25519', '.ssh/config.d/spare.key', '.codex/auth.json', '.claude/.credentials.json',
                     '.claude/projects/p/chat.jsonl', '.claude/skills/a/node_modules/x.js', '.netrc', 'secret.txt'):
            self.write(name)
        self.cook()
        self.assertEqual(self.kept(), ['Settings/' + name for name in (
            '.claude/CLAUDE.md', '.claude/projects/p/memory/note.md', '.claude/skills/a/SKILL.md', '.codex/config.toml',
            '.ssh/config', '.ssh/config.d/cookos.conf', '.zshrc')])

    def test_the_copy_follows_but_is_never_emptied(self):
        old = self.write('Developer/app/old.txt')
        self.write('Developer/app/keep.txt')
        self.cook()
        old.unlink()
        self.cook()
        self.assertEqual(self.kept(), ['Developer/app/keep.txt'])
        # A folder that is gone or emptied, say because it moved, keeps its copy.
        shutil.rmtree(self.home / 'Developer')
        self.assertIn('left as it is', self.cook())
        self.assertEqual(self.kept(), ['Developer/app/keep.txt'])
        (self.home / 'Developer').mkdir()
        self.cook()
        self.assertEqual(self.kept(), ['Developer/app/keep.txt'])

    def test_a_dry_run_copies_nothing(self):
        self.write('Developer/app/a.txt')
        self.assertIn('a.txt', self.cook('--dry-run'))
        self.assertEqual(self.kept(), [])
        self.assertFalse((self.home / '.local/state/cookos/backup.json').exists())

    def test_a_file_it_cannot_read(self):
        secret = self.write('Developer/app/locked.txt')
        self.write('School/2027-spring/hw.md')
        secret.chmod(0)
        self.assertIn('Developer did not finish', self.cook(ok=False))
        self.assertIn('School/2027-spring/hw.md', self.kept())          # The rest still went.
        self.assertNotIn('at', self.said())
        self.assertIn('locked.txt', self.said()['error'])

    def test_git_scratch_folders_and_vanished_files(self):
        self.write('Developer/app/.git/objects/tmp_objdir-t3code-abc/x')
        self.write('Developer/app/.git/objects/ab/cd')
        self.cook()
        self.assertEqual(self.kept(), ['Developer/app/.git/objects/ab/cd'])
        # An rsync that only missed files which went away has still done its job.
        tools = self.tmp / 'bin'
        tools.mkdir()
        stand_in = tools / 'rsync'
        gone = 'rsync(1): error: a: open (2) in /x: No such file or directory'
        for said, ok in ((gone, True), (gone + '\nrsync(1): error: b: open (2) in /x: Permission denied', False)):
            stand_in.write_text(f'#!/bin/sh\ncat >&2 <<\'END\'\n{said}\nEND\nexit 23\n')
            stand_in.chmod(0o755)
            with mock.patch.dict(os.environ, PATH=f'{tools}:{os.environ["PATH"]}'):
                self.cook(ok=ok)

    def test_a_folder_it_cannot_open_keeps_its_copy(self):
        self.write('Developer/app/sub/a.txt')
        self.cook()
        locked = self.home / 'Developer/app/sub'
        locked.chmod(0)
        try:
            self.assertIn('Developer did not finish', self.cook(ok=False))
        finally:
            locked.chmod(0o755)
        self.assertEqual((self.to / 'Developer/app/sub').stat().st_mode & 0o777, 0o755)
        self.assertEqual(self.kept(), ['Developer/app/sub/a.txt'])

    def test_a_pantry_that_does_not_answer(self):
        self.write('Developer/app/a.txt')
        (self.tmp / 'file').write_text('in the way')
        self.cook(ok=False, to=self.tmp / 'file/Counter')
        self.assertTrue(self.said()['error'])
        self.assertNotIn('at', self.said())

    def test_the_schedule_copies_once_a_day_and_waits_for_a_store(self):
        self.write('Developer/app/a.txt')
        lock = self.home / '.local/state/cookos/pantry/lock'
        lock.parent.mkdir(parents=True)
        with open(lock, 'w') as storing:
            fcntl.flock(storing, fcntl.LOCK_EX)
            self.cook('--scheduled')
            self.assertEqual(self.kept(), [])
        self.cook('--scheduled')
        self.assertEqual(self.kept(), ['Developer/app/a.txt'])
        self.write('Developer/app/b.txt')
        self.cook('--scheduled')                                        # Not due again yet.
        self.assertEqual(self.kept(), ['Developer/app/a.txt'])

    def test_no_schedule_from_a_throwaway_checkout(self):
        worktree = self.tmp / '.t3/worktrees/cookos/x/bin'
        worktree.mkdir(parents=True)
        for name in ('cook-backup', 'cook-pantry'):
            shutil.copy2(TOOL.parent / name, worktree / name)
        r = subprocess.run([str(worktree / 'cook-backup'), 'on'], capture_output=True, text=True,
                           env=dict(os.environ, HOME=str(self.home)))
        self.assertEqual(r.returncode, 1, r.stdout + r.stderr)
        self.assertFalse((self.home / 'Library/LaunchAgents').exists())


if __name__ == '__main__':
    unittest.main()
