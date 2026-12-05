FROM node:16-bookworm-slim

COPY apt-get.sh /usr/local/bin/
RUN apt-get.sh install git ca-certificates apt-cacher-ng rsync

# npm registry mirror (NPM_REGISTRY in etc/local.env)
ARG NPM_REGISTRY
RUN [ -z "${NPM_REGISTRY}" ] || echo "registry=${NPM_REGISTRY}" > /root/.npmrc

# fork with fixes for building and running behind an HTTP proxy
RUN git clone https://github.com/thdot/git-cache-http-server                  \
    && cd git-cache-http-server                                               \
    && npm install                                                            \
    && npm install --global

# make /bin/sh symlink to bash instead of dash
RUN echo "dash dash/sh boolean false" | debconf-set-selections                \
    && DEBIAN_FRONTEND=noninteractive dpkg-reconfigure dash

ARG SYNC_CACHES
RUN for cache in ${SYNC_CACHES} downloads; do                                 \
        /bin/echo -e                                                          \
            "[$cache]\n"                                                      \
            "path = /var/cache/$cache\n"                                      \
            "read only = no\n"                                                \
            "use chroot = false\n"                                            \
          >> /etc/rsyncd.conf;                                                \
        done

# zz_proxy.conf receives the upstream HTTP proxy at runtime, see entrypoint
RUN touch /etc/apt-cacher-ng/zz_proxy.conf                                    \
    && chmod 666 /etc/default/apt-cacher-ng /etc/apt-cacher-ng/*              \
    && sed -i 's|^\(RUNDIR=\).*|\1"/tmp/apt-cacher-ng"|'                      \
        /etc/init.d/apt-cacher-ng                                             \
    && /bin/echo -e                                                           \
            "SocketPath: /tmp/apt-cacher-ng/socket\n"                         \
            "PidFile: /tmp/apt-cacher-ng/pid\n"                               \
            "PassThroughPattern: .*\n"                                        \
            "LogDir:\n"                                                       \
        >> /etc/apt-cacher-ng/acng.conf

COPY build-cacher-entrypoint.sh /
CMD ["/build-cacher-entrypoint.sh"]
