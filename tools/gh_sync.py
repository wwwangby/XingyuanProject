# -*- coding: utf-8 -*-
"""gh_sync.py — 用 GitHub Git Data API 推送本地 HEAD 的树到远端 main。

为什么不用 git push：本机到 github.com:443 被重置，只有 api.github.com 通。
本脚本以「树」为单位同步：本地 HEAD 的 tree == 远端 main 的 tree 时视为已同步。

用法:
  python tools/gh_sync.py            # 同步（有差异才提交）
  python tools/gh_sync.py --status   # 只看差异
"""
import base64
import io
import json
import os
import subprocess
import sys
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GIT = os.path.join(ROOT, "tools", "PortableGit", "cmd", "git.exe")
PAT_FILE = os.path.join(ROOT, "tools", "gh_pat.txt")
REPO = "wwwangby/XingyuanProject"
API = "https://api.github.com"
STATE = os.path.join(ROOT, "tools", "remote_state.json")


def pat():
    return io.open(PAT_FILE, encoding="utf-8").read().strip()


def api(method, path, payload=None):
    data = json.dumps(payload).encode("utf-8") if payload is not None else None
    req = urllib.request.Request(API + path, data=data, method=method)
    req.add_header("Authorization", "token " + pat())
    req.add_header("User-Agent", "gh-sync")
    req.add_header("Accept", "application/vnd.github+json")
    if data:
        req.add_header("Content-Type", "application/json")
    with urllib.request.urlopen(req, timeout=180) as resp:
        body = resp.read().decode("utf-8")
    return json.loads(body) if body.strip() else {}


def git(*args, **kw):
    # -c core.quotepath=false：否则 git 会把中文路径输出成 "\345\220\257..." 的八进制转义字面量，
    # 上传到 GitHub 后就会变成一堆带引号的假文件名。
    p = subprocess.run([GIT, "-c", "core.quotepath=false"] + list(args), cwd=ROOT, capture_output=True, **kw)
    if p.returncode != 0:
        raise SystemExit("git %s failed: %s" % (" ".join(args), p.stderr.decode("utf-8", "replace")))
    return p.stdout.decode("utf-8", "replace")


def local_tree_map(tree_sha):
    """本地仓库的 {path: (mode, blob_sha)}。只能用于本地已有的 tree 对象。"""
    out = git("ls-tree", "-r", tree_sha)
    result = {}
    for line in out.splitlines():
        if not line.strip():
            continue
        meta, path = line.split("\t", 1)
        mode, typ, sha = meta.split()
        if typ == "blob":
            result[path] = (mode, sha)
    return result


def remote_tree_map(tree_sha):
    """远端的 {path: (mode, blob_sha)}。

    远端 tree 是 API 现场建的，本地仓库里没有这个对象，`git ls-tree` 会报
    "not a tree object"，所以必须走 API 的 recursive 列表。
    """
    data = api("GET", "/repos/%s/git/trees/%s?recursive=1" % (REPO, tree_sha))
    result = {}
    for e in data.get("tree", []):
        if e.get("type") == "blob":
            result[e["path"]] = (e.get("mode", "100644"), e["sha"])
    return result


def blob_bytes(sha):
    p = subprocess.run([GIT, "cat-file", "blob", sha], cwd=ROOT, capture_output=True)
    if p.returncode != 0:
        raise SystemExit("cat-file failed for " + sha)
    return p.stdout


def main():
    status_only = "--status" in sys.argv
    head = git("rev-parse", "HEAD").strip()
    local_tree = git("rev-parse", "HEAD^{tree}").strip()
    ref = api("GET", "/repos/%s/git/ref/heads/main" % REPO)
    remote_head = ref["object"]["sha"]
    remote_tree = api("GET", "/repos/%s/git/commits/%s" % (REPO, remote_head))["tree"]["sha"]

    print("local  HEAD %s tree %s" % (head[:12], local_tree[:12]))
    print("remote main %s tree %s" % (remote_head[:12], remote_tree[:12]))

    if local_tree == remote_tree:
        print("IN SYNC — 无需推送")
        save_state(head, remote_head, local_tree)
        return 0

    local = local_tree_map(local_tree)
    remote = remote_tree_map(remote_tree)
    added = sorted(p for p in local if p not in remote)
    removed = sorted(p for p in remote if p not in local)
    changed = sorted(p for p in local if p in remote and local[p][1] != remote[p][1])
    print("added %d / changed %d / removed %d" % (len(added), len(changed), len(removed)))
    for p in (added + changed)[:40]:
        print("  + " + p)
    for p in removed[:40]:
        print("  - " + p)
    if status_only:
        return 0

    entries = []
    for path in added + changed:
        mode, sha = local[path]
        data = blob_bytes(sha)
        blob = api("POST", "/repos/%s/git/blobs" % REPO, {
            "content": base64.b64encode(data).decode("ascii"),
            "encoding": "base64",
        })
        entries.append({"path": path, "mode": mode, "type": "blob", "sha": blob["sha"]})
    for path in removed:
        entries.append({"path": path, "mode": "100644", "type": "blob", "sha": None})

    tree = api("POST", "/repos/%s/git/trees" % REPO, {"base_tree": remote_tree, "tree": entries})
    message = git("log", "-1", "--format=%B", head).rstrip("\n")
    commit = api("POST", "/repos/%s/git/commits" % REPO, {
        "message": message, "tree": tree["sha"], "parents": [remote_head],
    })
    api("PATCH", "/repos/%s/git/refs/heads/main" % REPO, {"sha": commit["sha"], "force": False})
    print("PUSHED %s  (%d file(s))" % (commit["sha"], len(entries)))
    save_state(head, commit["sha"], local_tree)
    return 0


def save_state(local_head, remote_head, tree):
    payload = {"local_head": local_head, "remote_head": remote_head, "tree": tree}
    io.open(STATE, "w", encoding="utf-8", newline="\n").write(
        json.dumps(payload, ensure_ascii=False, indent=1) + "\n")


if __name__ == "__main__":
    sys.exit(main())
