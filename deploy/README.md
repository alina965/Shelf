# Развёртывание «Полки»

## Тестовый стенд из готовых образов

Нужны Docker с Linux-контейнерами и Docker Compose 2.24.4 или новее. Образы сервисов собираются для `linux/amd64`. На ARM требуется поддержка эмуляции amd64 в Docker.

1. В [Actions → Shelf backend](https://github.com/alina965/Shelf/actions/workflows/backend.yml) скачайте из **Artifacts** выбранного успешного запуска ZIP `shelf-sha-…`. Распакуйте в отдельную папку, откройте в ней терминал. В архиве должны быть оба файла `compose.yaml` и `compose.override.yaml`. Compose автоматически читает их вместе. В архиве второй файл фиксирует версию пяти образов.
2. Для закрытых пакетов выполните `docker login ghcr.io -u ВАШ_ЛОГИН`. Введите [личный токен GitHub classic](https://github.com/settings/tokens/new?scopes=read:packages) с правом `read:packages` в запросе пароля. Пользователю нужен доступ **Read** к пакетам Shelf.
3. Сгенерируйте секреты один раз. В PowerShell выполните `docker run --rm -v .:/work -w /work postgres:16-alpine sh init-env.sh`. В Linux, macOS или WSL — `sh init-env.sh`. Существующий `.env` сохраняется. При необходимости измените в нём `GATEWAY_PORT` до запуска.

```sh
docker compose config --quiet
docker compose pull
docker compose up -d --no-build
docker compose ps -a
```

### Обновление и возврат к предыдущей версии

Сохраните предыдущий ZIP и резервную копию БД. Распакуйте новый ZIP в **новую папку**, скопируйте туда свой прежний `.env` и при необходимости файлы из `env/`. Сравните с новой `.env.example`. Выполните в новой папке `docker compose pull`. Когда все образы скачаны, остановите стенд в старой папке командой `docker compose down` и в новой выполните `docker compose up -d --no-build`. Сохраняйте имя проекта `shelf` и тома. Флаг `-v` удаляет данные.

Для возврата остановите стенд и запустите предыдущий комплект с тем же `.env`. При несовместимых изменениях схемы понадобится резервная копия базы. Каждый запуск Actions имеет отдельную версию. Её можно посмотреть через `docker compose config --images`. Сохраните нужный ZIP до истечения срока хранения артефакта на GitHub.

## Локальная сборка для разработчиков

После клонирования Shelf или обновления через `git pull` выполните из корня репозитория обе команды. Они синхронизируют адреса, загружают исходники в каталоги подмодулей и подтягивают изменения из их веток.

```sh
git submodule sync --recursive
git submodule update --init --recursive --remote --merge
```

Чтобы собрать версии, зафиксированные в Shelf и используемые в CI, выполните `git submodule update --init --recursive --checkout` вместо обновления с `--remote --merge`. Коммит Community `2e0ae5d` из ветки сервиса не компилируется. Если вы уже выполнили обновление с `--remote`, вернитесь к закреплённой версии Community командой `git submodule update --init --recursive --checkout -- CommunityService`. Перед переключением сохраните свои локальные изменения, если они есть.

Файл `compose.override.yaml` задаёт контексты сборки и подключает SQL из подмодулей. Перейдите в `deploy`. При первом запуске создайте `.env` как в шаге 3 выше, затем выполните команды Compose.

```sh
cd deploy
# При первом запуске создайте .env по инструкции выше.
docker compose config --quiet
docker compose up -d --build
```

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

В локальном режиме Nginx маршрутизирует `PATCH /api/v1/collections/{id}` и операции со статусами и оценками по `/api/v1/users/me/objects/{object_id}` в Collection. В текущей версии Collection для редактирования есть обработчик `PUT /api/v1/collections/{id}`. Обработчики для `PATCH`, получения взаимодействия с объектом, изменения статуса и оценки ещё отсутствуют.

При инициализации тома PostgreSQL создаёт отдельную БД и роль для каждого сервиса. Контейнеры `user-migrate` и `moderation-migrate` применяют SQL из той же версии сервисов и штатно завершаются с кодом 0. В ZIP он находится в `migrations/`. Catalog и Collection применяют миграции EF Core при старте, Community использует Flyway. При подключении существующего тома изменение переменных паролей требует смены паролей ролей в PostgreSQL.

Ответ `/healthz` проверяет только Nginx. Дождитесь запуска API. Для диагностики выполните `docker compose logs --tail 60 user-migrate moderation-migrate` или укажите имя нужного сервиса. Не публикуйте содержимое `.env`, вывод полного `docker compose config` и логи с приватными данными.

## Подключение по HTTPS из клона Shelf

Укажите `TLS_DIR` с файлами `fullchain.pem` и `privkey.pem` для домена API. Шлюз слушает порт `443` по умолчанию. Для другого порта используйте `GATEWAY_TLS_PORT`.

```sh
docker compose -f compose.yaml -f compose.override.yaml -f compose.tls.yaml config --quiet
docker compose -f compose.yaml -f compose.override.yaml -f compose.tls.yaml up -d --build
```

Catalog для заявок и Collection для доступа к коллекциям пока используют тестовую идентификацию. Эти маршруты доступны через локальный HTTP и закрыты в конфигурации HTTPS. Просмотр каталога по HTTPS доступен. Текущий Catalog также ещё не обслуживает внутренние маршруты, которые вызывают Moderation, Collection и Community для решений по заявкам и проверки объектов. Шлюз не подменяет эти обработчики.

Для Messaging задайте `MESSAGING_IMAGE` и `MESSAGING_DB_PASSWORD` и добавьте `-f compose.messaging.yaml`. Для уже инициализированного тома PostgreSQL потребуется отдельно создать БД и роль Messaging по образцу в [init.sql](postgres/init.sql).
