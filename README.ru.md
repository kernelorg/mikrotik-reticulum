# mikrotik-reticulum

[English](README.md) | **Русский** | [Українська](README.uk.md) | [Polski](README.pl.md)

Транспортный узел [Reticulum](https://reticulum.network/) (`rnsd`) и, по желанию,
LXMF propagation node (`lxmd`) для контейнеров MikroTik RouterOS 7. Архитектуры:
arm64, arm (v7), x86 (amd64).

```
ghcr.io/kernelorg/mikrotik-reticulum:latest
```

Версия образа совпадает с версией пакета [rns](https://pypi.org/project/rns/),
новые версии собираются автоматически.

## Установка из магазина приложений (RouterOS 7.22+)

```
/app/settings set app-store-urls="https://raw.githubusercontent.com/kernelorg/mikrotik-apps/main/apps.yaml"
```

Установите `reticulum`. Точки входа уже заданы в `RNS_PEERS`, поменять их:

```
/app/set reticulum environment="reticulum:RNS_PEERS=188.166.83.139:4242 193.26.158.230:4965"
```

## Ручная установка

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

Без доступа к registry скачайте `mikrotik-reticulum-<версия>-<arch>.tar` из
[Releases](https://github.com/kernelorg/mikrotik-reticulum/releases) и укажите
`file=` вместо `remote-image=`.

Состояние: `/container/shell reticulum cmd="rnstatus"`.

## Клиенты в LAN

Sideband, MeshChat, Nomad Network или `~/.reticulum/config` на компьютере:

```
[[Home router]]
  type = TCPClientInterface
  enabled = yes
  target_host = 192.168.88.1
  target_port = 4242
```

TCP-сервер работает в режиме `gateway`: узел сам ищет пути, которые запрашивают
клиенты, даже если адрес ещё никто не анонсировал. Поэтому звонок с одного клиента
из LAN на другой проходит, даже если вызываемый не анонсировал адрес для звонков.
В режиме `full` узел отвечает только из кэша анонсов.

## Настройка

`/var/lib/reticulum/config` собирается при каждом старте: база из переменных
окружения, поверх неё по порядку имён накладываются все
`/var/lib/reticulum/config.d/*.conf`. В файле переопределения ключ заменяет такой
же ключ, новая секция `[[...]]` добавляет интерфейс, а `enabled = no` выключает
интерфейс из базы.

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

| Переменная | По умолчанию | |
|------------|--------------|-|
| `RNS_PEERS` | — | точки входа `host:port` через пробел или `;` (не через запятую), IPv6 как `[addr]:port` |
| `RNS_LISTEN_PORT` | `4242` | TCP-сервер для клиентов из LAN, `0` — выключен |
| `RNS_LISTEN_MODE` | `gateway` | режим этого сервера: `gateway`, `full`, `access_point`, `roaming`, `boundary` |
| `RNS_TRANSPORT` | `yes` | пересылать трафик других узлов |
| `RNS_DISCOVER` | `no` | узнавать интерфейсы из сети |
| `RNS_AUTOCONNECT` | `0` | сколько найденных интерфейсов подключать |
| `RNS_AUTOINTERFACE` | `no` | AutoInterface (локальный multicast) |
| `RNS_LOGLEVEL` | `4` | 0–7 |
| `LXMD_PROPAGATION` | `0` | `1` — запустить LXMF propagation node |
| `RNS_RNODE_PORT` | — | RNode: `/dev/ttyACM0`, `tcp://<host>` или `ble://<имя>` |
| `RNS_RNODE_FREQUENCY` | — | Гц, обязательна вместе с `RNS_RNODE_PORT` |
| `RNS_RNODE_BANDWIDTH` / `TXPOWER` / `SF` / `CR` | `125000` / `7` / `8` / `5` | параметры LoRa |

Точки входа: [directory.rns.recipes](https://directory.rns.recipes/), [rmap.world](https://rmap.world/).

## LoRa

RNode подключается тремя способами:

- по сети: `RNS_RNODE_PORT=tcp://192.168.88.60` для RNode на Wi-Fi или Ethernet, USB не нужен;
- по USB: передайте последовательный порт в контейнер (`devices=`) и укажите `RNS_RNODE_PORT=/dev/ttyACM0`;
- `ble://<имя>`, если есть Bluetooth.

KISS-TNC в сети подключается файлом переопределения с `TCPClientInterface` и
`kiss_framing = yes` (пример выше).

Частоты и ограничения мощности для вашей страны:
[частотные планы LoRa по странам](https://www.thethingsnetwork.org/docs/lorawan/frequencies-by-country/).

## Лицензия

Файлы контейнера: [MIT](LICENSE). Reticulum распространяется под
[Reticulum License](https://github.com/markqvist/Reticulum/blob/master/LICENSE).
