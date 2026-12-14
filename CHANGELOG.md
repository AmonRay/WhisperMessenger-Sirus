# Changelog

All releases: **2.2.x (current)**

## [Unreleased]

## [2.2.0] - 2026-12-14

- Новое: звук уведомления по умолчанию — собственный громкий перезвон. Он громче встроенных звуков игры при той же громкости, потому что записан на полной шкале.
- Новое: в «Уведомлениях» появился выбор канала звука: общая громкость, звуковые эффекты, окружение, музыка или диалоги. Канал действует на все звуки мессенджера, и предпросмотр играет сразу в выбранном канале.
- Новое: в списке звуков первым идёт «Громкий перезвон». Прежние звуки и звуки других аддонов остались на месте.
- Новое: ссылку на ауру WeakAuras можно открыть прямо в переписке, даже если автор вне группы и рейда. Открытие диалога ауру не запрашивает, а ссылка действует пять минут при включённом WeakAuras.
- Исправлено: в названии ауры вида «Щит (12)» число больше не принимается за номер задания. Цветной текст и вложенные квадратные скобки тоже работают, а аура и задание в одной строке открываются отдельно.
- Исправлено: старые ссылки в истории, ошибочно сохранённые как задания, снова показываются как ауры. Сами записи истории не меняются.
- Исправлено: пустые сообщения из пробелов, переносов и кодов цвета больше не создают диалог и не добавляют пустую строку в историю. Поле ввода тоже не отправляет пустой текст.
- Исправлено: меню старого сообщения больше не применяет ответ или повтор к другому чату после смены собеседника.
- Исправлено: «Повторить сообщение» снова работает для своих отправленных сообщений, в том числе после перезахода, и не отправляет сообщение дважды.
- Исправлено: черновик из виджета появляется в поле ввода при повторном открытии того же чата и не заменяет текст другого собеседника.
- Исправлено: части длинного шёпота собираются в правильном порядке, считаются одним непрочитанным, а превью в списке чатов соответствует последней строке.
- Исправлено: Shift-клик вставляет ссылку один раз в позиции курсора, а обычный и Ctrl-клик больше не меняют черновик. Стандартный чат игры по-прежнему получает свою вставку.
- Исправлено: отправка при большой истории больше не просматривает всю историю заново для каждого сообщения, поэтому окно отвечает быстрее.
- Новое: в настройках языка остались русский, английский и автовыбор. Если раньше был выбран один из удалённых языков, включится автовыбор, а неподдерживаемый язык клиента даёт английский интерфейс.
- Убраны старые описания обновлений и лишние переводы. Личные переписки при этом не удаляются.

- The language menu now offers Auto, English and Russian. Previous choices for other languages switch to Auto.
- Fixed: blank whispers no longer start a conversation, increase the unread count or change your reply target.
- Fixed: you can click WeakAuras shares from any sender. Names ending in numbers in parentheses also work in older chats.
- Fixed: a WeakAuras share that fits in one whisper stays together when you send a long message.
- Opening a large chat history takes less work, and plain messages use fewer interface elements.
- Fixed: after switching chats, an old message menu can no longer quote or resend a message to the new contact.
- Fixed: clicking Retry twice sends only one copy. Queued messages keep their own Send now action.
- Fixed: opening the same chat from the widget now shows the reply you just typed. A blank reply leaves your draft intact.
- Fixed: long whispers keep their word order, chat preview and unread count when parts arrive late.
- Fixed: Shift-click inserts a link once at the cursor. An ordinary click leaves your draft alone.
- Fixed: spaces before a long link no longer go out as a separate whisper.
- Sending several messages in a row is faster with a large chat history.

