#!/usr/bin/env python3
"""sketchybar plugin: show magpie's usage for today (tokens in 亿, cost).

Data source is `magpie usage --csv today`, not /v1/magpie/usage: the gateway
API only counts requests served through the gateway (source=live), while the
Magpie app's "今日" tooltip also includes calls imported from agent logs
(source=log), which is the number users compare against.
"""

import csv
import io
import os
import shutil
import subprocess

GATEWAY_CONFIG = os.path.expanduser("~/.config/magpie/gateway.json")
DEFAULT_PORT = 3425
TIMEOUT = 2.0
USD_CNY = 6.71033
ICON = "\U000f06a9"  # nf-md-robot (verified present in Hack Nerd Font)


def gateway_url() -> str:
    import json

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
    if cny >= 1:
        return f"¥{cny:.2f}"
    return f"¥{cny:.3f}"


def num(row: dict, key: str) -> int:
    try:
        return int(float(row.get(key) or 0))
    except (TypeError, ValueError):
        return 0


def fetch_usage_cli() -> tuple[int, float, bool]:
    binary = shutil.which("magpie") or os.path.expanduser("~/.local/bin/magpie")
    if not os.path.exists(binary):
        binary = "/Applications/magpie.app/Contents/MacOS/magpie"
    out = subprocess.run(
        [binary, "usage", "--csv", "today"],
        capture_output=True,
        text=True,
        timeout=max(TIMEOUT, 8.0),
        check=True,
    ).stdout
    tokens = 0
    cost = 0.0
    unpriced = False
    for row in csv.DictReader(io.StringIO(out)):
        row_tokens = (
            num(row, "input_tokens")
            + num(row, "output_tokens")
            + num(row, "cache_read_tokens")
            + num(row, "cache_write_tokens")
        )
        tokens += row_tokens
        row_cost = float(row.get("cost_usd") or 0)
        cost += row_cost
        if row_tokens > 0 and row_cost == 0:
            unpriced = True
    return tokens, cost, unpriced


def fetch_usage_http() -> tuple[int, float, bool]:
    import json
    import urllib.request

    request = urllib.request.Request(f"{gateway_url()}/v1/magpie/usage?period=today")
    with urllib.request.urlopen(request, timeout=TIMEOUT) as response:
        if response.status != 200:
            raise ValueError(f"HTTP {response.status}")
        data = json.load(response)
    tokens = (
        int(data.get("input") or 0)
        + int(data.get("output") or 0)
        + int(data.get("cache_read") or 0)
    )
    return tokens, float(data.get("cost") or 0), bool(data.get("unpriced"))


def build_label() -> str:
    try:
        tokens, cost, unpriced = fetch_usage_cli()
    except Exception:
        try:
            tokens, cost, unpriced = fetch_usage_http()
        except Exception:
            return "magpie ?"
    return f"{fmt_tokens_yi(tokens)} · ≈{fmt_cost(cost)}{'+' if unpriced else ''}"


def main() -> None:
    label = build_label()
    binary = shutil.which("sketchybar") or "/opt/homebrew/bin/sketchybar"
    subprocess.run(
        [binary, "--set", "magpie", f"icon={ICON}", f"label={label}", "drawing=on"],
        check=False,
    )


if __name__ == "__main__":
    main()
