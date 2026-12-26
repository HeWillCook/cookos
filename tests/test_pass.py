"""Run: python3 tests/test_pass.py   Talks to no machine but this one."""
import fcntl, importlib.machinery, importlib.util, io, json, os, sqlite3, ssl, subprocess, sys, tempfile, threading, time, unittest
from contextlib import redirect_stderr, redirect_stdout
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.dont_write_bytecode = True
TOKEN = '01234567-89ab-cdef-0123-456789abcdef'

BLENDER = r"""00:01.406  blend            | Read blend: "C:\Users\cook\jobs\film-abc123\film.blend"
00:02.188  render           | Rendering animation (frames 1..4)
00:02.188  render           | Rendering frame 1
00:03.891  render           | Fra: 1 | Mem: 1M | Synchronizing object | p.002
00:09.000  render           | Fra: 1 | Remaining: 00:00.47 | Mem: 619M | Sample 64/64
00:10.000  render           | Saved: 'C:\Users\cook\jobs\film-abc123\out\f_0001.png'
00:10.000  render           | Time: 00:10.00 (Saving: 00:00.18)
00:10.100  render           | Rendering frame 2
00:15.000  render           | Fra: 2 | Remaining: 00:05.00 | Mem: 619M | Sample 32/64
"""


# The parts of T3 Code's database that are read.
TABLES = '''CREATE TABLE orchestration_v2_projection_threads (thread_id, project_id, title, updated_at, archived_at, deleted_at, payload_json);
    CREATE TABLE orchestration_v2_projection_runs (run_id, thread_id, ordinal, status, requested_at, completed_at, payload_json);
    CREATE TABLE orchestration_v2_projection_runtime_requests (thread_id, status, runtime_request_id);
    CREATE TABLE orchestration_v2_projection_turn_items (thread_id, run_id, ordinal, type, updated_at, payload_json, status);
    CREATE TABLE orchestration_v2_projection_provider_threads (provider_thread_id, thread_id, payload_json);
    CREATE TABLE orchestration_v2_projection_provider_turns (thread_id, status, started_at, completed_at, payload_json);
    CREATE TABLE projection_projects (project_id, title); INSERT INTO projection_projects VALUES ('p', 'CookOS');'''


def iso(at):
    return time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime(at))


class Base(unittest.TestCase):
    def setUp(self):
        loader = importlib.machinery.SourceFileLoader('cook_pass', str(ROOT / 'bin/cook-pass'))
        self.app = importlib.util.module_from_spec(importlib.util.spec_from_loader('cook_pass', loader))
        loader.exec_module(self.app)
        state = tempfile.TemporaryDirectory()
        self.addCleanup(state.cleanup)
        self.home = Path(state.name)
        self.app.grill.JOBS = self.home / 'jobs'
        self.app.grill.JOBS.mkdir()
        self.app.KITCHEN = self.home / 'kitchen.json'
        self.app.CLAUDE = self.home / 'claude.json'
        self.app.LEFT = self.home / 'left.json'
        self.app.MOVES = self.home / 'moves'
        self.app.UPDATED, self.app.UPDATE_LOG = self.home / 'update.json', self.home / 'logs/update.log'

    def main(self, *args):
        out = io.StringIO()
        with redirect_stdout(out), redirect_stderr(out):
            return self.app.main(list(args)), out.getvalue()


class Build(Base):
    def test_builds_only_what_changed_and_reopens_only_what_was_open(self):
        app, ran, running = self.home / 'The Pass.app', [], [False]

        def run(command, **how):
            ran.append(command[0] if command[0] != 'open' else ' '.join(command[:-1]))
            return mock.Mock(returncode=0 if command[0] == 'open' or running[0] and command[0] != 'pgrep' else 1)
        with mock.patch.dict(os.environ, HOME=str(self.home), COOK_PASS_APP=str(app)), mock.patch.object(self.app.sys, 'platform', 'darwin'), \
                mock.patch.object(self.app.subprocess, 'run', run), mock.patch.object(self.app, 'build', lambda to: (ran.append('build'), to.mkdir(exist_ok=True))):
            self.assertEqual(self.main('build')[0], 0)
            self.assertEqual(ran, ['build', 'pkill'])           # It was closed, so it stays closed.
            self.main('build')
            self.assertEqual(ran, ['build', 'pkill'])           # Nothing changed.
            self.main()
            self.assertEqual(ran[2:], ['open'])
            (self.home / '.local/state/cookos/pass-build').write_text('older')
            running[0] = True
            self.main('build')
            self.assertEqual(ran[3:], ['build', 'pkill', 'pgrep', 'open -g'])        # Open until the new one is ready, and gone before that opens.


