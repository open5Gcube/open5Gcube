BASE_O5GC_DIR = ${MODULES_DIR}/base/docker/o5gc
USE_BUILD_CACHER ?= $(or $(call get_env,USE_BUILD_CACHER),1)
NPM_REGISTRY ?= $(call get_env,NPM_REGISTRY)
SYNC_CACHES = ccache sccache cargo-registry npm-cache go-cache-dl go-cache-build
CACHES = apt-cacher-ng git downloads ${SYNC_CACHES}

docker-build-o5gc-build-cacher:
	if [ ${USE_BUILD_CACHER} -eq 1 ]; then                                    \
	docker build --file ./modules/base/docker/o5gc/build-cacher.Dockerfile    \
	    --tag o5gc/build-cacher                                               \
	    --label ${OCI_IMG_KEY}.created="$(shell date --rfc-3339=seconds)"     \
	    --build-arg SYNC_CACHES="${SYNC_CACHES}"                              \
	    --build-arg NPM_REGISTRY="${NPM_REGISTRY}"                            \
	    ${DOCKER_PROXY_BUILD_ARGS}                                            \
	  ./modules/base/docker/o5gc;                                             \
	fi
build-cacher-start: docker-build-o5gc-build-cacher
	mkdir -p $(foreach cache,${CACHES},var/cache/${cache})
	cd ${BASE_O5GC_DIR};                                                      \
	if [ ${USE_BUILD_CACHER} -eq 1 ]; then                                    \
	$(DOCKER_COMPOSE) --profile=build-cacher up --detach;                     \
	fi
build-cacher-stop:
	cd ${BASE_O5GC_DIR};                                                      \
	$(DOCKER_COMPOSE) --profile=build-cacher down || true
build-cacher-restart:
	$(MAKE) build-cacher-stop build-cacher-start
build-cacher-clean:
	rm -rf $(foreach cache,${CACHES},var/cache/${cache}/*)

O5GC_BASE_IMAGES = jammy
TIMEZONE = $(shell timedatectl show -p Timezone --value)
# NPM_REGISTRY without a trailing slash: corepack appends /<package>
O5GC_BASE_BUILD_ARGS = USE_BUILD_CACHER=${USE_BUILD_CACHER}                   \
    NPM_REGISTRY=$(patsubst %/,%,${NPM_REGISTRY}) TZ=$(TIMEZONE)
docker-build-o5gc-base:
	$(call docker-build-remotely,${DOCKER_ALL_HOSTS},${O5GC_BASE_IMAGES})
	$(call docker_image_ls,o5gc-base)
docker-build-o5gc-base-%:
	$(call parse-stem,$*)
	$(call docker-build,base,o5gc,base,${O5GC_BASE_BUILD_ARGS} BUILD_HOST=${$@_H} BASE_IMG=${$@_V},,${$@_V},${$@_H})

docker-build-o5gc-zensical:
	$(call docker-build,base,o5gc,zensical)
docker-build-o5gc-webui: docker-build-o5gc-base Documentation-build
	rm -rf modules/base/docker/o5gc/webui/frontend/theme/*
	[ -z "$(call get_env,WEBUI_THEME)" ] ||                                   \
	    cp -a $(call get_env,WEBUI_THEME)/* modules/base/docker/o5gc/webui/frontend/theme/
	$(call docker-build,base,o5gc/webui)

docker-build-simcard: docker-build-o5gc-base
	$(call docker-build,base,simcard)

Documentation-stacks-svg:
	@scripts/stacks_svg.py ${MODULES_DIR}/o5gc/stacks Doc/img/stacks.svg animated
	@scripts/stacks_svg.py ${MODULES_DIR}/o5gc/stacks Doc/img/stacks-hover.svg hover

Documentation-build: docker-build-o5gc-zensical Documentation-stacks-svg
	cd ${BASE_O5GC_DIR};                                                      \
	$(DOCKER_COMPOSE) --profile=docu run --no-TTY --rm documentation build #--strict
Documentation-serve-start: docker-build-o5gc-zensical Documentation-stacks-svg
	cd ${BASE_O5GC_DIR};                                                      \
	$(DOCKER_COMPOSE) --profile=docu up --detach
	@echo Live-reloading docs server available at                             \
	    http://${DEFAULT_ROUTE_IFACE_IP}:$(call get_host_port,documentation_serve)
Documentation-serve-stop:
	cd ${BASE_O5GC_DIR};                                                      \
	$(DOCKER_COMPOSE) --profile=docu down || true

docker-volume-simcard-scripts:
	docker volume rm --force o5gc-simcard-scripts
	docker volume create o5gc-simcard-scripts
	docker container create --name o5gc-tmp -v o5gc-simcard-scripts:/scripts busybox
	docker cp modules/base/docker/simcard/scripts/ o5gc-tmp:/
	docker rm -f o5gc-tmp

webui-start: docker-volume-simcard-scripts
	cd ${BASE_O5GC_DIR};                                                      \
	$(DOCKER_COMPOSE) --profile=webui up --detach --wait
	@echo WebUI available at http://${DEFAULT_ROUTE_IFACE_IP}:${O5GC_WEBUI_HOST_PORT}
webui-stop:
	cd ${BASE_O5GC_DIR};                                                      \
	$(DOCKER_COMPOSE) --profile=webui down || true
webui-restart:
	$(MAKE) webui-stop webui-start

WEBUI_SRC_DIR = ${BASE_O5GC_DIR}/webui
CODESPELL_FILES += $(shell find ${WEBUI_SRC_DIR}/frontend/src/ -name *.ts)    \
                   $(shell find ${WEBUI_SRC_DIR}/frontend/src/ -name *.vue)   \
                   $(shell find ${WEBUI_SRC_DIR}/backend/src/ -name *.py)
