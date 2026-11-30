# Конфигурация виртуальной машины devops-vm

Студент: Якушин Владимир Николаевич, группа ЭФБО-16-24

## 1. Параметры машины
- Объем оперативной памяти: 2048 МБ
- Количество ядер процессора: 2
- Объем дискового накопителя: 25 ГБ, динамически расширяемый (VDI)
- Гостевая ОС: Ubuntu Server 24.04.5 LTS

## 2. Сетевые интерфейсы
- Адаптер 1: NAT (`enp0s3`, адрес `10.0.2.15/24`) — обеспечивает доступ гостевой системы в Интернет для установки и обновления пакетов.
- Адаптер 2: Host-only (`enp0s8`, адрес `192.168.56.101/24`) — изолированный сегмент между хостовой системой и ВМ для доступа к веб-сервисам.

## 3. Правило проброса портов
- Имя: `ssh`, протокол: `TCP`, адрес хоста: `127.0.0.1`, порт хоста: `2222`, порт гостя: `2222` (первоначально `22`).

## 4. Учётные записи
- `student` (uid=1000): учётная запись первичной установки, входит в группу `sudo`.
- `devops` (uid=1001): управляющая учётная запись, входит в группу `sudo`, аутентификация строго по открытому ключу `ed25519` (`~/.ssh/authorized_keys`, права `600`, каталог `~/.ssh` права `700`).

## 5. Служба SSH
- Порт прослушивания: `2222` (юнит `ssh.socket` отключён, активирован `ssh.service`).
- Файл конфигурации: `/etc/ssh/sshd_config.d/99-hardening.conf` (резервная копия `/etc/ssh/sshd_config.backup`).
- Изменённые директивы:
  - `Port 2222`
  - `PermitRootLogin no`
  - `PasswordAuthentication no`
  - `PubkeyAuthentication yes`
  - `PermitEmptyPasswords no`
  - `MaxAuthTries 3`
  - `LoginGraceTime 30`
  - `AllowUsers devops`
  - `X11Forwarding no`
  - `ClientAliveInterval 300`
  - `ClientAliveCountMax 2`

## 6. Правила межсетевого экрана (UFW)
- Политики по умолчанию: `deny` (incoming), `allow` (outgoing).
- Разрешающие правила:
  - `2222/tcp`: `LIMIT` (SSH rate-limited)
  - `80/tcp`: `ALLOW` (HTTP)
  - `443/tcp`: `ALLOW` (HTTPS)
- Логирование: `medium`.

## 7. Снимки состояния
- `01-clean-install`: после установки ОС Ubuntu Server 24.04 и обновления пакетов.
- `02-keys-configured`: после создания учётной записи `devops`, настройки аутентификации по ключу и `~/.ssh/config`.
- `03-ssh-hardened`: после усиления защиты SSH, перевода на порт 2222 и проверки отказов.

## 8. Веб-сервер
- Устанавливаемый пакет: `nginx` (1.24.0 Ubuntu).
- Конфигурация ресурса: `/etc/nginx/sites-available/devops-site`, активирована символической ссылкой `/etc/nginx/sites-enabled/devops-site` (стандартный `default` отключён).
- Назначение блоков: порт `80` выполняет перенаправление `301 https://$host$request_uri`; порт `443 ssl` обслуживает `devops.local` (протоколы `TLSv1.2`, `TLSv1.3`).
- Каталог публикуемых файлов: `/var/www/devops-site`, владелец `devops:devops`, права `755` на каталоги и `644` на файлы (доставка через `rsync --chmod=D755,F644`).
- Журналы: `/var/log/nginx/devops-site.access.log`, `/var/log/nginx/devops-site.error.log`.
- Сертификат: `/etc/ssl/certs/devops.crt` (права `644`, срок действия 365 дней).
- Закрытый ключ: `/etc/ssl/private/devops.key` (права `600`, владелец `root`).
- Команда формирования сертификата:
  `sudo openssl req -x509 -nodes -days 365 -newkey rsa:2048 -keyout /etc/ssl/private/devops.key -out /etc/ssl/certs/devops.crt -subj "/CN=devops.local" -addext "subjectAltName=DNS:devops.local"`
