#!/usr/bin/env bash
# Installs the AnoAI gateway next to other things on an Ubuntu server with nginx and PHP 8.3-FPM.
#
#   bash install.sh           install, or update an earlier installation (keys and codes are kept)
#   bash install.sh --remove  take everything away again
#
# It adds files of its own and changes none that exist. It answers on port 8443 of the server's IP
# address, with a free Let's Encrypt certificate for that address, so no domain is needed.
set -Eeuo pipefail

VERSION=${ANOLIFE_VERSION:?Set ANOLIFE_VERSION to the commit to install}
PORT=8443
HOME_DIR=/opt/anolife
APP=$HOME_DIR/app
TLS=/etc/anolife-tls
POOL=/etc/php/8.3/fpm/pool.d/anolife.conf
SITE=/etc/nginx/conf.d/anolife.conf
UNITS=/etc/systemd/system
CERTBOT=$HOME_DIR/certbot/bin/certbot

say() { printf '\n\033[1m%s\033[0m\n' "$*"; }
stop() { printf '\n\033[31m%s\033[0m\n' "$*" >&2; exit 1; }

reload_web() {
    # Checked first: a mistake here must never stop the other websites.
    nginx -t -q && systemctl reload nginx
}

# Asks until a key works or is skipped. Leaves it in KEY. The key is never shown, nor visible in the process list.
ask_key() { # name, address that needs the key, header
    local odd status
    while true; do
        KEY=
        read -rsp "$1 API key, or just Enter to skip: " KEY </dev/tty; echo
        # Terminals can wrap pasted text in invisible codes, and copying can add spaces or quotes.
        KEY=${KEY//$'\e[200~'/}; KEY=${KEY//$'\e[201~'/}
        KEY=$(printf %s "$KEY" | tr -d "[:space:][:cntrl:]\"'\`")
        KEY=${KEY#GEMINI_API_KEY=}; KEY=${KEY#OPENROUTER_API_KEY=}
        if [ -z "$KEY" ]; then echo "  Skipped."; return; fi
        odd=$(printf %s "$KEY" | tr -d 'A-Za-z0-9._:/+=~-')
        if [ -n "$odd" ]; then
            echo "  That is not only a key: it has ${#KEY} characters, among them: $odd"
            echo "  Copy only the key itself and paste it again."
            continue
        fi
        echo "  Received ${#KEY} characters. Checking it with $1..."
        status=$(printf 'header = "%s%s"\n' "$3" "$KEY" | curl -s -m 20 -o /dev/null -w '%{http_code}' -K - "$2" || true)
        case $status in
            200) echo "  It works."; return ;;
            400 | 401 | 403) echo "  $1 does not accept this key. Copy it again, all of it, or press Enter to skip." ;;
            *) echo "  $1 could not be reached to check it (answer $status). Continuing with it."; return ;;
        esac
    done
}

remove() {
    set +e
    trap - ERR
    systemctl disable --now anolife-daily.timer >/dev/null 2>&1
    rm -f "$UNITS/anolife-daily.timer" "$UNITS/anolife-daily.service" "$SITE" "$POOL"
    systemctl daemon-reload
    reload_web
    php-fpm8.3 -t >/dev/null 2>&1 && systemctl reload php8.3-fpm
    if [ -f "$HOME_DIR/.opened-port" ]; then ufw delete allow $PORT/tcp >/dev/null; fi
    rm -rf "$HOME_DIR" "$TLS"
    userdel anolife >/dev/null 2>&1
    set -e
}

[ "$(id -u)" = 0 ] || stop "Run this as root."
if [ "${1:-}" = --remove ]; then
    remove
    say "The AnoAI gateway is gone. Your other sites and programs were not touched."
    exit
fi

