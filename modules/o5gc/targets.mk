docker-build-srsran: docker-build-srsran-4g docker-build-srsran-project
docker-build-srsran-4g docker-build-srsran-project: docker-build-o5gc-base
	$(call docker-build,o5gc,srsran/$(word 4,$(subst -, ,$@)),,,proxy)
	$(call docker-build-remotely,${DOCKER_RAN_HOSTS})
docker-build-srsran-4g-% docker-build-srsran-project-%:
	$(call parse-stem,$*)
	$(call docker-build,o5gc,srsran/$(word 4,$(subst -, ,$@)),,,,,${$@_H})

docker-build-ocudu: docker-build-o5gc-base
	$(call docker-build,o5gc,ocudu)
docker-build-ocudu-%:
	$(call parse-stem,$*)
	$(call docker-build,o5gc,ocudu,,,,, ${$@_H})

OPEN5GS_VERSIONS = $(filter-out latest,$(call image_versions,open5gs))
docker-build-open5gs: docker-build-o5gc-base
	$(foreach ver,${OPEN5GS_VERSIONS},$(call docker-build,o5gc,open5gs,,OPEN5GS_VERSION=${ver},,${ver}))
	$(call docker-build,o5gc,open5gs)

OAI_RAN_VERSIONS = $(call image_versions,oai-ran)
docker-build-oai-ran: docker-build-o5gc-base
	$(MAKE) $(foreach ver,${OAI_RAN_VERSIONS},$@-proxy-${ver})
	$(call docker-build-remotely,${DOCKER_RAN_HOSTS},${OAI_RAN_VERSIONS})
docker-build-oai-ran-proxy-%:
	$(call docker-build,o5gc,oai,ran,BASE_IMG=jammy VERSION=$*,proxy,$*,localhost)
docker-build-oai-ran-%:
	$(call parse-stem,$*)
	$(eval $@_BASE_IMG = $(shell [ "${$@_V}" \> "2022.w33" ] && echo jammy || echo bionic))
	$(call docker-build,o5gc,oai,ran,BASE_IMG=${$@_BASE_IMG} VERSION=${$@_V},,${$@_V},${$@_H})

OAI_CORE_IMAGES = amf ausf lmf nrf smf udm udr upf
docker-build-oai-core:
	$(MAKE) ${PARALLEL_JOBS} RUN_PARALLEL=1 $(foreach img,${OAI_CORE_IMAGES},docker-build-oai-${img})
	$(call docker_image_ls,oai-*)

OAI_CN5G_VERSIONS = $(sort $(foreach img,${OAI_CORE_IMAGES},$(filter-out latest,$(call image_versions,oai-${img}))))
docker-build-oai-cn5g-base: docker-build-o5gc-base
	$(foreach ver,${OAI_CN5G_VERSIONS},$(call docker-build,o5gc,oai,cn5g-base,BASE_IMG=jammy OAI_CN5G_VERSION=${ver},,${ver}))
	$(call docker-build,o5gc,oai,cn5g-base)

docker-build-oai-amf docker-build-oai-ausf docker-build-oai-lmf               \
docker-build-oai-nrf docker-build-oai-smf docker-build-oai-udm                \
docker-build-oai-udr docker-build-oai-upf: docker-build-oai-cn5g-base
	$(foreach ver,${OAI_CN5G_VERSIONS} latest,$(call docker-build,o5gc,oai,$(subst docker-build-oai-,,$@),OAI_CN5G_VERSION=${ver}))

AETHER_CORE_IMAGES = amf ausf smf nrf nssf pcf udm udr upf webui
docker-build-aether-core: $(foreach img,${AETHER_CORE_IMAGES},docker-build-aether-${img})
	$(call docker_image_ls,aether-*)
docker-build-aether-core-base: docker-build-o5gc-base
	$(call docker-build,o5gc,aether,core-base)
docker-build-aether-%: docker-build-aether-core-base
	$(call docker-build,o5gc,aether,$(subst docker-build-aether-,,$@))

