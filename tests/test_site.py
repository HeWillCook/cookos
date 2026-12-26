"""Run: python3 tests/test_site.py   Talks to a pretend cf, never to Cloudflare."""
import importlib.machinery, importlib.util, io, json, os, shutil, sys, tempfile, unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.dont_write_bytecode = True          # Keep bin/ clean.


class Site(unittest.TestCase):
    def setUp(self):
        loader = importlib.machinery.SourceFileLoader('cook_site', str(ROOT / 'bin/cook-site'))
        self.site = importlib.util.module_from_spec(importlib.util.spec_from_loader('cook_site', loader))
        loader.exec_module(self.site)
        self.workers = {'hewillcook': ['example.com', 'www.example.com']}
        self.records = []
        self.calls, self.settings = [], None
        self.site.cf, self.site.answers, self.site.time.sleep = self.cf, lambda host: True, lambda s: None
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)
        (self.tmp / 'index.html').write_text('hi')

    def cf(self, *args, cwd=None):
        self.calls.append(args)
        page = int(args[args.index('--page') + 1]) if '--page' in args else 1
        if args[:2] == ('workers', 'list'):
            rows = [{'name': n, 'references': {'domains': [{'hostname': h} for h in hosts]}} for n, hosts in self.workers.items()]
            return json.dumps(rows[(page - 1) * 50:page * 50])
        if args[:2] == ('zones', 'list'):
            return json.dumps([{'id': 'z1', 'name': 'example.com', 'status': 'active'}, {'id': 'z2', 'name': 'waiting.com', 'status': 'pending'}])
        if args[0] == 'dns':
            return json.dumps(self.records)
        if args[0] == 'deploy':
            self.settings = json.loads((cwd / 'cloudflare.config.ts').read_text().removeprefix('export default ').rstrip(';\n'))['worker']
        if args[:2] == ('workers', 'delete'):
            del self.workers[args[2]]
        return ''

    def did(self, *command):
        return [c for c in self.calls if c[:len(command)] == command]

    def cook(self, *args, code=0):
        out = io.StringIO()
        with redirect_stdout(out), redirect_stderr(out):
            self.assertEqual(self.site.main([str(a) for a in args]), code, out.getvalue())
        return out.getvalue()

    def test_new_site(self):
        self.assertIn('Live: https://party.example.com', self.cook('up', self.tmp, 'https://Party.example.com/'))
        self.assertEqual((self.settings['name'], self.settings['domains']), ('site-party-example-com', ['party.example.com']))
        self.assertEqual(self.settings['assets'], {'notFoundHandling': 'none'})

    def test_update_and_missing_pages(self):
        self.workers['site-party-example-com'] = ['party.example.com']
        self.records = [{'type': 'AAAA'}]           # Its own.
        (self.tmp / '404.html').write_text('gone')
        self.assertIn('Updated', self.cook('up', self.tmp, 'party.example.com'))
        self.assertEqual(self.settings['assets'], {'notFoundHandling': '404-page'})
        self.cook('up', self.tmp, 'party.example.com', '--spa')
        self.assertEqual(self.settings['assets'], {'notFoundHandling': 'single-page-application'})

    def test_never_takes_an_address_in_use(self):
        self.assertIn('already used by the Worker "hewillcook"', self.cook('up', self.tmp, 'example.com', code=1))
        self.records = [{'type': 'CNAME'}]
        self.assertIn('already points somewhere else', self.cook('up', self.tmp, 'mail.example.com', code=1))
        self.workers['site-a-b-example-com'] = ['a-b.example.com']
        self.assertIn('names clash', self.cook('up', self.tmp, 'a.b.example.com', code=1))
        self.assertEqual(self.did('deploy'), [])

    def test_finds_a_worker_past_the_first_page(self):
        self.workers = {**{f'w{i}': [] for i in range(60)}, **self.workers}
        self.cook('up', self.tmp, 'www.example.com', code=1)

    def test_other_records_can_share_the_name(self):
        self.records = [{'type': 'TXT'}, {'type': 'MX'}]
        self.cook('up', self.tmp, 'party.example.com')

    def test_domain_must_be_in_the_account(self):
        for host in ('party.other.com', 'party.waiting.com', 'notexample.com'):
            self.assertIn('It has: example.com.', self.cook('up', self.tmp, host, code=1))
        self.assertIn('Not an address', self.cook('up', self.tmp, 'party', code=1))

    def test_private_files_stop_it(self):
        (self.tmp / 'deep').mkdir()
        for path in ('.env.local', 'deep/family.GED', 'deep/server.key'):
            (self.tmp / path).write_text('x')
            self.assertIn(path, self.cook('up', self.tmp, 'party.example.com', code=1))
            (self.tmp / path).unlink()
        (self.tmp / 'index.html').unlink()
        self.assertIn('no index.html', self.cook('up', self.tmp, 'party.example.com', code=1))
        self.assertEqual(self.calls, [])

    def test_dry_run(self):
        self.assertIn('Nothing was uploaded', self.cook('up', self.tmp, 'party.example.com', '--dry-run'))
        self.assertEqual([c[-1] for c in self.did('deploy')], ['--dry-run'])

    def test_down_only_removes_its_own(self):
        self.cook('down', 'example.com', code=1)
        self.assertEqual(self.did('workers', 'delete'), [])
        self.workers['site-party-example-com'] = ['party.example.com']
        self.assertIn('is down', self.cook('down', 'party.example.com'))
        self.assertEqual(list(self.workers), ['hewillcook'])

    def test_the_key_goes_only_to_cf(self):
        real = importlib.util.module_from_spec(self.site.__spec__)
        self.site.__spec__.loader.exec_module(real)
        real.KEY = self.tmp / 'cloudflare.env'
        real.CF = [sys.executable, '-c', 'import os; print(os.environ.get("CLOUDFLARE_API_TOKEN"))']
        with mock.patch.dict(os.environ):
            os.environ.pop('CLOUDFLARE_API_TOKEN', None)
            self.assertEqual(real.cf(), 'None\n')
            real.KEY.write_text('CLOUDFLARE_API_TOKEN=abc=1\nCLOUDFLARE_ACCOUNT_ID=2\n')
            real.KEY.chmod(0o644)
            self.assertRaisesRegex(real.Stop, 'chmod 600', real.cf)
            real.KEY.chmod(0o600)
            self.assertEqual(real.cf(), 'abc=1\n')
            self.assertNotIn('CLOUDFLARE_API_TOKEN', os.environ)

    def test_list(self):
        self.assertIn('No sites are up', self.cook())
        self.workers['site-party-example-com'] = ['party.example.com']
        self.assertEqual(json.loads(self.cook('--json')), [{'address': 'party.example.com', 'url': 'https://party.example.com'}])


if __name__ == '__main__':
    unittest.main()
