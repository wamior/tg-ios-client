import contextlib
import io
import json
import sys
import tempfile
import types
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import deliver

MANIFEST = {'app': {'CFBundleShortVersionString': '13.6'}, 'build_number': 200400}
ENV = {'TELEGRAM_API_ID': '1', 'TELEGRAM_API_HASH': 'hash', 'TELEGRAM_BOT_TOKEN': '5:secret', 'TELEGRAM_OWNER_ID': '77'}


class FakeClient:
    calls, fail = [], False

    def __init__(self, session, api_id, api_hash, **options):
        pass

    async def start(self, bot_token):
        if self.fail:
            raise ValueError('bad ' + bot_token)

    async def upload_file(self, path, file_name, **options):
        self.calls.append(('upload', Path(path).read_bytes(), file_name))
        return 'handle'

    async def send_file(self, peer, file, **options):
        self.calls.append(('send', peer, file, options['caption']))

    async def log_out(self):
        self.calls.append(('log_out',))


def fake_modules():
    root, sessions, tl, kinds = (types.ModuleType(n) for n in ('telethon', 'telethon.sessions', 'telethon.tl', 'telethon.tl.types'))
    root.TelegramClient, sessions.MemorySession, kinds.InputPeerUser = FakeClient, object, lambda user, access: (user, access)
    return {m.__name__: m for m in (root, sessions, tl, kinds)}


class DeliverTests(unittest.TestCase):
    def run_main(self, env, fail=False):
        FakeClient.calls, FakeClient.fail = [], fail
        output = io.StringIO()
        with tempfile.TemporaryDirectory() as folder, mock.patch.dict(sys.modules, fake_modules()), contextlib.redirect_stdout(output):
            (Path(folder) / 'build-manifest.json').write_text(json.dumps(MANIFEST), 'utf-8')
            (Path(folder) / 'Ghostgram-unsigned.ipa').write_bytes(b'ipa')
            return deliver.main(folder, env), output.getvalue(), FakeClient.calls

    def test_the_owner_gets_the_named_file(self):
        code, _, calls = self.run_main(ENV)
        self.assertEqual(code, 0)
        self.assertEqual(calls[0], ('upload', b'ipa', 'Ghostgram-13.6-200400.ipa'))
        self.assertEqual(calls[1][:3], ('send', (77, 0), 'handle'))
        self.assertIn('13.6', calls[1][3])
        self.assertEqual(calls[2], ('log_out',))

    def test_nothing_is_sent_without_every_secret(self):
        for name in deliver.NEEDED:
            code, output, calls = self.run_main({**ENV, name: ''})
            self.assertEqual((code, calls), (0, []))
            self.assertIn(name, output)

    def test_an_error_does_not_print_the_token(self):
        code, output, _ = self.run_main(ENV, fail=True)
        self.assertEqual(code, 1)
        self.assertNotIn('secret', output)


if __name__ == '__main__':
    unittest.main()
