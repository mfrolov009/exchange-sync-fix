#!/bin/bash
# Часовой лёгкий рестарт синка Exchange + дневной триггер глубокого
# пересинка: глубокий пересинк запускается на первом же часовом тике
# начиная с 6:00 по локальному времени, если сегодня он ещё не выполнялся
# успешно. Это устойчиво к тому, что Mac ночью может быть выключен/спать/
# заблокирован — просто сработает на первом тике после пробуждения/
# включения/разблокировки, а не молча пропустится.

killall dataaccessd exchangesyncd 2>/dev/null

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
STATE_DIR="$HOME/Library/Application Support/ExchangeSyncFix"
STATE_FILE="$STATE_DIR/last-deep-resync-date"
TODAY="$(date +%F)"
HOUR="$(date +%-H)"

if [ "$HOUR" -ge 6 ]; then
	LAST_DONE=""
	[ -f "$STATE_FILE" ] && LAST_DONE="$(cat "$STATE_FILE")"
	if [ "$LAST_DONE" != "$TODAY" ] && [ -x "$DIR/deep-resync.sh" ]; then
		"$DIR/deep-resync.sh"
	fi
fi

exit 0