class Jobs(Base):
    def job(self, command, log, stage='running', id='20261223-010203-000001-1', **more):
        about = {'id': id, 'name': 'film', 'folder': str(self.home), 'there': r'%USERPROFILE%\jobs\film-abc123',
                 'command': command, 'pid': 1, 'started': time.time() - 20, 'ran': time.time() - 15, 'stage': stage, **more}
        (self.app.grill.JOBS / f'{id}.json').write_text(json.dumps(about))
        path = self.app.grill.JOBS / f'{id}.log'
        path.write_text(log)
        return path

    def held(self, *args, **more):
        file = open(self.job(*args, **more), 'ab')
        self.addCleanup(file.close)
        fcntl.flock(file, fcntl.LOCK_EX)

    def one(self):
        [job] = self.app.jobs()['jobs']
        return job

    def test_blender_frames(self):
        self.held(['blender', '-b', 'film.blend', '-a'], BLENDER)
        job = self.one()
        self.assertEqual((job['kind'], job['stage'], job['label'], job['detail'], job['image']),
                         ('render', 'running', 'Frame 2 of 4', '10 s a frame', 'f_0001.png'))
        self.assertAlmostEqual(job['fraction'], 1.5 / 4)
        self.assertAlmostEqual(job['left'], 25)

    def test_blender_range_and_step(self):
        log = BLENDER.replace('1..4', '100..108').replace('frame 1\n', 'frame 100\n').replace('frame 2\n', 'frame 104\n').replace('Fra: 2', 'Fra: 104')
        self.held(['blender', '-j', '4', '-a'], log)
        job = self.one()
        self.assertEqual(job['label'], 'Frame 104, 100 to 108')
        self.assertAlmostEqual(job['fraction'], 1.5 / 3)

    def test_blender_still(self):
        self.held(['blender', '-f', '7'], 'x | Rendering frame 7\nx | Fra: 7 | Mem: 1M | Sample 16/64\n')
        job = self.one()
        self.assertEqual((job['label'], job['detail'], job['fraction']), ('Frame 7', 'Sample 16 of 64', .25))

    def test_ffmpeg(self):
        self.held(['ffmpeg', '-i', 'in.mov', 'out.mp4'], '  Duration: 00:02:00.00, start: 0\nframe=1 time=00:00:10.00 speed=4x\rframe=9 time=00:00:30.00 bitrate=1 speed=2.5x\r')
        job = self.one()
        self.assertEqual((job['label'], job['detail'], job['fraction']), ('0:30 of 2:00', '2.5× real time', .25))

    def test_video_shows_the_moment_it_got_to(self):
        self.held(['ffmpeg', '-i', './clips/in.mov', 'out.mp4'], 'frame=9 time=00:00:37.00 speed=2x\r')
        self.assertEqual(self.one()['image'], 'in.mov at 30 s')
        self.app.remote = mock.Mock(return_value=SimpleNamespace(returncode=0, stdout=b'\xff\xd8x'))
        self.assertEqual(self.main('preview', '20261223-010203-000001-1')[0], 0)
        self.assertIn(r'-ss 30 -i "%USERPROFILE%\jobs\film-abc123\clips\in.mov"', self.app.remote.call_args[0][0])
        self.assertTrue(self.one()['preview'].endswith('.jpg'))

    def test_exr_frame_is_not_given_to_ffmpeg(self):
        self.held(['blender', '-a'], BLENDER.replace('.png', '.exr'))
        self.app.remote = mock.Mock(return_value=SimpleNamespace(returncode=0, stdout=b'\xff\xd8x'))
        self.assertEqual(self.main('preview', '20261223-010203-000001-1')[0], 0)
        self.assertRegex(self.app.remote.call_args[0][0], r'^python - ".*\.exr"$')
        self.assertIn(b'OpenImageIO', self.app.remote.call_args[1]['input'])
        self.assertTrue(self.one()['preview'].endswith('.jpg'))

    def test_video_from_outside_the_job_has_no_picture(self):
        job = {'there': r'jobs\film-abc123'}
        for source in [r'C:\secret.mov', '../other/in.mov', 'frame_%04d.png', 'https://x.test/a.mp4', r'\\nas\in.mov']:
            self.assertEqual(self.app.newest(job, {'source': source, 'at': 30}), (None, None, ''), source)

    def test_blender_inside_a_script_is_a_render(self):
        self.held(['cmd', '/c', 'film.bat'], BLENDER)
        job = self.one()
        self.assertEqual((job['kind'], job['label'], job['image']), ('render', 'Frame 2 of 4', 'f_0001.png'))

    def test_finished_job_keeps_its_own_picture(self):
        (self.home / 'out').mkdir()
        (self.home / 'out/f_0001.png').write_text('made again by a later job')
        self.job(['blender', '-a'], BLENDER, stage='done', ended=1, picture='f_0004.png')
        shot = self.app.grill.JOBS / '20261223-010203-000001-1.jpg'
        shot.write_text('jpeg')
        job = self.one()
        self.assertEqual((job['image'], job['preview']), ('f_0004.png', str(shot)))
        self.assertNotIn('picture', job)

    def test_finished_exr_is_not_a_picture(self):
        (self.home / 'out').mkdir()
        (self.home / 'out/f_0001.exr').write_text('x')
        self.job(['blender', '-a'], BLENDER.replace('.png', '.exr'), stage='done', ended=1)
        self.assertEqual(self.one()['preview'], '')

    def test_training(self):
        self.held(['uv', 'run', 'train.py'], 'Epoch 3/10\n 50%|#####     | 5/10 [00:05<00:05, 1.0it/s]')
        job = self.one()
        self.assertEqual(job['label'], 'Epoch 3 of 10')
        self.assertAlmostEqual(job['fraction'], .25)

    def test_script_that_renders_pictures(self):
        self.held(['blender', '--python', 'r.py'], "x | Saved: 'C:\\Users\\cook\\jobs\\film-abc123\\a.png'\nx | Saved: 'C:\\Users\\cook\\jobs\\film-abc123\\b.png'\n")
        job = self.one()
        self.assertEqual((job['label'], job['image']), ('2 pictures so far', 'b.png'))

    def saved(self, *names, each=10):
        return ''.join(f"0{at * each // 60}:{at * each % 60:02}.000  render | Saved: 'C:\\Users\\cook\\jobs\\film-abc123\\{name}.exr'\n"
                       for at, name in enumerate(names))

    def test_script_that_names_its_frames_has_an_estimate(self):
        self.held(['cmd', '/c', 'full.bat'], 'C:\\jobs>blender -b -P r.py -- 0-179 1 140 full\n' + self.saved('0000', '0001', '0002', '0003', each=20))
        job = self.one()
        self.assertEqual((job['label'], job['detail']), ('4 of 180 frames', '20 s a frame'))
        self.assertAlmostEqual(job['fraction'], 4 / 180)
        self.assertAlmostEqual(job['left'], 20 * 176)

    def test_script_range_with_a_step(self):
        self.held(['film.bat'], 'C:\\jobs>blender -b b.blend -P b.py -- render 0-285-1 1 100 film\n' + self.saved('0000', '0001', '0002', each=10))
        out = self.app.frames(['blender', '-b', '--', '0-285-5'], '', self.saved('0000', '0005', '0010'))
        self.assertEqual(out['steps'], [3, 58])
        self.assertEqual(self.app.frames(['blender', '-b', '--', '0-285-5'], '', self.saved('0000', '0001')), {})

    def test_script_that_skips_frames(self):
        out = self.app.frames(['blender', '-b', '--', '10-50'], '', self.saved('f10', 'f20', 'f30'))
        self.assertEqual((out['label'], out['left']), ('3 of 5 frames', 20))

    def test_frames_that_do_not_fit_the_range_have_no_estimate(self):
        for range, names in [('0-100', ['a', 'b']), ('0-2', ['0002', '0003']), ('0-9 0-20', ['1', '2']), ('0-9', ['3', '2']),
                             ('0-9', ['1', '2', '5']), ('2026-12-23', ['1', '2']), ('0-9', ['1'])]:
            self.assertEqual(self.app.frames(['blender', '-b', '--', *range.split()], '', self.saved(*names)), {}, (range, names))

    def test_same_job_probably_takes_as_long_as_last_time(self):
        self.job(['make'], '', stage='done', id='20261222-010203-000001-1', ran=1000, ended=1060)
        self.held(['make'], 'building')
        job = next(job for job in self.app.jobs()['jobs'] if job['stage'] == 'running')
        self.assertEqual(job['detail'], 'Took 60 s last time')
        self.assertAlmostEqual(job['left'], 45, delta=2)
        self.assertEqual(job['basis'], 'last')
        self.assertNotIn('fraction', job)               # A guess is not progress.

    def test_changed_script_is_another_job(self):
        self.job(['film.bat'], '', stage='done', id='20261222-010203-000001-1', ran=1000, ended=1060, same='a')
        self.held(['film.bat'], 'building', same='b')
        self.assertNotIn('left', next(job for job in self.app.jobs()['jobs'] if job['stage'] == 'running'))

    def test_what_a_job_made(self):
        for files, want in [(['./boom.blend', './s7/0170.exr', './s7/0285.exr'], '2 frames in s7/'), (['./boom.blend', './live/cube.glb'], 'cube.glb'),
                            (['./out/a.json', './out/rack3.jpg'], 'rack3.jpg'), (['./out/a.jpg', './out/b.jpg', './x.log'], '2 pictures in out/'),
                            (['out.mp4', 'f/0001.png', 'f/0002.png'], 'out.mp4'), (['./s/0120.exr'], 'Frame 0120.exr'), (['../../x.mp4'], ''), ([], '')]:
            self.assertEqual(self.app.made({'folder': str(self.home), 'files': files, 'count': len(files)})[0], want)
        many = [f'./full/{n:04}.exr' for n in range(500)]
        self.assertEqual(self.app.made({'folder': '/x', 'files': many, 'count': 900}), ('900 frames in full/', '/x/full', many))

    def test_result_that_is_gone(self):
        self.job(['x'], '', stage='done', ended=1, files=['./a.glb'], count=1)
        self.assertNotIn('result', self.one())
        (self.home / 'a.glb').touch()
        self.assertEqual(self.one()['result'], str(self.home / 'a.glb'))

    def test_why_a_job_failed(self):
        log = "Blender quit\nTraceback (most recent call last):\n  File \"x.py\", line 4\nRuntimeError: Unable to open 'C:\\Users\\cook\\jobs\\a-1\\out\\b.exr' for read\n\n"
        self.job(['x'], log, stage='failed', ended=1, code=1)
        self.assertEqual(self.one()['error'], "RuntimeError: Unable to open 'out\\b.exr' for read")
        self.assertEqual(self.app.reason(['all good', 'bye']), ('', ''))
        self.assertNotIn('began', self.one())

    def test_first_error_is_kept_and_warnings_are_not_errors(self):
        self.assertEqual(self.app.reason(['WARNING: HIPEW initialization failed: Error opening it', "KeyError: 'Roof'", 'at line 3', 'Error: script failed, file: x.py']),
                         ('Error: script failed, file: x.py', "KeyError: 'Roof'"))
        self.assertEqual(self.app.reason(['WARNING: HIPEW initialization failed: Error opening it']), ('', ''))

    def test_long_logs_are_read_whole(self):
        pad = 'x' * 99 + '\n'
        self.held(['x'], ''.join(f'loss: {n}.0\n' + pad * 20 for n in range(200, 0, -1)))
        self.assertGreater(self.one()['curve'][0], 190)
        self.assertNotIn('partial', self.one())

    def test_pictures_are_counted_over_the_whole_log(self):
        pad = 'x' * 99 + '\n'
        self.held(['blender', '-P', 'a.py'], ''.join(f"Saved: 'C:\\Users\\cook\\jobs\\film-abc123\\{n}a.png'\n" + pad * 30 for n in range(150)))
        self.assertEqual(self.one()['label'], '150 pictures so far')

    def test_length_of_a_video(self):
        for command, long, whole in [('ffmpeg -i a.mp4 b.mp4', 60, 60), ('ffmpeg -i a.mp4 -t 10 b.mp4', 60, 10), ('ffmpeg -ss 50 -i a.mp4 -t 30 b.mp4', 60, 10),
                                     ('ffmpeg -ss 5 -to 0:20 -i a.mp4 b.mp4', 60, 15), ('ffmpeg -ss 5 -i a.mp4 -to 20 b.mp4', 60, 0), ('ffmpeg -i a.mp4 -i b.mp3 c.mp4', 60, 0),
                                     ('ffmpeg -i a.mp4 -vf setpts=2*PTS b.mp4', 60, 0), ('ffmpeg -loop 1 -i a.png b.mp4', 1, 0), ('ffmpeg -i a.mp4 -frames:v 9 b.mp4', 60, 0)]:
            self.assertEqual(self.app.lasts(command.split(), long), whole, command)

    def test_job_past_its_last_time_has_no_estimate(self):
        self.job(['make'], '', stage='done', id='20261222-010203-000001-1', ran=1000, ended=1005)
        self.job(['make'], '', stage='failed', id='20261222-020203-000001-1', ran=1000, ended=1500)
        self.held(['make'], 'building')
        job = next(job for job in self.app.jobs()['jobs'] if job['stage'] == 'running')
        self.assertEqual(job['detail'], 'Slower than last time (5 s)')
        self.assertNotIn('left', job)

    def test_trainers_and_builds(self):
        for log, label, detail in [(" 45%|####      | 900/2000 [12:00<14:40,  1.25it/s]{'loss': 1.2345, 'epoch': 0.45}", '900 of 2,000', 'Loss 1.23'),
                                   ('step 40/200 loss: 2.5', '40 of 200', 'Loss 2.5'), ('[12/80] CXX a.o\n[13/80] CXX b.o', '13 of 80', None)]:
            out = self.app.script(['x'], '', log)
            self.assertEqual((out['label'], out.get('detail')), (label, detail))
        self.assertEqual(self.app.script(['x'], '', 'fetched 3/4 of https://x.test/1/2'), {})

    def test_frames_can_be_counted(self):
        self.held(['blender', '-b', 'film.blend', '-a'], BLENDER)
        self.assertEqual(self.one()['steps'], [1, 4])
        self.assertEqual(self.app.frames(['blender', '-b', '--', '10-50'], '', self.saved('f10', 'f20', 'f30'))['steps'], [3, 5])

    def test_loss_so_far(self):
        log = ''.join(f'step {n}/1000 loss: {1000 - n}.0\n' for n in range(1, 801))
        curve = self.app.script(['x'], '', log)['curve']
        self.assertEqual((len(curve), curve[0] > curve[-1]), (160, True))
        self.assertNotIn('curve', self.app.script(['x'], '', 'loss: 2.5'))

    def test_files_that_changed_since(self):
        for name in ('a.glb', 'b.glb', *(f'f_{n:04}.png' for n in range(5))):
            (self.home / name).write_text('x')
        names = ['./a.glb', './b.glb', './gone.txt', *(f'./f_{n:04}.png' for n in range(5))]
        self.job(['x'], '', stage='done', ended=time.time(), files=names, count=8, stamps=self.app.grill.stamps(self.home, names))
        self.assertNotIn('changed', self.one())
        (self.home / 'f_0002.png').write_text('another')
        job = self.one()
        self.assertEqual((job['made'], job['changed']), ('5 frames', 1))
        said = self.app.files(job['id'])
        self.assertEqual([(row['name'], row['count'], row['state'], row['touched']) for row in said['files']],
                         [('a.glb', 1, 'same', 0), ('b.glb', 1, 'same', 0), ('gone.txt', 1, 'gone', 1), ('f_0000.png to f_0004.png', 5, 'changed', 1)])

    def test_files_of_jobs_from_before_the_marks(self):
        (self.home / 'a.glb').touch()
        self.job(['x'], '', stage='done', ended=time.time() - 100, files=['./a.glb'], count=1)
        self.assertEqual(self.one()['changed'], 1)

    def test_only_a_waiting_job_leaves_the_line(self):
        self.held(['make'], '')
        code, said = self.main('leave', '20261223-010203-000001-1')
        self.assertEqual(code, 1)
        self.assertIn('has started since', said)

    def test_how_long_files_take_to_come_back(self):
        self.job(['make'], '', stage='done', id='20261222-010203-000001-1', ran=1000, ended=1060, computed=1048)
        self.held(['make'], '')
        self.assertEqual(self.app.jobs()['jobs'][0]['back'], 12)

    def test_waiting_jobs(self):
        self.job(['make'], '', stage='done', id='20261222-010203-000001-1', ran=1000, ended=1060)
        self.job(['make'], '', stage='waiting', id='20261223-010204-000001-1')      # It gave up.
        self.held(['make'], '', stage='waiting')
        rows = self.app.jobs()['jobs']
        self.assertEqual([(job['id'], job['stage'], job.get('usual')) for job in rows],
                         [('20261223-010203-000001-1', 'waiting', 60), ('20261222-010203-000001-1', 'done', None)])

    def test_silent_script(self):
        self.held(['python', 'x.py'], '')
        job = self.one()
        self.assertEqual((job['stage'], job['last']), ('running', ''))
        self.assertNotIn('fraction', job)

    def test_job_that_died_is_lost(self):
        self.job(['python', 'x.py'], 'hello\n')
        self.assertEqual(self.one()['stage'], 'lost')
        self.assertEqual(self.main('stop', '20261223-010203-000001-1'), (1, 'That job is not running.\n'))

    def test_broken_record_hides_nothing_else(self):
        self.job(['python', 'x.py'], '', stage='done', ended=1)
        (self.app.grill.JOBS / '20990101-000000-000000-9.json').write_text('{')
        self.assertEqual(self.one()['stage'], 'done')

    def test_pictures_stay_inside_the_job(self):
        job = {'there': r'%USERPROFILE%\jobs\film-abc123'}
        base = 'C:\\Users\\cook\\jobs\\film-abc123\\'
        self.assertEqual(self.app.within(job, base + r'out\f 1.png'), ['out', 'f 1.png'])
        for path in [base + r'..\other\a.png', base + 'a"&del.png', base + '%X%.png', r'C:\Windows\a.png', '']:
            self.assertIsNone(self.app.within(job, path), path)

    def test_ids_cannot_leave_the_folder(self):
        self.assertEqual(self.main('stop', '../../x')[0], 1)

    def test_a_real_job_shows_and_stops(self):
        """cook grill run, with sh standing in for the Grill."""
        script = f"""
import importlib.machinery, importlib.util, pathlib, sys
loader = importlib.machinery.SourceFileLoader('g', {str(ROOT / 'bin/cook-grill')!r})
g = importlib.util.module_from_spec(importlib.util.spec_from_loader('g', loader)); loader.exec_module(g)
g.JOBS = pathlib.Path({str(self.app.grill.JOBS)!r}); g.BATCH_SSH = ['sh', '-c', 'printf R; echo 40%\\\\|; exec sleep 30', 'sh']
g.check = g.send = g.tell = lambda *a, **k: None
sys.exit(g.main(['run', '--name', 'Count to ten', 'python', 'x.py']))"""
        proc = subprocess.Popen([sys.executable, '-B', '-c', script], cwd=self.home, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.addCleanup(proc.kill)
        end = time.time() + 10
        while time.time() < end and not (self.app.jobs()['jobs'] and 'fraction' in self.one()):
            time.sleep(.05)
        job = self.one()
        self.assertEqual((job['stage'], job['fraction']), ('running', .4))
        self.assertEqual(self.main('stop', job['id'])[0], 0)
        self.assertEqual(proc.wait(10), 130)
        self.assertEqual(self.one()['stage'], 'stopped')


class Grill(Base):
    def test_off_is_left_asleep(self):
        self.app.tailnet, self.app.remote = lambda: {'grill': False}, mock.Mock()
        self.assertEqual(self.app.the_grill(), {'state': 'off'})
        self.app.remote.assert_not_called()

    def test_reading(self):
        said = {'held': 'film-abc123', 'gpu': 'NVIDIA GeForce RTX 3060, 9000, 12288, 97, 71, 164.2, 170.00, [N/A]\n', 'apps': 'C:\\Program Files\\Blender 5.3\\blender.exe\n[Insufficient Permissions]\n', 'cpu': .1, 'memory': [1, 2], 'disk': [1, 2], 'up': 5}
        self.app.tailnet = lambda: None
        self.app.remote = mock.Mock(return_value=SimpleNamespace(returncode=0, stdout=json.dumps(said), stderr=''))
        out = self.app.the_grill()
        self.assertEqual((out['state'], out['gpu']['name'], out['gpu']['busy'], out['gpu']['fan']), ('on', 'RTX 3060', .97, None))
        self.assertEqual((out['apps'], out['free'], out['why']), (['blender'], False, 'reserved'))

    def test_free_is_what_cook_grill_run_would_say(self):
        self.app.tailnet = lambda: None
        for held, used, apps, want in [('', '500', '', (True, '')), ('?', '500', '', (False, 'reserved')), ('', '9000', '', (False, 'game')),
                                       ('', '500', '[Insufficient Permissions]', (False, 'apps')), (None, '500', '', (None, 'Its reservation could not be read')),
                                       ('', '[N/A]', '', (None, 'The GPU did not answer')), ('', '500', None, (None, 'What runs on its GPU could not be read'))]:
            said = {'held': held, 'gpu': f'NVIDIA GeForce RTX 3060, {used}, 12288, 1, 40, 20, 170, 30', 'apps': apps}
            self.app.remote = mock.Mock(return_value=SimpleNamespace(returncode=0, stdout=json.dumps(said), stderr=''))
            out = self.app.the_grill()
            self.assertEqual((out['free'], out['why']), want)

    def test_no_answer(self):
        self.app.tailnet = lambda: {'grill': True}
        self.app.remote = mock.Mock(return_value=SimpleNamespace(returncode=255, stdout='', stderr='banner\ntimed out\n'))
        self.assertEqual(self.app.the_grill(), {'state': 'silent', 'note': 'timed out'})


class Tailnet(Base):
    def setUp(self):
        super().setUp()
        self.app.TAILNET, self.app.SOMETIMES = self.home / 'tailnet.json', self.home / 'sometimes'
        self.backend, self.online, self.peers, self.served, self.asked = 'Running', True, {}, {}, []
        self.app.tailscale = self.said
        self.peer('kitchen'), self.peer('oven', Tags=['tag:trial'], KeyExpiry=None), self.peer('attic')
        self.peer('grill', OS='windows'), self.peer('stove', Online=False, LastSeen='2026-12-01T10:00:00.123456789Z')
        (self.home / 'sometimes').write_text('# may be off\nattic aa:bb:cc:dd:ee:ff\n')

    def peer(self, name, **more):
        self.peers[name] = {'ID': f'n-{name}', 'DNSName': f'{name}.tail0000.ts.net.', 'OS': 'linux', 'Online': True,
                            'TailscaleIPs': [f'100.64.0.{len(self.peers) + 2}'], **more}

    def said(self, *args, **how):
        self.asked.append(args[0])
        if args[0] == 'ping':
            via = {'100.64.0.2': '192.168.1.9:41641', '100.64.0.3': 'DERP(mia)'}.get(args[-1])
            return SimpleNamespace(stdout=f'pong from x (100.64.0.9) via DERP(mia) in 90ms\npong from x (100.64.0.9) via {via} in 8ms\n' if via else 'no reply\n')
        out = {'status': {'BackendState': self.backend, 'Version': '1.2.3-tabc', 'MagicDNSSuffix': 'tail0000.ts.net', 'Peer': self.peers,
                          'Self': {'ID': 'n-mac', 'DNSName': 'mac.tail0000.ts.net.', 'OS': 'macOS', 'Online': self.online, 'KeyExpiry': '2027-04-30T19:45:37Z'}},
               'serve': self.served, 'version': {'upstream': '1.10.0'}}[args[0]]
        return SimpleNamespace(stdout=json.dumps(out))

    def look(self):
        out = self.app.the_tailnet()
        return out, {device['name']: device for device in out['devices']}

    def test_devices(self):
        out, devices = self.look()
        self.assertEqual((out['state'], out['version'], out['newer']), ('on', '1.2.3', '1.10.0'))
        # Only servers that are not on trial and not listed as sometimes on should always be there.
        self.assertEqual([name for name, device in devices.items() if device['always']], ['kitchen', 'stove'])
        self.assertEqual((devices['kitchen']['path'], devices['kitchen']['ms'], devices['oven']['path'], devices['oven']['via']), ('local', 8.0, 'relay', 'MIA'))
        self.assertNotIn('path', devices['stove'])
        self.assertNotIn('path', devices['grill'])
        self.assertEqual((devices['stove']['seen'], devices['mac']['expires'], devices['mac']['this']), (1796119200.0, 1809114337.0, True))

    def test_only_a_later_device_is_new(self):
        self.assertFalse(any(device['new'] for device in self.look()[1].values()))
        self.peer('phone', OS='iOS')
        self.assertEqual([name for name, device in self.look()[1].items() if device['new']], ['phone'])
        self.assertEqual([name for name, device in self.look()[1].items() if device['new']], ['phone'])
        self.assertEqual(self.asked.count('version'), 1)

    def test_off_says_so_and_remembers_nothing(self):
        for self.backend, self.online, state in [('Stopped', False, 'off'), ('NeedsLogin', False, 'signed out'), ('Running', False, 'unreachable')]:
            out = self.look()[0]
            self.assertEqual((out['state'], out['devices']), (state, []))
        self.assertFalse(self.app.TAILNET.exists())
        self.app.tailscale = lambda *args, **how: None
        with mock.patch.object(self.app.shutil, 'which', return_value='/usr/local/bin/tailscale'):
            self.assertEqual(self.app.the_tailnet()['state'], 'silent')

    def test_what_is_open_to_the_internet(self):
        web = lambda at, to: {at: {'Handlers': {'/': {'Proxy': to}}}}
        self.served = {'TCP': {'443': {'HTTPS': True}, '22': {'TCPForward': '127.0.0.1:22'}}, 'Web': web('mac.ts.net:443', 'http://127.0.0.1:3773'),
                       'Foreground': {'abc': {'Web': web('mac.ts.net:8443', 'http://127.0.0.1:3000'), 'AllowFunnel': {'mac.ts.net:8443': True}}}}
        self.assertEqual([(one['url'], one['public']) for one in self.look()[0]['serving']],
                         [('https://mac.ts.net', False), ('Port 22', False), ('https://mac.ts.net:8443', True)])

    def test_how_a_ping_got_there(self):
        mine = ['2601:db8:1:2::5']
        for via, want in [('10.0.0.4:41641', 'local'), ('[2601:db8:1:2::9]:41641', 'local'), ('[2601:db8:9:9::9]:41641', 'direct'),
                          ('8.8.8.8:41641', 'direct'), ('DERP(lax)', 'relay'), ('peer-relay(8.8.8.8:1:vni:2)', 'peer')]:
            self.assertEqual(self.app.route(via, mine)['path'], want, via)


class Moves(Base):
    def move(self, id, **said):
        self.app.MOVES.mkdir(exist_ok=True)
        (self.app.MOVES / f'{id}.json').write_text(json.dumps({'id': id, 'to': 'School/a', 'pid': os.getpid(), 'stage': 'copying', **said}))

    def test_direct_transfers_show_only_the_pantry_path(self):
        def read(args):
            return self.app.transfer('321', '01:05', 'rsync', args, '/Volumes/Library', 100)
        restore = read('rsync -a pantry:Pantry/Backups/Counter/Developer/hoop-lab/ /private/tmp/restore')
        self.assertEqual((restore['incoming'], restore['name'], restore['started']), (True, 'hoop-lab', 35))
        self.assertNotIn('/private', json.dumps(restore))
        send = read('rsync -a /Users/me/Documents/ /Volumes/Library/Term notes/')
        self.assertEqual((send['incoming'], send['name']), (False, 'Term notes'))
        self.assertIsNone(read('rsync -an /tmp/ pantry:Pantry/test/'))
        self.assertIsNone(read('rsync -a /tmp/ other:Pantry/test/'))

    def test_newer_completions_cannot_hide_a_long_transfer(self):
        self.move('00', to='long')
        for i in range(1, 9):
            self.move(str(i), to=str(i), stage='done', ended=time.time())
        with mock.patch.object(self.app, 'transfers', return_value=[]):
            self.assertEqual(self.app.moves()['moves'][0]['id'], '00')

    def test_cpu_sampling_skips_sleeping_hosts_and_keeps_partial_results(self):
        def remote(args, **options):
            self.assertNotIn('stove', args)
            if 'oven' in args:
                raise subprocess.TimeoutExpired(args, 8)
            return SimpleNamespace(returncode=0, stdout='[{"name":"python","cpu":2.5}]')
        with mock.patch.object(self.app, 'tailnet', return_value={'stove': False}), mock.patch.object(self.app.subprocess, 'run', side_effect=remote):
            rows = {m['host']: m for m in self.app.activity()['machines']}
        self.assertEqual((rows['stove']['state'], rows['oven']['state']), ('off', 'silent'))
        self.assertEqual(rows['grill']['apps'], [{'name': 'python', 'cpu': 2.5}])
        self.assertEqual(rows['pantry']['state'], 'on')

    def test_what_is_moving_and_what_ended(self):
        now = time.time()
        self.move('1', stage='failed', ended=now - 60)          # Tried again since, so it no longer matters.
        self.move('2', stage='done', ended=now - 30)
        self.move('3', to='School/b', stage='done', ended=now - 90000)      # More than a day ago.
        self.move('4', to='School/c')
        self.move('5', to='School/d', pid=999999999)            # Its process is gone.
        with mock.patch.object(self.app, 'transfers', return_value=[]):
            found = [(m['id'], m['stage']) for m in self.app.moves()['moves']]
        self.assertEqual(found, [('4', 'copying'), ('5', 'failed'), ('2', 'done')])


RESOURCES = [
    {'type': 'node', 'node': 'kitchen', 'status': 'online', 'cpu': .1, 'maxcpu': 16, 'mem': 5, 'maxmem': 32, 'uptime': 99},
    {'type': 'qemu', 'vmid': 101, 'name': 'oven', 'node': 'kitchen', 'status': 'stopped', 'maxcpu': 2, 'mem': 0, 'maxmem': 4, 'maxdisk': 40, 'template': 0},
    {'type': 'qemu', 'vmid': 100, 'name': 'stove', 'status': 'running', 'cpu': .3, 'maxcpu': 8, 'mem': 9, 'maxmem': 16, 'maxdisk': 200, 'uptime': 50},
    {'type': 'qemu', 'vmid': 900, 'name': 'ubuntu-base', 'status': 'stopped', 'template': 1},
    {'type': 'storage', 'storage': 'local-lvm', 'node': 'kitchen', 'disk': 10, 'maxdisk': 100},
    {'type': 'sdn', 'sdn': 'localnetwork'}]


class Kitchen(Base):
    def setUp(self):
        super().setUp()
        seen = self.seen = []
        settings = self.settings = {}
        now = time.time()
        tasks = [{'upid': 'a', 'type': 'vzdump', 'id': '100', 'starttime': now - 60},
                 {'upid': 'b', 'type': 'vzdump', 'id': '101', 'starttime': now - 900, 'endtime': now - 800, 'status': 'no space left'},
                 {'upid': 'c', 'type': 'qmstart', 'id': '100', 'starttime': now - 900, 'endtime': now - 899, 'status': 'OK'},
                 {'upid': 'd', 'type': 'vzdump', 'id': '', 'starttime': now - 2e5, 'endtime': now - 19e4, 'status': 'old'}]

        class Proxmox(BaseHTTPRequestHandler):
            def do_GET(self):
                seen.append((self.path, self.headers['Authorization']))
                good = self.headers['Authorization'] == f'PVEAPIToken=pass@pve!counter={TOKEN}'
                path = self.path.split('/api2/json/')[1]
                data = {'cluster/resources': RESOURCES, 'cluster/tasks': tasks,
                        'cluster/backup': [{'vmid': '100', 'schedule': 'sun 03:00', 'enabled': 1, 'storage': 'freezer', 'next-run': 900, 'prune-backups': {'keep-weekly': '4', 'keep-daily': '7'}},
                                           {'vmid': '101', 'schedule': '02:00', 'enabled': 1, 'next-run': 500, 'prune-backups': 'keep-weekly=4,keep-last=0'}],
                        'nodes/kitchen/status': {'cpuinfo': {'model': 'A Ryzen'}, 'pveversion': 'pve-manager/9.3.1/abc'},
                        'nodes/kitchen/disks/list': [{'devpath': '/dev/nvme0n1', 'model': 'Fast_One', 'size': 1000, 'health': 'PASSED', 'wearout': 97, 'type': 'nvme'},
                                                     {'devpath': '/dev/sda', 'model': 'Old', 'size': 2000, 'health': 'FAILED', 'wearout': 'N/A', 'type': 'hdd', 'transport': 'usb'}],
                        'nodes/kitchen/tasks?limit=80': [{'upid': 'x', 'type': 'vncshell', 'id': '', 'starttime': now, 'endtime': now, 'status': 'OK'},
                                                         {'upid': 'y', 'type': 'qmcreate', 'id': '100', 'starttime': now - 50, 'endtime': now - 40, 'status': 'OK'}],
                        'nodes/kitchen/qemu/101/config': settings}.get(path, [{'type': 'vzdump', 'id': '101', 'starttime': now - 5e5, 'endtime': now - 4e5, 'status': 'OK'}])
                body = json.dumps({'data': data}).encode()
                self.send_response(200 if good else 401)
                self.end_headers()
                self.wfile.write(body if good else b'')

            def log_message(self, *_):
                pass

        pem = self.home / 'pve.pem'
        subprocess.run(['openssl', 'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-subj', '/CN=kitchen', '-days', '1',
                        '-keyout', pem, '-out', self.home / 'cert.pem'], check=True, capture_output=True)
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(self.home / 'cert.pem', pem)
        self.server = HTTPServer(('127.0.0.1', 0), Proxmox)
        self.server.handle_error = lambda *_: None
        self.server.socket = context.wrap_socket(self.server.socket, server_side=True)
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)
        self.port = self.server.server_port
        self.app.tailnet = lambda: {}

    def known(self, token=TOKEN, mark=None):
        line, real = self.app.certificate('127.0.0.1', self.port)
        line.close()
        self.app.KITCHEN.write_text(json.dumps({'host': '127.0.0.1', 'port': self.port, 'user': 'pass@pve!counter', 'certificate': mark or real}))
        self.app.secret = lambda: token

    def test_not_set_up(self):
        self.assertEqual(self.app.the_kitchen(), {'state': 'unset'})

    def test_vms(self):
        self.known()
        out = self.app.the_kitchen()
        self.assertEqual(out['state'], 'on')
        self.assertEqual([(g['name'], g['state'], g['memory']) for g in out['guests']], [('stove', 'running', [9, 16]), ('oven', 'stopped', [0, 4])])
        self.assertEqual([(t['name'], t['state']) for t in out['tasks']], [('Backup of oven', 'failed'), ('Backup of stove', 'running')])     # Trouble first.
        self.assertEqual(out['stores'], [{'name': 'local-lvm', 'disk': [10, 100]}])
        # Oven's only good backup is older than the cluster's short list, and the node's history still has it.
        self.assertEqual([(g['backup'] is not None, g['allowed']) for g in out['guests']], [(False, 8 * 86400), (True, 2 * 86400)])
        self.assertEqual([(job['of'], job['keeps'], job['to']) for job in out['schedules']], [('oven', '4 weekly', ''), ('stove', '7 daily, 4 weekly', 'freezer')])     # Next first.
        self.assertEqual((out['cpu'], out['version']), ('A Ryzen', '9.3.1'))
        self.assertEqual([(disk['model'], disk['kind'], disk['health'], disk['life']) for disk in out['disks']], [('Fast One', 'NVME', 'PASSED', 97), ('Old', 'USB', 'FAILED', None)])
        self.assertEqual([(task['name'], task['state'], task['took']) for task in out['history']], [('Create stove', 'ok', 10)])       # A console that was opened is not news.

    def test_a_vm_that_does_not_start_by_itself_is_off_on_purpose(self):
        self.known()
        for onboot, meant in (({}, True), ({'onboot': 0}, True), ({'onboot': 1}, False), ({'onboot': 'odd'}, False)):
            self.settings.clear()
            self.settings.update(onboot)
            stove, oven = self.app.the_kitchen()['guests']
            self.assertEqual((stove.get('parked'), oven['parked']), (None, meant))

    def test_token_is_never_sent_to_a_stranger(self):
        self.known(mark='0' * 64)
        out = self.app.the_kitchen()
        self.assertEqual(out['state'], 'silent')
        self.assertIn('different certificate', out['note'])
        self.assertEqual(self.seen, [])

    def test_refused_token(self):
        self.known(token='wrong')
        self.assertIn('refused the token', self.app.the_kitchen()['note'])

    def test_unreachable(self):
        self.known()
        about = json.loads(self.app.KITCHEN.read_text())
        self.app.KITCHEN.write_text(json.dumps({**about, 'port': 1}))
        self.assertEqual({**self.app.the_kitchen(), 'link': ''}, {'state': 'silent', 'note': 'It did not answer', 'link': ''})
        self.app.tailnet = lambda: {'127': False}
        self.assertEqual(self.app.the_kitchen()['state'], 'off')

    def test_how_old_a_backup_may_get(self):
        for schedule, days in (('02:00', 2), ('sun 03:00', 8), ('mon..fri 02:00', 4), ('sat,sun 01:00', 7)):
            self.assertEqual(self.app.allowed([{'vmid': '100,101', 'schedule': schedule}], '101'), days * 86400, schedule)
        self.assertIsNone(self.app.allowed([{'vmid': '100', 'schedule': '02:00', 'enabled': 0}], '100'))

    def test_mac_backup(self):
        self.app.BACKUP, self.app.BACKUP_DAILY = self.home / 'backup.json', self.home / 'daily.plist'
        self.assertIsNone(self.app.backed_up())                     # Off, so nothing to warn about.
        self.app.BACKUP_DAILY.write_text('')
        self.assertIsNone(self.app.backed_up()['at'])
        self.app.BACKUP.write_text(json.dumps({'at': 500, 'error': 'pantry did not answer'}))
        said = self.app.backed_up()
        self.assertEqual((said['at'], said['error']), (500, 'pantry did not answer'))

    def test_offsite_copy(self):
        def answer(code, out):
            return mock.patch.object(self.app.subprocess, 'run', return_value=SimpleNamespace(returncode=code, stdout=out))
        with answer(255, ''):
            self.assertEqual(self.app.offsite('pantry', now=1000), {'checked': False, 'at': None})
        with answer(0, '500\n') as asked:
            self.assertEqual(self.app.offsite('pantry', now=1500), {'checked': False, 'at': None})      # Too soon to ask again.
            asked.assert_not_called()
            self.assertEqual(self.app.offsite('pantry', now=2000), {'checked': True, 'at': 500})
        with answer(255, ''):
            self.assertEqual(self.app.offsite('pantry', now=9000), {'checked': True, 'at': 500})        # It keeps what it last heard.
        with answer(0, ''):
            self.assertEqual(self.app.offsite('pantry', now=18000), {'checked': True, 'at': None})

    def test_connect_saves_the_token_out_of_sight(self):
        real, saved = subprocess.run, []
        def fake(args, **how):
            if args[0] != 'security':
                return real(args, **how)
            saved.append((args, how.get('input')))
            return SimpleNamespace(returncode=0, stdout='')
        with mock.patch('builtins.input', side_effect=[f'https://127.0.0.1:{self.port}/', 'y']), \
             mock.patch.object(self.app.getpass, 'getpass', return_value=TOKEN), mock.patch.object(self.app.subprocess, 'run', fake):
            code, text = self.main('kitchen')
        self.assertEqual(code, 0, text)
        self.assertIn('2 VMs: stove, oven', text)
        [(args, typed)] = saved
        self.assertNotIn(TOKEN, ' '.join(args))
        self.assertIn(TOKEN, typed)
        self.assertNotIn(TOKEN, self.app.KITCHEN.read_text())

    def test_connect_stops_at_a_wrong_fingerprint(self):
        with mock.patch('builtins.input', side_effect=[f'127.0.0.1:{self.port}', 'n']):
            self.assertEqual(self.main('kitchen')[0], 1)
        self.assertFalse(self.app.KITCHEN.exists())


