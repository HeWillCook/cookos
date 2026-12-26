"""Exercise cook bar without a Mac, AeroSpace or a real compiler."""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class BarBuild(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.bin = self.root / 'bin'
        self.bin.mkdir()
        shutil.copy(ROOT / 'bin/cook', self.bin)
        (self.root / 'counter').symlink_to(ROOT / 'counter')
        app = self.root / 'local/tiling.test/AeroSpace-v1/AeroSpace.app'
        app.mkdir(parents=True)
        (app.parent / 'bin').symlink_to(self.bin)
        self.script('aerospace', 'echo "$TEST_ROOT/counter/aerospace.toml"')
        for name in ('codesign', 'pkill', 'open', 'tmux'):
            self.script(name, 'exit 0')
        self.sdks = self.root / 'SDKs'
        self.sdks.mkdir()
        (self.sdks / 'MacOSX27.sdk').mkdir()
        (self.sdks / 'MacOSX.sdk').symlink_to('MacOSX27.sdk')
        (self.sdks / 'MacOSX26.sdk').mkdir()
        helper = (ROOT / 'bin/cook-swiftc').read_text()
        path = self.bin / 'cook-swiftc'
        path.write_text(helper.replace('/Library/Developer/CommandLineTools/SDKs', str(self.sdks)))
        path.chmod(0o755)
        self.script('swiftc', """
sdk=default
if [ "$1" = -sdk ]; then sdk=$2; shift 2; fi
echo "$sdk $*" >> "$TEST_ROOT/calls"
if [ "$sdk" != "$WORKING" ]; then
    echo "$sdk missing SwiftUIMacros" >&2
    exit 1
fi
while [ "$1" != -o ]; do shift; done
printf '#!/bin/sh\\nexit 0\\n' > "$2"
chmod +x "$2"
""")

    def script(self, name, body):
        path = self.bin / name
        path.write_text('#!/bin/sh\nset -eu\n' + body + '\n')
        path.chmod(0o755)

    def build(self, working):
        env = dict(os.environ, TEST_ROOT=str(self.root), WORKING=str(working),
                   PATH=f"{self.bin}:{os.environ['PATH']}")
        result = subprocess.run([self.bin / 'cook', 'bar'], env=env, capture_output=True, text=True)
        return result, (self.root / 'calls').read_text().splitlines()

    def test_default(self):
        result, calls = self.build('default')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(calls), 1)

    def test_retry_with_same_sources_and_target(self):
        older = self.sdks / 'MacOSX26.sdk'
        result, calls = self.build(older)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stderr, '')
        self.assertIn('ControlCenter.swift', calls[0])
        self.assertIn('-apple-macosx14.0', calls[0])
        self.assertEqual(calls[1:], [calls[0].replace('default', str(older), 1)])

    def test_original_error_when_all_fail(self):
        result, calls = self.build('none')
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(len(calls), 2)
        self.assertEqual(result.stderr, 'default missing SwiftUIMacros\n')
