import os
import socket
import subprocess
import sys
import threading
import time

GATE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "house", "gate.py")


def echo_server():
    listener = socket.create_server(("127.0.0.1", 0))

    def serve():
        while True:
            conn, _ = listener.accept()
            threading.Thread(target=echo, args=(conn,), daemon=True).start()

    def echo(conn):
        while True:
            data = conn.recv(65536)
            if not data:
                break
            conn.sendall(data)
        conn.close()

    threading.Thread(target=serve, daemon=True).start()
    return listener.getsockname()[1]


port = echo_server()

payload = os.urandom(3 << 20)
gate = subprocess.run([sys.executable, "-I", GATE, "0", str(port)], input=payload, stdout=subprocess.PIPE, timeout=30)
assert gate.returncode == 0 and gate.stdout == payload, "3 MB did not come back whole"
print("ok carries 3 MB both ways and ends with the connection")

gate = subprocess.Popen([sys.executable, "-I", GATE, "4", str(port)], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
started = time.time()
code = gate.wait(timeout=30)
assert code == 75 and time.time() - started >= 3, f"idle gate ended with {code}"
print("ok closes with 75 when nothing happens")
