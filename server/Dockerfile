FROM debian:bookworm-slim@sha256:e67eeead736ff7bbe258ef088bff683635c561b1fcfefad0806c1df4ab49ce0e AS base
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates simple-obfs jq tini && rm -rf /var/lib/apt/lists/*

FROM base AS tools
RUN apt-get update && apt-get install -y --no-install-recommends curl
RUN curl -fsSL --retry 3 https://github.com/SagerNet/sing-box/releases/download/v1.14.9/sing-box-1.14.9-linux-amd64.tar.gz -o /tmp/sb.tgz && \
    echo '24cadd90f6907ea0c5786a7dd61a3bfc1aa6b6fd0c4455fcf8737b57f6018f33  /tmp/sb.tgz' | sha256sum -c - && \
    tar -xzf /tmp/sb.tgz --strip-components=1 -C /usr/local/bin sing-box-1.14.9-linux-amd64/sing-box
RUN curl -fsSL --retry 3 https://github.com/caddyserver/caddy/releases/download/v2.11.9/caddy_2.11.9_linux_amd64.tar.gz -o /tmp/caddy.tgz && \
    echo '5b8cb7faf8726a2028ad96a66e54e6e81e8f361bc6175e5d22bbd997cc5177fb  /tmp/caddy.tgz' | sha256sum -c - && \
    tar -xzf /tmp/caddy.tgz -C /usr/local/bin caddy

FROM base
# Debian grants file capabilities for low ports. Use an unprivileged copy on 22002.
RUN cp --no-preserve=xattr /usr/bin/obfs-server /usr/local/bin/obfs-server
COPY --from=tools /usr/local/bin/ /usr/local/bin/
COPY Caddyfile config.jq start /opt/
ENV HOME=/tmp
USER 65534:65534
EXPOSE 9443/tcp 8443/tcp 22002/tcp
HEALTHCHECK --interval=20s --timeout=4s --retries=3 CMD ["/opt/start", "health"]
ENTRYPOINT ["/usr/bin/tini","-g","--","/opt/start"]