OSMOCOM_IMAGES = base hlr mgw stp msc bts trx bsc ggsn sgsn pcu cbc
docker-build-osmocom: $(foreach img,${OSMOCOM_IMAGES},docker-build-osmocom-${img})
	$(call docker_image_ls,osmocom-*)
docker-build-osmocom-base: docker-build-o5gc-base
	$(call docker-build-remotely,localhost ${DOCKER_RAN_HOSTS})
docker-build-osmocom-msc docker-build-osmocom-bsc:                            \
        docker-build-osmocom-hlr docker-build-osmocom-mgw docker-build-osmocom-stp
docker-build-osmocom-sgsn: docker-build-osmocom-hlr docker-build-osmocom-ggsn
docker-build-osmocom-%: docker-build-osmocom-base
	$(call docker-build,o5gc,osmocom,$*)
docker-build-osmocom-trx: docker-build-osmocom-base
	$(call docker-build,o5gc,osmocom,trx,,proxy)
	$(call docker-build-remotely,${DOCKER_RAN_HOSTS})
docker-build-osmocom-base-% docker-build-osmocom-trx-%:
	$(call parse-stem,$*)
	$(call docker-build,o5gc,osmocom,$(word 4,$(subst -, ,$@)),,,,${$@_H})

docker-build-volte: docker-build-volte-kamailio docker-build-volte-fhoss      \
                    docker-build-volte-dns docker-build-volte-rtpengine
	docker image ls o5gc/volte-*
docker-build-volte-%: docker-build-o5gc-base
	$(call docker-build,o5gc,volte/$*)

docker-build-ueransim: docker-build-o5gc-base
	$(call docker-build,o5gc,ueransim)

docker-build-packetrusher: docker-build-o5gc-base
	$(call docker-build,o5gc,packetrusher)

docker-build-mysql: docker-build-o5gc-base
	$(call docker-build,o5gc,mysql)

docker-build-free5gc: docker-build-o5gc-base
	$(call docker-build,o5gc,free5gc)

docker-build-ellacore: docker-build-o5gc-base
	$(call docker-build,o5gc,ellacore)
docker-build-ellacore-ims: docker-build-o5gc-base
	$(call docker-build,o5gc,ellacore,ims)
docker-build-ellacore-smsc: docker-build-o5gc-base
	$(call docker-build,o5gc,ellacore,smsc)

docker-build-misc-falcon docker-build-misc-sigdigger                          \
docker-build-misc-ltesniffer docker-build-misc-swagger: docker-build-o5gc-base
	$(call docker-build,o5gc,misc,$(subst docker-build-misc-,,$@))
docker-build-misc-nrscope: docker-build-o5gc-base
	$(call docker-build,o5gc,srsran/4g,,,develop,develop)
	$(call docker-build,o5gc,misc,nrscope)

run-oai-5g-basic: .create-running-env  ##
	export OAI_CN5G_TYPE=basic;                                               \
	$(call run_stack,o5gc,oai-5g-basic,gnb core)
stop-oai-5g-basic stop-oai-5g-basic-rfsim:  ##
	export OAI_CN5G_TYPE=basic;                                               \
	$(call stop_stack,o5gc,oai-5g-basic,gnb core)
run-oai-5g-basic-gnb run-oai-5g-basic-core run-oai-5g-basic-ue: .create-running-env
	export OAI_CN5G_TYPE=basic;                                               \
	$(call run_stack,o5gc,oai-5g-basic,$(subst run-oai-5g-basic-,,$@))
run-oai-5g-basic-rfsim: .create-running-env
	export OAI_RFSIM_ENABLE=1; export OAI_CN5G_TYPE=basic;                    \
	$(call run_stack,o5gc,oai-5g-basic,gnb core ue)

run-oai-5g-minimalist: .create-running-env  ##
	export OAI_CN5G_TYPE=minimalist;                                          \
	$(call run_stack,o5gc,oai-5g-minimalist,gnb core)
stop-oai-5g-minimalist stop-oai-5g-minimalist-rfsim:  ##
	export OAI_CN5G_TYPE=minimalist;                                          \
	$(call stop_stack,o5gc,oai-5g-minimalist,gnb core)
