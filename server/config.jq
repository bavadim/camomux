{
  log: {level: "warn"},
  dns: {servers: [{type: "local", tag: "system"}]},
  inbounds: [
    {type: "vless", listen: "::", listen_port: 9443,
     users: [{uuid: env.VLESS_UUID, flow: "xtls-rprx-vision"}],
     tls: {enabled: true, server_name: env.VLESS_SNI, reality: {
       enabled: true, private_key: env.REALITY_PRIVATE_KEY, short_id: [env.SHORT_ID],
       handshake: {server: "127.0.0.1", server_port: 18444}}}},
    {type: "trojan", tag: "trojan", listen: "::", listen_port: 8443,
     users: [{password: env.TROJAN_PASSWORD}],
     tls: {enabled: true, alpn: ["http/1.1"],
           certificate_path: "/tls/fullchain.pem", key_path: "/tls/privkey.pem"},
     fallback: {server: "127.0.0.1", server_port: 18080}},
    {type: "shadowsocks", listen: "127.0.0.1", listen_port: 18446,
     method: "aes-256-gcm", password: env.SS_PASSWORD, network: "tcp"}
  ],
  outbounds: [{type: "direct", tag: "internet"}],
  route: {
    default_domain_resolver: "system",
    rules: [
      {inbound: "trojan", ip_cidr: ["127.0.0.1/32"], port: 18080, action: "route", outbound: "internet"},
      {action: "resolve", strategy: (env.RESOLVE_STRATEGY // "prefer_ipv4")},
      {ip_is_private: true, action: "reject"},
      {ip_cidr: ["200::/7", "169.254.0.0/16", "100.64.0.0/10", "0.0.0.0/8", "224.0.0.0/4", "fe80::/10", "ff00::/8"], action: "reject"}
    ],
    final: "internet"
  }
}
