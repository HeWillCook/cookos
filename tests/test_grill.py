"""Run: python3 tests/test_grill.py   Talks to no machine."""
import base64, importlib.machinery, importlib.util, io, json, os, shutil, subprocess, sys, tempfile, unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.dont_write_bytecode = True          # Keep bin/ clean.
PIXEL = base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4n2ULAAQSAacoiX74AAAAAElFTkSuQmCC')   # A 1 by 1 PNG.


class Grill(unittest.TestCase):
    def setUp(self):
        loader = importlib.machinery.SourceFileLoader('cook_grill', str(ROOT / 'bin/cook-grill'))
        self.grill = importlib.util.module_from_spec(importlib.util.spec_from_loader('cook_grill', loader))
        loader.exec_module(self.grill)
        state = tempfile.TemporaryDirectory()
        self.addCleanup(state.cleanup)
        self.grill.JOBS = Path(state.name) / 'jobs'
        self.grill.SOMETIMES = Path(state.name) / 'sometimes'
        self.hand = self.patch(self.grill, 'by_hand', return_value=True)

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

    def test_same_job_means_same_scripts(self):
        with tempfile.TemporaryDirectory() as name:
            folder = Path(name)
            (folder / 'run.bat').write_text('blender -b -P tools\\board.py -- out/board.jpg\n')
            (folder / 'tools').mkdir()
            (folder / 'tools/board.py').write_text('size = 1')
            first = self.grill.recipe(folder, ['run.bat', '1'])
            (folder / 'out').mkdir()
            (folder / 'out/board.jpg').write_bytes(b'made')         # What it makes does not make it another job.
            self.assertEqual(self.grill.recipe(folder, ['run.bat', '1']), first)
            self.assertNotEqual(self.grill.recipe(folder, ['run.bat', '2']), first)
            (folder / 'tools/board.py').write_text('size = 2')
            self.assertNotEqual(self.grill.recipe(folder, ['run.bat', '1']), first)

    def test_status(self):
        self.answer()
        self.assertEqual(self.main(), (0, 'NVIDIA GeForce RTX 3060: free, 3% in use, 900 of 12288 MiB\n'))

    def test_offline_says_how_to_wake_it(self):
        self.answer(code=255, error='timed out')
        code, text = self.main('run', 'nvidia-smi')
        self.assertEqual(code, 1)
        self.assertIn('cook wake', text)

    def test_offline_auto_wakes_when_configured_unless_no_wake(self):
        self.grill.SOMETIMES.write_text('grill 02:00:00:aa:bb:cc\n')
        free = ('GPU', 900, 12288, 3, '', [])
        self.patch(self.grill, 'gpu', side_effect=[self.grill.Unknown('Offline'), free])
        wake = self.patch(self.grill, 'wake_grill', return_value=True)
        run_job = self.patch(self.grill, 'run_job', return_value=0)
        self.assertEqual(self.main('run', 'blender')[0], 0)
        wake.assert_called_once()
        run_job.assert_called_once()

        # --no-wake skips auto-wake even when configured.
        self.patch(self.grill, 'gpu', side_effect=self.grill.Unknown('Offline'))
        wake2 = self.patch(self.grill, 'wake_grill', return_value=True)
        self.assertEqual(self.main('run', '--no-wake', 'blender')[0], 1)
        wake2.assert_not_called()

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

    def test_files_that_came_back_stay_known_when_the_end_is_not(self):
        calls = self.reserved()
        calls.fetch.return_value = ['./film.mp4']
        calls.stream_job.side_effect = lambda *_: setattr(self.grill, 'tell', mock.Mock(side_effect=self.grill.Stop('No signal')))
        self.assertEqual(self.main('run', 'train')[0], 1)
        [ticket] = self.tickets()
        self.assertEqual((ticket['stage'], ticket['during'], ticket['files'], ticket['count']), ('failed', 'returning', ['./film.mp4'], 1))

    def test_ticket_says_how_a_job_ended(self):
        calls = self.reserved()
        self.assertEqual(self.main('run', 'train')[0], 0)
        calls.stream_job.side_effect = KeyboardInterrupt
        self.assertEqual(self.main('run', 'train')[0], 130)
        calls.stream_job.side_effect = self.grill.Stop('no room')
        self.assertEqual(self.main('run', 'train')[0], 1)
        self.assertEqual([(t['stage'], t.get('error')) for t in self.tickets()],
                         [('done', None), ('stopped', ''), ('failed', 'no room')])

    @unittest.skipUnless(shutil.which('sips'), 'sips is part of macOS')
    def test_ticket_keeps_the_newest_picture(self):
        with tempfile.TemporaryDirectory() as folder:
            for at, name in enumerate(['old.png', 'new.png', 'broken.txt']):
                Path(folder, name).write_bytes(PIXEL)
                os.utime(Path(folder, name), (at, at))
            ticket = self.grill.Ticket(Path(folder), 'there', ['blender'])
            ticket.picture(['./old.png', './new.png', './broken.txt', './gone.png'])
            ticket.now('done', ended=1)
            [about] = self.tickets()
            self.assertEqual(about['picture'], 'new.png')
            self.assertTrue((self.grill.JOBS / f'{about["id"]}.jpg').read_bytes().startswith(b'\xff\xd8'))

    def test_a_still_without_sips_is_shrunk_with_ffmpeg(self):
        with tempfile.TemporaryDirectory() as folder:
            Path(folder, 'a.png').write_bytes(PIXEL)
            ticket = self.grill.Ticket(Path(folder), 'there', ['blender'])
            with mock.patch.object(self.grill.shutil, 'which', side_effect=lambda name: None if name == 'sips' else f'/usr/bin/{name}'), \
                    mock.patch.object(self.grill.subprocess, 'run', return_value=subprocess.CompletedProcess([], 1)) as run:
                ticket.picture(['./a.png'])
            self.assertEqual(run.call_args[0][0][0], '/usr/bin/ffmpeg')

    def test_the_grill_shrinks_what_the_mac_cannot_read(self):
        with tempfile.TemporaryDirectory() as folder:
            Path(folder, 'out').mkdir()
            Path(folder, 'out', 'a.EXR').write_bytes(b'dwaa')
            ticket = self.grill.Ticket(Path(folder), r'jobs\film', ['blender'])
            answer = subprocess.CompletedProcess([], 0, b'\xff\xd8x')
            with mock.patch.object(self.grill.subprocess, 'run', return_value=answer) as run:
                ticket.picture(['./out/a.EXR'])
            ticket.now('done', ended=1)
            self.assertEqual(run.call_args[0][0][-1], r'python - "jobs\film\out\a.EXR"')
            [about] = self.tickets()
            self.assertEqual((about['picture'], (self.grill.JOBS / f'{about["id"]}.jpg').read_bytes()), ('a.EXR', b'\xff\xd8x'))

    def test_what_the_grill_is_sent_compiles(self):
        sent = {}
        exec(compile(self.grill.shrink('a.exr')[1].decode().split('\nfound = ')[0], 'sent', 'exec'), sent)
        compile(sent['CODE'], 'code', 'exec')

    def test_a_bad_picture_does_not_stop_a_job(self):
        with tempfile.TemporaryDirectory() as folder:
            Path(folder, 'a.png').write_text('not a picture')
            ticket = self.grill.Ticket(Path(folder), 'there', ['blender'])
            ticket.picture(['./a.png'])
            with mock.patch.object(self.grill.subprocess, 'run', side_effect=subprocess.TimeoutExpired('sips', 20)):
                ticket.picture(['./a.png'])
            ticket.now('done', ended=1)
        self.assertNotIn('picture', self.tickets()[0])

    def test_agents_must_name_a_job(self):
        self.hand.return_value = False
        send = self.patch(self.grill, 'run_job', return_value=0)
        self.patch(self.grill, 'check')
        self.patch(self.grill, 'job', return_value='there')
        code, text = self.main('run', 'blender')
        self.assertEqual(code, 1)
        self.assertIn('--name "Chip City loop, full quality"', text)
        for bad in ['machine', '', 'Run full.bat now', 'out/film again', '12 34', 'word ' * 9, 'x' * 30 + ' ' + 'y' * 30, Path.cwd().name.replace('-', ' ') + ' ']:
            self.assertEqual(self.main('run', '--name', bad, 'blender')[0], 1, bad)
        send.assert_not_called()
        self.assertEqual(self.main('run', '--wait', '--name', ' Egg in a pan loop,  180 frames ', 'blender', '-a')[0], 0)
        self.assertEqual((send.call_args[0][2], send.call_args[0][6]), (['blender', '-a'], 'Egg in a pan loop, 180 frames'))

    def test_waiting_jobs_go_in_order_and_leave_no_trace(self):
        seen = []
        first = self.grill.Ticket(Path('/x/film'), 'there', ['blender'], 'Egg in a pan loop', 'waiting')

        def pause(_):
            seen.append([(t['name'], t['stage']) for t in self.tickets()])
            if len(seen) == 1:
                first.now('done', ended=1)          # Its turn came and went.
            elif len(seen) == 2:
                raise KeyboardInterrupt
        self.patch(self.grill.time, 'sleep', side_effect=pause)
        self.patch(self.grill, 'job', return_value='there')
        self.patch(self.grill, 'check', side_effect=self.grill.Busy('The Grill is busy (running film).'))
        code, text = self.main('run', '--wait', '--name', 'Chip City loop', 'blender')
        self.assertEqual(code, 130)
        self.assertEqual(seen[0], [('Egg in a pan loop', 'waiting'), ('Chip City loop', 'waiting')])
        self.assertIn('The Grill is busy (running film). Waiting', text)
        self.assertIn('Egg in a pan loop', [t['name'] for t in self.tickets()])
        self.assertEqual(len(self.tickets()), 1)

    def test_a_job_leaves_the_line_only_while_it_waits(self):
        self.grill.Ticket.inline = None
        self.grill.leave()
        ticket = self.grill.Ticket(Path('/x/a'), 'there', ['true'], 'Job one', 'waiting')
        with self.assertRaises(KeyboardInterrupt):
            self.grill.leave()
        ticket.now('sending')
        self.grill.leave()
        ticket.drop()

    def test_the_first_to_ask_goes_first(self):
        old = self.grill.Ticket(Path('/x/a'), 'there', ['true'], 'Job one', 'waiting')
        new = self.grill.Ticket(Path('/x/b'), 'there', ['true'], 'Job two', 'waiting')
        self.assertEqual((self.grill.ahead(old), self.grill.ahead(new)), ('', 'Job one'))
        old.log.close()                             # Killed without a word.
        self.assertEqual(self.grill.ahead(new), '')
        self.patch(self.grill, 'job', return_value='there')
        self.patch(self.grill, 'check')
        self.grill.run_job = mock.Mock(return_value=0)
        code, text = self.main('run', '--name', 'Chip City loop', 'blender')       # The Grill may be free, but Job two was first.
        self.assertEqual((code, 'Job two waits for the Grill already' in text), (1, True))
        self.grill.run_job.assert_not_called()
        self.assertEqual(self.main('run', '--force', '--name', 'Chip City loop', 'blender')[0], 0)
        new.log.close()

    def test_old_jobs_are_forgotten(self):
        self.grill.KEEP = 3
        def add(n, old, stage='done'):
            ticket = self.grill.Ticket(Path('/x/a'), 'there', ['true'], f'Job {n}', 'waiting')
            if stage == 'done':
                ticket.now('done', ended=1)
            if old:
                os.utime(self.grill.JOBS / f'{ticket.about["id"]}.json', (1, 1))
            return ticket
        waits = add(0, True, 'waiting')
        for n in range(1, 8):
            add(n, n < 6)
        # The newest three from before Job 7 came, Job 7, the one that still waits, and nothing else. A log goes with its job.
        self.assertEqual(sorted(t['name'] for t in self.tickets()), ['Job 0', 'Job 4', 'Job 5', 'Job 6', 'Job 7'])
        self.assertEqual(len(list(self.grill.JOBS.glob('*.log'))), 5)
        waits.log.close()

    def test_the_picture_is_of_what_it_made(self):
        made = self.patch(self.grill.subprocess, 'run', return_value=SimpleNamespace(returncode=1))
        with tempfile.TemporaryDirectory() as home:
            for i, name in enumerate(['full/f_001.png', 'full/f_002.png', 'check/histogram.png']):
                file = Path(home, name)
                file.parent.mkdir(exist_ok=True)
                file.write_text('x')
                os.utime(file, (i + 1, i + 1))
            ticket = self.grill.Ticket(Path(home), 'there', ['true'], 'Job one', 'waiting')
            ticket.picture(['full/f_001.png', 'full/f_002.png', 'check/histogram.png'])
            self.assertIn(f'{home}/full/f_002.png', made.call_args[0][0])
            ticket.log.close()

    def test_a_job_that_waited_keeps_its_ticket(self):
        self.reserved()
        self.patch(self.grill.time, 'sleep')
        self.patch(self.grill, 'check', side_effect=[self.grill.Busy('busy'), None, None])
        self.assertEqual(self.main('run', '--wait', 'train')[0], 0)
        [ticket] = self.tickets()
        self.assertEqual(ticket['stage'], 'done')
        self.assertLessEqual(ticket['asked'], ticket['started'])

    def test_ticket_carries_the_name(self):
        self.grill.Ticket(Path('/x/machine'), 'there', ['true'], 'Egg in a pan loop').now('done', ended=1)
        self.assertEqual(self.tickets()[0]['name'], 'Egg in a pan loop')

    def test_unwritable_state_does_not_stop_a_job(self):
        self.reserved()
        self.grill.JOBS = Path('/dev/null/jobs')
        self.assertEqual(self.main('run', 'train')[0], 0)

    def test_job_script_fits_the_windows_command_line(self):
        command = self.grill.job_script(self.grill.job(Path('/somewhere/my-project')), ['blender', '-b', 'my scene.blend'], 'x' * 24)
        self.assertLess(len(command), 8000)
        with self.assertRaises(self.grill.Stop):
            self.grill.powershell('x' * 8000)

    def test_every_account_takes_the_shared_lock(self):
        self.assertIn(r'$env:ProgramData\CookOS\jobs\lock', self.grill.LOCK)
        self.assertIn(r'$env:USERPROFILE\.cook-grill.lock', self.grill.LOCK)     # Until ssh.ps1 has run again.
        setup = (ROOT / 'grill/ssh.ps1').read_text()
        self.assertIn(r'$Base = "$env:ProgramData\CookOS"', setup)
        self.assertIn(r'$Shared = "$Base\jobs"', setup)

    def test_oven_is_shut_in_before_its_key_is_written(self):
        setup = (ROOT / 'grill/ssh.ps1').read_text()
        key = setup.index('Move-Item $OvenNext $OvenKeys')
        for wall in ('Remove-Item $OvenKeys', 'New-NetFirewallRule -Name $OvenRule', '[CookOS.Walls]::Add', 'icacls $folder.FullName /deny',
                     'icacls $Low /setintegritylevel L'):
            self.assertLess(setup.index(wall), key, wall)
        self.assertNotIn('Set-Content $OvenKeys', setup)
        self.assertIn('ForceCommand $Desk $OvenHome', setup)
        self.assertIn('"low.exe"', (ROOT / 'grill/desk.cs').read_text())        # Which hands everything on to it.
        self.assertIn('127.0.0.0/8', setup)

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