run-oai-5g-minimalist-gnb run-oai-5g-minimalist-core run-oai-5g-minimalist-ue: .create-running-env
	export OAI_CN5G_TYPE=minimalist;                                          \
	$(call run_stack,o5gc,oai-5g-minimalist,$(subst run-oai-5g-minimalist-,,$@))
run-oai-5g-minimalist-rfsim: .create-running-env
	export OAI_RFSIM_ENABLE=1; export OAI_CN5G_TYPE=minimalist;               \
	$(call run_stack,o5gc,oai-5g-minimalist,gnb core ue)

run-oairan-open5gs-5g: .create-running-env  ##
	$(call run_stack,o5gc,oairan-open5gs-5g,core gnb)
stop-oairan-open5gs-5g stop-oairan-open5gs-5g-rfsim:  ##
	$(call stop_stack,o5gc,oairan-open5gs-5g,core gnb ue)
run-oairan-open5gs-5g-gnb run-oairan-open5gs-5g-core: .create-running-env
	$(call run_stack,o5gc,oairan-open5gs-5g,$(subst run-oairan-open5gs-5g-,,$@))
run-oairan-open5gs-5g-rfsim: .create-running-env
	export OAI_RFSIM_ENABLE=1;                                                \
	$(call run_stack,o5gc,oairan-open5gs-5g,gnb core ue)

run-oairan-free5gc-5g: .create-running-env  ##
	$(call run_stack,o5gc,oairan-free5gc-5g,core gnb)
stop-oairan-free5gc-5g stop-oairan-free5gc-5g-rfsim:  ##
	$(call stop_stack,o5gc,oairan-free5gc-5g,core gnb ue)
run-oairan-free5gc-5g-gnb run-oairan-free5gc-5g-core: .create-running-env
	$(call run_stack,o5gc,oairan-free5gc-5g,$(subst run-oairan-free5gc-5g-,,$@))
run-oairan-free5gc-5g-rfsim: .create-running-env
	export OAI_RFSIM_ENABLE=1;                                                \
	$(call run_stack,o5gc,oairan-free5gc-5g,gnb core ue)

run-osmocom-2g: .create-running-env  ##
	$(call run_stack,o5gc,osmocom-2g,osmocom)
stop-osmocom-2g:  ##
	$(call stop_stack,o5gc,osmocom-2g,osmocom)

run-srsran-4g-emu: .create-running-env
	$(call run_stack,o5gc,srsran-4g-emu,enb core ue)
stop-srsran-4g-emu:
	$(call stop_stack,o5gc,srsran-4g-emu,enb core ue)

run-srsran-open5gs-4g: .create-running-env  ##
	$(call run_stack,o5gc,srsran-open5gs-4g,enb core)
stop-srsran-open5gs-4g:  ##
	$(call stop_stack,o5gc,srsran-open5gs-4g,enb core)
run-srsran-open5gs-4g-enb run-srsran-open5gs-4g-core: .create-running-env
	$(call run_stack,o5gc,srsran-open5gs-4g,$(subst run-srsran-open5gs-4g-,,$@))

run-srsran-open5gs-4g-emu: .create-running-env  ##
	$(call run_stack,o5gc,srsran-open5gs-4g-emu,enb core ue)
stop-srsran-open5gs-4g-emu:  ##
	$(call stop_stack,o5gc,srsran-open5gs-4g-emu,enb core ue)
run-srsran-open5gs-4g-emu-enb run-srsran-open5gs-4g-emu-core run-srsran-open5gs-4g-emu-ue: .create-running-env
	$(call run_stack,o5gc,srsran-open5gs-4g-emu,$(subst run-srsran-open5gs-4g-emu-,,$@))

run-srsran-open5gs-4g-volte: ${ENV_DIR}/o5gc/srsran-open5gs-4g-volte.env .create-running-env  ##
	$(call run_stack,o5gc,srsran-open5gs-4g-volte,enb core volte                   \
	    $(if $(subst SMS-over-SGs,,$(call get_env,SMS_DOMAIN,$<)),smsc,osmocom))
