import socket, time
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s.bind(("10.10.1.10", 9999))
print("time server on 10.10.1.10:9999 (Ctrl+C to stop)")
while True:
    d, a = s.recvfrom(16)
    s.sendto(repr(time.time()).encode(), a)