say "1/7  Checking the server (nothing is changed yet)"
for tool in nginx php8.3 php-fpm8.3 composer curl tar ss openssl; do command -v $tool >/dev/null || stop "$tool is missing. Nothing was changed."; done
# Output is collected before searching it: "command | grep -q" can fail under pipefail although it matches,
# because grep stops reading early.
MODULES=$(php8.3 -m)
for module in curl mbstring pdo_sqlite dom openssl; do grep -qix $module <<<"$MODULES" || stop "PHP module $module is missing. Nothing was changed."; done
nginx -t -q || stop "The present nginx configuration has a mistake. Nothing was changed."
NGINX=$(nginx -T 2>/dev/null)
grep -qE '^\s*include\s+/etc/nginx/conf\.d/\*\.conf' <<<"$NGINX" || stop "nginx does not read /etc/nginx/conf.d. Nothing was changed."
IP=${ANOLIFE_IP:-$(ip -4 route get 1.1.1.1 | sed -n 's/.* src \([0-9.]*\).*/\1/p')}
[[ $IP =~ ^[0-9]+(\.[0-9]+){3}$ ]] || stop "The server's IP address was not found. Nothing was changed."
[[ $IP =~ ^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.|127\.|100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\.) && -z ${ANOLIFE_IP:-} ]] && \
    stop "This server only knows its private address ($IP). Run again with ANOLIFE_IP=your.public.address. Nothing was changed."
UPDATE=; [ -f "$APP/.env" ] && UPDATE=1
if [ -z "$UPDATE" ]; then
    [ -z "$(ss -tlnH "sport = :$PORT")" ] || stop "Port $PORT is already in use. Nothing was changed."
    for path in "$HOME_DIR" "$TLS" "$POOL" "$SITE"; do [ ! -e "$path" ] || stop "$path already exists. Nothing was changed."; done
fi
[ "$(df -m --output=avail /opt | tail -1)" -gt 1000 ] || stop "Less than 1 GB of disk is free. Nothing was changed."
[ "$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo)" -gt 300 ] || stop "Less than 300 MB of memory is available. Nothing was changed."
echo "Address: https://$IP:$PORT"

if [ -z "$UPDATE" ]; then
    # shellcheck disable=SC2154
    trap 'code=$?; printf "\n\033[31mStopped at line %s. Taking everything away again.\033[0m\n" "$LINENO"; remove; exit $code' ERR
    trap 'printf "\nCancelled. Taking everything away again.\n"; remove; exit 130' INT
fi

say "2/7  Your AI keys (what you type stays invisible and stays on this server)"
GEMINI=; ROUTER=
if [ -z "$UPDATE" ]; then
    ask_key "Gemini" "https://generativelanguage.googleapis.com/v1beta/models?pageSize=1" "x-goog-api-key: "; GEMINI=$KEY
    ask_key "OpenRouter" "https://openrouter.ai/api/v1/key" "Authorization: Bearer "; ROUTER=$KEY
    unset KEY
    [ -n "$GEMINI$ROUTER" ] || { echo "At least one key is needed."; false; }
else
    echo "Kept from before. Change them in $APP/.env, then run this installer again."
fi

say "3/7  Installing the program for a user of its own"
umask 027
id anolife >/dev/null 2>&1 || useradd --system --home-dir "$HOME_DIR" --shell /usr/sbin/nologin anolife
mkdir -p "$HOME_DIR"; chown root:anolife "$HOME_DIR"; chmod 750 "$HOME_DIR"
NEW=$(mktemp -d "$HOME_DIR/new.XXXXXX")
if [ -n "${ANOLIFE_ARCHIVE:-}" ]; then
    cp "$ANOLIFE_ARCHIVE" "$NEW/source.tar.gz"
else
    curl -fsSL "https://codeload.github.com/anollian-mushi/ano-life/tar.gz/$VERSION" -o "$NEW/source.tar.gz"
fi
tar -xzf "$NEW/source.tar.gz" -C "$NEW" --strip-components=2 --wildcards '*/backend/*'
rm "$NEW/source.tar.gz"
chown -R anolife:anolife "$NEW"
as_user() { (cd "$1" && shift && runuser -u anolife -- env HOME="$NEW/.home" COMPOSER_HOME="$NEW/.home" "$@"); }
as_user "$NEW" mkdir -p .home
as_user "$NEW" nice php8.3 "$(command -v composer)" install --no-dev --no-interaction --no-progress --optimize-autoloader --quiet
if [ -n "$UPDATE" ]; then
    cp -p "$APP/.env" "$NEW/.env"
    cp -p "$APP"/database/database.sqlite* "$NEW/database/"
