#!/usr/bin/env python3
"""
Offline VLESS URI -> Mihomo (Clash Meta) YAML converter.
Zero external dependencies; runs 100% locally without leaking your VPS credentials.

Usage:
  python3 mac/vless_to_mihomo.py "vless://..." "vless://..." -o nodes.yaml
  python3 mac/vless_to_mihomo.py --file vless_links.txt -o nodes.yaml
"""

import argparse
import sys
import urllib.parse


def yaml_quote(value: str) -> str:
    escaped = value.replace("\\", "\\\\").replace('"', '\\"')
    return f'"{escaped}"'


def parse_vless(uri: str, index: int, allow_mlkem: bool = True) -> dict:
    uri = uri.strip()
    if not uri.lower().startswith("vless://"):
        raise ValueError(f"Line {index}: not a vless:// URI")

    parsed = urllib.parse.urlsplit(uri)
    uuid = urllib.parse.unquote(parsed.username or "")
    server = parsed.hostname or ""
    port = parsed.port
    if not uuid or not server or not port:
        raise ValueError(f"Line {index}: missing uuid, server, or port")

    params = urllib.parse.parse_qs(parsed.query, keep_blank_values=True)

    def get(key: str, default: str = "") -> str:
        vals = params.get(key)
        return vals[0] if vals else default

    name = urllib.parse.unquote(parsed.fragment).strip() or f"vless-{index}"
    network = (get("type", "tcp") or "tcp").lower()
    security = (get("security", "none") or "none").lower()
    sni = get("sni") or get("servername")
    fp = get("fp") or get("client-fingerprint")
    flow = get("flow")
    alpn = get("alpn")
    pbk = get("pbk")
    sid = get("sid")
    mlkem = get("support-x25519mlkem768").lower() == "true"

    node = {
        "name": name,
        "type": "vless",
        "server": server,
        "port": port,
        "uuid": uuid,
        "network": network,
        "tls": security in ("tls", "reality"),
        "udp": True,
    }

    if flow:
        node["flow"] = flow
    if sni:
        node["servername"] = sni
    if fp:
        node["client-fingerprint"] = fp
    if alpn:
        node["alpn"] = [x.strip() for x in alpn.split(",") if x.strip()]

    if security == "reality":
        reality_opts = {}
        if pbk:
            reality_opts["public-key"] = pbk
        # Always keep short-id as a string (even if all-digits like "88")
        if sid != "":
            reality_opts["short-id"] = sid
        if allow_mlkem and mlkem:
            reality_opts["support-x25519mlkem768"] = True
        if reality_opts:
            node["reality-opts"] = reality_opts

    if network == "ws":
        ws_opts = {}
        path = get("path")
        host = get("host")
        if path:
            ws_opts["path"] = path
        if host:
            ws_opts["headers"] = {"Host": host}
        if ws_opts:
            node["ws-opts"] = ws_opts
    elif network == "grpc":
        service_name = get("serviceName")
        if service_name:
            node["grpc-opts"] = {"grpc-service-name": service_name}

    return node


def render_yaml(nodes: list[dict]) -> str:
    lines = ["proxies:"]
    for n in nodes:
        lines.append(f"  - name: {yaml_quote(n['name'])}")
        lines.append(f"    type: {n['type']}")
        lines.append(f"    server: {n['server']}")
        lines.append(f"    port: {n['port']}")
        lines.append(f"    uuid: {n['uuid']}")
        lines.append(f"    network: {n['network']}")
        lines.append(f"    tls: {'true' if n['tls'] else 'false'}")
        lines.append(f"    udp: {'true' if n['udp'] else 'false'}")
        if "flow" in n:
            lines.append(f"    flow: {n['flow']}")
        if "servername" in n:
            lines.append(f"    servername: {n['servername']}")
        if "client-fingerprint" in n:
            lines.append(f"    client-fingerprint: {n['client-fingerprint']}")
        if "alpn" in n:
            lines.append("    alpn:")
            for item in n["alpn"]:
                lines.append(f"      - {yaml_quote(item)}")
        if "reality-opts" in n:
            lines.append("    reality-opts:")
            ro = n["reality-opts"]
            if "public-key" in ro:
                lines.append(f"      public-key: {ro['public-key']}")
            if "short-id" in ro:
                lines.append(f"      short-id: {yaml_quote(str(ro['short-id']))}")
            if ro.get("support-x25519mlkem768"):
                lines.append("      support-x25519mlkem768: true")
        if "ws-opts" in n:
            lines.append("    ws-opts:")
            wo = n["ws-opts"]
            if "path" in wo:
                lines.append(f"      path: {yaml_quote(wo['path'])}")
            if "headers" in wo:
                lines.append("      headers:")
                for hk, hv in wo["headers"].items():
                    lines.append(f"        {hk}: {hv}")
        if "grpc-opts" in n:
            lines.append("    grpc-opts:")
            lines.append(f"      grpc-service-name: {yaml_quote(n['grpc-opts']['grpc-service-name'])}")
        lines.append("")
    return "\n".join(lines).rstrip() + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description="Offline VLESS URI to Mihomo YAML converter")
    parser.add_argument("uris", nargs="*", help="One or more vless:// URIs")
    parser.add_argument("-f", "--file", help="Text file containing one vless:// URI per line")
    parser.add_argument("-o", "--output", help="Output YAML file path (default: stdout)")
    parser.add_argument(
        "--no-mlkem",
        action="store_true",
        help="Omit support-x25519mlkem768 for older Mihomo builds",
    )
    args = parser.parse_args()

    raw_uris = list(args.uris)
    if args.file:
        with open(args.file, "r", encoding="utf-8") as fh:
            for line in fh:
                s = line.strip()
                if s and not s.startswith("#"):
                    raw_uris.append(s)

    if not raw_uris:
        parser.print_help(sys.stderr)
        return 2

    nodes = [parse_vless(u, idx + 1, allow_mlkem=not args.no_mlkem) for idx, u in enumerate(raw_uris)]
    output_text = render_yaml(nodes)

    if args.output:
        with open(args.output, "w", encoding="utf-8") as fh:
            fh.write(output_text)
        print(f"Wrote {len(nodes)} node(s) to {args.output}", file=sys.stderr)
    else:
        sys.stdout.write(output_text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
