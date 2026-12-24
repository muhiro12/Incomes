#!/usr/bin/env python3
"""Check the running Incomes sample with an isolated Codex app-server."""

import argparse
from decimal import Decimal
import getpass
import http.client
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import tempfile
import time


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


def check_codex(process, home, mode, *, change_access=None):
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
        signal.alarm(3 if mode == "stop" and method == "mcpServer/tool/call" else 30)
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
    if mode != "sample":
        if len(servers) != 1:
            raise RuntimeError("Expected one Incomes server")
        return check_actions(send, thread_id, servers[0]["tools"], mode, change_access=change_access)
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


def public_tools():
    sources = Path(__file__).resolve().parents[3] / "Incomes/Sources"
    tools = set()
    for path in sources.rglob("*Intent.swift"):
        source = path.read_text()
        if "func perform()" in source and not re.search(r"\bisDiscoverable\s*=\s*false\b", source):
            tools.add(re.sub(r"([a-z0-9])([A-Z])", r"\1_\2", path.stem[:-6]).lower())
    return tools


def check_actions(send, thread_id, tools, mode, *, change_access=None):
    expected = public_tools()
    if set(tools) != expected:
        raise RuntimeError(f"Missing {sorted(expected - set(tools))}, unexpected {sorted(set(tools) - expected)}")
    print(f"Codex discovered all {len(expected)} tools", flush=True)
    if mode == "catalog":
        return
    ids = iter(range(4, 100))

    def call(tool, args=None, error=None, *, requires_plan=False):
        response = send("mcpServer/tool/call", {
            "threadId": thread_id, "server": SERVER, "tool": tool, "arguments": args or {},
        }, next(ids), expected_error=error)
        if requires_plan:
            message = ("Creating or editing additional ledgers and their items requires the Monthly Plan. "
                       "Check your subscription in Incomes settings.")
            if response.get("isError") is not True or response["content"] != [{"type": "text", "text": message}]:
                raise RuntimeError(f"Missing subscription error for {tool}")
            return
        if error is None:
            if response.get("isError"):
                raise RuntimeError(f"Tool failed: {tool}")
            return json.loads(response["content"][0]["text"])

    if mode == "lapse":
        ledgers = call("get_ledgers")
        extra, = [ledger["id"] for ledger in ledgers if ledger["name"] == "Extra"]
        call("rename_ledger", {"ledger": "default", "name": "Extra"}, -32603)
        item = {"date": "2026-04-03", "income": "1", "outgo": "0", "category": "Test", "content": "Test"}
        created = call("create_item", {**item, "ledger": extra})
        target = {"item": created["id"], "revision": created["revision"]}
        change_access()
        call("create_ledger", {"name": "Other"}, requires_plan=True)
        call("rename_ledger", {"ledger": extra, "name": "Renamed"}, requires_plan=True)
        for tool in ("create_item", "create_and_show_item"):
            call(tool, {**item, "ledger": extra}, requires_plan=True)
        call("update_item", {**target, "income": "2"}, requires_plan=True)
        call("delete_item", target, requires_plan=True)
        if (call("get_ledgers") != ledgers or
                call("get_items", {"date": item["date"], "ledger": extra}) != [created]):
            raise RuntimeError("A denied write changed the additional ledger")
        if call("create_item", item)["ledger"] != "default" or call("get_all_items_count") != 4:
            raise RuntimeError("Subscription lapse blocked the default ledger or redirected a write")
        print("Plan errors, read-only additional ledger and editable default ledger verified", flush=True)
        return
    if mode == "expire":
        if call("get_all_items_count") != 3:
            raise RuntimeError("Timed grant was not usable before expiry")
        change_access()
        call("get_all_items_count", error=-32600)
        call("get_all_items_count", error=-32600)
        print("24-hour grant survived relaunch and expired on an open connection", flush=True)
        return
    if mode == "declined":
        call("get_all_items_count", error=-32600)
        call("get_all_items_count", error=-32600)
        return
    if mode == "approved":
        for name, read_only, destructive in (
            ("get_ledger_balance", True, None), ("create_item", False, False),
            ("update_item", False, True), ("delete_item", False, True),
            ("rename_ledger", False, True), ("show_items", False, False),
        ):
            hints = tools[name]["annotations"]
            if hints["readOnlyHint"] != read_only or (
                destructive is not None and hints["destructiveHint"] != destructive
            ):
                raise RuntimeError(f"Unexpected annotations for {name}")
        call("create_ledger", {"name": "Declined"}, -32600)
        item = {"date": "2026-04-03", "income": "1", "outgo": "0", "category": "Test", "content": "Test"}
        created = call("create_item", item)
        call("rename_ledger", {"ledger": "default", "name": "Sample"})
        if call("get_all_items_count") != 4 or call("get_ledgers")[0]["name"] != "Sample":
            raise RuntimeError("The approved writes did not round-trip")
        target = {"item": created["id"], "revision": created["revision"]}
        call("update_item", {**target, "scope": "allItems", "income": "3"}, -32602)
        call("delete_item", {"item": created["id"]}, -32602)
        changed = call("update_item", {**target, "priority": 3, "category": "Shared"})
        edited = {"item": changed["id"], "revision": changed["revision"]}
        call("update_item", {**target, "income": "7"}, -32602)
        call("delete_item", target, -32602)
        corrected = call("update_item", {**edited, "income": "123.45"})
        if (corrected["id"] != created["id"] or corrected["revision"] == changed["revision"]
                or corrected["income"] != "123.45" or corrected["priority"] != 3 or corrected["category"] != "Shared"
                or any(corrected[key] != item[key] for key in ("date", "content", "outgo"))):
            raise RuntimeError("Single-field correction changed other values")
        survivor = call("create_item", {**item, "category": "Shared"})
        if call("delete_item", {"item": corrected["id"], "revision": corrected["revision"]}) is not True:
            raise RuntimeError("Deletion failed")
        if call("get_items", {"date": item["date"]}) != [survivor]:
            raise RuntimeError("Wrong same-day item or relationship changed")
        series = call("create_item", {**item, "repeatCount": 3})
        repeat = {"repeatID": series["repeatID"]}
        selected = {"item": series["id"], "revision": series["revision"]}
        call("update_item", selected, -32602)
        call("update_item", {**selected, "income": "1"}, -32602)
        if call("get_repeat_items_count", repeat) != 3:
            raise RuntimeError("Unchanged input detached an occurrence")
        detached = call("update_item", {**selected, "outgo": "2"})
        if detached["repeatID"] == series["repeatID"] or call("get_repeat_items_count", repeat) != 2:
            raise RuntimeError("The edit did not detach exactly one occurrence")
        print("Single-item edits, repeat scope, stale and bulk rejection and shared-tag deletion passed", flush=True)
        return
    balance = call("get_ledger_balance", {"ledger": "default"})
    if not Decimal(balance["amount"]).is_finite() or not balance["currencyCode"]:
        raise RuntimeError("Unexpected balance format")
    print("Codex read the default balance and currency. Values withheld.", flush=True)
    if mode == "native":
        if call("get_all_items_count") != 3:
            raise RuntimeError("Expected only the three minimal fixtures")
        print("Native in-memory catalog and three sample items verified", flush=True)
        if change_access:
            change_access()
            try:
                call("get_all_items_count")
            except RuntimeError as error:
                if "Codex failed mcpServer/tool/call" not in str(error) and "Tool failed" not in str(error):
                    raise
            else:
                raise RuntimeError("A revoked connection could still read")
            print("Revocation also blocked the existing connection", flush=True)
        return
    if mode == "stop":
        call("create_ledger", {"name": "Cancelled"}, -32600)
        return
    if mode == "restarted":
        if call("get_all_items_count") != 2 or len(call("get_ledgers")) != 1:
            raise RuntimeError("The stopped operation changed the ledger")
        return
    if mode != "integration":
        return
    # Mutations are exclusive to the disposable host, never the TestFlight check.
    for tool, args in [
        ("get_ledger_balance", {"ledger": "unknown"}),
        ("get_ledger_balance", {"extra": True}),
        ("get_items", {"date": "2025-02-30"}),
        ("get_yearly_duplication_target_years", {"range": 51}),
        ("get_items", {}),
    ]:
        call(tool, args, -32602)
    count = call("get_all_items_count")
    if [x["id"] for x in call("get_ledgers")] != ["default"]:
        raise RuntimeError("Expected only the default ledger")
    call("create_ledger", {"name": "Declined"}, -32600)
    if len(call("get_ledgers")) != 1:
        raise RuntimeError("Declined creation changed the ledger")
    name = f"Sample {count + 1}"
    renamed = call("rename_ledger", {"ledger": "default", "name": name})
    if renamed != {"id": "default", "name": name} or call("get_ledgers") != [renamed]:
        raise RuntimeError("Ledger rename did not round-trip")
    # Item queries return the entire month. Give each client its own month.
    item = {"date": f"2026-{count + 1:02}-15", "income": "1200", "outgo": "0", "category": "Test", "content": "probe"}
    created = call("create_item", item)
    if (call("get_items", {"date": item["date"]}) != [created] or created["content"] != "probe"
            or call("get_all_items_count") != count + 1):
        raise RuntimeError("Created item did not round-trip")
    if call("get_repeat_items_count", {"repeatID": created["repeatID"]}) != 1:
        raise RuntimeError("Incorrect repeat membership")
    if call("show_items", {"date": item["date"]}) != [created]:
        raise RuntimeError("Display did not match the created item")
    for tool in ("get_previous_item", "get_previous_item_date", "get_previous_item_net_income",
                 "get_previous_item_content", "get_next_item", "get_next_item_content",
                 "get_next_item_net_income", "get_next_item_date", "get_next_items",
                 "get_previous_items", "get_year_items_count", "show_charts"):
        call(tool, {"date": item["date"]})
    for tool in ("get_category_facets", "get_duplicate_tags", "get_orphan_tags",
                 "get_yearly_duplication_source_years",
                 "get_yearly_duplication_target_years", "suggest_yearly_duplication"):
        call(tool)
    print("Validation, ledger denial, rename and item creation without confirmation, display and tags passed", flush=True)


