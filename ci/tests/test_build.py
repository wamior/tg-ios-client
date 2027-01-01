import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from build_ios import build_configuration, filter_build_output
from sideload import sideload_entitlements

ENV = {'TELEGRAM_API_ID': '12345', 'TELEGRAM_API_HASH': '0' * 32, 'APPLE_TEAM_ID': '', 'APP_BUNDLE_ID': ''}


class BuildTests(unittest.TestCase):
    def test_defaults(self):
        config = build_configuration(ENV)
        self.assertEqual(config['bundle_id'], 'app.ghostgram.ios')
        self.assertRegex(config['team_id'], r'^[A-Z0-9]{10}$')

    def test_missing_secret_is_named(self):
        with self.assertRaisesRegex(ValueError, 'TELEGRAM_API_HASH'):
            build_configuration({**ENV, 'TELEGRAM_API_HASH': ''})

    def test_bad_value_is_not_printed(self):
        with self.assertRaises(ValueError) as caught:
            build_configuration({**ENV, 'TELEGRAM_API_HASH': 'my-secret'})
        self.assertNotIn('my-secret', str(caught.exception))

    def test_warnings_are_dropped_and_errors_kept(self):
        kept = []
        filter_build_output(['a.swift:1:1: warning: x\n', '    code\n', 'a.swift:2:1: error: y\n', '    code\n'], kept.append)
        self.assertEqual(kept, ['a.swift:2:1: error: y\n', '    code\n'])

    def test_entitlements(self):
        value = sideload_entitlements('a.b', 'TEAM', 'group.a.b')
        self.assertEqual(value['com.apple.security.application-groups'], ['group.a.b'])


if __name__ == '__main__':
    unittest.main()
