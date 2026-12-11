#!/bin/sh
# Entrypoint for the Reticulum container.
#
# /var/lib/reticulum is the Reticulum config directory (identities, path tables).
# Its "config" file is rebuilt on every start: a base generated from the
# environment, then every /var/lib/reticulum/config.d/*.conf merged on top in
# name order (see rns-config-merge). Put your own interfaces and settings there.
#
# Environment (all optional):
#   RNS_PEERS            TCP entry points "host:port", separated by spaces or ";"
#                        (not commas: RouterOS separates variables with commas).
#                        IPv6 hosts as [addr]:port
#   RNS_LISTEN_PORT      TCP server port for LAN clients (default 4242, 0 = off)
#   RNS_LISTEN_MODE      interface mode of that server: gateway (default), full,
#                        access_point, roaming or boundary. gateway lets the node
#                        look up paths its clients ask for but nobody announced
#   RNS_TRANSPORT        yes (default) = route traffic for other nodes
#   RNS_AUTOINTERFACE    no (default) = AutoInterface, local multicast discovery
#   RNS_DISCOVER         yes = discover_interfaces
#   RNS_AUTOCONNECT      number of discovered interfaces to connect (default 0)
#   RNS_LOGLEVEL         0..7, default 4
#   RNS_RNODE_PORT       RNode: serial port (/dev/ttyACM0), tcp://<host> for an
#                        RNode on Wi-Fi/Ethernet, or ble://<name or address>
#   RNS_RNODE_FREQUENCY  Hz, required with RNS_RNODE_PORT
#   RNS_RNODE_BANDWIDTH  Hz, default 125000
#   RNS_RNODE_TXPOWER    dBm, default 7
#   RNS_RNODE_SF         spreading factor, default 8
#   RNS_RNODE_CR         coding rate, default 5
#   LXMD_PROPAGATION     1 = run an LXMF propagation node (lxmd -p) that hosts
#                        the Reticulum instance itself; otherwise rnsd runs
set -eu

DATA=/var/lib/reticulum
CONF="$DATA/config"
OVERRIDES="$DATA/config.d"

log() { echo "entrypoint: $*"; }

yesno() {
    case "$(echo "${1:-}" | tr 'A-Z' 'a-z')" in
        1|y|yes|true|on) echo yes ;;
        *) echo no ;;
    esac
}

case "${RNS_PEERS:-}${RNS_RNODE_PORT:-}" in
    *\"*|*\\*|*\[\[*) log "error: quotes, backslashes and [[ are not allowed in RNS_* values"; exit 1 ;;
esac

mkdir -p "$DATA" "$OVERRIDES"
base="$(mktemp)"
n=0
port="${RNS_LISTEN_PORT-4242}"
[ "$port" = 0 ] && port=
mode="$(echo "${RNS_LISTEN_MODE:-gateway}" | tr 'A-Z' 'a-z')"
case "$mode" in
    full|gateway|access_point|roaming|boundary) ;;
    *) log "error: RNS_LISTEN_MODE '$mode' is not full, gateway, access_point, roaming or boundary"; exit 1 ;;
esac
{
    echo "[reticulum]"
    echo "  enable_transport = $(yesno "${RNS_TRANSPORT:-yes}")"
    echo "  share_instance = yes"
    echo "  discover_interfaces = $(yesno "${RNS_DISCOVER:-no}")"
    echo "  autoconnect_discovered_interfaces = ${RNS_AUTOCONNECT:-0}"
    echo "[logging]"
    echo "  loglevel = ${RNS_LOGLEVEL:-4}"
    echo "[interfaces]"
    echo "  [[Default Interface]]"
    echo "    type = AutoInterface"
    echo "    enabled = $(yesno "${RNS_AUTOINTERFACE:-no}")"

    if [ -n "$port" ]; then
        echo "  [[TCP Server]]"
        echo "    type = TCPServerInterface"
        echo "    enabled = yes"
        echo "    listen_ip = 0.0.0.0"
        echo "    listen_port = $port"
        echo "    mode = $mode"
    fi

    for peer in $(echo "${RNS_PEERS:-}" | tr ';' ' '); do
        n=$((n + 1))
        case "$peer" in
            \[*\]:*) host="${peer%%]*}"; host="${host#[}"; tport="${peer##*]:}" ;;
            *:*)     host="${peer%:*}"; tport="${peer##*:}" ;;
            *)       log "error: peer '$peer' is not host:port"; exit 1 ;;
        esac
        echo "  [[Peer $n $host]]"
        echo "    type = TCPClientInterface"
        echo "    enabled = yes"
        echo "    target_host = $host"
        echo "    target_port = $tport"
    done

    if [ -n "${RNS_RNODE_PORT:-}" ]; then
        : "${RNS_RNODE_FREQUENCY:?RNS_RNODE_FREQUENCY is required with RNS_RNODE_PORT}"
        echo "  [[RNode LoRa]]"
        echo "    type = RNodeInterface"
        echo "    enabled = yes"
        echo "    port = $RNS_RNODE_PORT"
        echo "    frequency = $RNS_RNODE_FREQUENCY"
        echo "    bandwidth = ${RNS_RNODE_BANDWIDTH:-125000}"
        echo "    txpower = ${RNS_RNODE_TXPOWER:-7}"
        echo "    spreadingfactor = ${RNS_RNODE_SF:-8}"
        echo "    codingrate = ${RNS_RNODE_CR:-5}"
    fi
} >"$base"

log "transport=$(yesno "${RNS_TRANSPORT:-yes}"), $n TCP peer(s), listen=${port:-off}${port:+ ($mode)}${RNS_RNODE_PORT:+, RNode $RNS_RNODE_PORT}"

# shellcheck disable=SC2046 # config.d file names do not contain spaces by convention
rns-config-merge "$CONF" "$base" $(find "$OVERRIDES" -maxdepth 1 -type f -name '*.conf' | sort)
rm -f "$base"

if [ "$(yesno "${LXMD_PROPAGATION:-0}")" = yes ]; then
    mkdir -p "$DATA/lxmd"
    log "starting lxmd propagation node"
    exec lxmd --propagation-node --config "$DATA/lxmd" --rnsconfig "$DATA" "$@"
fi

exec rnsd --config "$DATA" "$@"
