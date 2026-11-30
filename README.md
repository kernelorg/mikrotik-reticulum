# mikrotik-reticulum

[Reticulum](https://reticulum.network/) в контейнере для MikroTik: транспортный
узел `rnsd` и, по желанию, LXMF propagation node `lxmd`. Работает на RouterOS 7
с пакетом `container`, на arm64, arm и x86 (CHR).

```
ghcr.io/kernelorg/mikrotik-reticulum:latest
```

Версия образа совпадает с версией пакета [rns](https://pypi.org/project/rns/),
`lxmf` берётся самый свежий на момент сборки. Новые версии собираются автоматически.

Reticulum написан на Python, поэтому образ больше, чем у Yggdrasil: около 60 МБ
в распакованном виде. Python и модуль `cryptography` взяты из пакетов Alpine.

## Зачем он на роутере

Роутер становится постоянно включённым узлом Reticulum для всего дома:

- держит соединение с публичной сетью через TCP-точки входа;
- принимает подключения клиентов из LAN (Sideband, MeshChat, Nomad Network) на порт 4242;
- с `LXMD_PROPAGATION=1` хранит LXMF-сообщения для тех, кто сейчас не в сети;
- может работать с LoRa через RNode, подключённый по USB.

## Быстрый старт через /app

```
/app/settings set app-store-urls="https://raw.githubusercontent.com/kernelorg/mikrotik-apps/main/apps.yaml"
```

Найдите `reticulum` в списке приложений и запустите. Точки входа в сеть уже
прописаны в `RNS_PEERS`. Свои можно взять на
[directory.rns.recipes](https://directory.rns.recipes/) или [rmap.world](https://rmap.world/).

## Как подключить клиентов

В Sideband, MeshChat или в `~/.reticulum/config` на компьютере добавьте TCP-клиент
на адрес роутера:

```
[[Home router]]
  type = TCPClientInterface
  enabled = yes
  target_host = 192.168.88.1
  target_port = 4242
```

Порт 4242 приложение пробрасывает с роутера в контейнер.

## Настройки

Конфиг Reticulum генерируется из переменных окружения при каждом старте.
Если хотите править его руками, удалите из `/var/lib/reticulum/config` первую строку
(`# managed by entrypoint …`), и контейнер перестанет его перезаписывать.

| Переменная | По умолчанию | |
|------------|--------------|-|
| `RNS_PEERS` | пусто | точки входа `host:port` через пробел или `;` (не через запятую), IPv6 как `[addr]:port` |
| `RNS_LISTEN_PORT` | `4242` | TCP-сервер для клиентов из LAN, `0` выключает |
| `RNS_TRANSPORT` | `yes` | пересылать трафик других узлов |
| `RNS_DISCOVER` | `no` | узнавать о новых точках входа из сети |
| `RNS_AUTOCONNECT` | `0` | сколько найденных точек входа подключать автоматически |
| `RNS_AUTOINTERFACE` | `no` | AutoInterface; на мосту контейнеров соседей нет |
| `RNS_LOGLEVEL` | `4` | 0–7 |
| `LXMD_PROPAGATION` | `0` | `1` запускает LXMF propagation node |
| `RNS_RNODE_PORT` | пусто | последовательный порт RNode, например `/dev/ttyACM0` |
| `RNS_RNODE_FREQUENCY` | — | частота в Гц, обязательна вместе с `RNS_RNODE_PORT` |
| `RNS_RNODE_BANDWIDTH`, `RNS_RNODE_TXPOWER`, `RNS_RNODE_SF`, `RNS_RNODE_CR` | `125000`, `7`, `8`, `5` | параметры LoRa |

Том `/var/lib/reticulum` обязателен: там лежит идентичность транспортного узла
и таблицы путей.

Проверить состояние:

```
/container/shell app-reticulum cmd="rnstatus"
```

## LoRa через RNode

RNode подключается к USB роутера. Если RouterOS видит его как последовательный
порт (`/port print`), этот порт можно передать в контейнер через `devices`
и указать в `RNS_RNODE_PORT` вместе с частотой и параметрами LoRa. Все узлы, которые
должны слышать друг друга, должны использовать одинаковые частоту, полосу, SF и CR.
Какие USB-serial чипы поддерживает конкретная модель MikroTik, проверьте сами:
это зависит от RouterOS и железа.

## Ручная установка

Так же, как для [mikrotik-yggdrasil](https://github.com/kernelorg/mikrotik-yggdrasil#ручная-установка):
veth, мост, NAT, том `/var/lib/reticulum`, `remote-image=kernelorg/mikrotik-reticulum:latest`
с `registry-url=https://ghcr.io`, плюс проброс TCP 4242 на контейнер.

## Лицензия

Reticulum распространяется под [Reticulum License](https://github.com/markqvist/Reticulum/blob/master/LICENSE):
это MIT с двумя ограничениями. Его нельзя использовать в системах, предназначенных
для причинения вреда людям, и в создании датасетов для обучения ИИ.
