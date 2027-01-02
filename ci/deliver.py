"""Send the built IPA to its owner through their Telegram bot.

The Bot API takes files up to 50 MB and the IPA is larger, so the bot signs in
over MTProto, where the limit is 2 GB. Without the secrets nothing is sent.
"""
import asyncio
import json
import os
import sys
from pathlib import Path

NEEDED = ('TELEGRAM_API_ID', 'TELEGRAM_API_HASH', 'TELEGRAM_BOT_TOKEN', 'TELEGRAM_OWNER_ID')


def describe(manifest):
    version, build = manifest['app']['CFBundleShortVersionString'], manifest['build_number']
    caption = (f'👻 Ghostgram {version}, сборка {build}\n\n'
               'Установка: откройте файл → «Поделиться» → SideStore. Ставьте поверх старого, не удаляя.\n\n'
               'Никому не пересылайте: внутри ваши ключи.')
    return f'Ghostgram-{version}-{build}.ipa', caption


async def deliver(ipa, manifest, env):
    from telethon import TelegramClient
    from telethon.sessions import MemorySession
    from telethon.tl.types import InputPeerUser

    name, caption = describe(manifest)
    client = TelegramClient(MemorySession(), int(env['TELEGRAM_API_ID']), env['TELEGRAM_API_HASH'], receive_updates=False)
    await client.start(bot_token=env['TELEGRAM_BOT_TOKEN'])
    try:
        file = await client.upload_file(str(ipa), file_name=name, part_size_kb=512)
        # A bot may address a user who has started it without an access hash.
        await client.send_file(InputPeerUser(int(env['TELEGRAM_OWNER_ID']), 0), file, caption=caption, parse_mode=None,
                               force_document=True)
    finally:
        await client.log_out()


def main(folder, env=os.environ):
    missing = [name for name in NEEDED if not env.get(name)]
    if missing:
        print('The IPA is not sent to Telegram, no secret: ' + ', '.join(missing))
        return 0
    folder = Path(folder)
    try:
        manifest = json.loads((folder / 'build-manifest.json').read_text('utf-8'))
        asyncio.run(deliver(folder / 'Ghostgram-unsigned.ipa', manifest, env))
    except Exception as error:
        # Only the kind of error: its text could quote a credential.
        print(f'::warning::The IPA was not sent to Telegram: {type(error).__name__}')
        return 1
    print('The IPA was sent to Telegram')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1]))
