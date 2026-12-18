#!/usr/bin/env python3
"""
App Store Connect の「このバージョンの最新情報」(whatsNew) を各言語で更新するスクリプト。

環境変数:
  ASC_KEY_ID / ASC_ISSUER_ID   : App Store Connect API キー
  ASC_KEY_CONTENT              : .p8 を base64 したもの（または ASC_KEY_PATH に .p8 のパス）
  BUNDLE_ID                    : 省略時 sakataQuiz.SakataChartQuiz

使い方:
  python3 ci/update_whats_new.py <version> <notes.json> [--dry-run]

notes.json は {"ja": "...", "en": "...", ...} の形。
App Store 側のロケール (en-US など) は、完全一致 → 先頭部分 (en) の順で対応させる。
"""

import base64
import json
import os
import sys
import tempfile
import urllib.parse

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cleanup_certs import API_BASE, make_jwt  # noqa: E402

import urllib.request
import urllib.error


def api(token, method, url, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(
        url, data=data, method=method,
        headers={"Authorization": "Bearer " + token, "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req) as resp:
            raw = resp.read().decode()
            return resp.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode(errors="replace")


def get_token():
    key_id = os.environ["ASC_KEY_ID"]
    issuer_id = os.environ["ASC_ISSUER_ID"]
    key_path = os.environ.get("ASC_KEY_PATH")
    if key_path:
        return make_jwt(key_id, issuer_id, key_path)
    fd, tmp = tempfile.mkstemp(suffix=".p8")
    try:
        with os.fdopen(fd, "wb") as f:
            f.write(base64.b64decode(os.environ["ASC_KEY_CONTENT"]))
        os.chmod(tmp, 0o600)
        return make_jwt(key_id, issuer_id, tmp)
    finally:
        os.remove(tmp)


def pick_note(locale, notes):
    if locale in notes:
        return notes[locale]
    for cand in (locale.rsplit("-", 1)[0], locale.split("-")[0]):
        if cand in notes:
            return notes[cand]
    return None


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    dry_run = "--dry-run" in sys.argv
    if len(args) != 2:
        sys.exit(__doc__)
    version, notes_path = args
    with open(notes_path, encoding="utf-8") as f:
        notes = json.load(f)
    bundle_id = os.environ.get("BUNDLE_ID", "sakataQuiz.SakataChartQuiz")

    token = get_token()

    q = urllib.parse.urlencode({"filter[bundleId]": bundle_id})
    status, data = api(token, "GET", f"{API_BASE}/v1/apps?{q}")
    if status != 200 or not data.get("data"):
        sys.exit(f"App not found for {bundle_id} (HTTP {status}): {data}")
    app_id = data["data"][0]["id"]

    q = urllib.parse.urlencode({"filter[versionString]": version, "filter[platform]": "IOS"})
    status, data = api(token, "GET", f"{API_BASE}/v1/apps/{app_id}/appStoreVersions?{q}")
    if status != 200 or not data.get("data"):
        sys.exit(f"Version {version} not found (HTTP {status}): {data}")
    ver = data["data"][0]
    print(f"Version {version}: id={ver['id']} state={ver['attributes'].get('appStoreState')}")

    status, data = api(token, "GET",
                       f"{API_BASE}/v1/appStoreVersions/{ver['id']}/appStoreVersionLocalizations?limit=50")
    if status != 200:
        sys.exit(f"Failed to list localizations (HTTP {status}): {data}")

    failed = False
    for loc in data.get("data", []):
        locale = loc["attributes"]["locale"]
        if dry_run:
            print(f"- {locale}: (current) {loc['attributes'].get('whatsNew')!r}")
        note = pick_note(locale, notes)
        if note is None:
            print(f"- {locale}: no note provided, skipped")
            continue
        if dry_run:
            print(f"- {locale}: (dry-run) -> {note}")
            continue
        body = {"data": {"type": "appStoreVersionLocalizations", "id": loc["id"],
                         "attributes": {"whatsNew": note}}}
        status, resp = api(token, "PATCH", f"{API_BASE}/v1/appStoreVersionLocalizations/{loc['id']}", body)
        if status == 200:
            print(f"- {locale}: updated -> {note}")
        else:
            failed = True
            print(f"- {locale}: FAILED (HTTP {status}) {resp}")
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    main()
