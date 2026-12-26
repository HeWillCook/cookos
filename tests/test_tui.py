"""Run: python3 tests/test_tui.py   Exercises cook-new and cook-tui without a real terminal."""
import datetime, importlib.machinery, importlib.util, json, os, shutil, subprocess, sys, tempfile, unittest
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.dont_write_bytecode = True


def load_module(name, rel_path):
    loader = importlib.machinery.SourceFileLoader(name, str(ROOT / rel_path))
    mod = importlib.util.module_from_spec(importlib.util.spec_from_loader(name, loader))
    loader.exec_module(mod)
    return mod


class CookNewTest(unittest.TestCase):
    def setUp(self):
        self.mod = load_module('cook_new', 'bin/cook-new')
        self.tmp = Path(os.path.realpath(tempfile.mkdtemp()))
        self.addCleanup(shutil.rmtree, self.tmp)
        self.home = self.tmp / 'home'
        self.home.mkdir()

    def test_default_term(self):
        self.assertEqual(self.mod.default_term(datetime.date(2027, 2, 10)), '2027-spring')
        self.assertEqual(self.mod.default_term(datetime.date(2027, 6, 15)), '2027-summer')
        self.assertEqual(self.mod.default_term(datetime.date(2027, 9, 1)), '2027-fall')

    def test_create_personal_initializes_git_github_and_t3(self):
        calls = []
        with mock.patch.object(self.mod, 'create_github_repo', side_effect=lambda t, n, public=False: (calls.append(('gh', n, public)), (True, 'ok'))[1]), \
             mock.patch.object(self.mod, 'register_t3', side_effect=lambda t: (calls.append(('t3', t.name)), (True, 'ok'))[1]):
            dest = self.mod.create_personal('sketchpad', visibility='private', add_t3=True, home=self.home, log=lambda *_: None)
        self.assertEqual(dest, self.home / 'Developer/sketchpad')
        self.assertTrue((dest / '.git').is_dir())
        self.assertTrue((dest / '.gitignore').is_file())
        self.assertEqual((dest / 'README.md').read_text(), '# sketchpad\n')
        self.assertEqual(calls, [('gh', 'sketchpad', False), ('t3', 'sketchpad')])
        # Duplicate fails cleanly
        with self.assertRaises(self.mod.Stop):
            self.mod.create_personal('sketchpad', visibility='local', add_t3=False, home=self.home, log=lambda *_: None)

    def test_create_school_class_and_repo(self):
        course = self.mod.create_school('CS-3210', term='2027-spring', home=self.home, log=lambda *_: None)
        self.assertEqual(course, self.home / 'School/2027-spring/CS-3210')
        self.assertTrue((course / 'work').is_dir())
        self.assertTrue((course / 'code').is_dir())

        with mock.patch.object(self.mod, 'create_github_repo', return_value=(True, 'ok')) as gh, \
             mock.patch.object(self.mod, 'register_t3', return_value=(True, 'ok')) as t3:
            repo = self.mod.create_school('CS-3210', repo='xv6', term='2027-spring', home=self.home, log=lambda *_: None)
        self.assertEqual(repo, self.home / 'School/2027-spring/CS-3210/code/xv6')
        self.assertTrue((repo / '.git').is_dir())
        gh.assert_called_once()
        t3.assert_called_once()

    def test_source_detection_and_bad_names(self):
        self.assertTrue(self.mod.is_git_source('HeWillCook/tiny-chef'))
        self.assertTrue(self.mod.is_git_source('https://github.com/HeWillCook/tiny-chef.git'))
        self.assertFalse(self.mod.is_git_source('sketchpad'))
        self.assertEqual(self.mod.repo_name_from_source('https://github.com/HeWillCook/tiny-chef.git'), 'tiny-chef')
        for bad in ('', '..', '.hidden', 'a/b'):
            with self.assertRaises(self.mod.Stop):
                self.mod.clean_name(bad)