class Here(Base):
    def test_battery(self):
        for text, want in [
                ("Now drawing from 'AC Power'\n -InternalBattery-0 (id=1)\t100%; charged; 0:00 remaining present: true", (100, True, None)),
                ("Now drawing from 'Battery Power'\n -InternalBattery-0 (id=1)\t64%; discharging; 5:12 remaining present: true", (64, False, '5:12')),
                ("Now drawing from 'Battery Power'\n -InternalBattery-0 (id=1)\t64%; discharging; (no estimate) present: true", (64, False, None)),
                ("Now drawing from 'AC Power'\n", None)]:
            with mock.patch.object(self.app.subprocess, 'run', return_value=SimpleNamespace(stdout=text)):
                got = self.app.battery()
            self.assertEqual(got and (got['percent'], got['plugged'], got['left']), want)

    def test_last_good_backup(self):
        tasks = [{'type': 'vzdump', 'id': '100', 'endtime': 5, 'status': 'OK'}, {'type': 'vzdump', 'id': '100', 'endtime': 9, 'status': 'no space'},
                 {'type': 'qmstart', 'id': '100', 'starttime': 7, 'endtime': 8, 'status': 'OK'}, {'type': 'vzdump', 'id': '', 'endtime': 7, 'status': 'OK'}, {'type': 'vzdump', 'id': '100', 'starttime': 9}]
        self.assertEqual((self.app.backup(tasks, '100'), self.app.backup(tasks, '102')), (5, None))
        self.assertEqual(self.app.latest(tasks, [{'vmid': 100, 'name': 'stove'}]), {'name': 'Start stove', 'at': 8, 'took': 1})
        self.assertIsNone(self.app.latest([], []))

    def test_memory_in_use(self):
        said = 'Mach Virtual Memory Statistics: (page size of 16384 bytes)\nPages wired down: 3.\nPages purgeable: 1.\nAnonymous pages: 10.\nPages occupied by compressor: 2.\n'
        with mock.patch.object(self.app.subprocess, 'run', return_value=SimpleNamespace(stdout=said)):
            self.assertEqual(self.app.ram()[0], 14 * 16384)
        with mock.patch.object(self.app.subprocess, 'run', return_value=SimpleNamespace(stdout='')):
            self.assertIsNone(self.app.ram())

    def test_unsaved_leaves_out_what_is_safe(self):
        items = [{'path': '~/Developer/a', 'safe': True, 'state': 'on GitHub', 'used': 3},
                 {'path': '~/Developer/b', 'safe': False, 'state': '1 uncommitted file', 'used': 1},
                 {'path': '~/Developer/c', 'safe': False, 'state': 'only here', 'used': 2},
                 {'path': '~/Developer/d', 'safe': False, 'state': '2 uncommitted files, 1 unpushed commit', 'used': 1}]
        self.app.tailnet = lambda: {}
        there = {'checked': 2, 'items': [{'path': '~/Code/e', 'safe': False, 'state': '3 uncommitted files', 'used': 1}]}
        with mock.patch.object(self.app.subprocess, 'run', return_value=SimpleNamespace(returncode=0, stdout=json.dumps({'items': items}))), \
                mock.patch.object(self.app, 'over_there', return_value=there):
            out = self.app.unsaved()
        self.assertEqual(([(item['name'], item['machine']) for item in out['items']], out['checked'], out['unchecked']),
                         ([('c', None), ('d', None), ('b', None), ('e', 'oven')], 6, []))
        # A machine that cannot be asked is named, so its silence is not taken for good news.
        self.app.tailnet = lambda: {'oven': False}
        with mock.patch.object(self.app.subprocess, 'run', return_value=SimpleNamespace(returncode=0, stdout=json.dumps({'items': items}))):
            out = self.app.unsaved()
        self.assertEqual((out['checked'], out['unchecked']), (4, ['Oven is offline']))

    def test_history(self):
        for at in (1000, 9000, 9005, 9020):
            with mock.patch.object(self.app.time, 'time', return_value=at):
                self.app.remember('grill', .51234, None, 118)
        with open(self.app.past() / 'grill.jsonl', 'a') as file:
            file.write('[90\n')
        self.assertEqual(self.app.history(9030), {'grill': [[9000, .512, None, 118], [9020, .512, None, 118]], 'counter': []})

    def test_history_does_not_grow_for_ever(self):
        self.app.past().mkdir()
        file = self.app.past() / 'grill.jsonl'
        file.write_text('[1, 0.5, 40, 20.0]\n' * 30000)
        self.app.remember('grill', 1)
        self.assertEqual(len(file.read_text().splitlines()), 3000)
        self.app.grill.JOBS = Path('/dev/null/jobs')
        self.app.remember('grill', 1)

    def test_agents(self):
        self.app.T3 = self.home / 'none.sqlite'
        self.assertEqual(self.app.agents(), {'working': None, 'unread': [], 'recent': []})
        self.app.T3 = self.home / 't3.sqlite'
        now = time.time()
        when = lambda ago: self.app.datetime.fromtimestamp(now - ago, self.app.timezone.utc).isoformat().replace('+00:00', 'Z')
        with self.app.contextlib.closing(sqlite3.connect(self.app.T3)) as book:
            book.executescript(TABLES + '''
                INSERT INTO orchestration_v2_projection_runtime_requests VALUES ('asks', 'resolved', 'r1'), ('asks', 'pending', 'r2'), ('asks', 'resolved', 'r3'), ('works', 'resolved', 'r4')''')
            for id, status, seen, by in [('works', 'running', 5, 'user'), ('asks', 'running', 5, 'user'), ('unread', 'completed', 90, 'user'),
                                         ('read', 'completed', 5, 'user'), ('helper', 'completed', 900, 'agent'), ('stopped', 'interrupted', 900, 'user'), ('broke', 'failed', 5, 'user')]:
                book.execute('INSERT INTO orchestration_v2_projection_threads VALUES (?, "p", ?, ?, NULL, NULL, ?)',
                             (id, id.title(), when(1), json.dumps({'createdBy': by, 'lastVisitedAt': when(seen), 'modelSelection': {'model': 'gpt-6.2-sol'},
                                                                         **({'group': {'id': 'g', 'name': 'CookOS', 'icon': {'kind': 'lucide', 'name': 'chef-hat', 'color': 'orange'}}} if id == 'works' else {})})))
                book.execute('INSERT INTO orchestration_v2_projection_runs VALUES (?, ?, 1, "completed", ?, ?, "{}")', (id + '1', id, when(800), when(700)))
                book.execute('INSERT INTO orchestration_v2_projection_runs VALUES (?, ?, 2, ?, ?, ?, ?)', (id + '2', id, status, when(60), None if status == 'running' else when(30),
                             json.dumps({'modelSelection': {'model': 'claude-opus-5-6'}})))
            for thread, ordinal, kind, about in [('works', 1, 'assistant_message', {'text': 'The **graph** is fixed. Next is the rest.\nMore'}), ('works', 2, 'command_execution', {}),
                                                 ('broke', 1, 'error', {'failure': {'message': 'Out of credit.'}}),
                                                 ('read', 1, 'assistant_message', {'text': 'Done.\n\n**Needs you:**\n- Restart the Mac once.\n- Sign in again too.'}),
                                                 ('asks', 1, 'user_input_request', {'requestId': 'r1', 'questions': [{'question': 'An old one?'}]}),
                                                 ('asks', 2, 'user_input_request', {'requestId': 'r2', 'questions': [{'question': 'Which one? Both work.'}]}),
                                                 ('asks', 3, 'user_input_request', {'requestId': 'r3', 'questions': [{'question': 'A newer one?'}]})]:
                book.execute('INSERT INTO orchestration_v2_projection_turn_items VALUES (?, ?, ?, ?, ?, ?, "completed")', (thread, thread + '2', ordinal, kind, when(3), json.dumps(about)))
            book.commit()
        said = self.app.agents()
        self.assertEqual([(row['state'], row['said'], row['question']) for row in said['working']], [('asks', '', 'Which one? Both work.'), ('running', 'The graph is fixed. Next is the rest. More', '')])
        self.assertEqual((said['working'][1]['act'], said['working'][1]['whole'][:9]), ('Ran a command', 'The **gra'))
        self.assertEqual([(row['id'], row['why']) for row in said['recent'] if row['failed']], [('broke', 'Out of credit.')])
        self.assertAlmostEqual(said['working'][1]['moved'], now - 3, delta=1)
        group = {'name': 'CookOS', 'icon': 'chef-hat', 'color': 'orange'}
        self.assertEqual(self.app.senders({'works', 'read', 'gone'}), {'works': {'by': 'Works', 'maker': 'openai', 'group': group}, 'read': {'by': 'Read', 'maker': 'openai', 'group': None}})
        self.assertEqual([(row['maker'], row['group']) for row in said['working']], [('claude', None), ('claude', group)])     # The model of its newest run.
        self.assertEqual({(row['maker'], row['group']) for row in said['owed']}, {('claude', None)})
        self.assertEqual([(row['id'], row['asks'], row['project'], row['model']) for row in said['working']],
                         [('asks', True, 'CookOS', 'Opus 5.6'), ('works', False, 'CookOS', 'Opus 5.6')])
        self.assertAlmostEqual(said['working'][1]['at'], now - 60, delta=1)
        self.assertEqual([row['id'] for row in said['unread']], ['unread'])
        self.assertEqual({row['id']: row['end'] for row in said['recent']}, {'unread': '', 'read': '', 'broke': '', 'stopped': 'interrupted'})

        # A run that ended is not done while its thread waits on something. A server left running does not count.
        def pend(thread, *tasks):
            with self.app.contextlib.closing(sqlite3.connect(self.app.T3)) as book:
                book.execute("UPDATE orchestration_v2_projection_threads SET payload_json = json_set(payload_json, '$.activeProviderThreadId', ?) WHERE thread_id = ?", (f'p-{thread}', thread))
                book.execute('DELETE FROM orchestration_v2_projection_provider_threads WHERE thread_id = ?', (thread,))
                book.execute('INSERT INTO orchestration_v2_projection_provider_threads VALUES (?, ?, ?)', (f'p-{thread}', thread, json.dumps({'pendingBackgroundTasks': tasks})))
                book.commit()
        pend('unread', {'kind': 'command', 'description': 'A dev server'})
        self.assertEqual([row['id'] for row in self.app.agents()['unread']], ['unread'])
        pend('unread', {'kind': 'command', 'description': 'Render the whole film', 'awaited': True})
        said = self.app.agents()
        self.assertEqual([(row['id'], row['state']) for row in said['working']], [('asks', 'asks'), ('works', 'running'), ('unread', 'waiting')])
        self.assertEqual((said['working'][2]['on'], said['unread'], [row['id'] for row in said['recent']].count('unread')), ('Render the whole film', [], 0))
        pend('unread', {'kind': 'command', 'description': 'Sign in', 'needsUserAction': True})
        self.assertEqual([(row['state'], row['question']) for row in self.app.agents()['working'] if row['id'] == 'unread'], [('asks', 'It waits for you: Sign in')])
        pend('read', {'kind': 'command', 'description': 'Copy the film', 'awaited': True, 'needsUserAction': True})
        self.assertEqual([(row['state'], row['question']) for row in self.app.agents()['working'] if row['id'] == 'read'], [('asks', 'It waits for you: Restart the Mac once.; Sign in again too.')])
        pend('read')
        pend('unread')
        self.assertEqual([row['id'] for row in self.app.agents()['unread']], ['unread'])

        # What is left stays when the thread gets old, when its agent goes on and when the user writes there, until the thread is archived.
        left = lambda: [(row['text'], row['title'], row['answered']) for row in self.app.agents()['owed']]
        both = [('Restart the Mac once.', 'Read', False), ('Sign in again too.', 'Read', False)]
        self.assertEqual(sorted(left()), both)
        ids = {row['id'] for row in self.app.agents()['owed']}
        def tell(*what):
            with self.app.contextlib.closing(sqlite3.connect(self.app.T3)) as book:
                book.execute(*what)
                book.commit()
        tell('UPDATE orchestration_v2_projection_threads SET updated_at = ? WHERE thread_id = "read"', (when(9 * 86400),))
        self.assertEqual((sorted(left()), {row['id'] for row in self.app.agents()['owed']}), (both, ids))
        tell('INSERT INTO orchestration_v2_projection_runs VALUES ("read3", "read", 3, "running", ?, NULL, "{}")', (when(2),))
        self.assertEqual(sorted(left()), both)
        tell('INSERT INTO orchestration_v2_projection_turn_items VALUES ("read", "read3", 9, "user_message", ?, ?, "completed")', (when(2), json.dumps({'text': 'Did that.'})))
        self.assertEqual([row[2] for row in left()], [True, True])
        tell('UPDATE orchestration_v2_projection_threads SET archived_at = ? WHERE thread_id = "read"', (when(1),))
        self.assertEqual(left(), [])

    def test_what_an_agent_left_for_you(self):
        for text, want in [('Merged.\n\n## Needs you\n\n- **a #3:** run a test build.\n  In Xcode.\n- play the arena.\n\nDone.\n- Not this.', ['A #3: run a test build.', 'Play the arena.']),
                           ('All good.\n\n**Needs you:** approve PR #7.', ['Approve PR #7.']), ('Needs you:\n1. Merge it.\n2. Publish it.', ['Merge it.', 'Publish it.']),
                           ('**Needs you**\n\nRestart the Mac,\nthen sign in.\n\nMore.', ['Restart the Mac, then sign in.']), ('Needs you: nothing.', []), ('Needs you: None', []),
                           ('## Needs you\n\n## Done\n\nAll of it.', []), ('```\nNeeds you: not this\n```', []),
                           # Remarks, all of them once taken for requests.
                           ('| Needs you | Scarlet |', []), ('Right now you have to remember a lot.', []), ('It waits for your approval.', []), ('A move that fails shows under Needs you.', [])]:
            self.assertEqual(self.app.threads.handed(text), want, text)

    def test_what_an_agent_does(self):
        for kind, about, want in [('file_change', {'fileName': '/a/b/cook-pass'}, 'Edited cook-pass'), ('dynamic_tool', {'toolName': 'Read', 'title': 'Read /a/b.swift'}, 'Read b.swift'),
                                  ('command_execution', {'input': 'cd ~/x; S=/y/z\nswiftc -O a.swift', 'status': 'running'}, 'Runs swiftc -O a.swift'),
                                  ('command_execution', {'input': "cd /x && python3 - <<'E'\nprint(1)"}, 'Ran python3'), ('dynamic_tool', {'toolName': 'mcp__t3-code__task_status'}, 'Used task status'),
                                  ('subagent', {'title': 'Review it'}, 'Asked a helper: Review it')]:
            self.assertEqual(self.app.threads.action(kind, about), want)

    def test_model_names(self):
        for name, said in [('gpt-6.3-astra', 'GPT 6.3 Astra'), ('claude-opus-5-6', 'Opus 5.6'), ('opencode-go/glm-5.3', 'GLM 5.3'), ('gemini-4-neon', 'Gemini 4 Neon'), (None, '')]:
            self.assertEqual(self.app.threads.model(name), said)

    def test_whose_model(self):
        for name, whose in [('claude-opus-5-6', 'claude'), ('gpt-6.3-astra', 'openai'), ('gemini-4-neon', 'gemini'), ('opencode-go/deepseek-v4.1-flash', 'deepseek'), ('opencode/big-pickle', ''), (None, '')]:
            self.assertEqual(self.app.maker(name), whose)
        for kept in (None, 'no', '[]', '{}', '{"name": ""}'):
            self.assertIsNone(self.app.group(kept), kept)
        self.assertEqual(self.app.group('{"name": "Mine", "icon": null}'), {'name': 'Mine', 'icon': '', 'color': ''})

    def test_newest_commits(self):
        def log(project, *lines):
            path = self.home / 'Developer' / project / '.git/logs/HEAD'
            path.parent.mkdir(parents=True)
            path.write_text(''.join(f'0 1 A B <a@b.c> {at} -0500\t{what}\n' for at, what in lines))
        self.assertEqual(self.app.commits(self.home), [])
        log('old', (100, 'commit: First'))
        log('new', (150, 'commit: Fix it: now'), (200, 'commit (amend): Fix it: now'), (300, 'checkout: moving from a to b'))
        said = self.app.commits(self.home)
        self.assertEqual([(one['at'], one['title'], one['repo']) for one in said], [(200, 'Fix it: now', 'new'), (100, 'First', 'old')])     # Amended is one commit.
        log('old/.git/worktrees/t3-1', (400, 'commit: From a worktree'))      # Agents work in these.
        path = self.home / 'Developer/old/.git/worktrees/t3-1'
        (path / '.git/logs').rename(path / 'logs')
        said = self.app.commits(self.home, most=1)
        self.assertEqual([(one['title'], one['repo'], one['path']) for one in said], [('From a worktree', 'old', str(self.home / 'Developer/old'))])

    def test_processes_of_one_app_are_added_up(self):
        said = ('  10  50.0  1000 /Applications/Zen.app/Contents/MacOS/zen\n'
                '  11  25.0  2000 /Applications/Zen.app/Contents/MacOS/plugin-container.app/Contents/MacOS/plugin-container\n'
                '  12 150.0   500 /usr/bin/a tool with spaces\n'
                '  13   1.0     1 ps\n')
        with mock.patch.object(self.app.subprocess, 'run', return_value=SimpleNamespace(stdout=said)):
            out = self.app.processes()
        self.assertEqual([(row['name'], row['cpu'], row['count']) for row in out['cpu']], [('a tool with spaces', 1.5, 1), ('Zen', .75, 2)])
        self.assertEqual(out['memory'][0]['memory'], 3000 * 1024)

    def test_what_fills_the_disk(self):
        self.app.SPACE = self.home / 'space.json'
        found = {self.home / 'Developer': 3e9, self.home / '.t3/worktrees': 9e9, self.home / '.bun': 1e6, Path('/Applications'): 5e9}
        with mock.patch.object(self.app, 'measure', return_value=found) as measure:
            out = self.app.space(1000, self.home)
            self.assertEqual(self.app.space(1200, self.home), out)          # Counting is slow, so not twice in half an hour.
            self.app.space(4000, self.home)
        self.assertEqual(measure.call_count, 2)
        self.assertEqual([item['path'] for item in out['items']], ['~/.t3/worktrees', '/Applications', '~/Developer'])

    def test_folders_are_measured_without_looking_where_macos_guards(self):
        for name in ('Developer/a', '.t3/worktrees', 'Documents'):
            (self.home / name).mkdir(parents=True)
        (self.home / '.t3/worktrees/big').write_bytes(b'x' * 100_000)
        found = self.app.measure(self.home)
        self.assertIn(self.home / 'Developer', found)
        self.assertGreater(found[self.home / '.t3/worktrees'], 50_000)
        self.assertNotIn(self.home / 'Documents', found)

    def test_pull_requests(self):
        def pull(number, merged=None, draft=False, checks=None, review=None, merges='MERGEABLE', state='CLEAN'):
            return {'repository': {'name': 'x'}, 'title': 't', 'number': number, 'url': 'u', 'isDraft': draft, 'mergedAt': merged, 'mergeable': merges, 'mergeStateStatus': state, 'reviewDecision': review,
                    'commits': {'nodes': [{'commit': {'statusCheckRollup': checks and {'state': checks}}}]}}
        open = [pull(1), pull(2, checks='FAILURE'), pull(3, checks='SUCCESS'), pull(4, review='CHANGES_REQUESTED', checks='SUCCESS'), pull(5, merges='CONFLICTING'),
                pull(6, draft=True, checks='SUCCESS'), pull(7, checks='PENDING', review='APPROVED', state='UNSTABLE'), pull(8, review='APPROVED'),
                pull(9, checks='SUCCESS', review='REVIEW_REQUIRED', state='BLOCKED'), pull(10, checks='SUCCESS', state='BEHIND')]
        said = {'data': {'open': {'issueCount': 40, 'nodes': open}, 'merged': {'nodes': [pull(20, '2026-12-23T10:00:00Z'), pull(21, '2026-12-22T10:00:00Z')]}}}
        self.app.USAGE_DASH = 'http://127.0.0.1:1'
        with mock.patch.object(self.app.subprocess, 'run', return_value=SimpleNamespace(returncode=0, stdout=json.dumps(said))):
            out = self.app.sous()
        self.assertEqual((out['open'], [row['number'] for row in out['done']], out['pulls'][0]['closed']), (40, [20, 21], 0))
        self.assertEqual([(row['number'], row['needs']) for row in out['pulls'] if row['needs']], [(2, 'Checks failed'), (4, 'Changes requested'), (5, 'Has conflicts')])
        self.assertEqual([row['number'] for row in out['pulls'] if row['can']], [1, 3, 8])
        for row in out['pulls'] + out['done']:
            self.assertEqual(row['can'], not row['blocked'])
        for opts in [dict(checks='PENDING'), dict(review='REVIEW_REQUIRED'), dict(state='UNKNOWN'), dict(merged='2026-12-23T10:00:00Z')]:
            self.assertFalse(self.app.pull(pull(11, **opts))['can'])
        self.assertEqual([row['number'] for row in out['pulls'] if row['ready']], [3, 8])       # Not one that waits for a check or a review.
        self.assertEqual([row['state'] for row in out['pulls']][6:], ['Approved, checks running, no conflicts', 'Approved, no checks, no conflicts',
                                                                      'Needs a review, checks passed, GitHub blocks the merge', 'No review, checks passed, behind its base branch'])

    def test_claude_limits_are_what_claude_code_was_told(self):
        now = self.app.moment('2026-12-23T17:46:00Z')
        kept = {'fetchedAtMs': (now - 60) * 1000, 'utilization': {'limits': [
            {'kind': 'session', 'group': 'session', 'percent': 35, 'percent_precise': 34.1, 'resets_at': '2026-12-23T22:00:00+00:00', 'scope': None},
            {'kind': 'weekly_all', 'group': 'weekly', 'percent': 81, 'resets_at': '2026-12-24T18:00:00+00:00', 'scope': None},
            {'kind': 'weekly_scoped', 'group': 'weekly', 'percent': 5, 'resets_at': None, 'scope': {'model': {'display_name': 'Fable'}}}]}}
        self.app.CLAUDE.write_text(json.dumps({'cachedUsageUtilization': kept, 'oauthAccount': 'x'}))
        self.assertEqual([(row['window'], row['percent'], row['exact']) for row in self.app.claude(now)], [('5-hour', 34.1, True), ('Weekly', 81, True), ('Weekly Fable', 5, True)])
        later = self.app.claude(now + 5 * 3600)
        self.assertEqual([(row['percent'], row['exact']) for row in later], [(None, False), (81, False), (5, False)])      # The first has started again.
        self.app.CLAUDE.write_text('{}')
        self.assertEqual([row['percent'] for row in self.app.claude(now)], [None])

    def test_pull_refresh_does_not_wait_for_usage_dashboard(self):
        data = {'open': {'nodes': [], 'issueCount': 0}, 'merged': {'nodes': []}}
        reply = SimpleNamespace(returncode=0, stdout=json.dumps({'data': data}))
        with mock.patch.object(self.app, 'ai_limits', side_effect=AssertionError), mock.patch.object(self.app.subprocess, 'run', return_value=reply), redirect_stdout(io.StringIO()) as output:
            self.app.main(['--json', 'pulls'])
        self.assertEqual(json.loads(output.getvalue()), {'open': 0, 'pulls': [], 'done': []})

    def test_sous_without_its_helpers(self):
        self.app.USAGE_DASH = 'http://127.0.0.1:1'
        with mock.patch.object(self.app.subprocess, 'run', side_effect=FileNotFoundError):
            out = self.app.sous()
        self.assertEqual(([row['percent'] for row in out['limits']], out['pulls'], out['done']), ([None], None, None))
        self.assertIn('is not running', out['why'])
        with mock.patch.object(self.app.subprocess, 'run', side_effect=FileNotFoundError), mock.patch.object(self.app.urllib.request, 'urlopen', side_effect=TimeoutError):
            self.assertIn('did not answer', self.app.sous()['why'])


