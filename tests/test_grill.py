"""Run: python3 tests/test_grill.py   Talks to no machine."""
import importlib.machinery, importlib.util, io, json, os, sys, tempfile, unittest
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

    def answer(self, used=900, code=0, error='', folder='', apps=''):
        text = f'{folder}\nNVIDIA GeForce RTX 3060, {used}, 12288, 3\n{apps}'
        return self.patch(self.grill.subprocess, 'run', return_value=SimpleNamespace(returncode=code, stdout=text, stderr=error))

    def patch(self, obj, name, **kwargs):
        patcher = mock.patch.object(obj, name, **kwargs)
        self.addCleanup(patcher.stop)
        return patcher.start()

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
        self.grill.run_job = mock.Mock(return_value=0)
        self.assertEqual(self.main('run', 'blender')[0], 1)
        self.grill.run_job.assert_not_called()
        self.assertEqual(self.main('run', '--force', 'blender')[0], 0)
        self.grill.run_job.assert_called_once()

    def test_compute_app_is_busy_even_with_little_memory_and_utilization(self):
        self.answer(used=2133, apps='123, C:\\Program Files\\Blender\\blender.exe\n')
        code, text = self.main()
        self.assertEqual(code, 0)
        self.assertIn('busy (blender.exe)', text)
        self.grill.run_job = mock.Mock()
        self.assertEqual(self.main('run', 'blender')[0], 1)
        self.grill.run_job.assert_not_called()

    def test_status_names_reserved_folder_and_force_cannot_skip_reservation(self):
        self.answer(folder='my-project-123abc')
        self.assertIn('busy (running my-project-123abc)', self.main()[1])
        self.grill.run_job = mock.Mock()
        self.assertEqual(self.main('run', '--force', 'blender')[0], 1)
        self.grill.run_job.assert_not_called()

    def test_failed_checks_are_never_free(self):
        call = self.patch(self.grill.subprocess, 'run')
        self.grill.run_job = mock.Mock()
        for result in [self.grill.subprocess.TimeoutExpired('ssh', 15),
                       SimpleNamespace(returncode=0, stdout='unexpected output\n', stderr=''),
                       SimpleNamespace(returncode=1, stdout='', stderr='GPU query failed')]:
            with self.subTest(result=result):
                call.side_effect = [result, result]
                code, text = self.main()
                self.assertEqual(code, 1)
                self.assertNotIn('free', text)
                self.assertEqual(self.main('run', '--force', 'blender')[0], 1)
        self.grill.run_job.assert_not_called()

    def test_wait_retries_dropouts_and_reservation_races(self):
        free = ('GPU', 900, 12288, 3, '', [])
        self.grill.gpu = mock.Mock(side_effect=[self.grill.Unknown('Offline'), free, free])
        self.grill.run_job = mock.Mock(side_effect=[self.grill.Busy('Already reserved'), 0])
        pause = self.patch(self.grill.time, 'sleep')
        code, text = self.main('run', '--force', '--wait', 'blender')
        self.assertEqual(code, 0)
        self.assertIn('Offline Waiting', text)
        self.assertIn('Already reserved Waiting', text)
        self.assertEqual(pause.call_count, 2)

    def reserved(self, reply=b'R', code=0):
        """A reservation on the Grill, with every step after it recorded in order."""
        calls, remote = mock.Mock(), self.answer()

        def notify_or_check(*args, **kwargs):
            if not kwargs.get('capture_output'):
                calls.notify()
            return remote.return_value

        remote.side_effect = notify_or_check
        self.grill.send, self.grill.stream_job, self.grill.fetch = calls.send, calls.stream_job, calls.fetch
        self.grill.copy = mock.Mock()
        calls.fetch.return_value = []
        process = mock.MagicMock()
        process.__enter__.return_value = process
        process.stdout.read.return_value = reply
        process.stderr.read.return_value = b'no room'
        process.wait.return_value = code
        calls.attach_mock(process.stdin.close, 'release')
        self.patch(self.grill.subprocess, 'Popen', return_value=process)
        self.patch(self.grill.select, 'select', return_value=([process.stdout], [], []))
        return calls

    def test_no_reservation_means_no_upload_and_no_ticket(self):
        for reply, words in [(b'B', 'another job reserved it'), (b'', 'no room')]:
            with self.subTest(reply=reply):
                calls = self.reserved(reply)
                code, text = self.main('run', 'blender')
                self.assertEqual(code, 1)
                self.assertIn(words, text)
                calls.send.assert_not_called()
                self.assertEqual(self.tickets(), [])

    def test_failed_job_still_brings_results_back(self):
        calls = self.reserved(code=3)
        calls.fetch.return_value = ['./log.txt']
        code, text = self.main('run', 'train')
        self.assertEqual(code, 3)
        self.assertIn('log.txt', text)
        self.assertEqual([call[0] for call in calls.mock_calls], ['send', 'notify', 'stream_job', 'fetch', 'notify', 'release'])
        [ticket] = self.tickets()
        self.assertEqual((ticket['stage'], ticket['code'], ticket['files']), ('failed', 3, ['./log.txt']))

    def test_ticket_says_how_a_job_ended(self):
        calls = self.reserved()
        self.assertEqual(self.main('run', 'train')[0], 0)
        calls.stream_job.side_effect = KeyboardInterrupt
        self.assertEqual(self.main('run', 'train')[0], 130)
        calls.stream_job.side_effect = self.grill.Stop('no room')
        self.assertEqual(self.main('run', 'train')[0], 1)
        self.assertEqual([(t['stage'], t.get('error')) for t in self.tickets()],
                         [('done', None), ('stopped', ''), ('failed', 'no room')])

    def test_unwritable_state_does_not_stop_a_job(self):
        self.reserved()
        self.grill.JOBS = Path('/dev/null/jobs')
        self.assertEqual(self.main('run', 'train')[0], 0)

    def test_job_script_fits_the_windows_command_line(self):
        command = self.grill.job_script(self.grill.job(Path('/somewhere/my-project')), ['blender', '-b', 'my scene.blend'], 'x' * 24)
        self.assertLess(len(command), 8000)
        with self.assertRaises(self.grill.Stop):
            self.grill.powershell('x' * 8000)

    def test_job_output_handles_split_end_marker(self):
        output, ticket = io.BytesIO(), mock.Mock()
        self.patch(self.grill.os, 'read', side_effect=[b'first\x1epayload\nsecond\x1e', b'do', b'ne'])
        with redirect_stdout(SimpleNamespace(buffer=output)):
            self.grill.stream_job(mock.Mock(), b'\x1edone', ticket)
        self.assertEqual(output.getvalue(), b'first\x1epayload\nsecond')
        self.assertEqual(b''.join(call.args[0] for call in ticket.heard.mock_calls), output.getvalue())

    def test_output_is_shown_and_kept(self):
        ticket = self.grill.Ticket(Path('/x/film'), 'there', ['true'])
        self.addCleanup(ticket.log.close)
        out, err = io.TextIOWrapper(io.BytesIO()), io.TextIOWrapper(io.BytesIO())
        pipes = []
        for data in (b'one\rtwo\x1edone', b'oops'):
            end, start = os.pipe()
            os.write(start, data)
            os.close(start)
            pipes.append(open(end, 'rb', buffering=0))
            self.addCleanup(pipes[-1].close)
        with redirect_stdout(out), redirect_stderr(err):
            self.grill.stream_job(pipes[0], b'\x1edone', ticket)
            self.grill.copy(pipes[1], sys.stderr, ticket)
        self.assertEqual((out.buffer.getvalue(), err.buffer.getvalue()), (b'one\rtwo', b'oops'))
        self.assertEqual(next(self.grill.JOBS.glob('*.log')).read_bytes(), b'one\rtwooops')

    def test_a_closed_terminal_does_not_stop_the_log(self):
        ticket = mock.Mock()
        self.grill.show(b'frame 1', SimpleNamespace(buffer=mock.Mock(write=mock.Mock(side_effect=BrokenPipeError))), ticket)
        ticket.heard.assert_called_once_with(b'frame 1')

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