class CookTuiTest(unittest.TestCase):
    def setUp(self):
        self.tui = load_module('cook_tui', 'bin/cook-tui')
        self.tmp = Path(os.path.realpath(tempfile.mkdtemp()))
        self.addCleanup(shutil.rmtree, self.tmp)
        self.home = self.tmp / 'home'
        for rel in (
            'Developer/cookos',
            'Developer/pixle',
            'School/2027-spring/CS-3210/code/xv6',
            'School/2027-spring/CS-3210/work',
            '.t3/worktrees/cookos/wt-should-not-appear',
        ):
            (self.home / rel).mkdir(parents=True)
        pantry_state = self.home / '.local/state/cookos/pantry'
        pantry_state.mkdir(parents=True)
        (pantry_state / 'index.json').write_text(json.dumps({
            'time': 1000,
            'rows': [
                ['d', 0, 'Developer/pixle'],          # already local -> skip in archived projects
                ['d', 0, 'Developer/old-site'],
                ['d', 0, 'School/2026-fall/CS-2200'],
                ['f', 4200, 'Documents/taxes.pdf'],
            ],
        }))

    def make_app(self, sessions=None):
        sessions = sessions or []
        with mock.patch.object(self.tui, 'load_active_tmux', return_value=sessions):
            return self.tui.App(initial_tab='projects', home=self.home, host_label='counter')

    def test_scans_personal_school_and_pantry_without_t3_worktrees(self):
        app = self.make_app()
        items = app.visible_items()
        names = [it['name'] for it in items]
        self.assertIn('cookos', names)
        self.assertIn('CS-3210 / xv6', names)
        self.assertIn('old-site', names)
        self.assertIn('2026-fall / CS-2200', names)
        self.assertNotIn('wt-should-not-appear', names)
        # Local pixle is not duplicated under archived Pantry
        self.assertEqual([it for it in items if it['name'] == 'pixle' and it['kind'] == 'pantry'], [])

    def test_open_workspaces_promote_to_top_with_windows_expand_and_kill(self):
        cookos_path = str(self.home / 'Developer/cookos')
        sessions = [
            {
                'session_id': '$1',
                'session_name': 'cookos',
                'attached': True,
                'project_path': cookos_path,
                'windows': [
                    {'window_id': '@1', 'index': '1', 'name': 'nvim', 'active': True, 'cmd': 'nvim', 'path': cookos_path},
                    {'window_id': '@2', 'index': '2', 'name': 'zsh', 'active': False, 'cmd': 'zsh', 'path': cookos_path},
                ],
            },
            {
                'session_id': '$2',
                'session_name': 'scratch',
                'attached': False,
                'project_path': '',
                'windows': [
                    {'window_id': '@3', 'index': '1', 'name': 'zsh', 'active': True, 'cmd': 'zsh', 'path': ''},
                ],
            },
        ]
        app = self.make_app(sessions=sessions)
        self.assertEqual((app.tmux_session_count, app.tmux_window_count), (2, 3))
        items = app.visible_items()
        # Both cookos and untagged scratch session appear at the top under OPEN WORKSPACES
        self.assertEqual(items[0]['group'], 'OPEN WORKSPACES')
        self.assertEqual(items[0]['name'], 'cookos')
        self.assertEqual(items[1]['group'], 'OPEN WORKSPACES')
        self.assertEqual(items[1]['name'], 'scratch')
        # cookos is NOT duplicated under PERSONAL
        self.assertEqual([it for it in items if it['name'] == 'cookos'], [items[0]])

        # Right arrow expands windows inline; Down + Enter jumps to window @1
        self.assertFalse(app.handle_key('RIGHT'))
        expanded = app.visible_items()
        self.assertEqual(expanded[1]['kind'], 'window')
        self.assertEqual(expanded[1]['name'], 'nvim')
        self.assertEqual(expanded[2]['name'], 'zsh')
        app.handle_key('DOWN')
        self.assertTrue(app.handle_key('ENTER'))
        self.assertEqual(app.action, ('open_window', '$1', '@1'))
        app.action = None

        # ^X on a window kills just that window
        with mock.patch.object(self.tui.subprocess, 'run', return_value=SimpleNamespace(returncode=0, stderr='')) as run, \
             mock.patch.object(self.tui, 'load_active_tmux', return_value=sessions):
            self.assertFalse(app.handle_key('CTRL_X'))
            run.assert_called_once_with(['tmux', 'kill-window', '-t', '@1'], capture_output=True, text=True)
        self.assertIn('Closed window 1:nvim', app.status_msg)

        # Left arrow collapses back to parent session row
        app.handle_key('LEFT')
        self.assertEqual(app.current_item()['name'], 'cookos')

        # ^E opens in Neovim, ^S opens on Stove
        self.assertTrue(app.handle_key('CTRL_E'))
        self.assertEqual(app.action, ('open_nvim', cookos_path))
        app.action = None
        self.assertTrue(app.handle_key('CTRL_S'))
        self.assertEqual(app.action, ('stove_path', cookos_path))
        app.action = None

        # ^X on session kills the workspace and moves cookos back to PERSONAL
        with mock.patch.object(self.tui.subprocess, 'run', return_value=SimpleNamespace(returncode=0, stderr='')) as run, \
             mock.patch.object(self.tui, 'load_active_tmux', return_value=sessions[1:]):
            self.assertFalse(app.handle_key('CTRL_X'))
            run.assert_called_once_with(['tmux', 'kill-session', '-t', '$1'], capture_output=True, text=True)
        self.assertEqual(app.tmux_session_count, 1)
        self.assertIn('Closed tmux workspace cookos', app.status_msg)

        # ^A opens confirm modal; k keeps local
        app.sel = next(i for i, it in enumerate(app.visible_items()) if it['name'] == 'cookos')
        self.assertFalse(app.handle_key('CTRL_A'))
        self.assertEqual(app.modal, 'confirm_store')
        self.assertTrue(app.handle_key('k'))
        self.assertEqual(app.action, ('store', cookos_path, True))

    def test_new_modal_flow_and_tab_switch(self):
        app = self.make_app()
        # Filter down to old-site (archived in Pantry) and Enter -> restore_and_open
        for ch in 'old-site':
            app.handle_key(ch)
        self.assertTrue(app.handle_key('ENTER'))
        self.assertEqual(app.action, ('restore_and_open', 'Developer/old-site'))

        # Reset, switch to Pantry tab and back
        app.action = None
        app.handle_key('TAB')
        self.assertEqual(app.tab, 'pantry')
        self.assertEqual(app.query, '')
        app.handle_key('TAB')
        self.assertEqual(app.tab, 'projects')

        # ^N opens new modal -> type name -> Enter builds cook-new command
        app.handle_key('CTRL_N')
        self.assertEqual(app.modal, 'new')
        for ch in 'fresh-app':
            app.handle_key(ch)
        self.assertTrue(app.handle_key('ENTER'))
        self.assertEqual(app.action[0], 'new')
        self.assertEqual(app.action[1][-2:], ['fresh-app', '--private'])

    def test_render_all_states_cleanly(self):
        cookos_path = str(self.home / 'Developer/cookos')
        sessions = [{
            'session_id': '$1',
            'session_name': 'cookos',
            'attached': True,
            'project_path': cookos_path,
            'windows': [{'window_id': '@1', 'index': '1', 'name': 'nvim', 'active': True, 'cmd': 'nvim', 'path': cookos_path}],
        }]
        app = self.make_app(sessions=sessions)
        app.expanded_sessions.add('$1')
        for tab, modal in (('projects', None), ('pantry', None), ('projects', 'new'), ('projects', 'confirm_store')):
            app.tab = tab
            app.modal = modal
            if modal == 'confirm_store':
                app.confirm_item = app.visible_items()[0]
            frame = app.render(88, 26)
            self.assertTrue(frame.startswith('\x1b[H'))
            self.assertEqual(len(frame.split('\r\n')), 26)


if __name__ == '__main__':
    unittest.main()
