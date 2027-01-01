# Ghostgram

Неофициальный клиент Telegram для iPhone на базе [Swiftgram](https://github.com/Swiftgram/Telegram-iOS) 13.5.1. Не связан с Telegram, Swiftgram и AyuGram.

## Что добавлено

- **Режим призрака** для всех аккаунтов: не отправляются прочтение, статус «в сети», набор текста и просмотр историй. Каждый пункт отключается отдельно.
- **Удалённые и изменённые сообщения** остаются в чате с отметкой «🗑 удалено»; прежние тексты видны в меню сообщения, пункт «История изменений».
- **Сохранение, копирование и пересылка** из чатов с запретом. Пересылка уходит копией, без имени автора.
- **Нет рекламы** в каналах.

Настройки: «Настройки» → «Swiftgram», три верхних раздела.

Исчезающие медиа, сообщения с таймером и секретные чаты работают как обычно и не сохраняются.

Обращения к серверам Swiftgram (`api.swiftgram.app`, настройки и строки с GitHub) убраны. Своего сервера и статистики у клиента нет.

## Ограничения

- Если ответить в чате, Telegram сам отметит его прочитанным и может ненадолго показать вас в сети.
- Сохраняется только то, что успело загрузиться на устройство.
- Режим призрака нарушает [правила Telegram для клиентов](https://core.telegram.org/api/terms). Проверяйте на запасном аккаунте.

## Сборка

Нужны свои `api_id` и `api_hash` с [my.telegram.org](https://my.telegram.org). Добавьте их в секреты репозитория `TELEGRAM_API_ID` и `TELEGRAM_API_HASH`, затем запустите workflow **iOS**. IPA содержит ваши ключи, поэтому в артефакты попадает зашифрованным: замените `ci/artifact-cert.pem` своим сертификатом и расшифруйте файл командой `openssl smime -decrypt -binary -inform DER -in Ghostgram-unsigned.ipa.enc -inkey private.pem -out Ghostgram-unsigned.ipa`. Перед установкой его нужно подписать, например через Sideloadly.

## Лицензия и авторы

GPL-2.0, см. [LICENSE](LICENSE). Основано на [Telegram-iOS](https://github.com/TelegramMessenger/Telegram-iOS) и [Swiftgram](https://github.com/Swiftgram/Telegram-iOS); сценарий сборки и пересылка копией взяты из [AyuGram-iOS](https://github.com/mapix3/AyuGram-iOS). Исходная инструкция Swiftgram: [docs/SWIFTGRAM_README.md](docs/SWIFTGRAM_README.md).
