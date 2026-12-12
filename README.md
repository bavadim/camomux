# CamoMux

Один контейнер на VPS и VPN для всей домашней сети через OpenWrt. В LuCI можно переключать VLESS REALITY, Trojan и Shadowsocks, отключать VPN и задавать домены для прямого доступа.

## 1. Сервер

Нужны Linux **amd64**, [Docker](https://docs.docker.com/engine/install/), `curl`, `openssl`, домен с A-записью на VPS и [сертификат TLS](https://certbot.eff.org/instructions). По умолчанию контейнер занимает TCP-порты 443, 8443 и 22002.

Если VPS не видит GHCR, перенесите на него [архив образа](https://github.com/bavadim/camomux/releases/download/v0.1.1/camomux-0.1.1-linux-amd64.tar.gz) и [контрольную сумму](https://github.com/bavadim/camomux/releases/download/v0.1.1/camomux-0.1.1-linux-amd64.tar.gz.sha256). Перед установкой выполните `sha256sum -c camomux-0.1.1-linux-amd64.tar.gz.sha256 && docker load -i camomux-0.1.1-linux-amd64.tar.gz`.

Замените `vpn.example.org` своим доменом и выполните блок один раз в Bash от root. Он скопирует сертификат Certbot, создаст ключи и пароли и запустит [образ CamoMux](https://github.com/users/bavadim/packages/container/package/camomux).

```bash
(
set -eu
umask 077
domain=vpn.example.org
image=ghcr.io/bavadim/camomux:0.1.1
mkdir -m 700 /etc/camomux
cd /etc/camomux
curl -fsSLo run https://raw.githubusercontent.com/bavadim/camomux/v0.1.1/server/run
echo '96a88b20f856c7c1d2d497aa44583f1b6755d393e4bbf879122ccf272e4705a6  run' | sha256sum -c -
install -m 640 -g 65534 /etc/letsencrypt/live/"$domain"/{fullchain,privkey}.pem .

generate() { docker run --rm --entrypoint sing-box "$image" generate "$1"; }
pair=$(generate reality-keypair)
echo "$pair" | awk '/^PublicKey:/ {print $2}' > public.key
cat > server.env <<EOF
VLESS_SNI=$domain
VLESS_UUID=$(generate uuid)
REALITY_PRIVATE_KEY=$(echo "$pair" | awk '/^PrivateKey:/ {print $2}')
SHORT_ID=$(openssl rand -hex 8)
TROJAN_PASSWORD=$(openssl rand -hex 32)
SS_PASSWORD=$(openssl rand -hex 32)
EOF
CM_IMAGE="$image" bash run
)
```

Через 30 секунд команда `docker inspect -f '{{.State.Health.Status}}' camomux` должна вернуть `healthy`. Разрешите вход на выбранный TCP-порт в файрволе VPS. После продления сертификата обновите оба PEM-файла в `/etc/camomux` и пересоздайте контейнер с прежним `server.env`.

## 2. Роутер

На OpenWrt 25.12 с LuCI подключитесь по SSH как root. Команды установят [два APK из релиза](https://github.com/bavadim/camomux/releases/tag/v0.1.1) — службу и страницу LuCI.

```sh
(
set -e
apk update
apk add sing-box kmod-tun ucode ucode-mod-uci luci-base
cd "$(mktemp -d)"
url=https://github.com/bavadim/camomux/releases/download/v0.1.1
for f in camomux-0.1.1-r1.apk luci-app-camomux-0.1.1-r1.apk camomux.pem SHA256SUMS; do
    wget -q "$url/$f"
done
echo '3ee7f8f0140acc7b0c587698801ce2b076d5e3ec77990caf8ad94bc9c3eb63c8  camomux.pem' | sha256sum -c -
sha256sum -c SHA256SUMS
apk --keys-dir "$PWD" --no-network --repositories-file /dev/null add ./*.apk
/etc/init.d/camomux enable
/etc/init.d/camomux start
/etc/init.d/rpcd reload
)
```

## 3. Подключение

В **Network → CamoMux → Gateways** добавьте профиль `home`. Укажите IP сервера, например `203.0.113.10`, и свой домен в **Server name**. Значения для выбранного протокола возьмите на VPS из `/etc/camomux/`.

| Протокол | TCP | Что указать в LuCI |
|---|---:|---|
| VLESS REALITY | 443 | UUID из `VLESS_UUID`, публичный ключ из `public.key`, Short ID из `SHORT_ID` |
| Trojan | 8443 | Пароль из `TROJAN_PASSWORD` |
| Shadowsocks | 22002 | Пароль из `SS_PASSWORD` |

Переменные хранятся в [`server.env`](server/server.env.example). Закрытый ключ REALITY оставьте на сервере.

Сохраните профиль, выберите `home` в **Active profile** и включите **Use VPN**. Для обычной LAN оставьте **Automatic** и `br-lan`. Нажмите **Save & Apply**.

С устройства за роутером [проверьте внешний адрес](https://www.cloudflare.com/cdn-cgi/trace). В строке `ip=` должен быть адрес выхода VPS. В режиме **Automatic** при остановке VPN возможен прямой выход в интернет.
