'use strict';
'require view';
'require form';
'require uci';

function domains(value) {
    return Array.from(new Set(String(value || '').split(/[,\r\n]/)
        .map(s => s.trim().toLowerCase()).filter(Boolean)));
}

return view.extend({
    load: function() {
        return uci.load('camomux');
    },

    render: function() {
        const m = new form.Map('camomux', 'CamoMux',
            _('Add a named gateway, save it and select it as the active profile. Changes take effect on Save & Apply.'));
        const main = m.section(form.NamedSection, 'main', 'settings', _('Connection'));
        const gateway = main.option(form.ListValue, 'gateway', _('Active profile'));
        gateway.value('', _('Unconfigured'));
        uci.sections('camomux', 'gateway').forEach(p =>
            gateway.value(p['.name'], p['.name'] + ' · ' + (p.protocol || '')));
        const enabled = main.option(form.Flag, 'enabled', _('Use VPN'),
            _('Turning this off explicitly sends traffic directly via the current WAN.'));
        enabled.default = '1';
        enabled.rmempty = false;

        const peers = m.section(form.GridSection, 'gateway', _('Gateways'));
        peers.addremove = true;
        peers.anonymous = false;
        peers.nodescriptions = true;
        const proto = peers.option(form.ListValue, 'protocol', _('Protocol'));
        proto.value('vless', 'VLESS + REALITY');
        proto.value('shadowsocks', 'Shadowsocks');
        proto.value('trojan', 'Trojan');
        proto.rmempty = false;
        function field(key, label, datatype, secret) {
            const f = peers.option(form.Value, key, label);
            f.rmempty = false;
            if (datatype) f.datatype = datatype;
            if (secret) f.password = true;
            return f;
        }
        field('address', _('Server address'), 'ipaddr("nomask")');
        field('port', _('TCP port'), 'port');
        field('sni', _('Server name'), 'hostname');
        function extra(key, label, protocols, secret) {
            const f = field(key, label, null, secret);
            f.modalonly = true;
            protocols.forEach(protocol => f.depends('protocol', protocol));
            return f;
        }
        extra('uuid', 'UUID', ['vless'], true);
        extra('public_key', _('REALITY public key'), ['vless']);
        extra('short_id', _('Short ID'), ['vless'], true);
        extra('password', _('Password'), ['trojan', 'shadowsocks'], true);
        extra('pin', _('Optional SHA-256 public key pin'), ['trojan']).rmempty = true;

        const routes = m.section(form.NamedSection, 'main', 'settings', _('Direct connections'));
        const bypass = routes.option(form.TextValue, 'bypass', _('Domains and masks'),
            _('Use example.org or *.example.org, separated by commas or new lines. Import replaces the list. Only traffic with a known domain can match.'));
        bypass.rows = 6;
        bypass.load = function(id) {
            return domains(uci.get('camomux', id, 'bypass')).join('\n');
        };
        bypass.validate = (id, value) => domains(value).every(s =>
            s.length <= 253 && /^(\*\.)?[a-z0-9-]+(\.[a-z0-9-]+)*$/.test(s)) ||
            _('Invalid domain or wildcard');
        bypass.write = (id, value) => {
            const names = domains(value);
            if (names.length) uci.set('camomux', id, 'bypass', names);
            else uci.unset('camomux', id, 'bypass');
        };
        const file = routes.option(form.DummyValue, '_import', _('Replace from CSV'));
        file.renderWidget = function(id) {
            return E('input', {type: 'file', accept: '.csv,.txt', change: async ev => {
                const f = ev.target.files[0];
                if (!f) return;
                const text = domains(await f.text()).join('\n');
                bypass.getUIElement(id).setValue(text);
            }});
        };

        const net = m.section(form.NamedSection, 'main', 'settings', _('Routing'));
        const routing = net.option(form.ListValue, 'routing', _('Manage routes'));
        routing.value('auto', _('Automatic'));
        routing.value('external', _('External routing and firewall'));
        routing.rmempty = false;
        for (const [key,label,datatype] of [
            ['lan', _('LAN device'), null], ['wan', _('Bind to WAN device'), null],
            ['tun', _('Tunnel device'), null], ['dns_port', _('Local DNS port'), 'port']
        ]) {
            const opt = net.option(form.Value, key, label);
            if (datatype) opt.datatype = datatype;
            opt.rmempty = key === 'wan';
            if (key === 'lan') opt.default = 'br-lan';
        }
        const strategy = net.option(form.ListValue, 'strategy', _('DNS strategy'));
        for (const value of ['ipv4_only', 'prefer_ipv4', 'prefer_ipv6', 'ipv6_only'])
            strategy.value(value, value);
        return m.render();
    }
});
