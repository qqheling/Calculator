#!/usr/bin/env python3
"""从 GitHub Releases 同步最新安装包，供 App 的备用更新线路使用。

用法：calc-mirror.py <网站目录> <网站地址>
先下载并核对大小和 SHA-256，全部无误后才更新 latest.json，中途失败不影响线上版本。
"""
import hashlib
import json
import os
import pathlib
import re
import sys
import urllib.request

REPO = "qqheling/Calculator"
MAX_SIZE = 100 * 1024 * 1024
KEEP = 3

root, base = pathlib.Path(sys.argv[1]), sys.argv[2].rstrip("/")


def get(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": "calc-mirror"})
    with urllib.request.urlopen(req, timeout=60) as r:
        data = r.read(MAX_SIZE + 1)
    if len(data) > MAX_SIZE:
        sys.exit("文件过大")
    return data


def write(path: pathlib.Path, data: bytes) -> None:
    tmp = path.with_name("." + path.name + ".tmp")
    tmp.write_bytes(data)
    tmp.chmod(0o644)
    os.replace(tmp, path)


release = json.loads(get(f"https://api.github.com/repos/{REPO}/releases/latest"))
tag = release["tag_name"]
if not re.fullmatch(r"v\d+(\.\d+){1,3}", tag):
    sys.exit(f"标签格式不对：{tag}")
asset = next(a for a in release["assets"] if a["name"].endswith(".ipa"))
digest = asset.get("digest") or ""
if not digest.startswith("sha256:"):
    sys.exit("GitHub 没有提供校验值，不同步")


def matches(data: bytes) -> bool:
    return len(data) == asset["size"] and hashlib.sha256(data).hexdigest() == digest[7:]


ipa = root / f"Calculator-{tag[1:]}.ipa"
if not (ipa.exists() and matches(ipa.read_bytes())):
    data = get(asset["browser_download_url"])
    if not matches(data):
        sys.exit("安装包校验失败")
    write(ipa, data)

info = json.dumps({
    "tag_name": tag,
    "html_url": release["html_url"],
    "body": release.get("body") or "",
    "assets": [{"name": ipa.name, "size": asset["size"], "digest": digest,
                "browser_download_url": f"{base}/{ipa.name}"}],
}, ensure_ascii=False, indent=2).encode()
latest = root / "latest.json"
if not latest.exists() or latest.read_bytes() != info:
    write(latest, info)
    print(f"已更新到 {tag}")

old = sorted((p for p in root.glob("Calculator-*.ipa") if p != ipa), key=lambda p: p.stat().st_mtime, reverse=True)
for p in old[KEEP - 1:]:
    p.unlink()
