# mikrotik-reticulum

[English](README.md) | [Русский](README.ru.md) | [Українська](README.uk.md) | **Polski**

Węzeł transportowy [Reticulum](https://reticulum.network/) (`rnsd`) oraz opcjonalny
węzeł propagacji LXMF (`lxmd`) dla kontenerów MikroTik RouterOS 7. Architektury:
arm64, arm (v7), x86 (amd64).

```
ghcr.io/kernelorg/mikrotik-reticulum:latest
```

Wersja obrazu odpowiada wersji pakietu [rns](https://pypi.org/project/rns/),
nowe wersje są budowane automatycznie.

## Instalacja ze sklepu aplikacji (RouterOS 7.22+)

```
/app/settings set app-store-urls="https://raw.githubusercontent.com/kernelorg/mikrotik-apps/main/apps.yaml"
```

Zainstaluj `reticulum`. Punkty wejścia są już ustawione w `RNS_PEERS`, aby je zmienić:

```
/app/set reticulum environment="reticulum:RNS_PEERS=188.166.83.139:4242 193.26.158.230:4965"
```

## Instalacja ręczna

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

Bez dostępu do rejestru pobierz `mikrotik-reticulum-<wersja>-<arch>.tar` z
[Releases](https://github.com/kernelorg/mikrotik-reticulum/releases) i użyj
`file=` zamiast `remote-image=`.

Stan: `/container/shell reticulum cmd="rnstatus"`.

## Klienci w LAN

Sideband, MeshChat, Nomad Network lub `~/.reticulum/config` na komputerze:

```
[[Home router]]
  type = TCPClientInterface
  enabled = yes
  target_host = 192.168.88.1
  target_port = 4242
```

Serwer TCP działa w trybie `gateway`: węzeł sam szuka ścieżek, o które pytają
klienci, nawet jeśli nikt jeszcze nie ogłosił danego adresu. Dzięki temu połączenie
głosowe między dwoma klientami z LAN działa, nawet gdy odbiorca nie ogłosił swojego
adresu do połączeń. W trybie `full` węzeł odpowiada tylko z pamięci ogłoszeń.

## Konfiguracja

`/var/lib/reticulum/config` jest budowany przy każdym starcie: baza ze zmiennych
środowiskowych, na którą w kolejności nazw nakładane są wszystkie pliki
`/var/lib/reticulum/config.d/*.conf`. W pliku nadpisującym klucz zastępuje ten sam
klucz, nowa sekcja `[[...]]` dodaje interfejs, a `enabled = no` wyłącza interfejs
z bazy.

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

| Zmienna | Domyślnie | |
|---------|-----------|-|
| `RNS_PEERS` | — | punkty wejścia `host:port` oddzielone spacją lub `;` (nie przecinkiem), IPv6 jako `[addr]:port` |
| `RNS_LISTEN_PORT` | `4242` | serwer TCP dla klientów z LAN, `0` — wyłączony |
| `RNS_LISTEN_MODE` | `gateway` | tryb tego serwera: `gateway`, `full`, `access_point`, `roaming`, `boundary` |
| `RNS_TRANSPORT` | `yes` | przekazywanie ruchu innych węzłów |
| `RNS_DISCOVER` | `no` | wykrywanie interfejsów z sieci |
| `RNS_AUTOCONNECT` | `0` | ile wykrytych interfejsów łączyć |
| `RNS_AUTOINTERFACE` | `no` | AutoInterface (lokalny multicast) |
| `RNS_LOGLEVEL` | `4` | 0–7 |
| `LXMD_PROPAGATION` | `0` | `1` — uruchom węzeł propagacji LXMF |
| `RNS_RNODE_PORT` | — | RNode: `/dev/ttyACM0`, `tcp://<host>` lub `ble://<nazwa>` |
| `RNS_RNODE_FREQUENCY` | — | Hz, wymagana razem z `RNS_RNODE_PORT` |
| `RNS_RNODE_BANDWIDTH` / `TXPOWER` / `SF` / `CR` | `125000` / `7` / `8` / `5` | parametry LoRa |

Punkty wejścia: [directory.rns.recipes](https://directory.rns.recipes/), [rmap.world](https://rmap.world/).

## LoRa

RNode można podłączyć na trzy sposoby:

- przez sieć: `RNS_RNODE_PORT=tcp://192.168.88.60` dla RNode na Wi-Fi lub Ethernet, USB niepotrzebne;
- przez USB: przekaż port szeregowy do kontenera (`devices=`) i ustaw `RNS_RNODE_PORT=/dev/ttyACM0`;
- `ble://<nazwa>`, jeśli jest Bluetooth.

TNC KISS w sieci dodaje się plikiem nadpisującym z `TCPClientInterface` i
`kiss_framing = yes` (przykład powyżej).

Częstotliwości i limity mocy dla twojego kraju:
[plany częstotliwości LoRa według krajów](https://www.thethingsnetwork.org/docs/lorawan/frequencies-by-country/).

## Licencja

Pliki kontenera: [MIT](LICENSE). Reticulum jest rozpowszechniany na
[Reticulum License](https://github.com/markqvist/Reticulum/blob/master/LICENSE).