stop-srsran-open5gs-4g-volte:  ##
	$(call stop_stack,o5gc,srsran-open5gs-4g-volte,enb core volte smsc osmocom)
run-srsran-open5gs-4g-volte-core: ${ENV_DIR}/o5gc/srsran-open5gs-4g-volte.env .create-running-env
	$(call run_stack,o5gc,srsran-open5gs-4g-volte,core volte                       \
	    $(if $(subst SMS-over-SGs,,$(call get_env,SMS_DOMAIN,$<)),smsc,osmocom))
run-srsran-open5gs-4g-volte-enb: .create-running-env
	$(call run_stack,o5gc,srsran-open5gs-4g-volte,enb)

run-srsran-open5gs-5g: .create-running-env  ##
	$(call run_stack,o5gc,srsran-open5gs-5g,gnb core)
stop-srsran-open5gs-5g:  ##
	$(call stop_stack,o5gc,srsran-open5gs-5g,gnb core)
run-srsran-open5gs-5g-gnb run-srsran-open5gs-5g-core: .create-running-env
	$(call run_stack,o5gc,srsran-open5gs-5g,$(subst run-srsran-open5gs-5g-,,$@))

run-srsran-free5gc-5g: .create-running-env  ##
	$(call run_stack,o5gc,srsran-free5gc-5g,gnb core)
stop-srsran-free5gc-5g:  ##
	$(call stop_stack,o5gc,srsran-free5gc-5g,gnb core)
run-srsran-free5gc-5g-gnb run-srsran-free5gc-5g-core: .create-running-env
	$(call run_stack,o5gc,srsran-free5gc-5g,$(subst run-srsran-free5gc-5g-,,$@))

run-srsran-oaicn5g-5g: .create-running-env  ##
	$(call run_stack,o5gc,srsran-oaicn5g-5g,gnb core)
stop-srsran-oaicn5g-5g:  ##
	$(call stop_stack,o5gc,srsran-oaicn5g-5g,gnb core)
run-srsran-oaicn5g-5g-gnb run-srsran-oaicn5g-5g-core: .create-running-env
	$(call run_stack,o5gc,srsran-oaicn5g-5g,$(subst run-srsran-oaicn5g-5g-,,$@))

run-srsran-open5gs-5g-emu: .create-running-env  ##
	$(call run_stack,o5gc,srsran-open5gs-5g-emu,gnb core ue)
stop-srsran-open5gs-5g-emu:  ##
	$(call stop_stack,o5gc,srsran-open5gs-5g-emu,gnb core ue)
run-srsran-open5gs-5g-emu-gnb run-srsran-open5gs-5g-emu-core run-srsran-open5gs-5g-emu-ue: .create-running-env
	$(call run_stack,o5gc,srsran-open5gs-5g-emu,$(subst run-srsran-open5gs-5g-emu-,,$@))

run-ocudu-open5gs-5g: .create-running-env  ##
	$(call run_stack,o5gc,ocudu-open5gs-5g,gnb core)
stop-ocudu-open5gs-5g:  ##
	$(call stop_stack,o5gc,ocudu-open5gs-5g,gnb core)
run-ocudu-open5gs-5g-gnb run-ocudu-open5gs-5g-core: .create-running-env
	$(call run_stack,o5gc,ocudu-open5gs-5g,$(subst run-ocudu-open5gs-5g-,,$@))

run-ocudu-open5gs-5g-oaiue: .create-running-env  ##
	$(call run_stack,o5gc,ocudu-open5gs-5g-oaiue,gnb core ue)
stop-ocudu-open5gs-5g-oaiue:  ##
	$(call stop_stack,o5gc,ocudu-open5gs-5g-oaiue,gnb core ue)
run-ocudu-open5gs-5g-oaiue-gnb run-ocudu-open5gs-5g-oaiue-core run-ocudu-open5gs-5g-oaiue-ue: .create-running-env
	$(call run_stack,o5gc,ocudu-open5gs-5g-oaiue,$(subst run-ocudu-open5gs-5g-oaiue-,,$@))

run-ocudu-split-open5gs-5g: .create-running-env  ##
	$(call run_stack,o5gc,ocudu-split-open5gs-5g,du cu-cp cu-up core)