class Threads(Base):
    """The reader that also runs on the other machines, and how its answer gets here."""
    def make(self, path, now, *threads, turns=()):
        """Each thread is (id, status of its only run, what it said last, more about the thread)."""
        path.parent.mkdir(parents=True, exist_ok=True)
        with self.app.contextlib.closing(sqlite3.connect(path)) as book:
            book.executescript(TABLES)
            for id, status, text, more in threads:
                book.execute('INSERT INTO orchestration_v2_projection_threads VALUES (?, "p", ?, ?, ?, ?, ?)',
                             (id, id.title(), iso(now), iso(now) if more.get('archived') else None, iso(now) if more.get('deleted') else None,
                              json.dumps({'createdBy': 'user', 'modelSelection': {'model': 'claude-sonnet-5-6'}})))
                if status:
                    book.execute('INSERT INTO orchestration_v2_projection_runs VALUES (?, ?, 1, ?, ?, ?, "{}")',
                                 (id + '1', id, status, iso(now - 60), iso(now - 30) if status in self.app.threads.OVER else None))
                if text:
                    book.execute('INSERT INTO orchestration_v2_projection_turn_items VALUES (?, ?, 1, "assistant_message", ?, ?, "completed")',
                                 (id, id + '1', iso(now - 30), json.dumps({'text': text})))
            for thread, status, start, end, about in turns:
                book.execute('INSERT INTO orchestration_v2_projection_provider_turns VALUES (?, ?, ?, ?, ?)',
                             (thread, status, iso(start), None if end is None else iso(end), json.dumps(about)))
            book.commit()

    def over_ssh(self, there):
        """ssh, with another Python here as the other machine. -S: it has only the standard library there too."""
        run, self.sent = subprocess.run, []

        def ssh(command, input, **more):
            self.sent.append(command)
            return run([sys.executable, '-S', '-'], input=input, env={**os.environ, 'HOME': str(there)}, capture_output=True, text=True)
        self.app.tailnet = lambda: {}
        return mock.patch.object(self.app.subprocess, 'run', side_effect=ssh)

    def test_another_machine(self):
        now, there = time.time(), self.home / 'oven'
        self.make(there / '.t3/userdata/statev2.sqlite', now, ('done', 'completed', 'Needs you: restart the Mac once.', {}), ('busy', 'running', '', {}))
        self.app.LEFT.write_text('{"mine": {"thread": "x", "text": "Still here.", "at": 1}}')
        with self.over_ssh(there):
            out = self.app.elsewhere('oven')
        self.assertEqual(self.sent[0][-2:], ['oven', 'python3 -'])
        self.assertEqual((out['state'], [row['id'] for row in out['agents']['working']], [row['id'] for row in out['agents']['recent']]), ('on', ['oven:busy'], ['oven:done']))
        self.assertEqual([(row['thread'], row['machine']) for row in out['agents']['owed']], [('oven:done', 'oven')])
        self.assertEqual({(row['id'], row['machine']) for row in out['every']}, {('oven:done', 'oven'), ('oven:busy', 'oven')})
        # What it left is kept by itself, so a look at this Mac cannot drop it, and the other way round.
        kept = json.loads((self.home / 'left-oven.json').read_text())
        self.assertEqual([item['thread'] for item in kept.values()], ['done'])
        self.assertIn('mine', self.app.LEFT.read_text())
        self.app.T3 = self.home / 'mac.sqlite'
        self.make(self.app.T3, now)
        self.app.agents()
        self.assertEqual(json.loads((self.home / 'left-oven.json').read_text()), kept)

    def test_a_machine_that_does_not_answer(self):
        with self.over_ssh(self.home / 'empty'):
            self.assertEqual(self.app.elsewhere('oven'), {'state': 'silent', 'note': 'T3 Code is not there, or keeps its threads another way'})
        refused = SimpleNamespace(returncode=255, stdout='', stderr='ssh: connect to host oven port 22: Connection refused\n')
        with mock.patch.object(self.app.subprocess, 'run', return_value=refused):
            self.assertEqual(self.app.elsewhere('oven'), {'state': 'silent', 'note': 'ssh: connect to host oven port 22: Connection refused'})
        with mock.patch.object(self.app.subprocess, 'run', side_effect=subprocess.TimeoutExpired('ssh', 30)):
            self.assertEqual(self.app.elsewhere('oven')['note'], 'It took too long to answer')
        with mock.patch.object(self.app.subprocess, 'run', return_value=SimpleNamespace(returncode=0, stdout='hello', stderr='')):
            self.assertEqual(self.app.elsewhere('oven')['state'], 'silent')
        self.app.tailnet = lambda: {'oven': False}
        with mock.patch.object(self.app.subprocess, 'run', side_effect=AssertionError):
            self.assertEqual(self.app.elsewhere('oven'), {'state': 'off'})

    def ticket(self, home, id, **more):
        jobs = home / '.local/state/cookos/jobs'
        jobs.mkdir(parents=True, exist_ok=True)
        about = {'id': id, 'name': 'film test', 'folder': str(home), 'there': r'%USERPROFILE%\jobs\film-abc123', 'command': ['python', 'x.py'],
                 'pid': 1, 'started': time.time() - 20, 'ran': time.time() - 15, 'ended': time.time() - 5, 'stage': 'done', 'thread': 'done', **more}
        (jobs / f'{id}.json').write_text(json.dumps(about))
        (jobs / f'{id}.log').write_text('one\ntwo\n')
        return jobs

    def test_another_machines_jobs(self):
        there, id = self.home / 'oven', '20261223-010203-000001-1'
        jobs = self.ticket(there, id, picture='a.png')
        (jobs / f'{id}.jpg').write_bytes(b'\xff\xd8jpg')
        self.make(there / '.t3/userdata/statev2.sqlite', time.time(), ('done', 'completed', '', {}))
        with self.over_ssh(there):
            out = self.app.away_jobs('oven')
        [job] = out['jobs']
        self.assertEqual((out['state'], job['id'], job['machine'], job['thread'], job['by'], job['last']),
                         ('on', f'oven:{id}', 'oven', 'oven:done', 'Done', 'two'))
        here = self.app.grill.JOBS / 'oven'
        self.assertEqual((job['preview'], (here / f'{id}.log').read_text()), (str(here / f'{id}.jpg'), 'one\ntwo\n'))
        self.assertEqual(self.app.jobs(), {'jobs': []})            # This Mac's jobs never take them for theirs.
        # What this Mac has is not sent again.
        asked, run = [], self.app.subprocess.run
        with self.over_ssh(there):
            ssh = self.app.subprocess.run.side_effect
            def heard(command, input, **more):
                said = ssh(command, input, **more)
                asked.append(json.loads(said.stdout)['files'])
                return said
            self.app.subprocess.run.side_effect = heard
            self.app.away_jobs('oven')
        self.assertEqual(asked, [{}])
        # While it is off or does not answer, what it said last stays.
        self.app.tailnet = lambda: {'oven': False}
        self.assertEqual([(said['state'], [job['id'] for job in said['jobs']]) for said in [self.app.away_jobs('oven')]], [('off', [f'oven:{id}'])])
        self.app.tailnet = lambda: {}
        with mock.patch.object(self.app.subprocess, 'run', side_effect=subprocess.TimeoutExpired('ssh', 30)):
            said = self.app.away_jobs('oven')
        self.assertEqual((said['state'], said['note'], len(said['jobs'])), ('silent', 'It took too long to answer', 1))
        # Once that machine forgets a job, its copies go too.
        for file in jobs.iterdir():
            file.unlink()
        with self.over_ssh(there):
            self.assertEqual(self.app.away_jobs('oven')['jobs'], [])
        self.assertEqual([file.name for file in here.iterdir()], ['last.json'])

    def test_an_id_from_another_machine_never_leaves_its_folder(self):
        there = self.home / 'oven'
        jobs = self.ticket(there, '20261223-010203-000001-1')
        about = json.loads(next(jobs.glob('*.json')).read_text())
        said = {'jobs': [{**about, 'id': '../../escape'}], 'files': {'../../escape': {'marks': [1, None], 'log': 'eA=='}}, 'commits': []}
        with mock.patch.object(self.app, 'over_there', return_value=said):
            self.app.tailnet = lambda: {}
            self.assertEqual(self.app.away_jobs('oven')['jobs'], [])
        self.assertEqual([file.name for file in (self.app.grill.JOBS / 'oven').iterdir()], ['last.json'])
        for id in ('oven:../x', 'attic:1', 'oven:1;rm'):
            with self.assertRaisesRegex(self.app.Stop, 'Not a job'):
                self.app.on_job('stop', id)

    def test_acts_on_a_job_where_it_is(self):
        there, id = self.home / 'oven', '20261223-010203-000001-1'
        self.ticket(there, id, files=['./out.txt'])
        (there / 'out.txt').write_text('made')
        with self.over_ssh(there):
            self.assertEqual([row['name'] for row in self.app.on_job('files', f'oven:{id}')['files']], ['out.txt'])
            self.assertEqual(self.sent[0][-2:], ['oven', 'python3 -'])
            with self.assertRaisesRegex(self.app.Stop, 'That job is not running'):
                self.app.on_job('stop', f'oven:{id}')

    def test_another_machines_projects(self):
        there = self.home / 'oven'
        project = there / 'Code/site'
        project.mkdir(parents=True)
        env = {**os.environ, 'HOME': str(there), 'GIT_CONFIG_GLOBAL': os.devnull, 'GIT_CONFIG_NOSYSTEM': '1'}
        for command in (['init', '-q'], ['-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-qm', 'First page', '--allow-empty']):
            subprocess.run(['git', '-C', str(project), *command], check=True, env=env)
        (project / 'draft.txt').write_text('new')
        self.app.tailnet = lambda: {}
        with self.over_ssh(there):
            said = self.app.over_there('oven', 'print(json.dumps({"here": app.only_here(), "commits": app.recent_work()}))', {})
        self.assertEqual([(row['path'], row['state']) for row in said['here']['items']], [('~/Code/site', 'no remote, 1 uncommitted file, 1 unpushed commit')])
        self.assertEqual([(one['repo'], one['title']) for one in said['commits']], [('site', 'First page')])

    def test_every_thread(self):
        self.app.T3 = self.home / 't3.sqlite'
        self.make(self.app.T3, time.time(), ('stopped', 'cancelled', '', {}), ('cut', 'interrupted', '', {}), ('queued', 'queued', '', {}),
                  ('old', 'completed', '', {'archived': True}), ('new', None, '', {}), ('gone', 'completed', '', {'deleted': True}))
        out = {row['id']: row for row in self.app.record()['every']}
        self.assertEqual({id: (row['end'], row.get('state'), row['archived']) for id, row in out.items()},
                         {'stopped': ('stopped', None, False), 'cut': ('interrupted', None, False), 'queued': ('', 'queued', False),
                          'old': ('', None, True), 'new': ('not started', None, False)})
        self.assertEqual((out['old']['model'], out['old']['maker'], out['old']['project']), ('Sonnet 5.6', 'claude', 'CookOS'))
        self.assertEqual([(row['id'], row['state']) for row in self.app.agents()['working']], [('queued', 'queued')])

    def test_hours_and_context(self):
        self.app.T3 = self.home / 't3.sqlite'
        hour = time.time() // 3600 * 3600 - 7200
        used = {'model': 'gpt-6.2-sol', 'turnTokenUsage': {'inputTokens': 900, 'outputTokens': 100, 'cachedInputTokens': 800}}
        self.make(self.app.T3, hour + 7200, ('a', 'running', '', {}), turns=[
            ('a', 'completed', hour - 600, hour + 1800, used),                              # A quarter of it in the hour before.
            ('a', 'cancelled', hour + 3600 - 36000, hour + 3600, {'model': 'claude-opus-5-6'}),     # Closed long after it stopped.
            ('a', 'running', hour + 7000, None, {'model': 'gemini-4-neon', 'tokenUsage': {'usedTokens': 50, 'maxTokens': 200}})])
        out = self.app.record(hour + 7200)
        hours = {(row['at'], row['maker']): (row['seconds'], row['tokens'], row['cached']) for row in out['hours']}
        self.assertEqual((hours[hour - 3600, 'openai'], hours[hour, 'openai']), ((600, 250, 200), (1800, 750, 600)))
        self.assertEqual(sum(spent for (_, maker), (spent, _, _) in hours.items() if maker == 'claude'), 3600)
        [lane] = out['runs']
        self.assertEqual([(span['maker'], span['live']) for span in lane['spans']], [('claude', False), ('openai', False), ('gemini', True)])
        self.assertEqual(self.app.agents()['working'][0]['context'], [50, 200])

    def test_the_app_carries_the_reader(self):
        self.assertIn('cook-threads', self.app.CARRIES)
        self.assertLessEqual({'record', 'trends', *self.app.MACHINES}, set(self.app.PARTS))
        self.assertNotIn('stove', self.app.PARTS)


