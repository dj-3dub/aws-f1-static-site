#!/usr/bin/env python3
"""
diagnose_f1_container.py

One-shot troubleshooting for your static-site container.

What it does:
1) Verifies Docker availability.
2) Checks if the image exists locally (and prints a hint to pull if not).
3) Checks if the chosen host port is already in use.
4) Runs a quick "safe mode" container (no hardening) and probes HTTP.
5) If OK, retries with hardened flags (read-only + tmpfs mounts).
6) Prints container logs on failure and a compact summary at the end.

Usage:
  python3 diagnose_f1_container.py --image ghcr.io/dj-3dub/aws-f1-static-site --tag latest --port 8080
  python3 diagnose_f1_container.py -i ghcr.io/dj-3dub/aws-f1-static-site -t dcdd4c9 -p 8080 -n aws-f1-static-site
"""

import argparse
import json
import os
import shutil
import socket
import subprocess
import sys
import time
from urllib.request import urlopen, Request
from urllib.error import URLError, HTTPError

GREEN = "\033[32m"
YELLOW = "\033[33m"
CYAN = "\033[36m"
RED = "\033[31m"
RESET = "\033[0m"

def sh(cmd, check=False, capture=False):
    if capture:
        return subprocess.run(cmd, shell=True, check=check, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    return subprocess.run(cmd, shell=True, check=check)

def info(msg): print(f"{CYAN}{msg}{RESET}")
def ok(msg): print(f"{GREEN}{msg}{RESET}")
def warn(msg): print(f"{YELLOW}{msg}{RESET}")
def err(msg): print(f"{RED}{msg}{RESET}")

def docker_available():
    if not shutil.which("docker"):
        err("Docker not found in PATH.")
        return False, "docker_not_found"
    out = sh("docker info", capture=True)
    if out.returncode != 0:
        err("`docker info` failed — is Docker Desktop/daemon running?")
        print(out.stdout.strip())
        return False, "docker_not_running"
    ok("Docker is available.")
    return True, "ok"

def image_present(image, tag):
    out = sh(f"docker image inspect {image}:{tag}", capture=True)
    if out.returncode == 0:
        ok(f"Image present locally: {image}:{tag}")
        return True
    warn(f"Image not found locally: {image}:{tag}")
    return False

def port_in_use(port):
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.settimeout(0.2)
        return s.connect_ex(("127.0.0.1", port)) == 0

def curl(url, timeout=3.0):
    try:
        req = Request(url, headers={"User-Agent": "diagnose-f1/1.0"})
        with urlopen(req, timeout=timeout) as resp:
            return resp.getcode(), dict(resp.headers)
    except HTTPError as e:
        return e.code, dict(e.headers) if e.headers else {}
    except URLError as e:
        raise e

def container_logs(name, tail=120):
    out = sh(f"docker logs {name} --tail={tail}", capture=True)
    return out.stdout.strip()

def rm_container(name):
    sh(f"docker rm -f {name} >/dev/null 2>&1 || true")

def run_container(image, tag, name, port, hardened=False):
    rm_container(name)
    base = f"docker run --name {name} -d -p {port}:80 "
    if hardened:
        base += "--read-only --tmpfs /var/run:rw,noexec,nosuid,size=16m "
        base += "--tmpfs /var/cache/nginx:rw,noexec,nosuid,size=32m "
        base += "--tmpfs /tmp:rw,noexec,nosuid,size=16m "
    base += f"{image}:{tag}"
    out = sh(base, capture=True)
    return out.returncode == 0, out.stdout.strip()

def probe_http(port, retries=10, delay=0.5):
    url = f"http://127.0.0.1:{port}/"
    last_err = None
    for i in range(retries):
        try:
            code, headers = curl(url, timeout=2.5)
            return True, code, headers
        except Exception as e:
            last_err = str(e)
            time.sleep(delay)
    return False, None, {"error": last_err or "unknown"}

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("-i", "--image", default="ghcr.io/dj-3dub/aws-f1-static-site", help="Container image")
    ap.add_argument("-t", "--tag", default="latest", help="Image tag")
    ap.add_argument("-n", "--name", default="aws-f1-static-site", help="Container name")
    ap.add_argument("-p", "--port", default=8080, type=int, help="Host port to expose")
    args = ap.parse_args()

    summary = {
        "docker": None,
        "image_present": None,
        "port_in_use": None,
        "safe_mode_ok": None,
        "hardened_ok": None,
        "http_headers": None,
        "http_status": None,
        "notes": [],
    }

    info("Checking Docker availability…")
    ok_docker, code = docker_available()
    summary["docker"] = code
    if not ok_docker:
        print(json.dumps(summary, indent=2))
        sys.exit(1)

    info(f"Checking local image: {args.image}:{args.tag}")
    summary["image_present"] = image_present(args.image, args.tag)
    if not summary["image_present"]:
        warn("Hint: docker pull {img}:{tag}".format(img=args.image, tag=args.tag))

    info(f"Checking if port {args.port} is already in use…")
    summary["port_in_use"] = port_in_use(args.port)
    if summary["port_in_use"]:
        err(f"Port {args.port} is in use. Try: -p 9090 or stop whatever is listening.")
        print(json.dumps(summary, indent=2))
        sys.exit(2)

    # Step 1: Safe mode run
    info("Starting SAFE MODE container (no hardening)…")
    ok_run, cid = run_container(args.image, args.tag, args.name, args.port, hardened=False)
    if not ok_run:
        err("Failed to start container in safe mode. Logs below:")
        print(container_logs(args.name))
        print(json.dumps(summary, indent=2))
        sys.exit(3)

    info("Probing HTTP (safe mode)…")
    ok_http, status, headers = probe_http(args.port)
    if ok_http and status and 200 <= status < 400:
        ok(f"Safe mode HTTP probe ok (status {status}).")
        summary["safe_mode_ok"] = True
        summary["http_status"] = status
        summary["http_headers"] = headers
    else:
        err("HTTP probe failed in safe mode. Container logs:")
        print(container_logs(args.name))
        summary["safe_mode_ok"] = False
        print(json.dumps(summary, indent=2))
        sys.exit(4)

    # Step 2: Hardened run
    info("Restarting with HARDENED flags (read-only + tmpfs)…")
    rm_container(args.name)
    ok_run, cid = run_container(args.image, args.tag, args.name, args.port, hardened=True)
    if not ok_run:
        err("Failed to start container with hardened flags. Logs below:")
        print(container_logs(args.name))
        summary["hardened_ok"] = False
        print(json.dumps(summary, indent=2))
        sys.exit(5)

    info("Probing HTTP (hardened)…")
    ok_http, status, headers = probe_http(args.port)
    if ok_http and status and 200 <= status < 400:
        ok(f"Hardened HTTP probe ok (status {status}).")
        summary["hardened_ok"] = True
        summary["http_status"] = status
        summary["http_headers"] = headers
    else:
        warn("HTTP probe failed in hardened mode. Fetching logs…")
        print(container_logs(args.name))
        summary["hardened_ok"] = False
        print(json.dumps(summary, indent=2))
        sys.exit(6)

    ok("All checks passed.")
    print(json.dumps(summary, indent=2))

if __name__ == "__main__":
    main()
