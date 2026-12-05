#! /bin/bash
#
# Simulate a network in which the containers reach the internet only through
# an HTTP proxy, to test the proxy support of the image builds:
# - a squid proxy on the host, serving the default Docker bridge and the host
#   itself only (configuration in squid.conf)
# - an iptables rule rejecting all new connections forwarded from the default
#   Docker bridge (used by the image builds and the build-cacher) to anywhere
#   else, DNS included. Replies to incoming connections (published ports) and
#   traffic to the host itself (squid, build-cacher ports) still work.
# The stack networks (corenet, extnet, ...) are not restricted.
#
# usage: proxy-sim.sh up|down|status|check|log

set -e

NAME=o5gc-proxy-sim
SQUID_IMAGE=ubuntu/squid:latest
CHECK_URL=http://archive.ubuntu.com/ubuntu/

DIR=$(realpath $(dirname "$0"))
CONF=${DIR}/squid.conf
CLIENTS=$(realpath ${DIR}/../..)/var/tmp/${NAME}-clients.txt
PORT=$(awk '$1 == "http_port" { print $2 }' ${CONF})

bridge() {
    docker network inspect bridge -f "$1"
}
BRIDGE_IFACE=$(bridge '{{index .Options "com.docker.network.bridge.name"}}')
BRIDGE_IP=$(bridge '{{range .IPAM.Config}}{{.Gateway}}{{end}}')
BRIDGE_SUBNET=$(bridge '{{range .IPAM.Config}}{{.Subnet}}{{end}}')
PROXY=http://${BRIDGE_IP}:${PORT}
RULE=(DOCKER-USER -i "${BRIDGE_IFACE}" ! -o "${BRIDGE_IFACE}"
      -m conntrack --ctstate NEW -m comment --comment "${NAME}" -j REJECT)

rule_present() {
    sudo iptables -C "${RULE[@]}" 2>/dev/null
}

squid_running() {
    [ "$(docker inspect -f '{{.State.Running}}' ${NAME} 2>/dev/null)" == "true" ]
}

# $1: proxy to use, empty for a direct connection
run_fetches() {
    docker run --rm ${1:+--env http_proxy=$1} busybox                         \
        wget -q -O /dev/null -T 10 ${CHECK_URL} 2>/dev/null
}
build_fetches() {
    local id
    id=$(printf 'FROM busybox\nRUN wget -q -O /dev/null -T 10 %s\n' ${CHECK_URL} \
        | DOCKER_BUILDKIT=1 docker build --no-cache --quiet                   \
            ${1:+--build-arg http_proxy=$1} - 2>/dev/null) || return 1
    docker image rm --force ${id} >/dev/null
}

# $1: description, $2: expected result (0: success), $3...: command
expect() {
    local rc=0
    "${@:3}" || rc=$?
    if [ $(( rc == 0 )) -eq $(( $2 == 0 )) ]; then
        echo "  ok    $1"
    else
        echo "  FAIL  $1"
        return 1
    fi
}

check() {
    echo "Checking the simulation:"
    local rc=0
    expect "container without proxy is blocked" 1 run_fetches || rc=1
    expect "container with proxy gets through"  0 run_fetches ${PROXY} || rc=1
    expect "build without proxy is blocked"     1 build_fetches || rc=1
    expect "build with proxy gets through"      0 build_fetches ${PROXY} || rc=1
    return ${rc}
}

up() {
    mkdir -p $(dirname ${CLIENTS})
    { echo ${BRIDGE_SUBNET}
      ip -4 -o addr show | awk '{ sub("/.*", "", $4); print $4 }'             \
          | grep -vx ${BRIDGE_IP}
    } > ${CLIENTS}
    if ! squid_running; then
        docker rm --force ${NAME} &>/dev/null || true
        (set -x
        docker run --detach --name ${NAME} --network host                     \
            --volume ${CONF}:/etc/squid/squid.conf:ro                         \
            --volume ${CLIENTS}:/etc/squid/clients.txt:ro ${SQUID_IMAGE} )
    fi
    echo "Waiting for squid at ${PROXY}"
    for _ in $(seq 30); do
        (exec 3<>/dev/tcp/${BRIDGE_IP}/${PORT}) 2>/dev/null && break
        sleep 1
    done
    rule_present || (set -x; sudo iptables -I "${RULE[@]}")
    check
    cat << EOF

Proxy-only network active. Use the proxy with:
  export http_proxy=${PROXY} https_proxy=${PROXY}
Stop the simulation with 'make tests-proxy-sim-stop'.
EOF
}

down() {
    # all rules with the comment, also those of older versions of this script
    sudo iptables -S DOCKER-USER | grep -e "--comment ${NAME} "               \
        | sed 's/^-A /-D /' | while read -r -a rule; do
            (set -x; sudo iptables "${rule[@]}")
        done
    docker rm --force ${NAME} &>/dev/null || true
    rm -f ${CLIENTS}
}

status() {
    squid_running && echo "squid: running at ${PROXY}" || echo "squid: stopped"
    if ! sudo -v 2>/dev/null; then
        echo "egress block: unknown (sudo failed)"
    elif rule_present; then
        echo "egress block: active"
    else
        echo "egress block: inactive"
    fi
}

case "$1" in
    up)     up ;;
    down)   down ;;
    status) status ;;
    check)  check ;;
    log)    docker exec ${NAME} tail -f /var/log/squid/access.log ;;
    *)      echo "usage: $0 up|down|status|check|log"; exit 1 ;;
esac
