"""Runs the PR #17558 cases against the installed RustDesk and checks the outcome.

Cases (each one session that turns privacy mode 2 on, then off):
  default      the runner's own primary display, first use of the Amyuni driver
  native       primary display at a larger mode the Amyuni display also offers, 100%
  scaled       the same mode at 125%
  unsupported  primary display at a mode the Amyuni display does not offer, 100%
usage: drive.py <pr|base> <out dir>
"""
import json
import os
import subprocess
import sys
import time

import disp

HERE = os.path.dirname(os.path.abspath(__file__))
FALLBACK = "1920x1080"


def area(m):
    w, h = map(int, m.split("x"))
    return w * h


def run_case(name, out_dir):
    p = subprocess.run([sys.executable, os.path.join(HERE, "probe.py"), name, out_dir],
                       capture_output=True, text=True, timeout=600)
    print(p.stderr, file=sys.stderr)
    line = [l for l in p.stdout.splitlines() if l.startswith("{")][-1]
    with open(os.path.join(out_dir, f"{name}.json"), "w") as f:
        f.write(line)
    print(f"--- case {name}\n{line}", flush=True)
    return json.loads(line)


def primary_of(state):
    return next((d for d in state if d.get("primary") and not d.get("amyuni")), None)


def amyuni_of(state):
    return next((d for d in (state or []) if d.get("amyuni") and d.get("mode")), None)


def main():
    variant, out_dir = sys.argv[1:3]
    os.makedirs(out_dir, exist_ok=True)
    results, checks = {}, []

    def check(ok, what):
        checks.append((bool(ok), what))
        print(f"{'PASS' if ok else 'FAIL'} {what}", flush=True)

    def case(name, expect):
        before = primary_of(disp.state())
        r = run_case(name, out_dir)
        results[name] = r
        on = r.get("privacy_on")
        ok_on = isinstance(on, list) and any(p["state"] == "PrvOnSucceeded" for p in on)
        check(ok_on, f"{name}: privacy mode 2 turned on ({on})")
        if not ok_on:
            return r
        amy2, amy12 = amyuni_of(r.get("host_on_2s")), amyuni_of(r.get("host_on_12s"))
        if callable(expect):
            expect = expect(r)
        phys_on = [d for d in r["host_on_12s"] if d.get("active") and not d.get("amyuni")]
        check(not phys_on, f"{name}: physical displays off while on ({phys_on})")
        check(amy12 and amy12["mode"] == expect,
              f"{name}: virtual display {amy12 and amy12['mode']} (2 s: {amy2 and amy2['mode']}), expected {expect}")
        check(r.get("frame_on") == expect, f"{name}: controller frame {r.get('frame_on')}, expected {expect}")
        off = r.get("privacy_off")
        check(isinstance(off, list) and any(p["state"] == "PrvOffSucceeded" for p in off),
              f"{name}: privacy mode 2 turned off ({off})")
        after = primary_of(r["host_after"])
        check(after and after["mode"] == before["mode"] and after["dpi"] == before["dpi"],
              f"{name}: physical display restored {after and after['mode']}@{after and after['dpi']}, "
              f"was {before['mode']}@{before['dpi']}")
        check(r.get("frame_off") == before["mode"],
              f"{name}: controller frame after off {r.get('frame_off')}, expected {before['mode']}")
        return r

    start = disp.state()
    print("host at start:", json.dumps(start), flush=True)
    p0 = primary_of(start)
    phys_modes = p0["modes"]

    # The Amyuni modes are only known once the driver has plugged a display in, so the first case
    # predicts nothing for pr: it records what happened and supplies the mode list.
    def modes_seen(r):
        amy = amyuni_of(r.get("host_on_2s")) or amyuni_of(r.get("host_on_12s"))
        return amy["modes"] if amy else []

    r0 = case("default", lambda r: FALLBACK if variant == "base" or p0["mode"] not in modes_seen(r)
              else p0["mode"])
    amy_modes = modes_seen(r0)
    print("amyuni modes:", amy_modes, flush=True)
    print("physical modes:", phys_modes, flush=True)

    common = [m for m in phys_modes if m in amy_modes and m not in (FALLBACK, p0["mode"])
              and int(m.split("x")[1]) >= 900]
    r1 = "2560x1440" if "2560x1440" in common else max(common, key=area, default=None)
    print("native case mode:", r1, flush=True)
    if r1:
        rc = disp.set_mode(p0["name"], *map(int, r1.split("x")))
        time.sleep(3)
        print("set native mode:", rc, disp.primary(), flush=True)
        case("native", FALLBACK if variant == "base" else r1)

        sc = disp.get_scale(p0["name"])
        print("scale range:", sc, flush=True)
        if sc["max"] >= 125:
            disp.set_scale(p0["name"], 125)
            time.sleep(3)
            now = disp.primary()
            print("set 125%:", now, flush=True)
            check(now["dpi"] == 120, f"scaled: primary dpi {now['dpi']} before the session")
            case("scaled", FALLBACK)
            disp.set_scale(p0["name"], 100)
            time.sleep(3)
            print("back to 100%:", disp.primary(), flush=True)
        else:
            print("scaled: skipped, 125% not offered at", r1, flush=True)
    else:
        print("native/scaled: skipped, no common mode", flush=True)

    only_phys = [m for m in phys_modes if m not in amy_modes and m != FALLBACK]
    r2 = max(only_phys, key=area, default=None)
    print("unsupported case mode:", r2, flush=True)
    if r2:
        rc = disp.set_mode(p0["name"], *map(int, r2.split("x")))
        time.sleep(3)
        print("set unsupported mode:", rc, disp.primary(), flush=True)
        case("unsupported", FALLBACK)
    else:
        print("unsupported: skipped, every physical mode is an Amyuni mode", flush=True)

    disp.set_mode(p0["name"], *map(int, p0["mode"].split("x")))
    failed = [w for ok, w in checks if not ok]
    print(f"\n==== {variant}: {len(checks) - len(failed)}/{len(checks)} checks passed", flush=True)
    for w in failed:
        print("FAILED:", w)
    with open(os.path.join(out_dir, "summary.json"), "w") as f:
        json.dump({"variant": variant, "checks": checks, "amyuni_modes": amy_modes,
                   "physical_modes": phys_modes}, f)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
