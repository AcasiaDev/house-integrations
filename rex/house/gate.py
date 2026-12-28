import os
import socket
import sys
import threading
import time

IDLE = int(sys.argv[1]) if len(sys.argv) > 1 else 0
EVERY = min(15, max(1, IDLE // 4)) if IDLE else 15
BUSY_CORES = 0.10
RESTING = 75


def cpu_seconds():
    with open("/proc/stat") as f:
        user, nice, system = f.readline().split()[1:4]
    return (int(user) + int(nice) + int(system)) / os.sysconf("SC_CLK_TCK")


def last_typed():
    newest = 0
    for name in os.listdir("/dev/pts"):
        if name.isdigit():
            try:
                st = os.stat("/dev/pts/" + name)
            except OSError:
                continue
            newest = max(newest, st.st_atime, st.st_mtime)
    return newest


def carry(read, write, done):
    try:
        while True:
            data = read(65536)
            if not data:
                break
            write(data)
    except OSError:
        pass
    done()


def write_all(fd):
    def write(data):
        view = memoryview(data)
        while view:
            view = view[os.write(fd, view):]
    return write


def main():
    ssh = socket.create_connection(("127.0.0.1", int(sys.argv[2]) if len(sys.argv) > 2 else 22))
    ssh.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
    closed = threading.Event()

    def stdin_done():
        try:
            ssh.shutdown(socket.SHUT_WR)
        except OSError:
            pass

    threading.Thread(target=carry, args=(lambda n: os.read(0, n), ssh.sendall, stdin_done), daemon=True).start()
    threading.Thread(target=carry, args=(ssh.recv, write_all(1), closed.set), daemon=True).start()

    busy_at, cpu, at = time.time(), cpu_seconds(), time.monotonic()
    while not closed.wait(EVERY):
        now, used = time.monotonic(), cpu_seconds()
        if (used - cpu) / (now - at) > BUSY_CORES:
            busy_at = time.time()
        cpu, at = used, now
        if IDLE and time.time() - max(busy_at, last_typed()) >= IDLE:
            os._exit(RESTING)
    os._exit(0)


main()
