#!/bin/bash

set -ex

service=$1

if [[ -z "${service}" ]]; then
    echo "Error: first argument SERVICE not set!";
    exit 1;
fi

[[ "${service}" == "gnb" ]] && retry --until=success --times=30 --delay=5 -- ncat -z --sctp ${AMF_IP_ADDR} 38412
[[ "${service}" == "ue" ]] && retry --until=success --times=30 --delay=5 --   \
    bash -c "ping -c 1 -W 1 ${GNB_RAN_IP_ADDR} && nc -v -z -u ${GNB_RAN_IP_ADDR} 4997"

envsubst.sh /mnt/ueransim/${service}.yaml config/${service}.yaml
cat config/${service}.yaml

exec ./build/nr-${service} -c config/${service}.yaml
