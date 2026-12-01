#!  /bin/bash

term_handler()
{
    if [[ -n "${srsue_pid}" ]]; then
        kill ${srsue_pid}
        wait ${srsue_pid}
    fi
    exit 0
}

trap 'term_handler' SIGTERM

set -ex

srv=$1
[ "${UHD_IMAGE_LOADER}" == "1" ] && srv=uhd_image_loader

case "${srv}" in
    enb | gnb | uhd_image_loader)
    if /docker-remote.sh --check; then
        exec /docker-remote.sh $1
    fi
esac

# srsEPC takes only the preferred algorithm, the first of each list
export FOURG_INTEGRITY_ALGO=${FOURG_INTEGRITY_ORDER%%,*}
export FOURG_CIPHERING_ALGO=${FOURG_CIPHERING_ORDER%%,*}
[ -f /mnt/srsran/${srv}.conf ] && envsubst.sh /mnt/srsran/${srv}.conf ${srv}.conf

add_user () {
    imsi=$1; key=$2; opc=$3; id=$4
    # Format: Name,Auth,IMSI,Key,OP_Type,OP/OPc,AMF,SQN,QCI,IP_alloc
    echo ue${id},mil,${imsi},${key},opc,${opc},8000,000000001234,7,dynamic >> user_db.csv
}

case "${srv}" in
    enb | gnb)
        [[ "${srv}" == "enb" ]] && retry --until=success --times=10 --delay=5 -- ncat -z --sctp ${MME_IP_ADDR} 36412
        envsubst.sh /mnt/srsran/rr_${srv}.conf rr_${srv}.conf
        envsubst.sh /mnt/srsran/rb.conf rb.conf
        envsubst.sh /mnt/srsran/sib.conf sib.conf
        exec /perf-wrapper.sh build/srsenb/src/srsenb ${srv}.conf
        ;;
    epc)
        { set +x; } 2>/dev/null
        source /mnt/o5gc/core-init.sh
        call_for_each_subscriber add_user
        { set -x; } 2>/dev/null
        iptables -t nat -A POSTROUTING -o $(route | grep '^default' | grep -o '[^ ]*$') -j MASQUERADE
        exec build/srsepc/src/srsepc ${srv}.conf
        ;;
    ue)
        retry --until=success --times=10 --delay=5 -- sh -c '
            wait-for-it -t 1 "${ENB_RAN_IP_ADDR}:2000" >/dev/null 2>&1 ||
            wait-for-it -t 1 "${GNB_RAN_IP_ADDR}:2000" >/dev/null 2>&1'
        sleep 5
        build/srsue/src/srsue ${srv}.conf &
        srsue_pid=$!
        { set +x; } 2>/dev/null
        while [ ! -d /sys/class/net/tun_srsue ]; do
            echo "Waiting for 'tun_srsue' to come up"
            sleep 1
        done
        set -x
        ip route del default
        ip route add default dev tun_srsue
        route -n
        wait -n $srsue_pid
        ;;
    uhd_image_loader)
        (set +x;
        for i in $(seq 10 -1 1); do echo "USRP will be flashed now. Press CTRL-C to abort. ($i)"; sleep 1s; done
        ) 2>/dev/null
        uhd_image_loader --args type=x300,addr=192.168.40.2
        ;;
esac
