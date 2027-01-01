import argparse
import asyncio
import ipaddress
import os
import random
import resource
import select
import socket
import ssl
import subprocess
import sys
import time

DOMAIN = "git.eepo.boo"
KNOWN = [3785, 179, 646, 3784, 4784, 5060, 443]
KNOWN_UDP = [3785, 443, 123, 500, 4500, 3478]


def lookup():
    for resolver in ("8.8.8.8", "1.1.1.1", None):
        command = ["dig", "+short", "+time=2", "+tries=1", "A", DOMAIN]
        if resolver:
            command.append(f"@{resolver}")
        for line in subprocess.run(command, capture_output=True, text=True).stdout.split():
            try:
                if ipaddress.ip_address(line).is_global:
                    return line
            except ValueError:
                pass
    sys.exit("DNS lookup failed. Pass porygon's IP, which is in your porygon-ip links: find-ports <ip>")


def parse_ports(text):
    ports = []
    for part in text.split(","):
        first, _, last = part.partition("-")
        ports.extend(range(int(first), int(last or first) + 1))
    if not all(1 <= port <= 65535 for port in ports):
        raise argparse.ArgumentTypeError("ports must be between 1 and 65535")
    return ports


async def check(host, port, context, timeout):
    try:
        _, writer = await asyncio.wait_for(asyncio.open_connection(host, port), timeout)
    except (OSError, asyncio.TimeoutError):
        return "blocked"
    writer.close()
    try:
        _, writer = await asyncio.wait_for(
            asyncio.open_connection(host, port, ssl=context, server_hostname=DOMAIN), timeout * 3)
    except (OSError, asyncio.TimeoutError):
        return "connects, but HTTPS fails"
    writer.close()
    return "works"


async def scan(host, ports, args, verbose):
    context = ssl.create_default_context()
    found = []
    done = 0
    stop = asyncio.Event()
    slots = asyncio.Semaphore(args.rate * 4)

    async def one(port):
        nonlocal done
        try:
            result = await check(host, port, context, args.timeout)
        finally:
            slots.release()
        done += 1
        if result == "works":
            found.append(port)
            if not verbose and len(found) >= args.stop_after:
                stop.set()
        if verbose or result != "blocked":
            print(f"\r{port:<6} {result}", flush=True)

    tasks = set()
    started = time.monotonic()
    for index, port in enumerate(ports):
        if stop.is_set():
            break
        await slots.acquire()
        task = asyncio.create_task(one(port))
        tasks.add(task)
        task.add_done_callback(tasks.discard)
        if not verbose and index % args.rate == 0 and sys.stdout.isatty():
            print(f"\r{done}/{len(ports)} checked", end="", flush=True)
        await asyncio.sleep(max(0, started + (index + 1) / args.rate - time.monotonic()))
    if stop.is_set():
        for task in tasks:
            task.cancel()
    await asyncio.gather(*tasks, return_exceptions=True)
    if not verbose and sys.stdout.isatty():
        print(f"\r{done}/{len(ports)} checked")
    return sorted(found, key=ports.index)


def scan_udp(host, ports, args, verbose):
    """Probe with a made-up QUIC version, which servers answer with the versions they support."""
    client_id, server_id = os.urandom(8), os.urandom(8)
    probe = (b"\xc0\x1a\x2a\x3a\x4a\x08" + server_id + b"\x08" + client_id).ljust(1200, b"\0")
    answer = b"\0\0\0\0\x08" + client_id + b"\x08" + server_id
    waiting = dict.fromkeys(ports)
    found = []
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.setblocking(False)

    def receive(until):
        while True:
            ready, _, _ = select.select([sock], [], [], max(0, until - time.monotonic()))
            if not ready:
                return
            try:
                data, (address, port) = sock.recvfrom(2048)
            except OSError:
                continue
            if address == host and port in waiting and data[1:].startswith(answer):
                del waiting[port]
                found.append(port)
                print(f"\r{port:<6} works", flush=True)

    def enough():
        return not verbose and len(found) >= args.stop_after

    for attempt in (1, 2):
        batch = list(waiting)
        started = time.monotonic()
        for index, port in enumerate(batch):
            if enough():
                break
            for _ in range(20):
                try:
                    sock.sendto(probe, (host, port))
                    break
                except OSError:
                    receive(time.monotonic() + 0.05)
            receive(started + (index + 1) / args.rate)
            if not verbose and index % args.rate == 0 and sys.stdout.isatty():
                print(f"\rtry {attempt} of 2: {index}/{len(batch)} checked", end="", flush=True)
        if waiting and not enough():
            receive(time.monotonic() + args.timeout)
    sock.close()
    if verbose:
        for port in waiting:
            print(f"{port:<6} no answer")
    return sorted(found, key=ports.index)


def main():
    parser = argparse.ArgumentParser(
        description="Find ports that reach porygon's xray from this network")
    parser.add_argument("ip", nargs="?", help="porygon's public IP (default: look it up)")
    parser.add_argument("--udp", action="store_true", help="skip TCP and look for UDP ports only")
    parser.add_argument("--full", action="store_true", help="scan every port without asking first")
    parser.add_argument("--ports", type=parse_ports, help="check only these, e.g. 8000-8100,9000")
    parser.add_argument("--rate", type=int, default=200, help="ports to try per second (default: 200)")
    parser.add_argument("--timeout", type=float, default=3, help="seconds to wait for a port (default: 3)")
    parser.add_argument("--stop-after", type=int, default=3,
                        help="stop the full scan after this many working ports (default: 3)")
    args = parser.parse_args()
    if args.rate < 1 or args.stop_after < 1:
        parser.error("--rate and --stop-after must be at least 1")

    needed = args.rate * 4 + 64
    soft, hard = resource.getrlimit(resource.RLIMIT_NOFILE)
    if hard != resource.RLIM_INFINITY and hard < needed:
        parser.error(f"--rate {args.rate} needs more open files than this system allows ({hard})")
    resource.setrlimit(resource.RLIMIT_NOFILE, (max(soft, needed), hard))

    host = args.ip or lookup()
    print("Turn off Happ and other VPNs first, or the results will be wrong.")

    def known(udp):
        return args.ports or (KNOWN_UDP if udp else KNOWN)

    def others(udp):
        ports = [port for port in range(1, 65536) if port not in known(udp)]
        random.shuffle(ports)
        return ports

    def first_working(choose_ports):
        for udp in protocols:
            ports = choose_ports(udp)
            verbose = len(ports) <= 20
            print(f"\n{'UDP' if udp else 'TCP'}:")
            if udp:
                found = scan_udp(host, ports, args, verbose)
            else:
                found = asyncio.run(scan(host, ports, args, verbose))
            if found:
                return udp, found
        return None

    protocols = [True] if args.udp else [False, True]
    result = first_working(known)
    if not result and not args.ports:
        minutes = 65535 / args.rate / 60
        times = ", then ".join(
            f"UDP up to {minutes * 2:.0f} min" if udp else f"TCP up to {minutes:.0f} min" for udp in protocols)
        question = f"\nNo known port works. Scan all the others? {times}, easy to notice. [y/N] "
        if args.full or (sys.stdin.isatty() and input(question).strip().lower() == "y"):
            result = first_working(others)

    if not result:
        sys.exit("\nNothing works. Try dns-tunnel.")
    udp, found = result
    link = "porygon-quic" if udp else "porygon-ip"
    print(f"\nIn Happ or v2rayN, set the port of a {link} link to: {', '.join(map(str, found))}")


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        os._exit(130)