class Pace(Base):
    def test_when_a_limit_runs_out(self):
        now = 1_000_000
        one = {'id': 'w', 'window': '5-hour', 'percent': 80, 'resets': now + 3 * 3600}      # Two hours in.
        self.app.paced(one, [[now - 3600, {'w': 30}]], now)
        self.assertEqual((one['pace'], one['out'], one['begins']), (40, now + 1800, now - 2 * 3600))
        self.assertEqual(one['line'], [[now - 3600, 30], [now, 80]])
        slow = {'id': 'w', 'window': 'Weekly', 'percent': 10, 'resets': now + 86400}
        self.app.paced(slow, [], now)
        self.assertNotIn('out', slow)
        for more in ({'percent': None}, {'percent': 100}, {'resets': None}, {'resets': now + 5 * 3600 - 60}):     # The last has only just begun.
            none = {'id': 'w', 'window': '5-hour', 'percent': 50, 'resets': now + 3600, **more}
            self.app.paced(none, [], now)
            self.assertNotIn('pace', none, more)

    def test_readings_are_kept_apart_and_not_for_ever(self):
        now, file = 40 * 86400, self.app.past() / 'limits.jsonl'
        file.parent.mkdir()
        old = [now - 32 * 86400, now - 3 * 86400, now - 3 * 86400 + 600, now - 3 * 86400 + 3600, now - 900]
        file.write_text(''.join(json.dumps([at, {'w': 1}]) + '\n' for at in old) + '[broken\n')
        rows = self.app.limits_so_far([{'id': 'w', 'percent': 2}, {'id': 'x', 'percent': None}], now)
        self.assertEqual([at for at, _ in rows], [now - 3 * 86400, now - 3 * 86400 + 3600, now - 900, now])
        self.assertEqual(rows[-1][1], {'w': 2})
        self.assertEqual(len(self.app.limits_so_far([{'id': 'w', 'percent': 3}], now + 60)), 4)    # Too soon for another row.