else
    key() { sed -i "s|^$1=.*|$1=$2|" "$NEW/.env"; }
    cp "$NEW/.env.example" "$NEW/.env"
    key APP_ENV production; key APP_DEBUG false; key APP_URL "https://$IP:$PORT"; key LOG_LEVEL warning
    key APP_KEY "base64:$(openssl rand -base64 32)"
    key GEMINI_API_KEY "$GEMINI"; key OPENROUTER_API_KEY "$ROUTER"
    if [ -z "$GEMINI" ]; then key AI_DEFAULT_PROVIDER openrouter; fi
    as_user "$NEW" touch database/database.sqlite
fi
unset GEMINI ROUTER
rm -rf "$NEW/.home" "$NEW/tests"
# The program can write only its storage and database, not its own code or keys.
chown -R root:anolife "$NEW"
chmod -R u=rwX,g=rX,o= "$NEW"
chown -R anolife:anolife "$NEW/storage" "$NEW/database"
if [ -n "$UPDATE" ]; then rm -rf "$HOME_DIR/old"; mv "$APP" "$HOME_DIR/old"; fi
mv "$NEW" "$APP"; NEW=$APP
rm -rf "$HOME_DIR/old"
as_user "$APP" php8.3 artisan migrate --force --quiet
php8.3 "$APP/artisan" config:cache --quiet
php8.3 "$APP/artisan" route:cache --quiet
chown -R root:anolife "$APP/bootstrap/cache"; chmod -R u=rwX,g=rX,o= "$APP/bootstrap/cache"
chown -R anolife:anolife "$APP/storage"

say "4/7  Starting it: at most 2 processes, none while nobody asks"
cat > "$POOL" <<CONF
[anolife]
user = anolife
group = anolife
listen = /run/php/anolife.sock
listen.owner = www-data
listen.group = www-data
listen.mode = 0660
pm = ondemand
pm.max_children = 2
pm.process_idle_timeout = 15s
pm.max_requests = 200
request_terminate_timeout = 110s
php_admin_value[memory_limit] = 96M
php_admin_value[open_basedir] = $APP:/tmp
php_admin_value[disable_functions] = exec,shell_exec,system,passthru,popen,proc_open
php_admin_flag[expose_php] = off
CONF
chmod 644 "$POOL"
php-fpm8.3 -t 2>/dev/null || { echo "PHP refused the settings."; false; }
systemctl reload php8.3-fpm

