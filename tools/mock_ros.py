import base64
import hashlib
import json
import math
import socket
import struct
import threading
import time

PORT = 9090
GUID = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11'


def handshake(conn):
    data = b''
    while b'\r\n\r\n' not in data:
        chunk = conn.recv(4096)
        if not chunk:
            return False
        data += chunk
    key = ''
    for line in data.decode('latin1').split('\r\n'):
        if line.lower().startswith('sec-websocket-key:'):
            key = line.split(':', 1)[1].strip()
    accept = base64.b64encode(hashlib.sha1((key + GUID).encode()).digest()).decode()
    resp = ('HTTP/1.1 101 Switching Protocols\r\n'
            'Upgrade: websocket\r\n'
            'Connection: Upgrade\r\n'
            'Sec-WebSocket-Accept: ' + accept + '\r\n\r\n')
    conn.sendall(resp.encode())
    return True


def frame(payload):
    data = payload.encode()
    header = bytearray([0x81])
    n = len(data)
    if n < 126:
        header.append(n)
    elif n < 65536:
        header.append(126)
        header += struct.pack('>H', n)
    else:
        header.append(127)
        header += struct.pack('>Q', n)
    return bytes(header) + data


def pose(t):
    cx = 6.0
    cy = 6.0
    r = 2.2
    w = 0.35
    a = w * t
    x = cx + r * math.cos(a)
    y = cy + r * math.sin(a)
    yaw = a + math.pi / 2.0
    return x, y, yaw


def scan_msg(t):
    x, y, yaw = pose(t)
    n = 120
    ranges = []
    for i in range(n):
        ang = -math.pi + 2 * math.pi * i / n
        d = 1.6 + 0.45 * math.sin(3.0 * ang + 0.4 * t)
        ranges.append(round(d, 3))
    return {
        'op': 'publish',
        'topic': '/scan',
        'msg': {
            'angle_min': -math.pi,
            'angle_max': math.pi,
            'angle_increment': 2 * math.pi / n,
            'range_min': 0.1,
            'range_max': 8.0,
            'ranges': ranges,
        },
    }


def odom_msg(t):
    x, y, yaw = pose(t)
    return {
        'op': 'publish',
        'topic': '/odom',
        'msg': {
            'pose': {
                'pose': {
                    'position': {'x': x, 'y': y, 'z': 0.0},
                    'orientation': {
                        'x': 0.0,
                        'y': 0.0,
                        'z': math.sin(yaw / 2.0),
                        'w': math.cos(yaw / 2.0),
                    },
                }
            }
        },
    }


def serve(conn):
    try:
        if not handshake(conn):
            return
        t0 = time.time()
        while True:
            t = time.time() - t0
            conn.sendall(frame(json.dumps(odom_msg(t))))
            conn.sendall(frame(json.dumps(scan_msg(t))))
            time.sleep(0.1)
    except Exception:
        pass
    finally:
        try:
            conn.close()
        except Exception:
            pass


def main():
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(('0.0.0.0', PORT))
    srv.listen(8)
    print('mock rosbridge on ws://0.0.0.0:%d' % PORT, flush=True)
    while True:
        conn, addr = srv.accept()
        threading.Thread(target=serve, args=(conn,), daemon=True).start()


if __name__ == '__main__':
    main()