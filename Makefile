SHELL := /bin/bash
.DEFAULT_GOAL := help

.PHONY: help local up confirm down ssh status packages smoke client sdk check test-apk reset

help:
	@echo 'make local | up | smoke | confirm | status | client | ssh | packages | sdk | test-apk | reset | down'

local:
	lab/vm up local
	lab/packages

up:
	@if systemctl --user is-active -q camomux-openwrt; then echo "Run make down before changing modes"; exit 1; fi
	@test -r lab/local.env || { echo 'Configure lab/local.env first'; exit 1; }
	@source lab/local.env && sudo bash lab/host-net up "$${NIC:-enp4s0}"
	lab/vm up vlan
	lab/router up
	lab/packages
	tests/smoke

confirm: smoke
	@test "$$(cat .lab/mode)" = vlan && test -w /run/camomux-lab/user
	lab/router confirm
	touch /run/camomux-lab/user/confirmed

down:
	lab/vm down
	@if test -f lab/local.env && { test -f /run/camomux-lab/ours || test "$$(cat .lab/mode 2>/dev/null)" = vlan; }; then lab/router down; fi
	@if test -f /run/camomux-lab/ours; then sudo bash lab/host-net down; fi

ssh status reset:
	lab/vm $@

packages sdk:
	lab/$@

smoke:
	tests/smoke

client:
	sudo ip netns exec camotest runuser -u "$$(id -un)" -- curl -q --noproxy '*' -fsS --max-time 15 https://1.1.1.1/cdn-cgi/trace | grep '^ip='

check:
	@for file in lab/host-net lab/image lab/router lab/sdk lab/vm tests/smoke tests/apk; do bash -n "$$file" || exit 1; done
	sh -n lab/guest-defaults
	sh -n lab/router-net
	python3 -m py_compile lab/packages
	git check-ignore -q lab/local.env
	git check-ignore -q .lab/id_ed25519

test-apk: sdk
	tests/apk
