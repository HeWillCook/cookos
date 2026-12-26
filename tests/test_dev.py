import os, pathlib, subprocess, tempfile, unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent


class Dev(unittest.TestCase):
    """cook dev, with a pretend ssh that runs the command here, in a pretend home."""

    def setUp(self):
        held = tempfile.TemporaryDirectory()
        self.addCleanup(held.cleanup)
        self.home = pathlib.Path(held.name).resolve()
        for folder in ('Developer/pixle', 'School/2027-spring/cs3210/code/xv6', 'School/2027-spring/cs3210/work'):
            (self.home / folder).mkdir(parents=True)
        tools = self.home / 'bin'
        tools.mkdir()
        for name, body in {'ssh': 'for last; do :; done; exec sh -c "$last"', 'cook': 'echo "$@"', 'fzf': 'cat >&2; exit 1',
                           'tmux': 'exit 1'}.items():
            (tools / name).write_text('#!/bin/sh\n' + body + '\n')
            (tools / name).chmod(0o755)
        (self.home / '.bash_profile').write_text('PATH="$HOME/bin:$PATH"\n')

    def run_it(self, *words):
        return subprocess.run([str(ROOT / 'bin' / words[0]), *words[1:]], capture_output=True, text=True,
                              env={**os.environ, 'HOME': str(self.home), 'PATH': f'{self.home}/bin:{os.environ["PATH"]}'})

    def test_a_name_opens_a_project_a_course_or_a_class_repo(self):
        for name, folder in (('pixle', 'Developer/pixle'), ('cs3210', 'School/2027-spring/cs3210'), ('xv6', 'School/2027-spring/cs3210/code/xv6')):
            self.assertEqual(self.run_it('cook', 'dev', name).stdout, f'project {self.home / folder}\n')
        self.assertEqual(self.run_it('cook', 'dev').stdout, 'project\n')

    def test_a_name_that_is_not_there_says_so(self):
        out = self.run_it('cook', 'dev', 'xv7')
        self.assertEqual((out.returncode, out.stdout), (1, ''))
        self.assertIn('No xv7 on Stove', out.stderr)
        self.assertEqual(self.run_it('cook', 'dev', 'a;b').returncode, 2)

    def test_the_picker_lists_school_too(self):
        listed = self.run_it('cook-project').stderr
        for folder in ('Developer/pixle', 'School/2027-spring/cs3210', 'School/2027-spring/cs3210/code/xv6'):
            self.assertIn(f'{self.home / folder}\n', listed)

    def test_the_picker_includes_archived_pantry_projects(self):
        import json
        state = self.home / '.local/state/cookos/pantry'
        state.mkdir(parents=True)
        (state / 'index.json').write_text(json.dumps({
            'time': 0,
            'rows': [
                ['d', 0, 'Developer/pixle'],                      # already local -> skip
                ['d', 0, 'Developer/archived-app'],               # archived -> show
                ['d', 0, 'School/2026-fall/CS-2200'],             # archived -> show
                ['d', 0, 'School/2026-fall/CS-2200/work'],        # subfolder -> skip
            ],
        }))
        listed = self.run_it('cook-project').stderr
        self.assertIn('[pantry] Developer/archived-app\n', listed)
        self.assertIn('[pantry] School/2026-fall/CS-2200\n', listed)
        self.assertNotIn('[pantry] Developer/pixle\n', listed)
        self.assertNotIn('[pantry] School/2026-fall/CS-2200/work\n', listed)


if __name__ == '__main__':
    unittest.main()
