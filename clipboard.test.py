#!/usr/bin/env python3
# Tests bin/omarchy-sandbox-clipboard against a fake guest. Uses the live Wayland
# clipboard (its text is put back afterwards): python3 clipboard.test.py
import base64, os, socket, subprocess, sys, tempfile, time

bridge = os.path.join(os.path.dirname(os.path.abspath(__file__)), "bin/omarchy-sandbox-clipboard")
paste = lambda: subprocess.run(["wl-paste", "-n", "-t", "text"], capture_output=True).stdout
frame = lambda m, d: m + b" " + base64.b64encode(d) + b"\n"
TEXT = b"text/plain;charset=utf-8"

saved = paste()
sockpath = os.path.join(tempfile.mkdtemp(), "clip.sock")
srv = socket.socket(socket.AF_UNIX)
srv.bind(sockpath)
srv.listen(1)
p = subprocess.Popen([sys.executable, bridge, sockpath])
try:
    guest, _ = srv.accept()
    time.sleep(1)
    # From the guest: only text and PNG, valid base64, at most 16 MiB, whole within 5 s.
    guest.sendall(frame(b"text/html", b"bad-type"))
    guest.sendall(TEXT + b" !!not-base64!!\n")
    guest.sendall(TEXT + b" " + b"A" * (23 << 20) + b"\n")
    # A copy that stops halfway is dropped after 5 seconds, not glued to the next.
    guest.sendall(TEXT + b" aGFsZi")
    time.sleep(6)
    guest.sendall(frame(TEXT, b"from-guest"))
    time.sleep(2.5)
    assert paste() == b"from-guest", paste()

    # To the guest: a password manager's copy never goes; an ordinary one does.
    subprocess.run(["wl-copy", "--sensitive"], input=b"host-secret")
    time.sleep(1)
    subprocess.run(["wl-copy"], input=b"host-plain")
    time.sleep(1.5)
    guest.settimeout(0.5)
    sent = b""
    try:
        while chunk := guest.recv(1 << 16):
            sent += chunk
    except socket.timeout:
        pass
    assert sent == frame(TEXT, b"host-plain"), sent
    print("ok")
finally:
    p.terminate()
    subprocess.run(["wl-copy"], input=saved)
