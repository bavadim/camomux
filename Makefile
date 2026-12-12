SHELL := /bin/bash
.DEFAULT_GOAL := help

.PHONY: help local up confirm down ssh status packages smoke client sdk check test-apk reset build install tunnel matrix

help:
	@echo 'make local | up | smoke | confirm | status | client | ssh | build | install | tunnel | matrix | check | down'

local:
	lab/vm up local
	lab/packages
	lab/build
	lab/install

up:
	@if systemctl --user is-active -q camomux-openwrt; then echo "Run make down before changing modes"; exit 1; fi
	@test -r lab/local.env || { echo 'Configure lab/local.env first'; exit 1; }
	@test -s .lab/profile || { echo 'Configure .lab/profile first'; exit 1; }
	lab/build
	@source lab/local.env && sudo bash lab/host-net up "$${NIC:-enp4s0}"
	lab/vm up vlan
	lab/router up
	lab/packages
	lab/setup
	lab/install
	lab/apply
	tests/smoke
	tests/tunnel

confirm: smoke tunnel
	@test "$$(cat .lab/mode)" = vlan && test -w /run/camomux-lab/user
	lab/router confirm
	touch /run/camomux-lab/user/confirmed

down:
	lab/vm down
	@rc=0; if test -f lab/local.env && test "$$(cat .lab/mode 2>/dev/null)" = vlan; then lab/router down || rc=1; fi; \
	if test -f /run/camomux-lab/ours; then sudo bash lab/host-net down || rc=1; fi; exit $$rc

ssh status reset:
	lab/vm $@

packages sdk build install:
	lab/$@

smoke tunnel matrix:
	tests/$@

client:
	sudo ip netns exec camotest runuser -u "$$(id -un)" -- curl -q --noproxy '*' -fsS --max-time 15 https://1.1.1.1/cdn-cgi/trace | grep '^ip='

check:
	@for file in lab/host-net lab/image lab/router lab/sdk lab/vm lab/build lab/install lab/setup lab/apply tests/* server/run server/start; do bash -n "$$file" || exit 1; done
	@for file in lab/guest-defaults lab/router-net lab/segment lab/routes openwrt/camomux/files/etc/init.d/camomux; do sh -n "$$file" || exit 1; done
	node --check openwrt/luci-app-camomux/files/www/luci-static/resources/view/camomux.js
	jq -e . openwrt/luci-app-camomux/files/usr/share/*/*/*.json >/dev/null
	jq -n -f server/config.jq >/dev/null
	python3 -m py_compile lab/packages
	git check-ignore -q lab/local.env
	git check-ignore -q .lab/id_ed25519

test-apk: sdk
	tests/apk