class Past(Base):
    def test_minutes_become_five(self):
        rows = [{'time': 600, 'cpu': .2, 'memused': 1, 'memtotal': 4, 'netin': 10, 'netout': 0},
                {'time': 660, 'cpu': .4, 'mem': 3, 'maxmem': 4, 'netin': 30},
                {'time': 900}, {'cpu': 1}]
        self.assertEqual(self.app.thinned(rows), [[600, .3, .5, 20, 0], [900, None, None, None, None]])

    def test_each_machine_that_is_on(self):
        self.app.KITCHEN.write_text('{}')
        self.app.secret = lambda: TOKEN
        rows = [{'type': 'node', 'node': 'kitchen', 'status': 'online'}, {'type': 'qemu', 'vmid': 100, 'name': 'stove', 'node': 'kitchen', 'status': 'running'},
                {'type': 'qemu', 'vmid': 101, 'name': 'oven', 'node': 'kitchen', 'status': 'stopped'}]
        self.app.ask = lambda about, token, path: rows if path == 'cluster/resources' else [{'time': 600, 'cpu': 1}]
        self.assertEqual([one['name'] for one in self.app.trends()['machines']], ['kitchen', 'stove'])
        self.app.ask = mock.Mock(side_effect=OSError)
        with self.assertRaises(self.app.Stop):
            self.app.trends()
        self.app.KITCHEN.unlink()
        self.assertEqual(self.app.trends(), {'machines': []})

    def test_disks_inside_a_vm(self):
        found = [{'name': 'sda1', 'mountpoint': '/var/lib/x', 'type': 'ext4', 'used-bytes': 9, 'total-bytes': 10 ** 10},
                 {'name': 'sda1', 'mountpoint': '/', 'type': 'ext4', 'used-bytes': 9, 'total-bytes': 10 ** 10},
                 {'name': 'sdb1', 'mountpoint': '/home', 'type': 'ext4', 'used-bytes': 1, 'total-bytes': 10 ** 11},
                 {'name': 'sda15', 'mountpoint': '/boot/efi', 'type': 'vfat', 'used-bytes': 1, 'total-bytes': 10 ** 8},
                 {'name': 'loop0', 'mountpoint': '/snap/x', 'type': 'squashfs', 'used-bytes': 10 ** 10, 'total-bytes': 10 ** 10}]
        self.app.ask = lambda *_: {'result': found}
        self.assertEqual(self.app.volumes({}, TOKEN, 'kitchen', 100), [{'at': '/home', 'disk': [1, 10 ** 11]}, {'at': '/', 'disk': [9, 10 ** 10]}])
        self.app.ask = mock.Mock(side_effect=self.app.Stop('no guest agent'))
        self.assertEqual(self.app.volumes({}, TOKEN, 'kitchen', 100), [])


