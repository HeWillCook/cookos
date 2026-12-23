"""Run: python3 tests/test_grill.py   Talks to no machine."""
import importlib.machinery, importlib.util, io, json, sys, tempfile, unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.dont_write_bytecode = True          # Keep bin/ clean.


class Grill(unittest.TestCase):
    def setUp(self):
        loader = importlib.machinery.SourceFileLoader('cook_grill', str(ROOT / 'bin/cook-grill'))
        self.grill = importlib.util.module_from_spec(importlib.util.spec_from_loader('cook_grill', loader))
        loader.exec_module(self.grill)
        state = tempfile.TemporaryDirectory()
        self.addCleanup(state.cleanup)
        self.grill.JOBS = Path(state.name) / 'jobs'

    def tickets(self):
        return [json.loads(file.read_text()) for file in sorted(self.grill.JOBS.glob('*.json'))]

    def answer(self, used=900, code=0, error=''):
        text = f'NVIDIA GeForce RTX 3060, {used}, 12288, 3\n'
        self.grill.remote = mock.Mock(return_value=SimpleNamespace(returncode=code, stdout=text, stderr=error))

    def main(self, *args):
        out = io.StringIO()
        with redirect_stdout(out), redirect_stderr(out):
            return self.grill.main(list(args)), out.getvalue()

    def test_status(self):
        self.answer()
        self.assertEqual(self.main(), (0, 'NVIDIA GeForce RTX 3060: free, 3% in use, 900 of 12288 MiB\n'))

    def test_offline_says_how_to_wake_it(self):
        self.answer(code=255, error='timed out')
        code, text = self.main('run', 'nvidia-smi')
        self.assertEqual(code, 1)
        self.assertIn('cook wake', text)

    def test_busy_gpu_is_left_alone_unless_forced(self):
        self.answer(used=9000)
        self.grill.send, self.grill.fetch, self.grill.start = mock.Mock(), mock.Mock(return_value=[]), mock.Mock(return_value=0)
        self.assertEqual(self.main('run', 'blender')[0], 1)
        self.grill.send.assert_not_called()
        self.assertEqual(self.main('run', '--force', 'blender')[0], 0)
        self.grill.send.assert_called_once()

    def test_failed_job_still_brings_results_back(self):
        self.answer()
        self.grill.gpu = lambda: ('GPU', 0, 12288, 0)
        self.grill.send, self.grill.fetch = mock.Mock(), mock.Mock(return_value=['./log.txt'])
        self.grill.start = mock.Mock(return_value=3)
        code, text = self.main('run', 'train')
        self.assertEqual(code, 3)
        self.assertIn('log.txt', text)
        [ticket] = self.tickets()
        self.assertEqual((ticket['stage'], ticket['code'], ticket['files']), ('failed', 3, ['./log.txt']))

    def test_ticket_says_how_a_job_ended(self):
        self.answer()
        self.grill.gpu = lambda: ('GPU', 0, 12288, 0)
        self.grill.send, self.grill.fetch, self.grill.start = mock.Mock(), mock.Mock(return_value=[]), mock.Mock(return_value=0)
        self.main('run', 'train')
        self.grill.start.side_effect = KeyboardInterrupt
        self.assertEqual(self.main('run', 'train')[0], 130)
        self.grill.start.side_effect = self.grill.Stop('no room')
        self.assertEqual(self.main('run', 'train')[0], 1)
        self.assertEqual([(t['stage'], t.get('error')) for t in self.tickets()],
                         [('done', None), ('stopped', ''), ('failed', 'no room')])

    def test_unwritable_state_does_not_stop_a_job(self):
        self.grill.gpu = lambda: ('GPU', 0, 12288, 0)
        self.grill.JOBS = Path('/dev/null/jobs')
        self.grill.send, self.grill.fetch, self.grill.start = mock.Mock(), mock.Mock(return_value=[]), mock.Mock(return_value=0)
        self.assertEqual(self.main('run', 'train')[0], 0)

    def test_output_is_shown_and_kept(self):
        self.grill.SSH = ['sh', '-c', 'printf "one\\rtwo"; printf oops >&2; exit 4', 'sh']
        ticket = self.grill.Ticket(Path('/x/film'), 'there', ['true'])
        out, err = io.TextIOWrapper(io.BytesIO()), io.TextIOWrapper(io.BytesIO())
        with redirect_stdout(out), redirect_stderr(err):
            self.assertEqual(self.grill.start('there', ['true'], ticket), 4)
        self.assertEqual((out.buffer.getvalue(), err.buffer.getvalue()), (b'one\rtwo', b'oops'))
        log = next(self.grill.JOBS.glob('*.log')).read_bytes()
        self.assertEqual(sorted(log), sorted(b'one\rtwooops'))

    def test_folder_names_cannot_leave_the_jobs_folder(self):
        for name in ['a & del b', '..%PATH%', 'it"s', 'My Film (v2)']:
            self.assertRegex(self.grill.job(Path('/x') / name), r'^%USERPROFILE%\\jobs\\[A-Za-z0-9_-]+$')
        for folder in [Path('/x/...'), Path.home()]:
            with self.assertRaises(self.grill.Stop):
                self.grill.job(folder)

    def test_same_name_in_two_projects_does_not_mix(self):
        self.assertNotEqual(self.grill.job(Path('/a/render')), self.grill.job(Path('/b/render')))
        self.assertEqual(self.grill.job(Path('/a/render')), self.grill.job(Path('/a/render')))

    def test_arguments_survive_the_windows_command_line(self):
        self.assertEqual([self.grill.quote(part) for part in ['-c:v', 'in file.mov', 'a&b', '//out/f_####', '']],
                         ['-c:v', '"in file.mov"', '"a&b"', '//out/f_####', '""'])

    def test_usage(self):
        self.assertEqual(self.main('run')[0], 2)
        self.assertEqual(self.main('--help')[0], 0)


if __name__ == '__main__':
    unittest.main()