def run_client(mode="sample"):
    with tempfile.TemporaryDirectory() as home:
        Path(home, "config.toml").write_text(
            f'[mcp_servers.{SERVER}]\nurl = "http://{HOST}:{PORT}/mcp"\n'
            'bearer_token_env_var = "INCOMES_MCP_TOKEN"\n'
        )
        with subprocess.Popen(
            ["codex", "app-server"], cwd=home,
            env={"HOME": home, "CODEX_HOME": home, "PATH": os.environ["PATH"], "TMPDIR": home,
                 "INCOMES_MCP_TOKEN": os.environ["INCOMES_MCP_TOKEN"]},
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True,
        ) as process:
            try:
                check_codex(process, home, mode)
            finally:
                process.stdin.close()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--live", action="store_true", help="Read only, with a temporary Incomes token")
    parser.add_argument("--catalog-only", action="store_true", help="Discover tools without reading any ledger")
    options = parser.parse_args()
    if options.catalog_only and not options.live:
        parser.error("--catalog-only requires --live")
    token = os.environ.get("INCOMES_MCP_TOKEN", "")
    if options.live:
        token = token or getpass.getpass("Incomes token: ")
        if not re.fullmatch(r"incomes_[A-Za-z0-9+/]{43}=", token):
            raise SystemExit("Expected a temporary Incomes token.")
        os.environ["INCOMES_MCP_TOKEN"] = token
        for _ in range(2):
            run_client("catalog" if options.catalog_only else "live")
    else:
        if len(token.encode()) < 32 or token.startswith("incomes_"):
            raise SystemExit("Set INCOMES_MCP_TOKEN to the probe's temporary token.")
        check_http(token)
        mode = "integration" if os.environ.get("INCOMES_INTEGRATION") == "1" else "sample"
        run_client(mode)
        run_client(mode)

        if mode == "integration":
            # Closing the listener can interrupt the reply to a pending call.
            try:
                run_client("stop")
            except TimeoutError:
                pass
            for _ in range(40):
                connection = http.client.HTTPConnection(HOST, PORT, timeout=2)
                try:
                    connection.request("POST", "/mcp", "", {"Authorization": f"Bearer {token}"})
                    if connection.getresponse().status == 401:
                        break
                except OSError:
                    pass
                finally:
                    connection.close()
                time.sleep(0.1)
            else:
                raise RuntimeError("Old token not rejected after restart")
            os.environ["INCOMES_MCP_TOKEN"] = token + "-new"
            run_client("restarted")
            print("Revoked a pending write, rejected the old token and reconnected with only the two expected items")