say "5/7  Getting a free certificate for $IP from Let's Encrypt"
mkdir -p "$HOME_DIR/challenge" "$TLS"
# nginx, which runs as www-data, may pass through to the challenge and nothing else.
chmod 751 "$HOME_DIR"; chmod 755 "$HOME_DIR/challenge"
challenge_site() {
    cat <<CONF
# AnoAI gateway. Made by its installer; other sites are not affected.
server {
    listen 80;
    server_name $IP;
    location ^~ /.well-known/acme-challenge/ { root $HOME_DIR/challenge; default_type text/plain; }
    location / { return 404; }
}
CONF
}
if [ ! -f "$TLS/live/anolife/fullchain.pem" ]; then
    challenge_site > "$SITE"; chmod 644 "$SITE"
    reload_web; sleep 1
    mkdir -p "$HOME_DIR/challenge/.well-known/acme-challenge"; chmod -R 755 "$HOME_DIR/challenge"
    echo ready > "$HOME_DIR/challenge/.well-known/acme-challenge/test"; chmod 644 "$HOME_DIR/challenge/.well-known/acme-challenge/test"
    [ "$(curl -s --noproxy '*' -m 10 "http://$IP/.well-known/acme-challenge/test")" = ready ] || { echo "Another site answers for http://$IP, so the certificate can't be checked."; false; }
fi
# Kept apart from the certbot that other sites on this server use.
if [ ! -x "$CERTBOT" ]; then
    python3 -m venv "$HOME_DIR/certbot" 2>/dev/null || { rm -rf "$HOME_DIR/certbot"; apt-get install -y -q python3-venv >/dev/null; python3 -m venv "$HOME_DIR/certbot"; }
    "$HOME_DIR/certbot/bin/pip" install --quiet --no-cache-dir --disable-pip-version-check 'certbot>=5.4,<6'
fi
certbot_dirs=(--config-dir "$TLS" --work-dir "$HOME_DIR/certbot/work" --logs-dir "$HOME_DIR/certbot/logs")
if [ ! -f "$TLS/live/anolife/fullchain.pem" ]; then
    "$CERTBOT" certonly "${certbot_dirs[@]}" --non-interactive --agree-tos --register-unsafely-without-email --quiet \
        --cert-name anolife --required-profile shortlived --webroot --webroot-path "$HOME_DIR/challenge" --ip-address "$IP"
fi

say "6/7  Opening https on port $PORT"
{ challenge_site; cat <<CONF
limit_req_zone \$binary_remote_addr zone=anolife:1m rate=5r/s;
server {
    listen $PORT ssl;
    server_name $IP;
    ssl_certificate $TLS/live/anolife/fullchain.pem;
    ssl_certificate_key $TLS/live/anolife/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    server_tokens off;
    access_log off;
    client_max_body_size 1m;
    limit_req zone=anolife burst=20 nodelay;
    location ^~ /api/v1/ {
        include fastcgi_params;
        fastcgi_param SCRIPT_FILENAME $APP/public/index.php;
        fastcgi_param SCRIPT_NAME /index.php;
        fastcgi_pass unix:/run/php/anolife.sock;
        fastcgi_read_timeout 110s;
    }
    location / { return 404; }
}
CONF
} > "$SITE"; chmod 644 "$SITE"
reload_web
FIREWALL=$(command -v ufw >/dev/null && ufw status || true)
if grep -q '^Status: active' <<<"$FIREWALL" && ! grep -qE "^$PORT(/tcp)?\s" <<<"$FIREWALL"; then
    ufw allow $PORT/tcp >/dev/null; touch "$HOME_DIR/.opened-port"
fi
# The certificate lasts six days, so it is looked at twice a day.
cat > "$UNITS/anolife-daily.service" <<CONF
[Unit]
Description=AnoAI gateway: renew the certificate and tidy up
[Service]
Type=oneshot
Nice=15
ExecStart=$CERTBOT renew ${certbot_dirs[*]} --quiet --deploy-hook "nginx -t -q && systemctl reload nginx"
ExecStart=/usr/sbin/runuser -u anolife -- /usr/bin/php8.3 $APP/artisan anolife:tidy --quiet
CONF
cat > "$UNITS/anolife-daily.timer" <<CONF
[Unit]
Description=AnoAI gateway, twice a day
[Timer]
OnCalendar=*-*-* 04,16:20:00
RandomizedDelaySec=30m
Persistent=true
[Install]
WantedBy=timers.target
CONF
chmod 644 "$UNITS"/anolife-daily.*
systemctl daemon-reload
systemctl enable --now anolife-daily.timer >/dev/null 2>&1

say "7/7  Trying it out"
sleep 1
HEALTH=$(curl -fsS --noproxy '*' -m 20 "https://$IP:$PORT/api/v1/health" || true)
[[ $HEALTH == *'"ok"'* ]] || { echo "It does not answer over https."; false; }
echo "It answers over https."
trap - ERR INT
if [ -z "$UPDATE" ]; then
    CODE=$(as_user "$APP" php8.3 artisan anolife:connect owner@example.com)
    CODE=${CODE%%$'\n'*}
    echo "Asking the AI to say hello..."
    ANSWER=$(printf 'header = "Authorization: Bearer %s"\n' "$CODE" | curl -s --noproxy '*' -m 110 -K - -H 'Content-Type: application/json' -H 'Accept: application/json' \
        -d '{"task":"general","allow_fallback":true,"messages":[{"role":"user","content":"Say hello in five words."}]}' "https://$IP:$PORT/api/v1/ai/chat" || true)
    php8.3 -r '$a = json_decode($argv[1], true); echo isset($a["text"]) ? "AI ({$a["provider"]}, {$a["model"]}): ".trim($a["text"]) : "The AI did not answer: ".($a["error"]["message"] ?? "no reply"), "\n";' "$ANSWER"
    say "Finished. In AnoLife, open AnoAI settings and enter:"
    echo "  Server:       $IP:$PORT"
    echo "  Access code:  $CODE"
    echo
    echo "Treat the code like a password and do not send it to anyone. It is not shown again."
    echo "A new one: cd $APP && runuser -u anolife -- php8.3 artisan anolife:connect owner@example.com --revoke"
else
    say "Updated. Your access code still works."
fi
