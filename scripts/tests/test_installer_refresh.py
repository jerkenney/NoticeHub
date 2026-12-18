"""Exercise the actual postinstall function without touching launchd or installed files."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
ROOT = Path(__file__).resolve().parents[2]
class RefreshTests(unittest.TestCase):
    def run_case(self, mode):
        source=(ROOT/'packaging/scripts/postinstall').read_text().split('# Agent refresh functions are isolated for regression tests.')[1].split('# End agent refresh functions.')[0]
        with tempfile.TemporaryDirectory() as tmp:
            d=Path(tmp); stub=d/'launchctl'
            stub.write_text('''#!/bin/bash
printf '%s\\n' "$*" >> "$CASE_DIR/calls"
case "$1" in
print)
 if [[ "$2" == gui/502 ]]; then [[ "$CASE_MODE" != logout ]]; exit; fi
 if [[ "$CASE_MODE" == upgrade || "$CASE_MODE" == restart_fail || -f "$CASE_DIR/registered" ]]; then
 echo ' program = /Applications/NoticeHub.app/Contents/MacOS/noticehub-app'; exit 0
 fi
 if [[ "$CASE_MODE" == migration && ! -f "$CASE_DIR/removed" ]]; then
 echo ' program = /Applications/Older NoticeHub.app/Contents/MacOS/noticehub-app'; exit 0
 fi
 exit 1;;
bootout) touch "$CASE_DIR/removed"; exit 0;;
bootstrap)
 if [[ "$CASE_MODE" == permanent ]]; then exit 5; fi
 if [[ "$CASE_MODE" == transient && ! -f "$CASE_DIR/tried" ]]; then touch "$CASE_DIR/tried"; exit 5; fi
 touch "$CASE_DIR/registered"; exit 0;;
kickstart) [[ "$CASE_MODE" != restart_fail ]]; exit;;
esac
exit 99
''');stub.chmod(0o755)
            source=source.replace('/bin/launchctl',str(stub)).replace('/bin/sleep 1',':')
            result=subprocess.run(['/bin/bash','-c','set -euo pipefail\n'+source+'\nrefresh_agent 502'],env=dict(os.environ,CASE_DIR=tmp,CASE_MODE=mode),capture_output=True,text=True)
            return result.returncode,(d/'calls').read_text()
    def test_upgrade_keeps_registration(self):
        code,calls=self.run_case('upgrade');self.assertEqual(code,0);self.assertIn('kickstart -k',calls);self.assertNotIn('bootout',calls);self.assertNotIn('bootstrap',calls)
    def test_fresh_install(self):
        code,calls=self.run_case('fresh');self.assertEqual(code,0);self.assertIn('bootstrap',calls)
    def test_migration(self):
        code,calls=self.run_case('migration');self.assertEqual(code,0);self.assertIn('bootout',calls);self.assertIn('bootstrap',calls)
    def test_transient_retry(self):
        code,calls=self.run_case('transient');self.assertEqual(code,0);self.assertEqual(calls.count('bootstrap'),2)
    def test_permanent_failure(self):
        code,calls=self.run_case('permanent');self.assertNotEqual(code,0);self.assertEqual(calls.count('bootstrap'),5)
    def test_restart_failure(self):
        code,calls=self.run_case('restart_fail');self.assertNotEqual(code,0);self.assertNotIn('bootout',calls)
    def test_logout(self):
        code,calls=self.run_case('logout');self.assertEqual(code,0);self.assertNotIn('bootstrap',calls)
if __name__=='__main__': unittest.main()
