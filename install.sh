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
echo "ВАЖНО: скрипт глубокого пересинка (deep-resync.sh) управляет"
echo "Системными настройками через Accessibility. При первом реальном"
echo "срабатывании (первый час после 6:00 утра, либо раньше — если сработает"
echo "watchdog) macOS покажет системный запрос на разрешение Accessibility для"
echo "Терминала/osascript — его нужно один раз подтвердить в"
echo "Системные настройки -> Конфиденциальность и безопасность -> Универсальный доступ."
echo ""
echo "Проверить, что всё установлено:"
echo "  launchctl list | grep com.internal.exchange"
