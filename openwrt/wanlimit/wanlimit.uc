#!/usr/bin/env utpl
{%
'use strict';

import { cursor } from "uci";

const fw4 = require("fw4");
const uci = cursor();
const sections = uci.get_all("wanlimit") ?? {};
const defaults = sections.default ?? {};

if (!fw4.parse_bool(defaults.enabled ?? "1"))
	exit(0);

const meter_timeout = defaults.meter_timeout || "1h";
const ban_timeouts = fw4.parse_list(defaults, "ban_timeouts", "parse_string") || [ "1h", "1d", "7d" ];
const timeouts = slice(ban_timeouts, 1);
const blacklist = fw4.parse_list(defaults, "blacklist", "parse_string") ?? [];
const whitelist = fw4.parse_list(defaults, "whitelist", "parse_string") ?? [];

const targets = [];

for (let section in values(sections)) {
	const ports = fw4.parse_list(section, "ports", "parse_string") ?? [];
	const limit_rate = section.limit_rate ?? defaults.limit_rate;

	if (!length(ports) || !limit_rate)
		continue;

	const proto = fw4.parse_list(section, "proto", "parse_string") ?? [ "tcp", "udp" ];

	push(targets, { ports, proto, limit_rate });
}

const iifnames = filter(fw4.read_state()?.zones ?? [], z => z.name == "wan")[0]?.match_devices;

if (!length(iifnames) || !length(targets))
	exit(0);
%}
table inet fw4 {
{% if (length(blacklist)): %}
	set wanlimit_blacklist {
		type ipv4_addr
		auto-merge
		flags interval
		elements = {{ fw4.set(blacklist, true) }}
	}
{% endif %}
{% if (length(whitelist)): %}
	set wanlimit_whitelist {
		type ipv4_addr
		auto-merge
		flags interval
		elements = {{ fw4.set(whitelist, true) }}
	}
{% endif %}
	set wanlimit_ban {
		type ipv4_addr
		flags dynamic, timeout
	}
{% for (let i, timeout in timeouts): %}
	set wanlimit_level{{ i }} {
		type ipv4_addr
		flags dynamic, timeout
		timeout {{ timeout }}
	}
{% endfor %}
	set wanlimit_meter {
		type ipv4_addr
		flags dynamic, timeout
		timeout {{ meter_timeout }}
	}

{# A first offender is banned for ban_timeouts[0] and a hit on wanlimit_levelN for timeouts[N], so the highest level is tested first #}
	chain wanlimit_escalate {
{% if (!length(timeouts)): %}
		update @wanlimit_ban { ip saddr timeout {{ ban_timeouts[0] }} } log prefix "wanlimit ban {{ ban_timeouts[0] }} " counter drop
{% else %}
{% for (let i = length(timeouts) - 1; i >= 0; i--): %}
		ip saddr @wanlimit_level{{ i }} {{ i < length(timeouts) - 1 ? `add @wanlimit_level${i + 1} { ip saddr } ` : "" }}update @wanlimit_ban { ip saddr timeout {{ timeouts[i] }} } log prefix "wanlimit ban {{ timeouts[i] }} " counter drop
{% endfor %}
		add @wanlimit_level0 { ip saddr } update @wanlimit_ban { ip saddr timeout {{ ban_timeouts[0] }} } log prefix "wanlimit ban {{ ban_timeouts[0] }} " counter drop
{% endif %}
	}

	chain wanlimit {
		type filter hook prerouting priority -110; policy accept;
{% if (length(blacklist)): %}
		ip saddr @wanlimit_blacklist counter drop
{% endif %}
{% if (length(whitelist)): %}
		ip saddr @wanlimit_whitelist accept
{% endif %}
		iifname {{ fw4.set(iifnames) }} ip saddr @wanlimit_ban counter drop
{% for (let target in targets): %}
		iifname {{ fw4.set(iifnames) }} meta l4proto {{ fw4.set(target.proto) }} th dport {{ fw4.set(target.ports) }} ct state new add @wanlimit_meter { ip saddr limit rate over {{ target.limit_rate }} } goto wanlimit_escalate
{% endfor %}
	}
}