stop-ocudu-split-open5gs-5g:  ##
	$(call stop_stack,o5gc,ocudu-split-open5gs-5g,du cu-cp cu-up core)
run-ocudu-split-open5gs-5g-cu-cp run-ocudu-split-open5gs-5g-cu-up \
run-ocudu-split-open5gs-5g-core run-ocudu-split-open5gs-5g-du: .create-running-env
	$(call run_stack,o5gc,ocudu-split-open5gs-5g,$(subst run-ocudu-split-open5gs-5g-,,$@))

run-ueransim-open5gs run-ueransim-free5gc run-ueransim-oai run-ueransim-aether: .create-running-env  ##
	export OAI_CN5G_TYPE=basic;                                               \
	$(call run_stack,o5gc,$(subst run-,,$@),core gnb ue metrics)
stop-ueransim-open5gs stop-ueransim-free5gc stop-ueransim-oai stop-ueransim-aether:  ##
	$(call stop_stack,o5gc,$(subst stop-,,$@),core gnb ue metrics)
run-ueransim-ellacore: .create-running-env  ##
	$(call run_stack,o5gc,ueransim-ellacore,core gnb ue volte smsc metrics)
stop-ueransim-ellacore:  ##
	$(call stop_stack,o5gc,ueransim-ellacore,core gnb ue volte smsc metrics)

run-packetrusher-open5gs run-packetrusher-open5gs-roaming: .create-running-env  ##
	$(call run_stack,o5gc,$(subst run-,,$@),core gnb-ue metrics)
stop-packetrusher-open5gs stop-packetrusher-open5gs-roaming:  ##
	$(call stop_stack,o5gc,$(subst stop-,,$@),core gnb-ue metrics)

run-ltesniffer: .create-running-env  ##
	$(call run_stack,o5gc,ltesniffer,ltesniffer)
stop-ltesniffer:  ##
	$(call stop_stack,o5gc,ltesniffer,ltesniffer)

run-oai-upf-iperf:
	docker exec upf iperf3 -s

run-oai-ran-tracer-enb run-oai-ran-tracer-gnb:  ##
run-oai-ran-tracer-%:
	cd docker/oai; export OAI_TRACEE=$*;                                      \
	$(DOCKER_COMPOSE) --profile=oai-ran-tracer up

run-oai-ran-macpdu2wireshark-enb run-oai-ran-macpdu2wireshark-gnb:  ##
run-oai-ran-macpdu2wireshark-%:
	cd docker/oai; export OAI_TRACEE=$*;                                      \
	$(DOCKER_COMPOSE) --profile=oai-ran-macpdu2wireshark up

DOCKER_RUN_SRSRAN_4G = docker run --rm --privileged --tty                     \
    --entrypoint /bin/bash --volume="/dev/bus/usb:/dev/bus/usb" o5gc/srsran-4g
run-srsran-4g-cell_search: ${O5GC_ENV}  ##
	source ${O5GC_ENV};                                                       \
	${DOCKER_RUN_SRSRAN_4G} -xc "build/lib/examples/cell_search               \
	    -b $${EUTRA_BAND} -s $${EUTRA_ARFCN_DL} -e $$((EUTRA_ARFCN_DL+1))"
run-srsran-4g-cell_search-band: ${O5GC_ENV}  ##
	source ${O5GC_ENV};                                                       \
	${DOCKER_RUN_SRSRAN_4G} -xc "build/lib/examples/cell_search               \
	    -b $${EUTRA_BAND}"
run-srsran-4g-cell_measurement: ${O5GC_ENV}  ##
	source ${O5GC_ENV};                                                       \
	${DOCKER_RUN_SRSRAN_4G} -xc "build/lib/examples/cell_measurement -d       \
	    -f $$(scripts/band_helper.py earfcn_to_freq_dl $${EUTRA_BAND} $${EUTRA_ARFCN_DL})"

run-sigdigger run-swagger-ui: .xhost  ##
	cd modules/o5gc/docker/misc;                                              \
	$(DOCKER_COMPOSE) --profile=$(subst run-,,$@) up
