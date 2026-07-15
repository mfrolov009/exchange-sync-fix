#!/bin/bash
# Watchdog: следит за признаками "протухшего" sync-state у exchangesyncd
# и лечит его глубоким пересинком (deep-resync.sh), не дожидаясь ночного
# планового запуска.
#
# ВАЖНО (честно, см. README.txt): в нашем реальном случае exchangesyncd
# все время отдавал "успешные" 200 OK и Committed successfully по ДРУГИМ
# папкам/событиям, пока одна конкретная перенесённая встреча тихо не
# обновлялась — без явной ошибки в логе. Поэтому детекция ниже — это
# best-effort слой, а не гарантия. Основная защита от ИМЕННО этого сценария
# — безусловный дневной пересинк, встроенный в часовой LaunchAgent
# (com.internal.restart-exchange-sync), который срабатывает независимо
# от того, поймал ли watchdog проблему.

LOG_DIR="$HOME/Library/Logs"
mkdir -p "$LOG_DIR"
WATCHDOG_LOG="$LOG_DIR/exchange-watchdog.log"
LAST_FIX_FILE="/tmp/exchange-watchdog-last-fix"
DEBOUNCE_SECONDS=1800
HEARTBEAT_CHECK_INTERVAL=900
STALE_THRESHOLD_HOURS=6

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

log() {
	echo "$(date '+%Y-%m-%d %H:%M:%S') $1" >> "$WATCHDOG_LOG"
}

can_fix_now() {
	if [ -f "$LAST_FIX_FILE" ]; then
		last=$(cat "$LAST_FIX_FILE")
		now=$(date +%s)
		if (( now - last < DEBOUNCE_SECONDS )); then
			return 1
		fi
	fi
	return 0
}

trigger_fix() {
	if can_fix_now; then
		log "Триггер сработал — запускаю глубокий пересинк"
		date +%s > "$LAST_FIX_FILE"
		"$DIR/deep-resync.sh"
	else
		log "Триггер сработал, но недавно уже лечили — жду debounce (30 мин)"
	fi
}

log "Watchdog запущен (PID $$)"

# Защита от утечки фонового heartbeat-процесса: если log stream оборвётся
# (например, logd перезапустится) — этот скрипт дойдёт до конца и launchd
# (KeepAlive=true) поднимет новый экземпляр. Без явного kill фоновый
# heartbeat-цикл ниже мог бы остаться сиротой и не завершиться вместе со
# старым экземпляром — при повторяющихся обрывах log stream они бы
# копились. Trap гарантирует, что при любом завершении скрипта (в том
# числе по сигналу от launchd) heartbeat-подпроцесс убивается вместе с ним.
HEARTBEAT_PID=""
cleanup() {
	if [ -n "$HEARTBEAT_PID" ]; then
		kill "$HEARTBEAT_PID" 2>/dev/null
	fi
}
trap cleanup EXIT INT TERM

# Heartbeat-проверка в фоне: если демон вообще перестал жить (наш первый
# инцидент — 4-7 дней аптайма без единого успешного sync) — почти
# гарантированно поймает. Если тихо стухла одна запись при в целом живом
# синке — может не поймать, это ограничение подхода.
(
	while true; do
		sleep "$HEARTBEAT_CHECK_INTERVAL"
		last_commit=$(/usr/bin/log show --last "${STALE_THRESHOLD_HOURS}h" \
			--predicate 'process == "exchangesyncd" AND eventMessage CONTAINS "Committed successfully"' \
			--style compact 2>/dev/null | tail -1)
		if [ -z "$last_commit" ]; then
			log "Heartbeat: нет ни одного успешного commit'а за ${STALE_THRESHOLD_HOURS}ч — демон, похоже, не синкается вовсе"
			trigger_fix
		fi
	done
) &
HEARTBEAT_PID=$!

# Живая подписка на лог с узким предикатом. Точные строки ошибок EWS для
# протухшего SyncState не подтверждены эмпирически на этой машине — это
# набор правдоподобных сигнатур по документации Microsoft EWS, может
# потребовать донастройки, если реальная ошибка выглядит иначе.
/usr/bin/log stream \
	--predicate 'process == "exchangesyncd" AND (eventMessage CONTAINS "InvalidSyncState" OR eventMessage CONTAINS "SyncStateNotFound" OR eventMessage CONTAINS "ErrorInvalidSyncStateData" OR eventMessage CONTAINS "CorruptData")' \
	--style compact 2>/dev/null | while read -r line; do
		# log stream сам печатает служебную строку вида
		# `Filtering the log data using "<весь предикат целиком>"` сразу при
		# старте — а предикат содержит все наши же слова-триггеры, так что
		# без этого фильтра watchdog засчитывает собственный запуск за
		# найденную ошибку и лечит несуществующую проблему при каждом старте.
		[[ "$line" == *"Filtering the log data using"* ]] && continue
		log "Сигнатура протухшего sync-state: $line"
		trigger_fix
	done

log "log stream завершился — скрипт выходит, launchd поднимет новый экземпляр (KeepAlive)"
