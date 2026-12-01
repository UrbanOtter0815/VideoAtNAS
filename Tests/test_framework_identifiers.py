#!/usr/bin/env python3
"""Portable tests for built-copy normalization and signature command ordering."""
from pathlib import Path
import importlib.util
import plistlib
import tempfile
import unittest
from unittest.mock import Mock

root = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('framework_ids', root/'Scripts/fix-framework-identifiers.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

class FrameworkIdentifiers(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.frameworks = Path(self.temp.name)

    def framework(self, name='libshaderc_combined', identifier='com.kintan.ksplayer.libshaderc_combined'):
        path = self.frameworks/(name+'.framework')
        path.mkdir()
        (path/name).write_bytes(b'unchanged executable')
        with (path/'Info.plist').open('wb') as handle:
            plistlib.dump({'CFBundleIdentifier':identifier, 'CFBundleExecutable':name},handle)
        return path

    def test_corrects_only_identifier_and_resigns_idempotently(self):
        f = self.framework()
        calls = []
        def sign(command, check):
            data = plistlib.loads((f/'Info.plist').read_bytes())
            self.assertEqual(data['CFBundleIdentifier'],'com.kintan.ksplayer.libshaderc-combined')
            calls.append(command)
        env = {'CODE_SIGNING_ALLOWED':'YES','PLATFORM_NAME':'appletvsimulator'}
        module.normalize(self.frameworks,env,run=sign)
        self.assertEqual(len(calls),2)
        self.assertIn('--identifier',calls[0])
        self.assertEqual(calls[0][calls[0].index('--sign')+1],'-')
        self.assertIn('--verify',calls[1])
        self.assertEqual((f/'libshaderc_combined').read_bytes(),b'unchanged executable')
        self.assertEqual(plistlib.loads((f/'Info.plist').read_bytes())['CFBundleExecutable'],'libshaderc_combined')
        before = (f/'Info.plist').read_bytes()
        module.normalize(self.frameworks,env,run=sign)
        self.assertEqual(len(calls),2)
        self.assertEqual((f/'Info.plist').read_bytes(),before)

    def test_device_identity(self):
        self.framework()
        run = Mock()
        module.normalize(self.frameworks,{'EXPANDED_CODE_SIGN_IDENTITY':'testidentity','PLATFORM_NAME':'appletvos'},run)
        self.assertEqual(run.call_args_list[0].args[0][3],'testidentity')

    def test_missing_device_identity_fails_before_mutation(self):
        f=self.framework();before=(f/'Info.plist').read_bytes()
        with self.assertRaises(ValueError): module.normalize(self.frameworks,{'PLATFORM_NAME':'appletvos'})
        self.assertEqual(before,(f/'Info.plist').read_bytes())

    def test_unsigned_removes_stale_signature(self):
        f=self.framework();(f/'_CodeSignature').mkdir();run=Mock()
        module.normalize(self.frameworks,{'CODE_SIGNING_ALLOWED':'NO'},run)
        self.assertEqual(run.call_args.args[0][1],'--remove-signature')

    def test_valid_framework_untouched(self):
        f=self.framework('AMSMB2','de.stephanstumpf.VideoAtNAS.AMSMB2');before=(f/'Info.plist').read_bytes();run=Mock()
        module.normalize(self.frameworks,{'CODE_SIGNING_ALLOWED':'NO'},run)
        self.assertEqual(before,(f/'Info.plist').read_bytes());run.assert_not_called()

    def test_unexpected_invalid_identifier_rejected(self):
        f=self.framework(identifier='org.other.bad_id');before=(f/'Info.plist').read_bytes()
        with self.assertRaises(ValueError): module.normalize(self.frameworks,{'CODE_SIGNING_ALLOWED':'NO'})
        self.assertEqual(before,(f/'Info.plist').read_bytes())

    def test_collision_rejected_before_mutation(self):
        f=self.framework();before=(f/'Info.plist').read_bytes()
        self.framework('other','com.kintan.ksplayer.libshaderc-combined')
        with self.assertRaises(ValueError): module.normalize(self.frameworks,{'CODE_SIGNING_ALLOWED':'NO'})
        self.assertEqual(before,(f/'Info.plist').read_bytes())

    def test_signing_failure_propagates(self):
        self.framework();run=Mock(side_effect=RuntimeError('sign failed'))
        with self.assertRaises(RuntimeError): module.normalize(self.frameworks,{'PLATFORM_NAME':'appletvsimulator'},run)

if __name__=='__main__': unittest.main()
