#!/bin/bash
set -e
DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
UID_NUM="$(id -u)"

mkdir -p "$HOME/Scripts"
mkdir -p "$HOME/Library/LaunchAgents"
mkdir -p "$HOME/Library/Logs"
mkdir -p "$HOME/Library/Application Support/ExchangeSyncFix"

install_agent() {
	local script_name="$1"
	local plist_template="$2"
	local label="$3"

	cp "$DIR/$script_name" "$HOME/Scripts/$script_name"
	chmod +x "$HOME/Scripts/$script_name"

	local plist="$HOME/Library/LaunchAgents/$label.plist"
	sed "s|__HOME__|$HOME|g" "$DIR/launchagents/$plist_template" > "$plist"

	launchctl bootout "gui/$UID_NUM" "$plist" 2>/dev/null || true
	launchctl bootstrap "gui/$UID_NUM" "$plist"
	echo "  установлено: $label"
}

echo "Устанавливаю deep-resync.sh (запускается по требованию, без своего таймера)..."
cp "$DIR/deep-resync.sh" "$HOME/Scripts/deep-resync.sh"
chmod +x "$HOME/Scripts/deep-resync.sh"

echo "1/2 Часовой рестарт синка + дневной пересинк (первый тик после 6:00)..."
install_agent "restart-exchange-sync.sh" "com.internal.restart-exchange-sync.plist.template" "com.internal.restart-exchange-sync"

echo "2/2 Watchdog (следит за протухшим синком в реальном времени)..."
install_agent "watchdog.sh" "com.internal.exchange-watchdog.plist.template" "com.internal.exchange-watchdog"

echo ""
echo "Готово! Установлена защита синхронизации Exchange. Подробности — в README.md."
echo ""
echo "ВАЖНО про доступ Accessibility: если запускать глубокий пересинк из"
echo "фонового LaunchAgent (по расписанию/через watchdog), macOS НЕ покажет"
echo "системный запрос разрешения вообще — он появляется только когда"
echo "osascript вызывается из интерактивной сессии, как сейчас. Поэтому"
echo "пробую выполнить первый пересинк прямо сейчас, пока вы за компьютером:"
echo "если появится диалог с запросом доступа Accessibility для"
echo "Терминала/osascript — ПОДТВЕРДИТЕ его, это единственный надёжный"
echo "момент, когда это можно сделать."
echo ""
"$HOME/Scripts/deep-resync.sh" || true
echo ""
echo "Если диалог так и не появился (или вы его пропустили) — добавьте"
echo "доступ вручную: Системные настройки -> Конфиденциальность и"
echo "безопасность -> Универсальный доступ -> добавьте через \"+\" Терминал"
echo "(Cmd+Shift+G -> /usr/bin/osascript, если нужен именно osascript) и"
echo "включите переключатель. Без этого шага глубокий пересинк работать не будет."
echo ""
echo "Проверить, что всё установлено:"
echo "  launchctl list | grep com.internal.exchange"
