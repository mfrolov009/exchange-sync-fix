#!/bin/bash
UID_NUM="$(id -u)"

for label in com.internal.restart-exchange-sync com.internal.exchange-watchdog; do
	plist="$HOME/Library/LaunchAgents/$label.plist"
	launchctl bootout "gui/$UID_NUM" "$plist" 2>/dev/null || true
	rm -f "$plist"
	echo "удалено: $label"
done

rm -f "$HOME/Scripts/restart-exchange-sync.sh"
rm -f "$HOME/Scripts/deep-resync.sh"
rm -f "$HOME/Scripts/watchdog.sh"
rm -rf "$HOME/Library/Application Support/ExchangeSyncFix"

echo ""
echo "Защита синхронизации Exchange отключена и удалена."
