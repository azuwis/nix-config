#!/usr/bin/env utpl
{%
'use strict';

import { cursor } from "uci";

const fw4 = require("fw4");
const uci = cursor();
const defaults = uci.get_all("portknock")?.default ?? {};

if (!fw4.parse_bool(defaults.enabled ?? "1"))
	exit(0);

const sequence = uniq(fw4.parse_list(defaults, "sequence", "parse_string") ?? []);
const step_timeout = defaults.step_timeout || "3s";
const client_timeout = defaults.client_timeout || "1m";
const whitelist = fw4.parse_list(defaults, "whitelist", "parse_string") ?? [];
const proto = fw4.parse_list(defaults, "proto", "parse_string") ?? [ "tcp", "udp" ];
const ports = uniq(fw4.parse_list(defaults, "ports", "parse_string") ?? []);

const iifnames = filter(fw4.read_state()?.zones ?? [], z => z.name == "wan")[0]?.match_devices;

if (!length(iifnames) || !length(ports) || length(sequence) < 2)
	exit(0);
%}
table inet fw4 {
{% if (length(whitelist)): %}
	set portknock_whitelist {
		type ipv4_addr
		auto-merge
		flags interval
		elements = {{ fw4.set(whitelist, true) }}
	}
{% endif %}
	set portknock_clients {
		type ipv4_addr
		flags dynamic, timeout
	}
	set portknock_candidates {
		type ipv4_addr . inet_service
		flags dynamic, timeout
	}

	chain portknock {
		type filter hook prerouting priority -110; policy accept;

		iifname {{ fw4.set(iifnames) }} meta nfproto ipv4 jump portknock_wan
	}

	chain portknock_wan {
		ct state established,related accept
{% for (let i = 0; i < length(sequence); i++): %}
{%   if (i == 0): %}
		meta nfproto ipv4 tcp dport {{ sequence[i] }} add @portknock_candidates { ip saddr . {{ sequence[i + 1] }} timeout {{ step_timeout }} }
{%   elif (i == length(sequence) - 1): %}
		meta nfproto ipv4 tcp dport {{ sequence[i] }} ip saddr . tcp dport @portknock_candidates ip saddr != @portknock_clients add @portknock_clients { ip saddr timeout {{ client_timeout }} } log prefix "Successful portknock: "
{%   else %}
		meta nfproto ipv4 tcp dport {{ sequence[i] }} ip saddr . tcp dport @portknock_candidates add @portknock_candidates { ip saddr . {{ sequence[i + 1] }} timeout {{ step_timeout }} }
{%   endif %}
{% endfor %}
{% if (length(whitelist)): %}
		meta l4proto {{ fw4.set(proto) }} th dport {{ fw4.set(ports) }} ip saddr @portknock_whitelist accept
{% endif %}
		meta l4proto {{ fw4.set(proto) }} th dport {{ fw4.set(ports) }} ip saddr @portknock_clients accept
		meta l4proto {{ fw4.set(proto) }} th dport {{ fw4.set(ports) }} counter drop
	}
}
