#!/usr/bin/env python3
"""sketchybar plugin: show magpie's usage for today (tokens in 亿, cost)."""

import json
import os
import shutil
import subprocess
import urllib.request

GATEWAY_CONFIG = os.path.expanduser("~/.config/magpie/gateway.json")
DEFAULT_PORT = 3425
TIMEOUT = 2.0
USD_CNY = 6.71
ICON = "\U000f06a9"  # nf-md-robot (verified present in Hack Nerd Font)


def gateway_url() -> str:
    port = DEFAULT_PORT
    try:
        with open(GATEWAY_CONFIG, encoding="utf-8") as f:
            addr = json.load(f).get("addr")
        if isinstance(addr, str) and ":" in addr:
            candidate = addr.rsplit(":", 1)[1]
            if candidate.isdigit():
                port = int(candidate)
    except (OSError, ValueError, AttributeError):
        pass
    return f"http://127.0.0.1:{port}"


def fmt_tokens_yi(count: float) -> str:
    yi = int(count) / 100_000_000
    text = f"{yi:.2f}" if yi >= 1 else f"{yi:.3f}"
    return f"{text.rstrip('0').rstrip('.')}亿"


def fmt_cost(usd: float) -> str:
    cny = float(usd) * USD_CNY
    if cny >= 100:
        return f"¥{cny:.0f}"
    return f"¥{cny:.2f}"


def fetch_usage() -> dict:
    request = urllib.request.Request(f"{gateway_url()}/v1/magpie/usage?period=today")
    with urllib.request.urlopen(request, timeout=TIMEOUT) as response:
        if response.status != 200:
            raise ValueError(f"HTTP {response.status}")
        return json.load(response)


def build_label(data: dict) -> str:
    # 今天 97% 的流量是 cache_read，只算 input+output 会长期停在 0.026亿 不动
    tokens = (
        int(data.get("input") or 0)
        + int(data.get("output") or 0)
        + int(data.get("cache_read") or 0)
    )
    return f"{fmt_tokens_yi(tokens)} · {fmt_cost(data.get('cost') or 0)}"


def main() -> None:
    try:
        label = build_label(fetch_usage())
    except Exception:
        label = "magpie ?"

    binary = shutil.which("sketchybar") or "/opt/homebrew/bin/sketchybar"
    subprocess.run(
        [binary, "--set", "magpie", f"icon={ICON}", f"label={label}", "drawing=on"],
        check=False,
    )


if __name__ == "__main__":
    main()
