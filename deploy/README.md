# Развёртывание «Полки»

Для первоначального создания администратора задайте в `deploy/.env` переменную `ADMIN_PASSWORD` (8–32 символа; для локальной проверки можно `admin123`). Compose передаёт её в User Service. Нужна версия образа User с командой `init-db`: при отсутствии администратора она создаёт аккаунт `admin` / `admin@example.com` с ролью `platform_moderator`. Существующие администраторы и их пароли не меняются. Обычное применение SQL контейнером `user-migrate` само по себе аккаунт не создаёт.

## Тестовый стенд из готовых образов

Нужны Docker с Linux-контейнерами и Docker Compose 2.24.4 или новее. Образы сервисов собираются для `linux/amd64`. На ARM требуется поддержка эмуляции amd64 в Docker.

1. В [Actions → Shelf backend](https://github.com/alina965/Shelf/actions/workflows/backend.yml) скачайте из **Artifacts** выбранного успешного запуска ZIP `shelf-sha-…`. Распакуйте в отдельную папку, откройте в ней терминал. В архиве должны быть оба файла `compose.yaml` и `compose.override.yaml`. Compose автоматически читает их вместе. В архиве второй файл фиксирует версию пяти образов.
2. Для закрытых пакетов выполните `docker login ghcr.io -u ВАШ_ЛОГИН`. Введите [личный токен GitHub classic](https://github.com/settings/tokens/new?scopes=read:packages) с правом `read:packages` в запросе пароля. Пользователю нужен доступ **Read** к пакетам Shelf.
3. Подготовьте секреты. В PowerShell выполните `.\init-env.ps1`, в Linux, macOS или WSL — `sh init-env.sh`. При повторном запуске скрипт добавляет отсутствующие служебные токены и сохраняет существующие значения. При необходимости измените `GATEWAY_PORT` до запуска.

```sh
docker compose config --quiet
docker compose pull
docker compose up -d --no-build
docker compose ps -a
```

### Обновление и возврат к предыдущей версии

Сохраните предыдущий ZIP и резервную копию БД. Распакуйте новый ZIP в **новую папку**, скопируйте туда свой прежний `.env` и при необходимости файлы из `env/`. Запустите скрипт подготовки `.env` из шага 3, чтобы добавить отсутствующие токены, и выполните `docker compose pull`. Когда все образы скачаны, остановите стенд в старой папке командой `docker compose down` и в новой выполните `docker compose up -d --no-build`. Сохраняйте имя проекта `shelf` и тома. Флаг `-v` удаляет данные.

Для возврата остановите стенд и запустите предыдущий комплект с тем же `.env`. При несовместимых изменениях схемы понадобится резервная копия базы. Каждый запуск Actions имеет отдельную версию. Её можно посмотреть через `docker compose config --images`. Сохраните нужный ZIP до истечения срока хранения артефакта на GitHub.

## Локальная сборка для разработчиков

Для команд ниже нужны WSL, Docker с Linux-контейнерами, Docker Compose 2.24.4 или новее и Buildx. Если Docker доступен без `sudo`, его можно опустить.

1. Откройте в WSL корень клона Shelf, где находится `.gitmodules`.
2. Синхронизируйте адреса и загрузите закреплённые версии подмодулей.

   ```sh
   git submodule sync --recursive
   git submodule update --init --recursive --checkout
   ```

3. Перейдите в `deploy`, подготовьте `.env` и запустите сборку. Скрипт сохраняет существующие пароли и токены.

   ```sh
   cd deploy
   sh init-env.sh
   sudo docker compose up -d --build
   ```

   В PowerShell используйте `.\init-env.ps1` и запускайте Docker без `sudo`.

4. Проверьте запуск.

   ```sh
   sudo docker compose ps -a
   curl -fsS http://127.0.0.1:8080/healthz
   curl -fsS http://127.0.0.1:8080/api/v1/catalog/categories
   ```

   После запуска `/healthz` вернёт `{"status":"ok"}`, каталог — JSON. Для `user-migrate` и `moderation-migrate` статус `Exited (0)` означает успешное завершение миграций.

Для повторного запуска из `deploy` достаточно `sudo docker compose up -d`. После `git pull` повторите шаги 2 и 3.

### Обновление подмодулей

Из корня Shelf синхронизируйте адреса и подтяните коммиты из веток подмодулей.

```sh
git submodule sync --recursive
git submodule update --init --recursive --remote --merge
```

Коммит Community `2e0ae5d` из ветки сервиса не компилируется. Если вы его подтянули, вернитесь к рабочей версии, закреплённой в Shelf, командой `git submodule update --init --recursive --checkout -- CommunityService`.

Для изображений укажите адрес S3, разные закрытые бакеты и ключи Catalog и Community в переменных `CATALOG_S3_*` и `COMMUNITY_S3_*`. Для Yandex Object Storage адрес обоих бакетов начинается с `https://storage.yandexcloud.net`. С пустыми настройками можно проверить API без загрузки изображений.

## Проверка обоих режимов

```sh
docker compose ps -a
docker compose exec nginx nginx -t
curl -fsS http://127.0.0.1:8080/healthz
curl -fsS 'http://127.0.0.1:8080/api/v1/users?q=shelf'
curl -fsS http://127.0.0.1:8080/api/v1/catalog/categories
curl -fsS http://127.0.0.1:8080/api/v1/communities
```

Для запроса с компьютера используйте `http://127.0.0.1:8080/api/v1`. Nginx сохраняет параметры запроса, убирает префикс перед User, Catalog, Collection и Moderation и сохраняет его для Community. Порты контейнеров сервисов и PostgreSQL доступны только в сетях Compose.

В локальном режиме Nginx маршрутизирует запросы редактирования коллекций, статусов и оценок в Collection. В проверенной версии Collection редактирование реализовано через `PUT /api/v1/collections/{id}` с параметрами запроса. Для `PATCH` обработчик отсутствует.

При инициализации тома PostgreSQL создаёт отдельную БД и роль для каждого сервиса. Контейнеры `user-migrate` и `moderation-migrate` применяют SQL из той же версии сервисов и штатно завершаются с кодом 0. В ZIP он находится в `migrations/`. Catalog и Collection применяют миграции EF Core при старте, Community использует Flyway. При подключении существующего тома изменение переменных паролей требует смены паролей ролей в PostgreSQL.

Ответ `/healthz` проверяет только Nginx. Дождитесь запуска API. Для диагностики выполните `docker compose logs --tail 60 user-migrate moderation-migrate` или укажите имя нужного сервиса. Не публикуйте содержимое `.env`, вывод полного `docker compose config` и логи с приватными данными.

## Подключение по HTTPS из клона Shelf

Укажите `TLS_DIR` с файлами `fullchain.pem` и `privkey.pem` для домена API. Шлюз слушает порт `443` по умолчанию. Для другого порта используйте `GATEWAY_TLS_PORT`.

```sh
docker compose -f compose.yaml -f compose.override.yaml -f compose.tls.yaml config --quiet
docker compose -f compose.yaml -f compose.override.yaml -f compose.tls.yaml up -d --build
```

Маршруты заявок Catalog и маршруты Collection доступны только через локальный HTTP, пока проверка пользовательской авторизации в этих сценариях не исправлена. Просмотр каталога по HTTPS доступен. Внутренние вызовы идут напрямую между контейнерами по именам сервисов с токенами из `.env`.

Для Messaging задайте `MESSAGING_IMAGE` и `MESSAGING_DB_PASSWORD` и добавьте `-f compose.messaging.yaml`. Для уже инициализированного тома PostgreSQL потребуется отдельно создать БД и роль Messaging по образцу в [init.sql](postgres/init.sql).
