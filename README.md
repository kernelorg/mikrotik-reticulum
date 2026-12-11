# mikrotik-reticulum

**English** | [Русский](README.ru.md) | [Українська](README.uk.md) | [Polski](README.pl.md)

[Reticulum](https://reticulum.network/) transport node (`rnsd`) and optional LXMF
propagation node (`lxmd`) for MikroTik RouterOS 7 containers. Architectures:
arm64, arm (v7), x86 (amd64).

```
ghcr.io/kernelorg/mikrotik-reticulum:latest
```

Image versions follow the [rns](https://pypi.org/project/rns/) package; new
versions are built automatically.

## Install from the app store (RouterOS 7.22+)

```
/app/settings set app-store-urls="https://raw.githubusercontent.com/kernelorg/mikrotik-apps/main/apps.yaml"
```

Install `reticulum`. Entry points are preset in `RNS_PEERS`; to change them:

```
/app/set reticulum environment="reticulum:RNS_PEERS=188.166.83.139:4242 193.26.158.230:4965"
```

## Manual install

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

Without registry access, download `mikrotik-reticulum-<version>-<arch>.tar` from
[Releases](https://github.com/kernelorg/mikrotik-reticulum/releases) and use
`file=` instead of `remote-image=`.

Status: `/container/shell reticulum cmd="rnstatus"`.

## Clients in the LAN

Sideband, MeshChat, Nomad Network or `~/.reticulum/config` on a computer:

```
[[Home router]]
  type = TCPClientInterface
  enabled = yes
  target_host = 192.168.88.1
  target_port = 4242
```

The TCP server runs in `gateway` mode, so the node looks up paths that its clients
ask for but nobody has announced yet: a call from one LAN client to another works
even when the callee never announced its call address. With `full` the node answers
only from its announce cache.

## Configuration

`/var/lib/reticulum/config` is rebuilt on every start: a base from the
environment, then every `/var/lib/reticulum/config.d/*.conf` merged on top in
name order. In an override file a key replaces the same key, a new `[[section]]`
adds an interface, and `enabled = no` switches off an interface from the base.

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

| Variable | Default | |
|----------|---------|-|
| `RNS_PEERS` | — | entry points `host:port`, separated by spaces or `;` (not commas), IPv6 as `[addr]:port` |
| `RNS_LISTEN_PORT` | `4242` | TCP server for LAN clients, `0` = off |
| `RNS_LISTEN_MODE` | `gateway` | mode of that server: `gateway`, `full`, `access_point`, `roaming`, `boundary` |
| `RNS_TRANSPORT` | `yes` | route traffic for other nodes |
| `RNS_DISCOVER` | `no` | learn interfaces from the network |
| `RNS_AUTOCONNECT` | `0` | how many discovered interfaces to connect |
| `RNS_AUTOINTERFACE` | `no` | AutoInterface (local multicast) |
| `RNS_LOGLEVEL` | `4` | 0–7 |
| `LXMD_PROPAGATION` | `0` | `1` = run an LXMF propagation node |
| `RNS_RNODE_PORT` | — | RNode: `/dev/ttyACM0`, `tcp://<host>` or `ble://<name>` |
| `RNS_RNODE_FREQUENCY` | — | Hz, required with `RNS_RNODE_PORT` |
| `RNS_RNODE_BANDWIDTH` / `TXPOWER` / `SF` / `CR` | `125000` / `7` / `8` / `5` | LoRa parameters |

Entry points: [directory.rns.recipes](https://directory.rns.recipes/), [rmap.world](https://rmap.world/).

## LoRa

An RNode can be attached three ways:

- over the network: `RNS_RNODE_PORT=tcp://192.168.88.60` for an RNode on Wi-Fi or Ethernet, no USB needed;
- USB: pass the serial port to the container (`devices=`) and set `RNS_RNODE_PORT=/dev/ttyACM0`;
- `ble://<name>` where Bluetooth is available.

A KISS TNC on the network is an override file with `TCPClientInterface` and
`kiss_framing = yes` (see the example above).

Frequencies and power limits for your country:
[LoRa frequency plans by country](https://www.thethingsnetwork.org/docs/lorawan/frequencies-by-country/).

## License

Container files: [MIT](LICENSE). Reticulum is distributed under the
[Reticulum License](https://github.com/markqvist/Reticulum/blob/master/LICENSE).
