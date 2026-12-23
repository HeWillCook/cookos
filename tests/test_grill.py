"""Run: python3 tests/test_grill.py   Talks to no machine."""
import importlib.machinery, importlib.util, io, sys, unittest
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

    def test_reservation_race_refuses_before_upload(self):
        self.answer()
        process = mock.MagicMock()
        process.__enter__.return_value = process
        process.stdout.read.return_value = b'B'
        self.patch(self.grill.subprocess, 'Popen', return_value=process)
        self.patch(self.grill.select, 'select', return_value=([process.stdout], [], []))
        self.grill.send = mock.Mock()
        self.assertEqual(self.main('run', 'blender')[0], 1)
        self.grill.send.assert_not_called()

    def test_failed_job_still_brings_results_back(self):
        remote = self.answer()
        calls = mock.Mock()

        def notify_or_check(*args, **kwargs):
            if not kwargs.get('capture_output'):
                calls.notify()
            return remote.return_value

        remote.side_effect = notify_or_check
        self.grill.send, self.grill.stream_job, self.grill.fetch = calls.send, calls.stream_job, calls.fetch
        calls.fetch.return_value = ['./log.txt']
        process = mock.MagicMock()
        process.__enter__.return_value = process
        process.stdout.read.return_value = b'R'
        process.wait.return_value = 3
        calls.attach_mock(process.stdin.close, 'release')
        self.patch(self.grill.subprocess, 'Popen', return_value=process)
        self.patch(self.grill.select, 'select', return_value=([process.stdout], [], []))
        code, text = self.main('run', 'train')
        self.assertEqual(code, 3)
        self.assertIn('log.txt', text)
        self.assertEqual([call[0] for call in calls.mock_calls], ['send', 'notify', 'stream_job', 'fetch', 'notify', 'release'])

    def test_job_script_fits_the_windows_command_line(self):
        command = self.grill.job_script(self.grill.job(Path('/somewhere/my-project')), ['blender', '-b', 'my scene.blend'], 'x' * 24)
        self.assertLess(len(command), 8000)
        with self.assertRaises(self.grill.Stop):
            self.grill.powershell('x' * 8000)

    def test_job_output_handles_split_end_marker(self):
        output = io.BytesIO()
        self.patch(self.grill.os, 'read', side_effect=[b'first\x1epayload\nsecond\x1e', b'do', b'ne'])
        with redirect_stdout(SimpleNamespace(buffer=output)):
            self.grill.stream_job(mock.Mock(), b'\x1edone')
        self.assertEqual(output.getvalue(), b'first\x1epayload\nsecond')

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
