import os
import sys


def newest_gate():
    found = []
    for pid in os.listdir("/proc"):
        if not pid.isdigit() or int(pid) == os.getpid():
            continue
        try:
            if os.stat("/proc/" + pid).st_uid != os.getuid():
                continue
            with open("/proc/" + pid + "/cmdline", "rb") as f:
                words = f.read().split(b"\0")
            if not any(w.endswith(b"/.config/rex-house/gate.py") for w in words) or b"python3" not in words[0]:
                continue
            with open("/proc/" + pid + "/environ", "rb") as f:
                found.append((os.stat("/proc/" + pid).st_ctime, f.read()))
        except OSError:
            continue
    return max(found)[1] if found else b""


for pair in newest_gate().split(b"\0"):
    name, equals, value = pair.partition(b"=")
    if equals and name not in os.environb:
        os.environb[name] = value

run = sys.argv[1] if len(sys.argv) > 1 else ""
os.execvp("bash", ["bash", "-lc", run + "; exec bash -l"] if run else ["bash", "-l"])