class Merging(Base):
    URL = 'https://github.com/me/x/pull/7'

    def hub(self, head='abc', gate=True, merged=True):
        """GitHub, as far as a merge asks it. With a gate, the check passes once the right environment is approved."""
        self.sent, approved = [], []
        def answer(*args, sent=None):
            path = next(arg for arg in args if arg.startswith(('repos/', 'graphql')))
            if sent is not None:
                self.sent.append((path, sent))
                approved.append(path)
                return {'merged': merged} if path.endswith('/merge') else {}
            if path.endswith('/pulls/7'):
                return {'merged': False, 'state': 'open', 'draft': False, 'head': {'sha': head}}
            if 'check-runs' in path:
                return {'check_runs': [{'conclusion': 'success' if approved else None}] if gate else []}
            if 'pending_deployments' in path:
                return [{'environment': {'name': name, 'id': id}, 'current_user_can_approve': True} for name, id in (('production', 1), ('approval', 2))]
            if 'actions/runs' in path:
                return {'workflow_runs': [{'id': 9}]}
            return {'data': {'repository': {'viewerDefaultMergeMethod': 'SQUASH'}}}
        return mock.patch.object(self.app, 'github', side_effect=answer)

    def test_approves_only_the_approval_and_merges_what_was_shown(self):
        with self.hub(), mock.patch.object(self.app.time, 'sleep'):
            self.assertEqual(self.app.merge(self.URL, 'abc'), {'merged': self.URL})
        (approve, said), (merged, how) = self.sent
        self.assertEqual((approve, said['environment_ids'], said['state']), ('repos/me/x/actions/runs/9/pending_deployments', [2], 'approved'))
        self.assertEqual((merged, how), ('repos/me/x/pulls/7/merge', {'sha': 'abc', 'merge_method': 'squash'}))

    def test_unconfirmed_merge_is_not_reported_as_merged(self):
        with self.hub(gate=False, merged=False), self.assertRaisesRegex(self.app.Stop, 'did not confirm'):
            self.app.merge(self.URL, 'abc')

    def test_merging_cookos_updates_it(self):
        root, ran = self.home / 'cookos', self.home / 'ran'
        (root / 'bin').mkdir(parents=True)
        (root / 'bin/cook').write_text('')
        (root / 'bin/cook-update').write_text(f'#!/bin/sh\necho went; touch "{ran}"\n')
        (root / 'bin/cook-update').chmod(0o755)
        subprocess.run(['git', 'init', '-q', str(root)], check=True)
        def merged(origin, base='main'):
            subprocess.run(['git', '-C', str(root), 'config', 'remote.origin.url', origin], check=True)
            with self.hub(gate=False) as hub, mock.patch.object(self.app.shutil, 'which', return_value=str(root / 'bin/cook')):
                answer = hub.side_effect
                hub.side_effect = lambda *args, **more: {**answer(*args, **more), 'base': {'ref': base}}
                self.assertEqual(self.app.merge(self.URL, 'abc'), {'merged': self.URL})
            until = time.time() + (5 if self.app.UPDATE_LOG.exists() else 0)
            while time.time() < until and not ran.exists():
                time.sleep(.02)
            return ran.exists()
        self.assertFalse(merged('https://github.com/me/other.git'))
        self.assertFalse(merged('https://github.com/me/x.git', base='idea'))
        self.assertTrue(merged('git@github.com:me/x.git'))

    def test_what_is_not_up_to_date(self):
        self.assertEqual(self.app.behind(), [])
        self.app.UPDATED.write_text('{"here": "The Pass did not build", "stove": "not updated: conflict"}')
        self.assertEqual(self.app.behind(), ['This Mac: The Pass did not build', 'Stove: not updated: conflict'])

    def test_without_a_gate_it_only_merges(self):
        with self.hub(gate=False):
            self.app.merge(self.URL, 'abc')
        self.assertEqual([path for path, _ in self.sent], ['repos/me/x/pulls/7/merge'])

    def test_newer_commits_stop_it(self):
        with self.hub(head='def'):
            code, said = self.main('merge', self.URL, 'abc')
        self.assertEqual((code, self.sent), (1, []))
        self.assertIn('new commits', said)

    def test_only_a_pull_request_on_github(self):
        with self.assertRaises(self.app.Stop):
            self.app.merge('https://example.com/me/x/pull/7', 'abc')

    def test_one_that_waits_for_you_can_be_merged(self):
        def row(*others, state='BLOCKED'):
            each = [{'name': 'approved', 'status': 'WAITING', 'conclusion': None}, *others]
            return self.app.pull({'repository': {'name': 'x'}, 'title': 't', 'number': 7, 'url': 'u', 'isDraft': False, 'mergedAt': None, 'mergeable': 'MERGEABLE',
                                  'mergeStateStatus': state, 'reviewDecision': None, 'headRefOid': 'abc',
                                  'commits': {'nodes': [{'commit': {'statusCheckRollup': {'state': 'PENDING', 'contexts': {'nodes': each}}}}]}})
        said = row()
        self.assertEqual((said['waits'], said['can'], said['needs'], said['state']), (True, True, '', 'Waits for your approval, no conflicts'))
        self.assertFalse(row({'name': 'tests', 'status': 'IN_PROGRESS', 'conclusion': None})['can'])
        self.assertEqual(row({'name': 'tests', 'status': 'COMPLETED', 'conclusion': 'FAILURE'})['needs'], 'Checks failed')
        self.assertFalse(row(state='BEHIND')['can'])


