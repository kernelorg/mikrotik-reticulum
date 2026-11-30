#!/bin/sh
# Entrypoint for the Reticulum container.
#
# /var/lib/reticulum is the Reticulum config directory: config, identities,
# path tables. Keep it on a volume, the transport identity lives there.
#
# The config file is generated from the environment on every start, unless you
# remove the "managed by entrypoint" line from it: then it is left alone and
# you edit it by hand.
#
# Environment (all optional):
#   RNS_PEERS            TCP entry points "host:port", separated by spaces or ";"
#                        (not commas: RouterOS uses commas between variables).
#                        IPv6 hosts as [addr]:port
#   RNS_LISTEN_PORT      TCP server port for clients in your LAN (default 4242,
#                        "" or 0 = off)
#   RNS_TRANSPORT        yes (default) = route traffic for others
#   RNS_AUTOINTERFACE    no (default) = AutoInterface (local multicast discovery);
#                        useless on the RouterOS container bridge
#   RNS_DISCOVER         yes = discover_interfaces (learn entry points from the network)
#   RNS_AUTOCONNECT      number of discovered interfaces to connect automatically (default 0)
#   RNS_LOGLEVEL         0..7, default 4
#   RNS_RNODE_PORT       serial port of an RNode, e.g. /dev/ttyACM0, enables LoRa with
#   RNS_RNODE_FREQUENCY  Hz (required with RNS_RNODE_PORT)
#   RNS_RNODE_BANDWIDTH  Hz, default 125000
#   RNS_RNODE_TXPOWER    dBm, default 7
#   RNS_RNODE_SF         spreading factor, default 8
#   RNS_RNODE_CR         coding rate, default 5
#   LXMD_PROPAGATION     1 = run an LXMF propagation node (lxmd -p) that hosts the
#                        Reticulum instance itself; otherwise rnsd runs
set -eu

DATA=/var/lib/reticulum
CONF="$DATA/config"
MARK="# managed by entrypoint: delete this line to edit the file by hand"

log() { echo "entrypoint: $*"; }

yesno() {
    case "$(echo "${1:-}" | tr 'A-Z' 'a-z')" in
        1|y|yes|true|on) echo yes ;;
        *) echo no ;;
    esac
}

mkdir -p "$DATA"

if [ -f "$CONF" ] && ! grep -qF "$MARK" "$CONF"; then
    log "using hand-edited $CONF"
else
    case "${RNS_PEERS:-}${RNS_RNODE_PORT:-}" in
        *\"*|*\\*|*\[\[*) log "error: quotes, backslashes and [[ are not allowed in RNS_* values"; exit 1 ;;
    esac
    tmp="$CONF.new"
    {
        echo "$MARK"
        echo "# Generated from the container environment, see entrypoint.sh."
        echo
        echo "[reticulum]"
        echo "  enable_transport = $(yesno "${RNS_TRANSPORT:-yes}")"
        echo "  share_instance = yes"
        echo "  discover_interfaces = $(yesno "${RNS_DISCOVER:-no}")"
        echo "  autoconnect_discovered_interfaces = ${RNS_AUTOCONNECT:-0}"
        echo
        echo "[logging]"
        echo "  loglevel = ${RNS_LOGLEVEL:-4}"
        echo
        echo "[interfaces]"
        echo "  [[Default Interface]]"
        echo "    type = AutoInterface"
        echo "    enabled = $(yesno "${RNS_AUTOINTERFACE:-no}")"

        port="${RNS_LISTEN_PORT-4242}"
        if [ -n "$port" ] && [ "$port" != 0 ]; then
            echo
            echo "  [[TCP Server]]"
            echo "    type = TCPServerInterface"
            echo "    enabled = yes"
            echo "    listen_ip = 0.0.0.0"
            echo "    listen_port = $port"
        fi

        n=0
        for peer in $(echo "${RNS_PEERS:-}" | tr ';' ' '); do
            n=$((n + 1))
            case "$peer" in
                \[*\]:*) host="${peer%%]*}"; host="${host#[}"; tport="${peer##*]:}" ;;
                *:*)     host="${peer%:*}"; tport="${peer##*:}" ;;
                *)       log "error: peer '$peer' is not host:port"; exit 1 ;;
            esac
            echo
            echo "  [[Peer $n $host]]"
            echo "    type = TCPClientInterface"
            echo "    enabled = yes"
            echo "    target_host = $host"
            echo "    target_port = $tport"
        done

        if [ -n "${RNS_RNODE_PORT:-}" ]; then
            : "${RNS_RNODE_FREQUENCY:?RNS_RNODE_FREQUENCY is required with RNS_RNODE_PORT}"
            echo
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
    } >"$tmp"
    mv "$tmp" "$CONF"
    log "generated $CONF: transport=$(yesno "${RNS_TRANSPORT:-yes}"), $n TCP peer(s)," \
        "listen=${port:-off}${RNS_RNODE_PORT:+, RNode on $RNS_RNODE_PORT}"
    [ "$n" -gt 0 ] || [ -n "${RNS_RNODE_PORT:-}" ] ||
        log "warning: no RNS_PEERS and no RNode, only LAN clients on port ${port:-?} can connect"
fi

if [ "$(yesno "${LXMD_PROPAGATION:-0}")" = yes ]; then
    mkdir -p "$DATA/lxmd"
    log "starting lxmd propagation node (it hosts the Reticulum instance)"
    exec lxmd --propagation-node --config "$DATA/lxmd" --rnsconfig "$DATA" "$@"
fi

exec rnsd --config "$DATA" "$@"
