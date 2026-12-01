# Reticulum (rnsd) and LXMF (lxmd) for RouterOS containers (arm64, arm/v7, amd64).
#
# Python and the compiled cryptography module come from Alpine packages, so
# nothing is compiled here; rns and lxmf are pure Python and come from PyPI.

ARG ALPINE_VERSION=3.22

FROM docker.io/library/alpine:${ALPINE_VERSION}
ARG RNS_VERSION
ARG LXMF_VERSION
RUN test -n "$RNS_VERSION" || { echo "RNS_VERSION build-arg is required" >&2; exit 1; } \
 && apk add --no-cache python3 py3-cryptography py3-pyserial \
 && apk add --no-cache --virtual .build py3-pip \
 && pip install --no-cache-dir --break-system-packages --no-deps \
        "rns==${RNS_VERSION}" ${LXMF_VERSION:+"lxmf==${LXMF_VERSION}"} \
 && apk del .build \
 && ln -s /var/lib/reticulum /root/.reticulum \
 && ln -s /var/lib/reticulum/lxmd /root/.lxmd \
 && rnsd --version
LABEL org.opencontainers.image.title="mikrotik-reticulum" \
      org.opencontainers.image.description="Reticulum transport node (rnsd) with optional LXMF propagation node, for MikroTik RouterOS containers" \
      org.opencontainers.image.source="https://github.com/kernelorg/mikrotik-reticulum" \
      org.opencontainers.image.licenses="LicenseRef-Reticulum-License" \
      org.opencontainers.image.version="${RNS_VERSION}"
COPY rns-config-merge.py /usr/bin/rns-config-merge
COPY entrypoint.sh /usr/bin/entrypoint.sh
VOLUME ["/var/lib/reticulum"]
EXPOSE 4242
ENTRYPOINT ["/usr/bin/entrypoint.sh"]
