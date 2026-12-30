"""Check the ADHdo native installation and OAuth callback contract."""
import json
from pathlib import Path
import plistlib
import struct
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / 'app'
IDENTITY = 'com.oniimediaworks.adhdo'
SCHEME = 'vikunja-' + IDENTITY
A = '{http://schemas.android.com/apk/res/android}'


class ADHdoIdentityTests(unittest.TestCase):
    def test_android_callback_and_application(self):
        gradle = (APP / 'android/app/build.gradle.kts').read_text()
        self.assertIn(f'applicationId = "{IDENTITY}"', gradle)
        manifest = ET.parse(APP / 'android/app/src/main/AndroidManifest.xml').getroot()
        self.assertEqual(manifest.find('application').get(A+'label'), 'ADHdo')
        callbacks = [d for d in manifest.iter('data') if d.get(A+'host') == 'oauth']
        self.assertEqual(len(callbacks), 1)
        self.assertEqual(callbacks[0].get(A+'scheme'), SCHEME)
        self.assertEqual(callbacks[0].get(A+'path'), '/callback')

    def test_ios_callback_and_isolated_group(self):
        ios = APP / 'ios'
        info = plistlib.loads((ios / 'Runner/Info.plist').read_bytes())
        self.assertIn(SCHEME, [s for t in info['CFBundleURLTypes'] for s in t['CFBundleURLSchemes']])
        self.assertEqual(info['CFBundleDisplayName'], 'ADHdo')
        self.assertIn(IDENTITY+'.sync', info['BGTaskSchedulerPermittedIdentifiers'])
        for p in ('Runner/Runner.entitlements','VikunjaWidgets/VikunjaWidgets.entitlements'):
            groups = plistlib.loads((ios / p).read_bytes())['com.apple.security.application-groups']
            self.assertEqual(groups, ['group.'+IDENTITY])
        project = (ios / 'Runner.xcodeproj/project.pbxproj').read_text()
        self.assertIn(f'PRODUCT_BUNDLE_IDENTIFIER = {IDENTITY};', project)
        self.assertIn(f'PRODUCT_BUNDLE_IDENTIFIER = {IDENTITY}.widgets;', project)

    def test_dart_native_auth_and_no_public_demo(self):
        auth = (APP / 'lib/core/auth/oauth_client.dart').read_text()
        self.assertIn(f"oauthCallbackScheme = '{SCHEME}'", auth)
        self.assertIn(f"clientId: '{SCHEME}'", auth)
        self.assertIn('://oauth/callback', auth)
        controller = (APP / 'lib/features/onboarding/application/connect_server_controller.dart').read_text()
        screen = (APP / 'lib/features/onboarding/presentation/connect/connect_server_screen.dart').read_text()
        self.assertNotIn('publicDemoAddress', controller)
        self.assertNotIn('connectTryDemo', screen)
        self.assertNotIn('try.vikunja.io', screen+controller)
        for arb in (APP / 'lib/l10n/arb').glob('app_*.arb'):
            title = json.loads(arb.read_text()).get('appTitle')
            if title is not None:
                self.assertEqual(title, 'ADHdo', arb.name)
        self.assertIn(IDENTITY+'.sync', (APP/'lib/core/background/workmanager_background_scheduler.dart').read_text())

    def test_ios_icons_are_opaque_rgb(self):
        assets = APP/'ios/Runner/Assets.xcassets/AppIcon.appiconset'
        for icon in json.loads((assets/'Contents.json').read_text())['images']:
            data = (assets/icon['filename']).read_bytes()
            width, height, depth, colour = struct.unpack('>IIBB', data[16:26])
            self.assertEqual(width, height)
            self.assertEqual((depth, colour), (8, 2))


if __name__ == '__main__':
    unittest.main()
