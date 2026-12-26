"""Tests for bin/cook-clean safety and cleanup behavior."""
import importlib.util, os, subprocess, tempfile, time, unittest
from importlib.machinery import SourceFileLoader
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def load_clean():
    loader = SourceFileLoader('cook_clean', str(ROOT / 'bin/cook-clean'))
    mod = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
    loader.exec_module(mod)
    return mod


def git(cwd, *args):
    subprocess.run(['git', '-C', str(cwd), *args], check=True, capture_output=True)


def backdate(path, days):
    ts = time.time() - days * 86400
    for root, dirs, files in os.walk(path):
        for name in files:
            os.utime(os.path.join(root, name), (ts, ts))
        os.utime(root, (ts, ts))


class TestClean(unittest.TestCase):
    def setUp(self):
        self.mod = load_clean()
        self.tmp = Path(tempfile.mkdtemp(prefix='cook-clean-test-'))
        self.mod.STATE = self.tmp / 'state/clean.json'
        self.mod.LOCK = self.tmp / 'state/clean.lock'
        self.mod.DOWNLOADS = self.tmp / 'Downloads'
        self.wt_root = self.tmp / 'worktrees'
        self.dev_root = self.tmp / 'Developer'
        self.voice_dir = self.tmp / 'Voice2File'
        self.trash_dir = self.tmp / 'Trash'
        for d in (self.wt_root, self.dev_root, self.voice_dir, self.trash_dir):
            d.mkdir(parents=True)

    def make_repo(self, name):
        repo = self.dev_root / name
        repo.mkdir()
        git(repo, 'init', '-b', 'main')
        git(repo, 'config', 'user.email', 'test@example.com')
        git(repo, 'config', 'user.name', 'Test')
        (repo / 'package.json').write_text('{"name":"demo"}\n')
        (repo / '.gitignore').write_text('node_modules/\ndist/\n')
        (repo / 'index.js').write_text('console.log("hi");\n')
        git(repo, 'add', '.')
        git(repo, 'commit', '-m', 'init')
        return repo

    def test_idle_developer_repo_strips_untracked_deps_keeps_code_and_tracked_dist(self):
        repo = self.make_repo('idle-app')
        nm = repo / 'node_modules' / 'pkg'
        nm.mkdir(parents=True)
        (nm / 'index.js').write_text('x' * 2048)
        (repo / '.env').write_text('SECRET=1\n')
        # Track a file inside dist/ — cook-clean MUST keep tracked build output
        dist = repo / 'dist'
        dist.mkdir()
        (dist / 'keep.js').write_text('tracked\n')
        git(repo, 'add', '-f', 'dist/keep.js')
        git(repo, 'commit', '-m', 'track dist')
        backdate(repo, 20)

        # Dry run touches nothing
        self.mod.run(dry=True, worktrees_root=self.wt_root, dev_root=self.dev_root,
                     voice_dir=self.voice_dir, trash_dir=self.trash_dir, run_caches=False)
        self.assertTrue((repo / 'node_modules').exists())

        # Real run removes node_modules, keeps .env, code, and tracked dist
        self.mod.run(dry=False, worktrees_root=self.wt_root, dev_root=self.dev_root,
                     voice_dir=self.voice_dir, trash_dir=self.trash_dir, run_caches=False)
        self.assertFalse((repo / 'node_modules').exists())
        self.assertTrue((repo / 'dist/keep.js').exists())
        self.assertTrue((repo / '.env').exists())
        self.assertTrue((repo / 'index.js').exists())

    def test_recent_developer_repo_is_untouched(self):
        repo = self.make_repo('active-app')
        nm = repo / 'node_modules' / 'pkg'
        nm.mkdir(parents=True)
        (nm / 'index.js').write_text('x' * 1024)
        self.mod.run(dry=False, worktrees_root=self.wt_root, dev_root=self.dev_root,
                     voice_dir=self.voice_dir, trash_dir=self.trash_dir, run_caches=False)
        self.assertTrue((repo / 'node_modules').exists())

    def test_merged_vs_dirty_worktrees(self):
        repo = self.make_repo('proj')
        bucket = self.wt_root / 'proj'
        bucket.mkdir()

        # 1) Clean merged worktree, 10 days old -> removed completely
        wt_merged = bucket / 'wt-merged'
        git(repo, 'worktree', 'add', '-b', 'feat-merged', str(wt_merged), 'main')
        backdate(wt_merged, 10)
        backdate(repo / '.git/worktrees', 10)

        # 2) Dirty worktree, 10 days old -> code preserved, node_modules stripped
        wt_dirty = bucket / 'wt-dirty'
        git(repo, 'worktree', 'add', '-b', 'feat-dirty', str(wt_dirty), 'main')
        (wt_dirty / 'uncommitted.txt').write_text('keep me\n')
        nm = wt_dirty / 'node_modules' / 'a'
        nm.mkdir(parents=True)
        (nm / 'file.js').write_text('y' * 2048)
        backdate(wt_dirty, 10)
        backdate(repo / '.git/worktrees', 10)

        self.mod.run(dry=False, worktrees_root=self.wt_root, dev_root=self.dev_root,
                     voice_dir=self.voice_dir, trash_dir=self.trash_dir, run_caches=False)

        self.assertFalse(wt_merged.exists())
        self.assertTrue(wt_dirty.exists())
        self.assertTrue((wt_dirty / 'uncommitted.txt').exists())
        self.assertFalse((wt_dirty / 'node_modules').exists())

    def test_old_voice_clip_moves_to_trash(self):
        old_clip = self.voice_dir / 'old.m4a'
        old_clip.write_bytes(b'audio' * 500)
        ts = time.time() - 40 * 86400
        os.utime(old_clip, (ts, ts))
        new_clip = self.voice_dir / 'new.m4a'
        new_clip.write_bytes(b'fresh')

        self.mod.run(dry=False, worktrees_root=self.wt_root, dev_root=self.dev_root,
                     voice_dir=self.voice_dir, trash_dir=self.trash_dir, run_caches=False)
        self.assertFalse(old_clip.exists())
        self.assertTrue((self.trash_dir / 'old.m4a').exists())
        self.assertTrue(new_clip.exists())


if __name__ == '__main__':
    unittest.main()
