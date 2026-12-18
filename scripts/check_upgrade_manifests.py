#!/usr/bin/env python3
"""Compare read-only UpgradeFixtureHarness snapshots. Never print IDs or amounts."""

import argparse
import json
import re
from decimal import Decimal, InvalidOperation
from pathlib import Path


COUNTS = ("ledgerCount", "accountCount", "categoryCount", "budgetCount", "tagCount", "transactionCount")
METRICS = ("transactionTypeCounts", "relationshipIssueCounts", "sentinelNoteCounts")
METADATA = ("stage", "appVersion")


def require(condition, field):
    if not condition:
        raise ValueError(field)


def read_snapshot(path):
    data = json.loads(path.read_text(encoding="utf-8"))
    require(isinstance(data, dict), "JSON object")
    expected = set(COUNTS + METRICS + METADATA + ("profile", "contentChecksum", "accountBalances", "totalAccountBalance"))
    require(data.keys() == expected, "snapshot schema")
    for key in (*METADATA, "profile"):
        require(isinstance(data.get(key), str) and data[key].strip(), key)
    for key in COUNTS:
        require(type(data.get(key)) is int and data[key] >= 0, key)
    require(data["ledgerCount"] > 0, "empty ledger baseline")
    require(re.fullmatch(r"[0-9a-f]{64}", str(data.get("contentChecksum"))), "contentChecksum")
    for key in METRICS:
        require(isinstance(data.get(key), dict), key)
        require(all(type(count) is int and count >= 0 for count in data[key].values()), key)
    require(sum(data["transactionTypeCounts"].values()) == data["transactionCount"], "transactionTypeCounts")
    require(data["relationshipIssueCounts"] and data["sentinelNoteCounts"], "missing diagnostics")
    balances = data.get("accountBalances")
    require(isinstance(balances, dict) and len(balances) == data["accountCount"], "accountBalances")
    try:
        total = sum(Decimal(str(balance)) for balance in balances.values())
        reported = Decimal(str(data.get("totalAccountBalance")))
        require(reported.is_finite() and total == reported, "totalAccountBalance")
    except InvalidOperation:
        raise ValueError("accountBalances") from None
    return data


def compare(paths):
    baseline = None
    stages = set()
    for index, path in enumerate(paths, 1):
        try:
            snapshot = read_snapshot(path)
            stage = snapshot["stage"]
            require(stage not in stages, "repeated stage")
            stages.add(stage)
        except (OSError, UnicodeError, json.JSONDecodeError):
            raise SystemExit(f"第 {index} 份清单无法读取或解析") from None
        except ValueError as error:
            raise SystemExit(f"第 {index} 份清单无效，检查 {error}") from None
        business = {key: value for key, value in snapshot.items() if key not in METADATA}
        if baseline is None:
            baseline = business
        elif business != baseline:
            fields = sorted(key for key in baseline if business[key] != baseline[key])
            raise SystemExit(f"第 {index} 份清单与基线不符，停止写入。差异字段为 {', '.join(fields)}")
    print(f"{len(paths)} 份清单一致，{baseline['ledgerCount']} 本，{baseline['transactionCount']} 笔。")
    if any(baseline["relationshipIssueCounts"].values()):
        print("基线已报告关系异常，请单独复核。")
    print("请另核对选中账本和逐本备份。")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="比对升级前后、尚未编辑的虚构账本审计清单")
    parser.add_argument("baseline", type=Path)
    parser.add_argument("after", type=Path, nargs="+")
    args = parser.parse_args()
    compare([args.baseline, *args.after])
