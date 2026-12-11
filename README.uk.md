# mikrotik-reticulum

[English](README.md) | [Русский](README.ru.md) | **Українська** | [Polski](README.pl.md)

Транспортний вузол [Reticulum](https://reticulum.network/) (`rnsd`) і, за бажанням,
LXMF propagation node (`lxmd`) для контейнерів MikroTik RouterOS 7. Архітектури:
arm64, arm (v7), x86 (amd64).

```
ghcr.io/kernelorg/mikrotik-reticulum:latest
```

Версія образу збігається з версією пакета [rns](https://pypi.org/project/rns/),
нові версії збираються автоматично.

## Встановлення з магазину застосунків (RouterOS 7.22+)

```
/app/settings set app-store-urls="https://raw.githubusercontent.com/kernelorg/mikrotik-apps/main/apps.yaml"
```

Встановіть `reticulum`. Точки входу вже задані в `RNS_PEERS`, змінити їх:

```
/app/set reticulum environment="reticulum:RNS_PEERS=188.166.83.139:4242 193.26.158.230:4965"
```

## Встановлення вручну

```
/interface/veth/add name=veth-rns address=172.17.0.4/24 gateway=172.17.0.1
/interface/bridge/add name=containers
/ip/address/add address=172.17.0.1/24 interface=containers
/interface/bridge/port/add bridge=containers interface=veth-rns
/ip/firewall/nat/add chain=srcnat action=masquerade src-address=172.17.0.0/24
/ip/firewall/nat/add chain=dstnat action=dst-nat protocol=tcp dst-port=4242 \
    dst-address=192.168.88.1 to-addresses=172.17.0.4 to-ports=4242

/container/mounts/add list=RNS src=disk1/reticulum dst=/var/lib/reticulum
/container/envs/add list=RNS key=RNS_PEERS value="188.166.83.139:4242 193.26.158.230:4965"
/container/config/set registry-url=https://ghcr.io tmpdir=disk1/tmp
/container/add remote-image=kernelorg/mikrotik-reticulum:latest interface=veth-rns \
    root-dir=disk1/images/reticulum mountlists=RNS envlists=RNS name=reticulum \
    logging=yes start-on-boot=yes
/container/start reticulum
```

Без доступу до registry завантажте `mikrotik-reticulum-<версія>-<arch>.tar` з
[Releases](https://github.com/kernelorg/mikrotik-reticulum/releases) і вкажіть
`file=` замість `remote-image=`.

Стан: `/container/shell reticulum cmd="rnstatus"`.

## Клієнти в LAN

Sideband, MeshChat, Nomad Network або `~/.reticulum/config` на комп'ютері:

```
[[Home router]]
  type = TCPClientInterface
  enabled = yes
  target_host = 192.168.88.1
  target_port = 4242
```

TCP-сервер працює в режимі `gateway`: вузол сам шукає шляхи, які запитують
клієнти, навіть якщо адресу ще ніхто не анонсував. Тому дзвінок з одного клієнта
з LAN на іншого проходить, навіть якщо абонент не анонсував адресу для дзвінків.
У режимі `full` вузол відповідає лише з кешу анонсів.

## Налаштування

`/var/lib/reticulum/config` збирається під час кожного запуску: база зі змінних
оточення, поверх неї в порядку імен накладаються всі
`/var/lib/reticulum/config.d/*.conf`. У файлі перевизначення ключ замінює такий
самий ключ, нова секція `[[...]]` додає інтерфейс, а `enabled = no` вимикає
інтерфейс із бази.

```
# /var/lib/reticulum/config.d/10-local.conf
[logging]
  loglevel = 5
[interfaces]
  [[Peer 2 193.26.158.230]]
    enabled = no
  [[Packet radio TNC]]
    type = TCPClientInterface
    enabled = yes
    kiss_framing = yes
    target_host = 192.168.88.50
    target_port = 8001
```

| Змінна | За замовчуванням | |
|--------|------------------|-|
| `RNS_PEERS` | — | точки входу `host:port` через пробіл або `;` (не через кому), IPv6 як `[addr]:port` |
| `RNS_LISTEN_PORT` | `4242` | TCP-сервер для клієнтів із LAN, `0` — вимкнено |
| `RNS_LISTEN_MODE` | `gateway` | режим цього сервера: `gateway`, `full`, `access_point`, `roaming`, `boundary` |
| `RNS_TRANSPORT` | `yes` | пересилати трафік інших вузлів |
| `RNS_DISCOVER` | `no` | дізнаватися про інтерфейси з мережі |
| `RNS_AUTOCONNECT` | `0` | скільки знайдених інтерфейсів підключати |
| `RNS_AUTOINTERFACE` | `no` | AutoInterface (локальний multicast) |
| `RNS_LOGLEVEL` | `4` | 0–7 |
| `LXMD_PROPAGATION` | `0` | `1` — запустити LXMF propagation node |
| `RNS_RNODE_PORT` | — | RNode: `/dev/ttyACM0`, `tcp://<host>` або `ble://<ім'я>` |
| `RNS_RNODE_FREQUENCY` | — | Гц, обов'язкова разом із `RNS_RNODE_PORT` |
| `RNS_RNODE_BANDWIDTH` / `TXPOWER` / `SF` / `CR` | `125000` / `7` / `8` / `5` | параметри LoRa |

Точки входу: [directory.rns.recipes](https://directory.rns.recipes/), [rmap.world](https://rmap.world/).

## LoRa

RNode підключається трьома способами:

- через мережу: `RNS_RNODE_PORT=tcp://192.168.88.60` для RNode на Wi-Fi або Ethernet, USB не потрібен;
- через USB: передайте послідовний порт у контейнер (`devices=`) і вкажіть `RNS_RNODE_PORT=/dev/ttyACM0`;
- `ble://<ім'я>`, якщо є Bluetooth.

KISS-TNC у мережі підключається файлом перевизначення з `TCPClientInterface` і
`kiss_framing = yes` (приклад вище).

Частоти й обмеження потужності для вашої країни:
[частотні плани LoRa за країнами](https://www.thethingsnetwork.org/docs/lorawan/frequencies-by-country/).

## Ліцензія

Файли контейнера: [MIT](LICENSE). Reticulum поширюється під
[Reticulum License](https://github.com/markqvist/Reticulum/blob/master/LICENSE).
