"""Run: python3 tests/test_context.py   Uses a throwaway home."""
import importlib.machinery, importlib.util, io, os, shutil, sys, tempfile, unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.dont_write_bytecode = True          # Keep bin/ clean.


class Context(unittest.TestCase):
    def setUp(self):
        self.home = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.home)
        patch = mock.patch.dict(os.environ, {'HOME': str(self.home)})
        patch.start()
        self.addCleanup(patch.stop)
        loader = importlib.machinery.SourceFileLoader('cook_context', str(ROOT / 'bin/cook-context'))
        self.context = importlib.util.module_from_spec(importlib.util.spec_from_loader('cook_context', loader))
        loader.exec_module(self.context)
        self.context.machine = lambda: 'oven'
        self.claude = self.home / '.claude/CLAUDE.md'
        self.claude.parent.mkdir()

    def cook(self, *args, code=0):
        out = io.StringIO()
        with redirect_stdout(out), redirect_stderr(out):
            self.assertEqual(self.context.main(list(args)), code, out.getvalue())
        return out.getvalue()

    def test_adds_once_and_only_for_agents_used_here(self):
        self.claude.write_text('# Mine\n\n- A rule\n')
        self.assertIn('added', self.cook())
        text = self.claude.read_text()
        self.assertTrue(text.startswith('# Mine\n\n- A rule\n\n<!-- cookos:start'))
        self.assertIn('This machine: Oven', text)
        self.assertFalse((self.home / '.codex').exists())
        self.assertIn('ok', self.cook())
        self.assertEqual(self.claude.read_text(), text)

    def test_replaces_its_own_section_and_nothing_else(self):
        self.claude.write_text('Before\n\n<!-- cookos:start -->\nOld facts\n<!-- cookos:end -->\n\nAfter\n')
        self.assertIn('stale', self.cook('--check', code=1))
        self.assertIn('Old facts', self.claude.read_text())
        self.assertIn('updated', self.cook())
        text = self.claude.read_text()
        self.assertNotIn('Old facts', text)
        self.assertTrue(text.startswith('Before\n\n<!-- cookos:start'))
        self.assertTrue(text.endswith('<!-- cookos:end -->\n\nAfter\n'))
        self.cook('--check')

    def test_check_writes_nothing(self):
        self.assertIn('missing', self.cook('--check', code=1))
        self.assertFalse(self.claude.exists())

    def test_leaves_a_file_with_a_lost_marker(self):
        self.claude.write_text('<!-- cookos:start -->\nHalf\n\n- A rule\n')
        self.assertIn('broken', self.cook(code=1))
        self.assertEqual(self.claude.read_text(), '<!-- cookos:start -->\nHalf\n\n- A rule\n')

    def test_other_machines_are_left_alone(self):
        self.context.machine = lambda: None
        self.assertEqual(self.cook(), '')
        self.assertFalse(self.claude.exists())

    def test_every_machine_has_a_text(self):
        for name in ('counter', 'oven', 'stove'):
            self.assertIn('## CookOS', self.context.section(name))


if __name__ == '__main__':
    unittest.main()
