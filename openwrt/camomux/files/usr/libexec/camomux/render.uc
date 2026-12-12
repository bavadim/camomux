'use strict';
import { cursor } from 'uci';

const db = cursor();
const cfg = db.get_all('camomux', 'main') || {};
const peer = cfg.gateway ? db.get_all('camomux', cfg.gateway) : null;

function check(ok, field) {
    if (!ok) die('Invalid CamoMux setting: ' + field + '\n');
}
function required(key) {
    check(length(peer[key]) > 0, key);
    return peer[key];
}
function port(value, field) {
    check(match(value, /^[1-9][0-9]{0,4}$/) && int(value) <= 65535, field);
    return int(value);
}
function domain(s) {
    check(length(s) <= 253 && match(s, /^[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)*$/), 'domain');
    return lc(s);
}
check(peer && peer['.type'] == 'gateway', 'gateway');
const enabled = cfg.enabled != '0';
const strategy = cfg.strategy || 'ipv4_only';
check(index(['ipv4_only', 'prefer_ipv4', 'prefer_ipv6', 'ipv6_only'], strategy) >= 0, 'strategy');
const device = cfg.tun || 'cmvpn0';
check(match(device, /^[a-zA-Z0-9_.-]{1,15}$/), 'tun');
const external = cfg.routing == 'external';
check(external || cfg.routing == 'auto', 'routing');
const tun = {
    type: 'tun', tag: 'lan', interface_name: device, mtu: 1280,
    address: [cfg.tun4 || '172.31.254.1/30', cfg.tun6 || 'fd77:77:77::1/126'],
    stack: 'gvisor', auto_route: !external
};
if (!external) {
    check(match(cfg.lan, /^[a-zA-Z0-9_.-]{1,15}$/), 'lan');
    tun.include_interface = [cfg.lan];
    tun.auto_redirect = true;
    tun.strict_route = true;
    tun.route_exclude_address = ['10.0.0.0/8','172.16.0.0/12','192.168.0.0/16','fc00::/7','fe80::/10'];
}
const output = [{type: 'direct', tag: 'direct'}];
if (enabled) {
    const proto = required('protocol');
    const remote = required('address');
    check(iptoarr(remote) != null, 'address');
    const upstream = {
        tag: 'vpn', type: proto, server: remote,
        server_port: port(required('port'), 'port'), connect_timeout: '8s'
    };
    if (cfg.wan) upstream.bind_interface = cfg.wan;
    const sni = domain(required('sni'));
    if (proto == 'vless') {
        upstream.uuid = required('uuid');
        upstream.flow = 'xtls-rprx-vision';
        upstream.tls = {
            enabled: true, server_name: sni, utls: {enabled: true, fingerprint: 'chrome'},
            reality: {enabled: true, public_key: required('public_key'), short_id: required('short_id')}
        };
    } else if (proto == 'trojan') {
        upstream.password = required('password');
        upstream.tls = {enabled: true, server_name: sni, alpn: ['http/1.1']};
        if (peer.pin) upstream.tls.certificate_public_key_sha256 = [peer.pin];
    } else if (proto == 'shadowsocks') {
        upstream.password = required('password');
        upstream.method = 'aes-256-gcm';
        upstream.plugin = 'obfs-local';
        upstream.plugin_opts = 'obfs=tls;obfs-host=' + sni;
        upstream.udp_over_tcp = true;
    } else die('Unsupported protocol\n');
    push(output, upstream);
}
const final = enabled ? 'vpn' : 'direct';
const rules = [
    {inbound: 'dns-in', action: 'hijack-dns'},
    {inbound: 'lan', port: 53, action: 'hijack-dns'}
];
const exact = [], suffix = [];
for (let item in (type(cfg.bypass) == 'array' ? cfg.bypass : [cfg.bypass || ''])) {
    for (let raw in split(item, ',')) {
        const name = trim(raw);
        if (!length(name)) continue;
        if (substr(name, 0, 2) == '*.') push(suffix, '.' + domain(substr(name, 2)));
        else push(exact, domain(name));
    }
}
if (enabled && (length(exact) || length(suffix))) {
    push(rules, {action: 'sniff', timeout: '500ms'});
    push(rules, {domain: exact, domain_suffix: suffix, action: 'route', outbound: 'direct'});
}
const inbounds = [tun, {
    type: 'direct', tag: 'dns-in', listen: '127.0.0.1',
    listen_port: port(cfg.dns_port || '1053', 'dns_port')
}];
if (cfg.local_port)
    push(inbounds, {type: 'mixed', tag: 'local', listen: '127.0.0.1',
                    listen_port: port(cfg.local_port, 'local_port')});
const resolver = {
    type: 'https', tag: 'upstream', server: '8.8.8.8', server_port: 443,
    tls: {enabled: true, server_name: 'dns.google', alpn: ['http/1.1']},
    path: '/dns-query'
};
if (enabled) resolver.detour = 'vpn';
print(sprintf('%J\n', {
    log: {level: 'warn'},
    inbounds, outbounds: output,
    dns: {
        servers: [resolver],
        final: 'upstream', reverse_mapping: true, strategy
    },
    route: {rules, final, auto_detect_interface: !external}
}));
