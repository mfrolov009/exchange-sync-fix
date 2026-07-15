#!/bin/bash
# Полный пересинк Exchange-календаря: выключает и включает синхронизацию
# календаря в Системных настройках, чтобы сбросить протухший sync-token
# (см. README.txt — почему простой рестарт процессов этого не чинит).
#
# Требует доступа Accessibility для процесса, который это запускает
# (Terminal / osascript) — macOS запросит это один раз при первом запуске.

LOG_FILE="$HOME/Library/Logs/exchange-deep-resync.log"
STATE_DIR="$HOME/Library/Application Support/ExchangeSyncFix"
STATE_FILE="$STATE_DIR/last-deep-resync-date"
mkdir -p "$(dirname "$LOG_FILE")" "$STATE_DIR"
echo "$(date '+%Y-%m-%d %H:%M:%S') Запуск глубокого пересинка" >> "$LOG_FILE"

RESULT=$(osascript <<'APPLESCRIPT' 2>&1
try
	do shell script "open 'x-apple.systempreferences:com.apple.preferences.internetaccounts'"
	delay 2
	tell application "System Events"
		tell process "System Settings"
			set frontmost to true
			delay 1
			try
				click (first UI element whose name contains "Exchange") of window 1
			end try
			delay 1
			set calBox to missing value
			repeat with cb in checkboxes of window 1
				if name of cb is "Календари" then
					set calBox to cb
					exit repeat
				end if
			end repeat
			if calBox is not missing value then
				click calBox
				delay 1
				if exists sheet 1 of window 1 then
					try
						click button "Удалить с этого Mac" of sheet 1 of window 1
					end try
				end if
				delay 15
				click calBox
				delay 2
				return "OK"
			else
				return "Чекбокс Календари не найден — возможно, изменился интерфейс Системных настроек"
			end if
		end tell
	end tell
on error errMsg
	return "Ошибка: " & errMsg
end try
APPLESCRIPT
)

echo "$(date '+%Y-%m-%d %H:%M:%S') Результат: $RESULT" >> "$LOG_FILE"
osascript -e 'tell application "System Settings" to quit' >/dev/null 2>&1

if [[ "$RESULT" == "OK" ]]; then
	date +%F > "$STATE_FILE"
	osascript -e 'display notification "Выполнен плановый полный пересинк Exchange-календаря" with title "Exchange Sync"' >/dev/null 2>&1
else
	osascript -e 'display notification "Автопересинк не удался — см. exchange-deep-resync.log" with title "Exchange Sync — ошибка"' >/dev/null 2>&1
fi

echo "$(date '+%Y-%m-%d %H:%M:%S') Глубокий пересинк завершён" >> "$LOG_FILE"
