"""生成备用更新线路的文件：带版本号的 IPA 和 latest.json（字段与 GitHub Releases 接口一致）。

用法：make-mirror.py <标签> <IPA> <更新说明> <输出目录>
"""
import hashlib
import json
import pathlib
import shutil
import sys

tag, ipa, notes, out = sys.argv[1], pathlib.Path(sys.argv[2]), pathlib.Path(sys.argv[3]), pathlib.Path(sys.argv[4])
name = f"Calculator-{tag.removeprefix('v')}.ipa"
data = ipa.read_bytes()

out.mkdir(parents=True, exist_ok=True)
shutil.copyfile(ipa, out / name)
(out / "latest.json").write_text(json.dumps({
    "tag_name": tag,
    "html_url": f"https://github.com/qqheling/Calculator/releases/tag/{tag}",
    "body": notes.read_text(encoding="utf-8"),
    "assets": [{
        "name": name,
        "size": len(data),
        "digest": "sha256:" + hashlib.sha256(data).hexdigest(),
        "browser_download_url": f"https://cdn.jsdelivr.net/gh/qqheling/Calculator@dist/{name}",
    }],
}, ensure_ascii=False, indent=2), encoding="utf-8")
