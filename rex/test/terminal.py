import os
import subprocess
import sys
import tempfile
import time

here = os.path.dirname(os.path.abspath(__file__))
with tempfile.TemporaryDirectory() as home:
    folder = home + "/.config/rex-house"
    os.makedirs(folder)
    with open(folder + "/gate.py", "w") as f:
        f.write("import time\ntime.sleep(30)\n")
    base = {"PATH": os.environ["PATH"], "HOME": home}
    gate = subprocess.Popen(["python3", "-I", folder + "/gate.py"], env={**base, "TEAM_TOKEN": "from the house", "KEPT": "gate"})
    time.sleep(0.5)
    out = subprocess.run(
        [sys.executable, "-I", here + "/../house/terminal.py", 'printf "%s|%s" "$TEAM_TOKEN" "$KEPT"'],
        env={**base, "KEPT": "terminal"}, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=10,
    ).stdout
    gate.kill()
    gate.wait()
assert out == "from the house|terminal", out
print("ok a terminal gets the house's variables and keeps its own")
