"""Makes the GPU PC look like a local server: 127.0.0.1:11500 on this laptop -> snowball over Tailscale.

Why: assistant apps such as Opensky only allow plain HTTP to local addresses, and Ollama only answers
requests addressed to a local name. Tailscale already encrypts the traffic between the two machines.
Only programs on this laptop can connect. Standard library only.

python client/relay.py [--target snowball:11434] [--port 11500]
"""
import argparse, asyncio, socket


async def pipe(r, w):
    try:
        while data := await r.read(65536):
            w.write(data); await w.drain()
    except (ConnectionError, asyncio.CancelledError):
        pass
    finally:
        if not w.is_closing():
            try: w.write_eof()
            except (OSError, RuntimeError): w.close()


def nodelay(w):
    s = w.get_extra_info("socket")
    s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1); s.setsockopt(socket.SOL_SOCKET, socket.SO_KEEPALIVE, 1)


async def main():
    a = argparse.ArgumentParser(); a.add_argument("--target", default="snowball:11434"); a.add_argument("--port", type=int, default=11500)
    o = a.parse_args(); host, port = o.target.rsplit(":", 1)

    async def handle(r, w):
        try:
            ur, uw = await asyncio.wait_for(asyncio.open_connection(host, int(port)), 8)
        except (OSError, asyncio.TimeoutError) as e:
            print(f"cannot reach {o.target}: {e or 'timed out'}", flush=True)
            body = b'{"error":"The GPU PC is not reachable right now"}'
            w.write(b"HTTP/1.1 502 Bad Gateway\r\nContent-Type: application/json\r\nConnection: close\r\nContent-Length: %d\r\n\r\n" % len(body) + body)
            await w.drain(); w.close(); return
        nodelay(w); nodelay(uw)
        await asyncio.gather(pipe(r, uw), pipe(ur, w))
        uw.close(); w.close()

    s = await asyncio.start_server(handle, "127.0.0.1", o.port)
    print(f"relay ready: http://127.0.0.1:{o.port} -> {o.target}", flush=True)
    async with s: await s.serve_forever()


if __name__ == "__main__":
    try: asyncio.run(main())
    except KeyboardInterrupt: pass
