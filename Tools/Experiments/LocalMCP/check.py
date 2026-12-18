#!/usr/bin/env python3
"""Check the running Incomes sample with an isolated Codex app-server."""

import http.client
import json
import os
from pathlib import Path
import signal
import subprocess
import tempfile


SERVER = "incomes_sample"
TOOL = "get_sample_ledger_balance"
HOST = "127.0.0.1"
PORT = 18765


def check_http(token):
    body = json.dumps({
        "jsonrpc": "2.0",
        "id": 1,
        "method": "initialize",
        "params": {
            "protocolVersion": "2025-11-25",
            "capabilities": {},
            "clientInfo": {"name": "incomes-smoke", "version": "1"},
        },
    })
    auth = {"Authorization": f"Bearer {token}"}

    def request(headers, expected, method="POST", payload=body):
        connection = http.client.HTTPConnection(HOST, PORT, timeout=5)
        try:
            connection.request(method, "/mcp", payload if method == "POST" else None, {
                "Content-Type": "application/json",
                "Accept": "application/json, text/event-stream",
                **headers,
            })
            response = connection.getresponse()
            response.read()
            if response.status != expected:
                raise RuntimeError(f"{method} returned HTTP {response.status}, expected {expected}")
            return response.getheader("Mcp-Session-Id")
        finally:
            connection.close()

    request({}, 401)
    request({"Authorization": "Bearer wrong"}, 401)
    request({**auth, "Origin": "https://example.org"}, 403)
    request({**auth, "Host": "example.org"}, 421)
    print("Missing and wrong tokens, foreign Origin and foreign Host rejected")

    sessions = [request(auth, 200) for _ in range(4)]
    invalid = json.loads(body)
    invalid["params"]["clientInfo"] = False
    request(auth, 400, payload=json.dumps(invalid))
    request({**auth, "Mcp-Session-Id": sessions[0]}, 202, payload=json.dumps({
        "jsonrpc": "2.0", "method": "notifications/initialized",
    }))
    sessions.append(request(auth, 200))
    if not all(sessions) or len(set(sessions)) != 5:
        raise RuntimeError("Expected five distinct session IDs")
    for index, identifier in enumerate(sessions):
        headers = {**auth, "Mcp-Session-Id": identifier, "MCP-Protocol-Version": "2025-11-25"}
        if index > 0:
            request(headers, 200, "DELETE")
        request(headers, 404, "DELETE")
    print("Oldest session expired and deleted sessions rejected")


def check_codex(process, home):
    def timeout(signum, frame):
        raise TimeoutError("Timed out waiting for Codex")

    def send(method, params=None, request_id=None, *, expected_error=None):
        message = {"method": method}
        if params is not None:
            message["params"] = params
        if request_id is not None:
            message["id"] = request_id
        process.stdin.write(json.dumps(message) + "\n")
        process.stdin.flush()
        if request_id is None:
            return
        signal.alarm(30)
        try:
            for line in process.stdout:
                response = json.loads(line)
                if response.get("id") == request_id and "method" not in response:
                    if expected_error is not None:
                        if response.get("error", {}).get("code") != expected_error:
                            raise RuntimeError(f"Expected {method} to return {expected_error}")
                        return
                    if "error" in response:
                        raise RuntimeError(f"Codex failed {method} ({response['error']['code']})")
                    return response["result"]
            raise RuntimeError(f"Codex closed before answering {method}")
        finally:
            signal.alarm(0)

    signal.signal(signal.SIGALRM, timeout)
    send("initialize", {"clientInfo": {"name": "incomes_probe", "version": "1"}}, 1)
    send("initialized")
    thread = send("thread/start", {"cwd": home, "ephemeral": True}, 2)
    thread_id = thread["thread"]["id"]
    status = send("mcpServerStatus/list", {
        "serverName": SERVER, "threadId": thread_id, "detail": "toolsAndAuthOnly",
    }, 3)
    servers = [entry for entry in status["data"] if entry["name"] == SERVER]
    if len(servers) != 1 or set(servers[0]["tools"]) != {TOOL}:
        raise RuntimeError("Expected only the sample balance tool")
    print(f"Codex discovered {TOOL}")

    def call(arguments, request_id, *, expected_error=None):
        return send("mcpServer/tool/call", {
            "threadId": thread_id, "server": SERVER, "tool": TOOL, "arguments": arguments,
        }, request_id, expected_error=expected_error)

    balance = call({"ledger": "sample"}, 4)
    if balance.get("isError") or balance["content"] != [{"type": "text", "text": "175500"}]:
        raise RuntimeError("Unexpected sample balance")
    print("Sample balance is 175500")
    for ident, arguments in enumerate([{}, {"ledger": "other"}, {"ledger": "sample", "extra": 1}], 5):
        call(arguments, ident, expected_error=-32602)
    print("Missing, non-sample and extra arguments rejected")


def run_client():
    with tempfile.TemporaryDirectory() as home:
        Path(home, "config.toml").write_text(
            f'[mcp_servers.{SERVER}]\nurl = "http://{HOST}:{PORT}/mcp"\n'
            'bearer_token_env_var = "INCOMES_MCP_TOKEN"\n'
        )
        with subprocess.Popen(
            ["codex", "app-server"], cwd=home, env={**os.environ, "CODEX_HOME": home},
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True,
        ) as process:
            try:
                check_codex(process, home)
            finally:
                process.terminate()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()


if __name__ == "__main__":
    token = os.environ.get("INCOMES_MCP_TOKEN", "")
    if len(token.encode()) < 32:
        raise SystemExit("Set INCOMES_MCP_TOKEN to the probe's temporary token.")
    check_http(token)
    run_client()
    run_client()
