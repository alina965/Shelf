# Полка

Мобильное приложение для коллекционирования. Серверный стенд включает User, Moderation, Catalog, Collection, Community, PostgreSQL и Nginx.

## Локальный запуск после клонирования

Для команд ниже нужны WSL, Docker с Linux-контейнерами, Docker Compose 2.24.4 или новее и Buildx. Если Docker доступен без `sudo`, его можно опустить.

1. Откройте в WSL корень клона Shelf, где находится `.gitmodules`.
2. Синхронизируйте адреса и загрузите закреплённые версии подмодулей.

   ```sh
   git submodule sync --recursive
   git submodule update --init --recursive --remote --checkout
   ```

3. Перейдите в `deploy`, создайте `.env` и запустите сборку.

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

Для повторного запуска из `deploy` достаточно `sudo docker compose up -d`. После `git pull` повторите шаги 2 и 3. Для `git submodule update --init --recursive --remote --merge` см. [обновление подмодулей](deploy/README.md#обновление-подмодулей).

## Запустить стенд для тестирования

Понадобятся Docker с Linux-контейнерами и Compose 2.24.4 или новее. Запустите Docker перед началом.

1. Откройте [Actions → Shelf backend](https://github.com/alina965/Shelf/actions/workflows/backend.yml), выберите успешную сборку нужного коммита `develop`. В **Artifacts** скачайте `shelf-sha-…`, распакуйте ZIP в отдельную папку и откройте в ней терминал. В архиве есть только файлы развёртывания. Git, подмодули и SDK не нужны.
2. Для закрытых пакетов выполните `docker login ghcr.io -u ВАШ_ЛОГИН`. В поле пароля введите личный токен GitHub **classic** с правом `read:packages`. Для общедоступных образов вход можно пропустить.
3. Подготовьте `.env`. В PowerShell выполните `.\init-env.ps1`, в Linux, macOS или WSL — `sh init-env.sh`.
4. Скачайте образы и запустите стенд.

```sh
docker compose pull
docker compose up -d --no-build
docker compose ps -a
```

Проверьте [Nginx](http://127.0.0.1:8080/healthz) и [каталог через API](http://127.0.0.1:8080/api/v1/catalog/categories). Сервисы могут запускаться дольше шлюза. [Обновление, миграции, настройка хранилища и локальная сборка](deploy/README.md).

## Как выпускается версия

[Workflow](.github/workflows/backend.yml) запускается при каждом push в `develop`. Четыре серверных подмодуля берутся по SHA из дерева Shelf. Обновление ветки отдельного сервиса попадёт в сборку после обновления указателя подмодуля в `develop`. Android и iOS для сборки не загружаются.

Для ручного запуска выберите **Actions → Shelf backend → Run workflow**. Workflow собирает `develop`. Повторить запуск можно кнопкой **Re-run all jobs**. Для нового запуска также можно отправить уникальный тег на текущую вершину `develop` из клона Shelf.

```sh
git fetch origin develop
git push origin refs/remotes/origin/develop:refs/tags/shelf-build-001
```

Для следующего запуска выберите новое имя с префиксом `shelf-build-`. Сборка по тегу проверяет, что он указывает на текущий `develop`.

Пять образов получают общий тег `sha-<полный SHA Shelf>-<run_id>-<run_attempt>` и метки OCI `source`, `revision`, `version`. Например, адрес образа User имеет вид `ghcr.io/alina965/shelf/user:<тег>`. В сводке успешного запуска есть ссылка на архив, коммит Shelf и список версий подмодулей и образов.

Сначала Actions собирает все образы и дважды поднимает тестовый стенд, проверяя миграции и ответы пяти сервисов через Nginx. Затем публикует образы, после чего загружает ZIP. При сбое публикации часть новых тегов может существовать в GHCR. Для тестирования выбирайте ZIP успешного запуска. Теги прошлых сборок сохраняются, общие изменяемые теги `latest` и `develop` не используются.

### Доступ и диагностика

- Workflow публикует через встроенный `GITHUB_TOKEN` с `contents: read` и `packages: write`. Личные токены участников в Secrets не требуются.
- До первой публикации каждый образ получает `org.opencontainers.image.source=https://github.com/alina965/Shelf` для [наследования прав Shelf](https://docs.github.com/en/packages/learn-github-packages/configuring-a-packages-access-control-and-visibility). Видимость пакетов настраивается отдельно. Если участник не может скачать образ, владелец проверяет **Package settings → Inherit access from repository** или выдаёт участнику **Read**. Для ранее созданного пакета проверьте также **Manage Actions access → Shelf → Write**.
- При сбое откройте красный шаг задания **backend**. Для подмодулей проверьте доступность SHA, для сборки найдите сервис и команду с ошибкой, для проверки стенда — имя БД либо путь и полученный HTTP-код. При `denied` на публикации проверьте права пакета и политики Actions. После исправления повторите запуск.
- Доступ к [GHCR через Docker](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry) настраивается через `docker login`. Не помещайте токен в `.env`, Dockerfile или параметры сборки.
