# Развёртывание «Полки»

Compose собирает User и Moderation из `UserAndModerationService`, Catalog из `CatalogService`, Collection из `CollectionService`, Community из `CommunityService`. Исходники Android и iOS подключены как отдельные подмодули.

Community зафиксирован на `7c10cd8`. Следующий коммит `2e0ae5d` не компилируется из-за вызова `CommunityCursor.afterId()`.

## Запуск локально

1. В каталоге `Shelf` выполните `git submodule update --init --recursive`.
2. В `deploy` скопируйте `.env.example` в `.env`. Для каждого пароля и токена задайте отдельную случайную hex-строку, например с помощью `openssl rand -hex 32`. Буквы и цифры в паролях можно подставлять в строки подключения без дополнительного экранирования.
3. Для изображений укажите адрес S3, разные закрытые бакеты и ключи Catalog и Community в переменных `CATALOG_S3_*` и `COMMUNITY_S3_*`. Для Yandex Object Storage адрес обоих бакетов начинается с `https://storage.yandexcloud.net`. С пустыми настройками можно проверить API без загрузки изображений.

Нужны Docker с Linux-контейнерами и Docker Compose 2.24.4 или новее. Команды запуска выполняются из каталога `deploy`.

```sh
docker compose config --quiet
docker compose up -d --build
docker compose ps -a
docker compose exec nginx nginx -t
curl -fsS http://127.0.0.1:8080/healthz
curl -fsS 'http://127.0.0.1:8080/api/v1/users?q=shelf'
curl -fsS http://127.0.0.1:8080/api/v1/catalog/categories
curl -fsS http://127.0.0.1:8080/api/v1/communities
```

Для запроса с компьютера используйте `http://127.0.0.1:8080/api/v1`. Nginx сохраняет параметры запроса, убирает префикс перед User, Catalog, Collection и Moderation и сохраняет его для Community. Порты контейнеров сервисов и PostgreSQL доступны только в сетях Compose.

При инициализации тома PostgreSQL создаёт отдельную БД и роль для каждого сервиса. Контейнеры `user-migrate` и `moderation-migrate` применяют SQL из подмодулей и штатно завершаются после выполнения. Catalog и Collection применяют миграции EF Core при старте, Community использует Flyway. При подключении существующего тома изменение переменных паролей требует смены паролей ролей в PostgreSQL.

## Подключение по HTTPS

Укажите `TLS_DIR` с файлами `fullchain.pem` и `privkey.pem` для домена API. Шлюз слушает порт `443` по умолчанию. Для другого порта используйте `GATEWAY_TLS_PORT`.

```sh
docker compose -f compose.yaml -f compose.tls.yaml config --quiet
docker compose -f compose.yaml -f compose.tls.yaml up -d --build
```

Catalog для заявок и Collection для доступа к коллекциям пока используют тестовую идентификацию. Эти маршруты доступны через локальный HTTP и закрыты в конфигурации HTTPS. Просмотр каталога по HTTPS доступен. Текущий Catalog также ещё не обслуживает внутренние маршруты, которые вызывают Moderation, Collection и Community для решений по заявкам и проверки объектов. Шлюз не подменяет эти обработчики.

Для Messaging задайте `MESSAGING_IMAGE` и `MESSAGING_DB_PASSWORD` и добавьте `-f compose.messaging.yaml`. Для уже инициализированного тома PostgreSQL потребуется отдельно создать БД и роль Messaging по образцу в [init.sql](postgres/init.sql).
