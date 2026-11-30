#!/usr/bin/env bash
set -uo pipefail

PASS=0; FAIL=0

check() {
    local desc="$1" expected="$2" actual="$3"
    if [[ "$actual" == "$expected" ]]; then
        echo "  [OK] $desc"; ((PASS++))
    else
        echo "  [FAIL] $desc (ожидалось: '$expected', получено: '$actual')"; ((FAIL++))
    fi
}

echo "Аудит конфигурации: $(hostname -f), $(date '+%Y-%m-%d %H:%M')"

echo "[1] Служба SSH"
check "Вход от имени root запрещён" "no" "$(sudo sshd -T | awk '/^permitrootlogin/{print $2}')"
check "Парольная аутентификация отключена" "no" "$(sudo sshd -T | awk '/^passwordauthentication/{print $2}')"
check "Порт отличен от 22" "yes" "$(sudo sshd -T | awk '/^port/{print ($2 != 22 ? "yes" : "no")}')"
check "MaxAuthTries равен 3" "3" "$(sudo sshd -T | awk '/^maxauthtries/{print $2}')"

echo "[2] Межсетевой экран"
check "Межсетевой экран активен" "active" "$(sudo ufw status | awk '/^Status:/{print $2}')"
check "Политика по умолчанию для входящего трафика равна deny" "deny" "$(sudo ufw status verbose | grep -i '^Default:' | awk '{print $2}' | tr -d ',')"

echo "[3] Учётные записи"
awk -F: '$3>=1000 && $3<65534 {printf "  %s (uid=%s)\n",$1,$3}' /etc/passwd

echo "[4] Веб-сервер"
check "Служба nginx активна" "active" "$(systemctl is-active nginx)"
check "Конфигурация nginx корректна" "ok" "$(sudo nginx -t >/dev/null 2>&1 && echo 'ok' || echo 'fail')"
check "Сертификат действует не менее 30 дней" "ok" "$(openssl x509 -in /etc/ssl/certs/devops.crt -noout -checkend $((30*86400)) >/dev/null 2>&1 && echo 'ok' || echo 'fail')"
check "Нет файлов, доступных для записи всем" "0" "$(find /var/www/devops-site -perm -o+w | wc -l)"
check "Права закрытого ключа равны 600" "600" "$(sudo stat -c '%a' /etc/ssl/private/devops.key)"


echo "[5] Контейнеризация"
check "Служба docker активна" "active" "$(systemctl is-active docker)"
check "Контейнер СУБД в состоянии healthy" "healthy" "$(docker inspect -f '{{.State.Health.Status}}' app-db-1 2>/dev/null || echo 'missing')"
check "Порты 5000 и 5432 не открыты на 0.0.0.0" "0" "$(ss -tln | awk '$4 ~ /:(5000|5432)$/ && $4 !~ /^127\.0\.0\.1:/' | wc -l)"
check "Права файла ~/app/.env равны 600" "600" "$(stat -c '%a' ~/app/.env 2>/dev/null || echo 'missing')"


echo "[6] Контрольная работа № 2"
check "Контейнер redis в состоянии healthy" "healthy" "$(docker inspect -f '{{.State.Health.Status}}' "$(docker compose --project-directory ~/kr2 ps -q redis)" 2>/dev/null || echo 'missing')"
check "Порт 8002 опубликован только на 127.0.0.1" "127.0.0.1:8002" "$(docker compose --project-directory ~/kr2 port app 8002 2>/dev/null || echo 'missing')"
check "Права файла ~/kr2/.env равны 600" "600" "$(stat -c '%a' ~/kr2/.env 2>/dev/null || echo 'missing')"
check "Сертификат kr2.crt действует не менее 30 дней" "ok" "$(openssl x509 -in /etc/ssl/certs/kr2.crt -noout -checkend $((30*86400)) >/dev/null 2>&1 && echo 'ok' || echo 'fail')"
check "Ресурс kr2 активирован в Nginx" "ok" "$(test -L /etc/nginx/sites-enabled/kr2 && echo 'ok' || echo 'fail')"

echo "Пройдено: $PASS, не пройдено: $FAIL"
[[ $FAIL -eq 0 ]] && exit 0 || exit 1
