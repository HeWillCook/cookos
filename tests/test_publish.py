"""Run: python3 tests/test_publish.py   Uses a pretend site repo, npm and Cloudflare. Nothing goes online."""
import importlib.machinery, importlib.util, io, os, shutil, subprocess, sys, tempfile, unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.dont_write_bytecode = True          # Keep bin/ clean.
FEED = '<link>https://hewillcook.com/</link><link>https://hewillcook.com/blog/first/</link>'


class Publish(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(os.path.realpath(tempfile.mkdtemp()))
        self.addCleanup(shutil.rmtree, self.tmp)
        loader = importlib.machinery.SourceFileLoader('cook_publish', str(ROOT / 'bin/cook-publish'))
        self.app = importlib.util.module_from_spec(importlib.util.spec_from_loader('cook_publish', loader))
        loader.exec_module(self.app)
        self.home, self.repo, bin = self.tmp / 'home', self.tmp / 'repo', self.tmp / 'bin'
        for folder in (self.home / '.config/cookos', self.repo / 'deploy/cloudflare', bin):
            folder.mkdir(parents=True)
        self.saved = self.home / '.config/cookos/cloudflare.env'
        self.saved.write_text('CLOUDFLARE_API_TOKEN=secret\n')
        self.saved.chmod(0o600)
        for tool in ('npm', 'npx'):
            (bin / tool).write_text(f'#!/bin/sh\necho "{tool} $* key=${{CLOUDFLARE_API_TOKEN:-none}}" >> "{self.tmp}/log"\n')
            (bin / tool).chmod(0o755)
        build = self.repo / 'deploy/publish.sh'
        build.write_text(f'#!/bin/sh\necho "build $* key=${{CLOUDFLARE_API_TOKEN:-none}}" >> "{self.tmp}/log"\n'
                         'mkdir -p dist/blog/first && cp page dist/index.html && cp page dist/blog/first/index.html\n')
        build.chmod(0o755)
        (self.repo / 'deploy/cloudflare/package.json').write_text('{}')
        (self.repo / 'page').write_text('merged')
        self.git('init', '-q', '-b', 'main')
        self.commit('merged')
        self.online = {'/rss.xml': FEED.encode(), '/': b'merged'}
        for patch in (mock.patch.dict(os.environ, HOME=str(self.home), PATH=f'{bin}:{os.environ["PATH"]}', CLOUDFLARE_API_TOKEN='someone else'),
                      mock.patch.object(self.app, 'REPO', f'file://{self.repo}'), mock.patch.object(self.app.sys, 'platform', 'linux'),
                      mock.patch.object(self.app, 'live', lambda path: self.online[path]), mock.patch.object(self.app.time, 'sleep')):
            patch.start()
            self.addCleanup(patch.stop)

    def git(self, *args):
        subprocess.run(['git', '-C', str(self.repo), '-c', 'user.name=t', '-c', 'user.email=t@t', *args], check=True, capture_output=True)

    def commit(self, title):
        self.git('add', '.')
        self.git('commit', '-qm', title)

    def cook(self, *args, code=0):
        out = io.StringIO()
        with redirect_stdout(out), redirect_stderr(out):
            self.assertEqual(self.app.main(list(args)), code, out.getvalue())
        self.assertEqual(list((self.home / '.cache/cookos').glob('*')), [])        # Leaves nothing behind.
        return out.getvalue()

    def log(self):
        return (self.tmp / 'log').read_text().splitlines()

    def test_publishes_main_and_nothing_else(self):
        self.git('switch', '-qc', 'idea')
        (self.repo / 'page').write_text('not merged')
        self.commit('idea')
        (self.repo / 'page').write_text('not even committed')
        self.assertIn('Live: https://hewillcook.com is main at', self.cook())
        self.assertEqual(self.log()[-1], 'npx --no-install cf deploy key=secret')

    def test_only_the_upload_sees_the_key(self):
        self.cook()
        self.assertEqual([line.rsplit(' ', 1)[1] for line in self.log()], ['key=none'] * 3 + ['key=secret'])

    def test_a_dry_run_uploads_nothing(self):
        self.assertIn('Nothing was uploaded', self.cook('--dry-run'))
        self.assertFalse([line for line in self.log() if line.startswith('npx')])

    def test_a_post_that_is_only_online_stops_it(self):
        self.online['/rss.xml'] = (FEED + '<link>https://hewillcook.com/blog/on-the-mac/</link>').encode()
        self.assertIn('blog/on-the-mac', self.cook(code=1))
        self.assertFalse([line for line in self.log() if line.startswith('npx')])

    def test_says_so_when_the_site_does_not_change(self):
        self.online['/'] = b'old'
        self.assertIn('does not show it yet', self.cook(code=1))

    def test_refuses_without_a_key_kept_to_itself(self):
        self.saved.chmod(0o644)
        self.assertIn('chmod 600', self.cook(code=1))
        self.saved.unlink()
        self.assertIn('no Cloudflare key', self.cook(code=1))
        self.cook('--commit', code=2)
        self.assertFalse((self.tmp / 'log').exists())


if __name__ == '__main__':
    unittest.main()
