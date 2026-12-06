# 本地构建：Supervisor 在 HAOS 上直接 build，config.yaml 里不写 image。
# base 为多架构镜像（amd64 / aarch64），已自带 bash、curl、jq、CA 证书、bashio、S6 overlay v3。
FROM ghcr.io/home-assistant/base:3.24

# Supervisor 本地构建会传入 BUILD_ARCH；给默认值便于在本机手工 build 验证。
ARG BUILD_ARCH=amd64
ARG VNT2_VERSION=2.0.11
# 官方 release 资产摘要（GitHub API 的 asset.digest），下载后强制校验，防止供应链篡改。
# 升级 VNT2_VERSION 时必须同步更新这两个值，否则构建会失败。
ARG VNT2_SHA256_AMD64=ca71ac5d9062a06928c1154b7aeb590c62a523570ff471bd69d2f20ab0b4e12e
ARG VNT2_SHA256_AARCH64=12dc3994bc510d0ec95e703254da5115dc70cd48ad9133d767bfee5217087509

RUN apk add --no-cache unzip

# 从 VNT 官方 release 取 musl 静态工具包，同时保留 vnt2_cli 与 vnt2_web（0.3.8 起按运行模式二选一）。
# 用 find 定位而不假设 zip 内部目录结构，避免版本调整后路径变化导致构建失败。
RUN set -eux; \
    case "${BUILD_ARCH}" in \
        amd64)   VNT_TARGET="x86_64-unknown-linux-musl"; VNT_SHA256="${VNT2_SHA256_AMD64}" ;; \
        aarch64) VNT_TARGET="aarch64-unknown-linux-musl"; VNT_SHA256="${VNT2_SHA256_AARCH64}" ;; \
        *) echo "Unsupported BUILD_ARCH: ${BUILD_ARCH}" >&2; exit 1 ;; \
    esac; \
    VNT_URL="https://github.com/vnt-dev/vnt/releases/download/v${VNT2_VERSION}/vnt2-${VNT_TARGET}-v${VNT2_VERSION}.zip"; \
    curl -fsSL -o /tmp/vnt2.zip "${VNT_URL}"; \
    echo "${VNT_SHA256}  /tmp/vnt2.zip" | sha256sum -c -; \
    unzip -o -q /tmp/vnt2.zip -d /opt/vnt2; \
    VNT_CLI="$(find /opt/vnt2 -type f -name vnt2_cli -print -quit)"; \
    VNT_WEB="$(find /opt/vnt2 -type f -name vnt2_web -print -quit)"; \
    test -n "${VNT_CLI}"; \
    test -n "${VNT_WEB}"; \
    install -m 0755 "${VNT_CLI}" /usr/local/bin/vnt2_cli; \
    install -m 0755 "${VNT_WEB}" /usr/local/bin/vnt2_web; \
    rm -rf /tmp/vnt2.zip /opt/vnt2; \
    /usr/local/bin/vnt2_cli -h >/dev/null 2>&1 || true; \
    /usr/local/bin/vnt2_web -h >/dev/null 2>&1 || true

COPY run.sh /
RUN chmod a+x /run.sh

CMD [ "/run.sh" ]
