#!/usr/bin/env python3
"""Send a Python file (or -c code) to the Blender MCP addon on localhost:9876 and print its stdout; -c code that sets a
`result` variable gets it printed too."""
import json
import socket
import sys

RESULT_PRINT = "\ntry:\n    print(result)\nexcept NameError:\n    pass\n"


def send(command, timeout=600.0):
    s = socket.create_connection(("localhost", 9876), timeout=timeout)
    s.sendall(json.dumps(command).encode("utf-8"))
    buf = b""
    while True:
        chunk = s.recv(1 << 20)
        if not chunk:
            break
        buf += chunk
        try:
            return json.loads(buf.decode("utf-8"))
        except json.JSONDecodeError:
            continue
    return json.loads(buf.decode("utf-8"))


def main():
    args = sys.argv[1:]
    if args and args[0] == "-c":
        code = args[1] + RESULT_PRINT
    elif args and args[0] == "--type":
        print(json.dumps(send({"type": args[1], "params": json.loads(args[2]) if len(args) > 2 else {}}), indent=1))
        return
    else:
        code = open(args[0]).read()
    r = send({"type": "execute_code", "params": {"code": code}})
    if r.get("status") != "success":
        msg = r.get("message", "")
        try:
            print(json.loads(msg).get("traceback", msg))
        except Exception:
            print(msg)
        sys.exit(1)
    print(r["result"].get("result", ""), end="")


if __name__ == "__main__":
    main()
