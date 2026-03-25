# Деплой Messenger

## Вариант А — с Windows (PowerShell)

```powershell
# Первый деплой (устанавливает Docker на сервере)
.\deploy.ps1 -Server 1.2.3.4 -User root -FirstDeploy

# Обновление (пересобирает только API + Web, БД не трогает)
.\deploy.ps1 -Server 1.2.3.4 -User root

# С SSH ключом
.\deploy.ps1 -Server 1.2.3.4 -User root -KeyFile ~/.ssh/id_rsa

# Только перезапустить контейнеры без пересборки
.\deploy.ps1 -Server 1.2.3.4 -User root -SkipBuild
```

## Вариант Б — прямо на Ubuntu сервере

```bash
# 1. Скопировать архив на сервер
scp messenger_phase1_v2.zip root@1.2.3.4:/root/

# 2. Зайти на сервер
ssh root@1.2.3.4

# 3. Распаковать и запустить
unzip messenger_phase1_v2.zip
cd messenger
sudo bash server/scripts/server-deploy.sh --first-deploy --domain trydev.tech

# Последующие обновления:
sudo bash server/scripts/server-deploy.sh
```

## После деплоя

```bash
# Логи в реальном времени
docker compose logs api -f

# Статус всех контейнеров
docker compose ps

# Перезапуск одного сервиса
docker compose restart api

# Бэкап PostgreSQL
docker compose exec postgres pg_dump -U messenger messenger > backups/db_$(date +%Y%m%d).sql
```

## Полезные адреса после запуска

| Что | Адрес |
|-----|-------|
| Web клиент | http://ВАШ_IP |
| API Health | http://ВАШ_IP:8080/health |
| Swagger | http://ВАШ_IP:8080/swagger |