class Reading(Base):
    """A pull request read in The Pass."""
    URL = 'https://github.com/me/x/pull/7'

    def hub(self, heads=('abc',), files=2):
        who = lambda name: {'login': name}
        row = {'title': 'Add it', 'body': 'Why', 'url': self.URL, 'state': 'OPEN', 'isDraft': False, 'createdAt': '2026-12-20T10:00:00Z', 'mergedAt': None,
               'baseRefName': 'main', 'headRefName': 'feature', 'headRefOid': 'abc', 'additions': 9, 'deletions': 1, 'changedFiles': files + 1, 'author': who('me'),
               'commits': {'totalCount': 1, 'nodes': [{'commit': {'abbreviatedOid': 'abc', 'messageHeadline': 'Add it', 'committedDate': '2026-12-20T09:00:00Z'}}]},
               'reviews': {'nodes': [{'author': who('a'), 'state': 'COMMENTED', 'body': '', 'submittedAt': '2026-12-21T10:00:00Z'},
                                     {'author': who('b'), 'state': 'APPROVED', 'body': '', 'submittedAt': '2026-12-22T10:00:00Z'}]},
               'comments': {'nodes': [{'author': None, 'body': 'Nice', 'createdAt': '2026-12-21T11:00:00Z'}]},
               'reviewThreads': {'nodes': [{'isResolved': False, 'isOutdated': False, 'path': 'a.py', 'line': 3,
                                            'comments': {'nodes': [{'author': who('a'), 'body': 'Why this?', 'createdAt': '2026-12-21T12:00:00Z'},
                                                                   {'author': who('me'), 'body': 'Because', 'createdAt': '2026-12-21T13:00:00Z'}]}},
                                           {'isResolved': True, 'isOutdated': False, 'path': 'a.py', 'line': 4, 'comments': {'nodes': [{'author': who('a'), 'body': 'Old', 'createdAt': None}]}}]},
               'latest': {'nodes': [{'commit': {'statusCheckRollup': {'contexts': {'nodes': [
                   {'name': 'approved', 'status': 'COMPLETED', 'conclusion': 'CANCELLED', 'detailsUrl': 'u1'},
                   {'name': 'approved', 'status': 'WAITING', 'conclusion': None, 'detailsUrl': 'u2'},
                   {'name': 'tests', 'status': 'COMPLETED', 'conclusion': 'FAILURE', 'detailsUrl': 'u3'},
                   {'context': 'deploy', 'state': 'SUCCESS', 'targetUrl': 'u4'}]}}}}]}}
        self.pages, seen = [], iter([*heads, *heads])
        def answer(*args, sent=None):
            if args[0] == 'graphql':
                return {'data': {'repository': {'pullRequest': row}}}
            if '/files' in args[0]:
                self.pages.append(args[0])
                page = int(args[0].rsplit('=', 1)[1])
                return [{'filename': f'{page}-{n}.py', 'status': 'modified', 'additions': 1, 'deletions': 0, 'patch': '@@ -1 +1 @@\n-a\n+b'} for n in range(min(100, files - (page - 1) * 100))]
            return {'head': {'sha': next(seen)}}
        return mock.patch.object(self.app, 'github', side_effect=answer)

    def test_all_there_is_to_read(self):
        with self.hub():
            out = self.app.view(self.URL)
        self.assertEqual((out['head'], out['branch'], out['base'], out['by'], out['more']), ('abc', 'feature', 'main', 'me', 1))
        self.assertEqual([(one['name'], one['state'], one['url']) for one in out['checks']], [('approved', 'waiting', 'u2'), ('tests', 'failed', 'u3'), ('deploy', 'passed', 'u4')])
        self.assertEqual([(note['who'], note['what'], note.get('line')) for note in out['notes']], [('Someone', 'commented', None), ('a', 'commented', 3), ('b', 'approved', None)])
        self.assertEqual(out['notes'][1]['body'], 'Why this?\n\nme: Because')
        self.assertEqual((out['files'][0]['patch'], out['files'][0]['cut']), ('@@ -1 +1 @@\n-a\n+b', 0))

    def test_more_than_a_page_of_files(self):
        with self.hub(files=150):
            out = self.app.view(self.URL)
        self.assertEqual((len(out['files']), len(self.pages)), (150, 2))

    def test_a_long_diff_is_cut_and_says_so(self):
        files = [{'filename': name, 'patch': '\n'.join(['+x'] * 100), 'additions': 100} for name in 'abc'] + [{'filename': 'picture.png', 'status': 'added'}]
        said = self.app.changes(files, each=60, most=150)
        self.assertEqual([(one['patch'] and len(one['patch'].split('\n')), one['cut']) for one in said], [(60, 40), (60, 40), (30, 70), (None, 0)])
        self.assertEqual(self.app.changes(files[:1], each=60, most=0)[0]['cut'], 100)

    def test_the_diff_is_of_the_commit_it_names(self):
        with self.hub(heads=('def', 'abc')):                 # A commit arrived between the two questions.
            self.assertEqual(self.app.view(self.URL)['head'], 'abc')
        with self.hub(heads=('def', 'def')):
            code, said = self.main('pr', self.URL)
        self.assertEqual(code, 1)
        self.assertIn('new commits', said)

    def test_only_a_pull_request_on_github(self):
        code, said = self.main('pr', 'https://example.com/me/x/pull/7')
        self.assertEqual(code, 1)

    def test_a_month_of_ai_use(self):
        model = lambda name, tokens: {'model': name, 'provider': 'claude', 'tokens': tokens, 'cost': 1}
        said = {'totals': {'tokens': 10, 'cacheRead': 4, 'cost': 2.5, 'unpriced': 1, 'events': 3}, 'models': [model('small', 1), model('big', 9)],
                'projects': [{'project': 'x', 'tokens': 10, 'cost': None}],
                'machines': [{'name': 'Counter', 'tokens': 8, 'cost': 2, 'state': 'ok', 'seenAt': 9000}, {'name': 'Oven', 'tokens': 2, 'cost': 0, 'state': 'silent', 'seenAt': None}],
                'limits': [{'id': 'a', 'provider': 'codex', 'timestamp': 1000, 'message': 'Weekly limit reached', 'resetsAt': 5000},
                           {'id': 'b', 'provider': 'claude', 'timestamp': 2000, 'message': 'Limit', 'resetsAt': None}]}
        with mock.patch.object(self.app.urllib.request, 'urlopen', return_value=io.BytesIO(json.dumps(said).encode())):
            out = self.app.usage()
        self.assertEqual((out['state'], out['tokens'], out['cached'], out['models'][0]['name'], out['projects'][0]['cost']), ('on', 10, 4, 'big', 0))
        self.assertEqual([(hit['id'], hit['at'], hit['resets']) for hit in out['hits']], [('b', 2.0, None), ('a', 1.0, 5.0)])
        self.assertEqual([(one['name'], one['silent'], one['seen']) for one in out['machines']], [('Counter', False, 9.0), ('Oven', True, None)])
        self.app.USAGE_DASH = 'http://127.0.0.1:1'
        self.assertIn('is not running', self.app.usage()['note'])


class Usage(Base):
    def test_a_limit_that_started_again_is_unknown(self):
        for ends, at, want in [(2000, 990, (40, True)), (900, 990, (None, True)), (2000, 100, (40, False))]:
            said = self.app.limit({'id': 'codex', 'name': 'Codex'}, {'id': 'w', 'label': 'Weekly', 'percent': 40, 'resetAt': ends * 1000, 'updatedAt': at * 1000}, now=1000)
            self.assertEqual((said['percent'], said['exact']), want)

    def test_antigravity_limits_from_usage_dash(self):
        card = {'id': 'antigravity', 'name': 'Antigravity'}
        live = self.app.limit(card, {'id': 'gemini-5h', 'label': 'Gemini 5-hour', 'percent': 25.6, 'resetAt': 2_000_000, 'updatedAt': 990_000, 'confidence': 'exact'}, now=1000)
        unused = self.app.limit(card, {'id': '3p-5h', 'label': 'Claude/GPT 5-hour', 'percent': 0, 'resetAt': None, 'updatedAt': 990_000, 'confidence': 'exact'}, now=1000)
        stale = self.app.limit(card, {'id': 'gemini-weekly', 'label': 'Gemini weekly', 'percent': 69.3, 'resetAt': 2_000_000, 'updatedAt': 0, 'confidence': 'stale'}, now=1000)
        self.assertEqual((live['who'], live['window'], live['percent'], live['exact']), ('Antigravity', 'Gemini 5-hour', 25.6, True))
        self.assertEqual((unused['percent'], unused['resets'], unused['exact']), (0, None, True))
        self.assertEqual((stale['percent'], stale['exact']), (69.3, False))

    def test_usage(self):
        self.assertEqual(self.main('--help')[0], 0)
        self.assertEqual(self.main('nonsense')[0], 2)
        self.assertEqual(self.main('--json', 'nonsense')[0], 2)


if __name__ == '__main__':
    unittest.main()
