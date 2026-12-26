"""Run: python3 tests/test_pantry.py   Uses a throwaway home and Pantry."""
import importlib.machinery, importlib.util, json, os, shutil, subprocess, tempfile, unittest
from pathlib import Path
from unittest import mock

TOOL = Path(__file__).resolve().parent.parent / 'bin/cook-pantry'


class Pantry(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(os.path.realpath(tempfile.mkdtemp()))
        self.home, self.shelf, self.bin = (self.tmp / n for n in ('home', 'pantry', 'bin'))
        for d in (self.home, self.shelf, self.bin, self.tmp / 'trash'):
            d.mkdir()
        # A stand-in, so tests never reach the real Trash.
        (self.bin / 'trash').write_text(f'#!/bin/sh\nrm -rf "{self.tmp}/trash/${{1##*/}}"; exec mv "$1" "{self.tmp}/trash/"\n')
        (self.bin / 'trash').chmod(0o755)
        self.finder('exit 1')                                   # Nor the real Finder.
        self.course = self.home / 'School/2026-fall/CS-3210'
        self.cook('pantry', self.shelf)

    def finder(self, does):
        (self.bin / 'osascript').write_text(f'#!/bin/sh\nfor last; do :; done\n{does}\n')
        (self.bin / 'osascript').chmod(0o755)

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def cook(self, *args, ok=True):
        env = dict(os.environ, HOME=str(self.home), PATH=f'{self.bin}:{os.environ["PATH"]}')
        r = subprocess.run([str(TOOL), *map(str, args)], capture_output=True, text=True, env=env, stdin=subprocess.DEVNULL)
        self.assertEqual(r.returncode == 0, ok, r.stdout + r.stderr)
        return r.stdout + r.stderr

    def write(self, name, text, base=None):
        path = (base or self.course) / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
        return path

    def repo(self, name):
        path = self.home / 'Developer' / name
        self.write('a.txt', 'a', path)
        self.git(path, 'init', '-q', '-b', 'main')
        self.git(path, 'add', '.')
        self.git(path, 'commit', '-qm', 'one')
        return path

    def git(self, path, *args):
        subprocess.run(['git', '-C', str(path), '-c', 'user.name=t', '-c', 'user.email=t@t', *args], check=True, capture_output=True)

    def test_a_share_that_refuses_mac_flags(self):
        # iCloud marks its files, and an SMB share will not take the mark.
        loader = importlib.machinery.SourceFileLoader('cook_pantry', str(TOOL))
        tool = importlib.util.module_from_spec(importlib.util.spec_from_loader('cook_pantry', loader))
        loader.exec_module(tool)
        source = self.write('a.txt', 'a')
        source.chmod(0o755)
        with mock.patch.object(tool.os, 'chflags', side_effect=OSError(22, 'Invalid argument'), create=True):
            tool.copy(source, self.shelf / 'a.txt', tool.fingerprint(source))
        self.assertEqual((self.shelf / 'a.txt').stat().st_mode & 0o777, 0o755)

    def test_how_far_a_store_got(self):
        self.write('a.txt', 'hello')
        self.cook('store', self.course, '--dry-run')
        moves = self.home / '.local/state/cookos/pantry/moves'
        self.assertFalse(moves.exists())                # A dry run moves nothing.
        self.cook('store', self.course)
        (said,) = [json.loads(f.read_text()) for f in moves.glob('*.json')]
        self.assertEqual((said['stage'], said['name'], said['done'], said['of'], said['bytes']), ('done', 'CS-3210', 1, 1, 5))
        self.assertIn('Trash', said['note'])

    def over_ssh(self, before=':'):
        """A stand-in for SSH to Pantry: runs the command here, after doing something to Pantry."""
        (self.bin / 'ssh').write_text(f'#!/bin/sh\necho asked >> "{self.tmp}/asked"\n{before}\nfor last; do :; done\nexec sh -c "$last"\n')
        (self.bin / 'ssh').chmod(0o755)

    def machines(self, after=':'):
        """Pantry and Oven as folders. SSH runs the command there, then does something."""
        (self.bin / 'ssh').write_text(f"""#!/bin/sh
for last; do host=$command; command=$last; done
mkdir -p "{self.tmp}/$host"; cd "{self.tmp}/$host"; HOME=$PWD; export HOME
sh -c "$command"; code=$?
{after}
exit $code
""")
        (self.bin / 'ssh').chmod(0o755)
        (self.home / '.config/cookos/pantry-ssh').write_text('box:Pantry/Library\n')
        self.film, self.oven = self.tmp / 'box/Pantry/Library/Developer/film', self.tmp / 'oven'
        self.write('frames/a b.exr', 'light', self.film)
        self.write("it's.npz", 'where', self.film)

    def test_lend_gives_oven_a_checked_copy_without_secrets(self):
        self.machines()
        for name in ('.env', '.env.local', 'deploy.pem', '.git/config', 'node_modules/x.js'):
            self.write(name, 'hidden', self.film)
        self.write('.env.example', 'KEY=', self.film)
        (self.film / 'way-out').symlink_to(self.home)
        out = self.cook('lend', 'Developer/film')
        self.assertIn('Left out 3 files', out)
        got = self.oven / 'Developer/film'
        self.assertEqual(sorted(str(p.relative_to(got)) for p in got.rglob('*') if not p.is_dir()), ['.env.example', 'frames/a b.exr', "it's.npz"])
        self.assertEqual([p.name for p in self.oven.iterdir()], ['Developer'])
        self.assertFalse((self.home / 'Developer').exists())            # Nothing stays on this machine.
        self.assertIn('already has it', self.cook('lend', 'Developer/film'))

    def test_lend_never_replaces_work_on_oven(self):
        self.machines()
        self.cook('lend', 'Developer/film')
        mine = self.write('frames/a b.exr', 'better light', self.oven / 'Developer/film')
        self.assertIn('1 files there are missing or changed', self.cook('lend', 'Developer/film', ok=False))
        self.assertEqual(mine.read_text(), 'better light')

    def test_lend_keeps_personal_things_home(self):
        self.machines()
        for path in ('School/2026-fall/CS-3210', 'Documents/Records', 'Developer', '../Backups', 'Developer/../../Backups/x'):
            self.cook('lend', path, ok=False)
        self.assertFalse(self.oven.exists())

    def test_lend_drops_a_copy_that_arrived_wrong(self):
        self.machines('for f in "$HOME"/.cook-lend-*/film/frames/*; do [ ! -f "$f" ] || echo junk >> "$f"; done')
        self.assertIn('does not match', self.cook('lend', 'Developer/film', ok=False))
        self.assertEqual(list(self.oven.iterdir()), [])

    def lent_film(self):
        """Pantry over SSH and over the share are the same folder, and Oven has borrowed the film."""
        self.machines()
        real = self.tmp / 'box/Pantry/Library'
        shutil.copytree(self.shelf, real, dirs_exist_ok=True)
        shutil.rmtree(self.shelf)
        self.shelf.symlink_to(real)
        self.write('.env', 'KEY=1', self.film)
        self.cook('lend', 'Developer/film')
        return self.oven / 'Developer/film'

    def shelved(self):
        return {str(p.relative_to(self.film)): p.read_text() for p in self.film.rglob('*') if p.is_file()}

    def test_lend_back_brings_changes_and_keeps_the_old_ones(self):
        there = self.lent_film()
        before = self.shelved()
        self.assertIn('already has everything', self.cook('lend', '--back', 'Developer/film'))
        self.write('frames/a b.exr', 'better light', there)
        self.write('frames/new/c.exr', 'more', there)
        self.write('.env', 'KEY=stolen', there)
        (there / "it's.npz").unlink()                                   # Gone on Oven is not gone in Pantry.
        self.assertIn('Would copy 2 files', self.cook('lend', '--back', '--dry-run', 'Developer/film'))
        self.assertEqual(self.shelved(), before)
        self.assertIn('2 files from Oven', self.cook('lend', '--back', 'Developer/film'))
        self.assertEqual(self.shelved(), {**before, 'frames/a b.exr': 'better light', 'frames/new/c.exr': 'more'})
        kept = [p for p in (self.shelf / '.versions').rglob('*') if p.is_file()]
        self.assertEqual([(p.name, p.read_text()) for p in kept], [('a b.exr', 'light')])
        self.assertIn('already has everything', self.cook('lend', '--back', 'Developer/film'))

    def test_lend_back_knows_whose_change_is_newer(self):
        there = self.lent_film()
        self.write('frames/a b.exr', 'from the Mac', self.film)
        self.assertIn('newer versions of 1 files', self.cook('lend', '--back', 'Developer/film'))
        self.assertEqual(self.shelved()['frames/a b.exr'], 'from the Mac')
        self.write('frames/a b.exr', 'from Oven', there)
        self.assertIn('changed in Pantry and on Oven', self.cook('lend', '--back', 'Developer/film', ok=False))
        self.assertEqual(self.shelved()['frames/a b.exr'], 'from the Mac')

    def test_lend_back_changes_nothing_when_the_copy_goes_wrong(self):
        there = self.lent_film()
        self.write('frames/a b.exr', 'better light', there)
        before = self.shelved()
        ssh = (self.bin / 'ssh').read_text()
        # The file changes between Oven's list and Oven's copy.
        (self.bin / 'ssh').write_text(ssh.replace('sh -c "$command"', 'case "$command" in tar*) echo worse > "Developer/film/frames/a b.exr";; esac\nsh -c "$command"'))
        self.assertIn('changed on Oven while copying', self.cook('lend', '--back', 'Developer/film', ok=False))
        (self.bin / 'ssh').write_text(ssh.replace('sh -c "$command"', 'case "$command" in tar*) exit 1;; esac\nsh -c "$command"'))
        self.assertIn('stopped halfway', self.cook('lend', '--back', 'Developer/film', ok=False))
        self.assertEqual(self.shelved(), before)
        self.assertEqual([p for p in (self.shelf / '.versions').rglob('*')], [])

    def test_lend_back_does_not_trust_what_oven_says(self):
        self.lent_film()
        before = self.shelved()
        outside = self.write('elsewhere/x', 'safe', self.shelf)
        (self.film / 'way').symlink_to(outside.parent)
        ssh = (self.bin / 'ssh').read_text()
        for name, says in (('film/../../elsewhere/x', 'does not belong'), ('/etc/x', 'does not belong'), ('film/.GIT/hooks/x', 'does not belong'),
                           ('film/way/x', 'link or a folder'), ('film/.env', 'keeps')):
            lie = json.dumps({'there': True, 'files': {name: [1, 'aa']}, 'left': [], 'free': 1})
            (self.bin / 'ssh').write_text(ssh.replace('sh -c "$command"', f"if [ $host = oven ]; then echo 'COOK{lie}'; exit 0; fi\nsh -c \"$command\""))
            self.assertIn(says, self.cook('lend', '--back', 'Developer/film', ok=False), name)
        self.assertEqual((self.shelved(), outside.read_text()), ({**before}, 'safe'))

    def test_restore_progress_includes_direction_and_bytes(self):
        self.write('a.txt', 'hello')
        self.cook('store', self.course)
        self.cook('get', 'School/2026-fall/CS-3210')
        moves = [json.loads(f.read_text()) for f in (self.home / '.local/state/cookos/pantry/moves').glob('*.json')]
        self.assertEqual(len(moves), 2)
        [restored] = [m for m in moves if m['incoming']]
        self.assertEqual((restored['stage'], restored['done'], restored['of'], restored['bytes']), ('done', 1, 1, 5))

    def test_pantry_checks_its_own_copies(self):
        self.over_ssh()
        self.cook('pantry', '--ssh', f'pantry:{self.shelf}')
        self.write('é a:b?.txt', 'hello')
        out = self.cook('store', self.course, '--keep')
        self.assertNotIn('over the share', out)
        self.assertGreaterEqual((self.tmp / 'asked').read_text().count('asked'), 2)
        self.assertEqual(list(self.shelf.rglob('.cook-part-*')), [])

    def test_a_copy_pantry_reads_differently_is_not_trusted(self):
        self.over_ssh()
        self.cook('pantry', '--ssh', f'pantry:{self.shelf}')
        kept = self.write('a.txt', 'hello')
        # What Pantry holds changes after the copy, as a bad write would.
        self.over_ssh(f'[ ! -f "{self.shelf}/School/2026-fall/CS-3210/a.txt" ] || echo junk >> "{self.shelf}/School/2026-fall/CS-3210/a.txt"')
        self.assertIn('do not match', self.cook('store', self.course, ok=False))
        self.assertTrue(kept.exists())

    def test_the_wrong_folder_over_ssh(self):
        other = self.tmp / 'other'
        other.mkdir()
        self.over_ssh()
        self.assertIn('did not answer', self.cook('pantry', '--ssh', f'pantry:{other}', ok=False))
        self.assertFalse((self.home / '.config/cookos/pantry-ssh').exists())

    def test_round_trip(self):
        self.write('work/é notes.md', 'hello')
        self.write('run.sh', 'x').chmod(0o755)
        (self.course / 'empty').mkdir()
        os.symlink('run.sh', self.course / 'link')
        self.cook('store', self.course)
        self.assertFalse(self.course.exists())
        self.assertTrue((self.tmp / 'trash/CS-3210/work/é notes.md').exists())
        self.assertEqual((self.shelf / 'School/2026-fall/CS-3210/work/é notes.md').read_text(), 'hello')
        self.cook('get', 'School/2026-fall/CS-3210')
        self.assertEqual((self.course / 'work/é notes.md').read_text(), 'hello')
        self.assertTrue(os.access(self.course / 'run.sh', os.X_OK))
        self.assertEqual(os.readlink(self.course / 'link'), 'run.sh')
        self.assertTrue((self.course / 'empty').is_dir())
        self.assertTrue((self.shelf / 'School/2026-fall/CS-3210/run.sh').exists())

    def test_edit_after_borrowing_keeps_the_old_version(self):
        self.write('a.md', 'one')
        self.cook('store', self.course)
        self.cook('get', 'School/2026-fall/CS-3210')
        self.write('a.md', 'two')
        self.cook('store', self.course)
        self.assertEqual((self.shelf / 'School/2026-fall/CS-3210/a.md').read_text(), 'two')
        self.assertEqual([p.read_text() for p in (self.shelf / '.versions').rglob('a.md')], ['one'])

    def test_both_changed_touches_nothing(self):
        self.write('a.md', 'one')
        self.cook('store', '--keep', self.course)
        self.write('a.md', 'mine')
        self.write('new.md', 'new')
        self.write('a.md', 'theirs', self.shelf / 'School/2026-fall/CS-3210')
        self.assertIn('Both copies changed', self.cook('store', self.course, ok=False))
        self.assertEqual((self.course / 'a.md').read_text(), 'mine')
        self.assertEqual((self.shelf / 'School/2026-fall/CS-3210/a.md').read_text(), 'theirs')
        self.assertFalse((self.shelf / 'School/2026-fall/CS-3210/new.md').exists())
        self.cook('get', 'School/2026-fall/CS-3210', ok=False)
        self.assertEqual((self.course / 'a.md').read_text(), 'mine')

    def test_unknown_existing_copy_is_a_conflict(self):
        self.write('a.md', 'mine')
        self.write('a.md', 'theirs', self.shelf / 'School/2026-fall/CS-3210')
        self.cook('store', self.course, ok=False)
        self.assertTrue(self.course.exists())

    def test_newer_pantry_copy_wins_over_an_unchanged_one(self):
        self.write('a.md', 'one')
        self.cook('store', '--keep', self.course)
        self.write('a.md', 'newer', self.shelf / 'School/2026-fall/CS-3210')
        self.cook('store', self.course)
        self.assertEqual((self.shelf / 'School/2026-fall/CS-3210/a.md').read_text(), 'newer')

    def test_deleting_here_never_deletes_in_pantry(self):
        self.write('a.md', 'one')
        self.write('b.md', 'two')
        self.cook('store', '--keep', self.course)
        (self.course / 'b.md').unlink()
        self.cook('store', self.course)
        self.assertTrue((self.shelf / 'School/2026-fall/CS-3210/b.md').exists())

    def test_unmounted_pantry_is_never_written(self):
        self.write('a.md', 'one')
        (self.shelf / '.pantry').unlink()
        self.assertIn('not reachable', self.cook('store', self.course, ok=False))
        self.assertEqual(list(self.shelf.iterdir()), [])
        self.assertTrue(self.course.exists())

    def test_generated_folders_are_skipped_unless_committed(self):
        repo = self.repo('app')
        self.write('package.json', '{}', repo)
        self.write('node_modules/x/i.js', 'junk', repo)
        self.write('build/mine.txt', 'not generated: no gradle file here', repo)
        self.cook('store', '--keep', repo)
        self.assertFalse((self.shelf / 'Developer/app/node_modules').exists())
        self.assertTrue((self.shelf / 'Developer/app/build/mine.txt').exists())
        self.git(repo, 'add', '-f', 'node_modules')
        self.cook('store', '--keep', repo)
        self.assertTrue((self.shelf / 'Developer/app/node_modules/x/i.js').exists())

    def test_repo_still_works_after_a_round_trip(self):
        repo = self.repo('app')
        self.write('a.txt', 'uncommitted', repo)
        self.cook('store', repo)
        self.cook('get', 'Developer/app')
        self.git(repo, 'fsck', '--strict')
        out = subprocess.run(['git', '-C', str(repo), 'status', '--porcelain'], capture_output=True, text=True).stdout
        self.assertEqual(out, ' M a.txt\n')

    def tip(self, repo, ref):
        return subprocess.run(['git', '-C', str(repo), 'rev-parse', ref], capture_output=True, text=True).stdout.strip()

    def test_packed_refs_do_not_bring_back_an_old_branch(self):
        repo = self.repo('app')
        self.cook('store', '--keep', repo)
        self.write('a.txt', 'two', repo)
        self.git(repo, 'commit', '-qam', 'two')
        self.git(repo, 'gc', '-q', '--prune=now')          # moves refs/heads/main into packed-refs
        new = self.tip(repo, 'main')
        self.cook('store', repo)
        self.assertEqual(self.tip(self.shelf / 'Developer/app', 'main'), new)
        self.cook('get', 'Developer/app')
        self.assertEqual(self.tip(repo, 'main'), new)
        self.git(repo, 'fsck', '--strict')

    def test_two_changed_repos_are_never_mixed(self):
        repo, far = self.repo('app'), self.shelf / 'Developer/app'
        self.cook('store', '--keep', repo)
        self.git(far, 'commit', '-q', '--allow-empty', '-m', 'there')
        self.git(repo, 'branch', 'only-here')
        a, b = self.tip(repo, 'main'), self.tip(far, 'main')
        self.cook('store', repo, ok=False)
        self.cook('get', 'Developer/app', ok=False)
        self.assertEqual((self.tip(repo, 'main'), self.tip(far, 'main')), (a, b))
        self.assertFalse((far / '.git/refs/heads/only-here').exists())

    def test_newer_pantry_repo_wins_over_an_unchanged_one(self):
        repo, far = self.repo('app'), self.shelf / 'Developer/app'
        self.cook('store', '--keep', repo)
        self.git(far, 'commit', '-q', '--allow-empty', '-m', 'there')
        self.git(far, 'gc', '-q', '--prune=now')
        tip = self.tip(far, 'main')
        self.cook('store', repo)
        self.assertFalse(repo.exists())
        self.assertEqual(self.tip(far, 'main'), tip)
        self.git(far, 'fsck', '--strict')

    def test_a_refusing_trash_leaves_the_copy(self):
        self.write('a.md', 'one')
        (self.bin / 'trash').write_text('#!/bin/sh\nexit 1\n')
        self.assertIn('still here', self.cook('store', self.course, ok=False))
        self.assertTrue(self.course.exists())

    def test_finder_is_asked_when_trash_refuses(self):
        paper = self.write('taxes.pdf', 'pdf', self.home / 'Documents')
        (self.bin / 'trash').write_text('#!/bin/sh\nexit 1\n')
        self.finder(f'exec mv "$last" "{self.tmp}/trash/"')
        self.assertIn('Moved your copy to the Trash', self.cook('store', paper))
        self.assertEqual((self.tmp / 'trash/taxes.pdf').read_text(), 'pdf')

    def meanwhile(self, does):
        """Runs `does` on this machine after the copy is read and before it goes to the Trash."""
        self.over_ssh()
        self.cook('pantry', '--ssh', f'pantry:{self.shelf}')
        self.over_ssh(does)

    def test_a_date_that_moved_is_not_a_change(self):
        kept = self.write('a.txt', 'hello')                     # iCloud does this when it downloads a file.
        self.meanwhile(f'touch -t 202001010000 "{kept}"')
        self.cook('store', self.course)
        self.assertFalse(self.course.exists())

    def test_a_file_edited_while_copying_stays(self):
        kept = self.write('a.txt', 'hello')
        self.meanwhile(f'echo more >> "{kept}"')
        self.assertIn('Something changed', self.cook('store', self.course, ok=False))
        self.assertEqual(kept.read_text(), 'hellomore\n')

    def test_a_file_added_while_copying_stays(self):
        self.write('a.txt', 'hello')
        self.meanwhile(f'echo new > "{self.course}/b.txt"')
        self.assertIn('b.txt', self.cook('store', self.course, ok=False))
        self.assertTrue((self.course / 'b.txt').exists())

    def test_linked_worktrees_are_refused(self):
        repo = self.repo('app')
        self.git(repo, 'worktree', 'add', '-q', str(self.home / 'Developer/side'), '-b', 'side')
        self.assertIn('worktree', self.cook('store', repo, ok=False))
        self.assertIn('worktree', self.cook('store', self.home / 'Developer/side', ok=False))
        self.assertTrue(repo.exists())

    def test_refuses_whole_homes_and_strangers(self):
        self.write('a.md', 'one')
        self.write('x', 'x', self.home / 'Brain')
        for path in (self.home, self.home / 'School', self.home / 'Brain', self.home / 'Brain/x', '/etc/hosts', self.home / 'nope'):
            self.cook('store', path, ok=False)
        for shelf in ('../out', '/abs', '.versions/x'):
            self.cook('store', self.course, '--as', shelf, ok=False)
            self.cook('get', shelf, ok=False)
        self.assertTrue(self.course.exists())

    def test_box_and_borrowed_paths(self):
        box = self.home / 'Documents/To Pantry/Screenshots/2025'
        self.write('s.png', 'png', box)
        self.cook('store', box)
        self.assertTrue((self.shelf / 'Screenshots/2025/s.png').exists())
        self.cook('get', 'Screenshots/2025')
        back = self.home / 'Downloads/From Pantry/Screenshots/2025'
        self.assertTrue((back / 's.png').exists())
        self.cook('store', back)
        self.assertFalse(back.exists())

    def test_renaming_on_the_way_in(self):
        old = self.home / 'Documents/To Pantry/School/GT Y1S1'
        self.write('a.md', 'one', old)
        self.cook('store', old, '--as', 'School/2024-fall')
        self.cook('get', 'School/2024-fall')
        self.assertTrue((self.home / 'School/2024-fall/a.md').exists())

    def test_find_works_offline_and_after_storing(self):
        self.write('report.md', 'one')
        self.cook('find', '--refresh', '--json')
        self.cook('store', self.course)
        (self.shelf / '.pantry').rename(self.tmp / 'mark')
        out = self.cook('find', 'cs-3210', 'REPORT')
        self.assertIn('offline', out)
        self.assertIn('School/2026-fall/CS-3210/report.md', out)
        self.cook('find', 'nothing-like-this', ok=False)

    def test_single_file_and_dry_run(self):
        paper = self.write('taxes.pdf', 'pdf', self.home / 'Documents')
        self.assertIn('Would copy 1', self.cook('store', '--dry-run', paper))
        self.assertFalse((self.shelf / 'Documents').exists())
        self.cook('store', paper)
        self.cook('get', 'Documents/taxes.pdf')
        self.assertEqual(paper.read_text(), 'pdf')

    def test_counter_says_what_is_safe(self):
        self.write('a.md', 'one')
        repo = self.repo('app')

        def state():
            return {i['path']: (i['safe'], i['state']) for i in json.loads(self.cook('counter', '--json'))['items']}
        self.assertEqual(state(), {'~/School/2026-fall/CS-3210': (False, 'only here'),
                                   '~/Developer/app': (False, 'no remote, 1 unpushed commit')})
        self.cook('store', '--keep', self.course)
        self.git(self.tmp, 'init', '-q', '--bare', 'far.git')
        self.git(repo, 'remote', 'add', 'origin', str(self.tmp / 'far.git'))
        self.git(repo, 'push', '-q', 'origin', 'main')
        self.assertEqual(state(), {'~/School/2026-fall/CS-3210': (True, 'in Pantry'), '~/Developer/app': (True, 'on its remote')})
        self.write('a.md', 'changed')
        self.assertEqual(state()['~/School/2026-fall/CS-3210'], (False, 'changed since Pantry'))

    def test_pantry_url_and_no_arg_store_non_tty(self):
        out = self.cook('pantry', '--url', 'smb://pantry/Library')
        self.assertIn('auto-connect', out)
        self.assertEqual((self.home / '.config/cookos/pantry-url').read_text().strip(), 'smb://pantry/Library')
        self.assertIn('cook store', self.cook('pantry'))
        self.assertIn('Pass a file or folder', self.cook('store', ok=False))


if __name__ == '__main__':
    unittest.main()
