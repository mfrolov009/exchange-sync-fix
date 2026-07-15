# Сборка .pkg-инсталлятора

Если хотите раздать этот фикс коллегам как обычный macOS-инсталлятор (двойной клик → мастер установки → «Установить»), а не через `git clone && ./install.sh`, соберите `.pkg` из содержимого `packaging/`.

Пакет собирается стандартными macOS-утилитами `pkgbuild`/`productbuild`, ничего стороннего ставить не нужно.

```bash
cd packaging

pkgbuild --nopayload \
  --scripts scripts \
  --identifier "com.internal.exchangesyncfix" \
  --version "1.0" \
  out/ExchangeSyncFixComponent.pkg

productbuild --distribution distribution.xml \
  --resources resources \
  --package-path out \
  out/ExchangeSyncFix.pkg
```

Готовый установщик — `packaging/out/ExchangeSyncFix.pkg`.

## Про подпись и Gatekeeper

Без сертификата Apple Developer ID пакет не подписан — при первом запуске macOS покажет предупреждение «неизвестный разработчик». Снимается через Finder: правый клик на `.pkg` → «Открыть» → подтвердить ещё раз в диалоге. Это ожидаемо для внутренних инструментов без подписи.

Если у вас есть сертификат `Developer ID Installer`, добавьте подпись при сборке `productbuild`:

```bash
productbuild --sign "Developer ID Installer: Ваша Компания (XXXXXXXXXX)" \
  --distribution distribution.xml \
  --resources resources \
  --package-path out \
  out/ExchangeSyncFix.pkg
```

## Опционально — DMG-обёртка

Чтобы упаковать `.pkg` вместе с деинсталлятором в образ диска:

```bash
mkdir -p dmg-root
cp packaging/out/ExchangeSyncFix.pkg dmg-root/
cp README.md dmg-root/
cat > "dmg-root/Uninstall ExchangeSyncFix.command" <<'EOF'
#!/bin/bash
cd "$(dirname "$0")" || exit 1
./uninstall.sh 2>/dev/null || true
EOF
chmod +x "dmg-root/Uninstall ExchangeSyncFix.command"

hdiutil create -volname "ExchangeSyncFix" -srcfolder dmg-root -ov -format UDZO ExchangeSyncFix.dmg
```

Что делает `postinstall` внутри `.pkg`: определяет реального залогиненного пользователя (постинсталл-скрипт `.pkg` выполняется от root), копирует скрипты в `~/Scripts`, генерирует LaunchAgent-plist из шаблонов (подставляя реальный `$HOME`) и регистрирует их через `launchctl bootstrap gui/<uid>`.
