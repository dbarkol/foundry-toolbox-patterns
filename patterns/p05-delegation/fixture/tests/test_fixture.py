import json
from datetime import UTC, datetime, timedelta
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Thread
from uuid import UUID

import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import rsa
from jwt.algorithms import RSAAlgorithm
from starlette.testclient import TestClient

from fixture import Settings, create_app

TENANT = UUID("10000000-0000-4000-8000-000000000001")
AUDIENCE = UUID("10000000-0000-4000-8000-000000000002")
CLIENT = UUID("10000000-0000-4000-8000-000000000003")
USER_A = "10000000-0000-4000-8000-000000000004"
USER_B = "10000000-0000-4000-8000-000000000005"


@pytest.fixture
def fixture_client():
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    public_key = json.loads(RSAAlgorithm.to_jwk(key.public_key()))
    public_key.update(kid="test-key", use="sig")
    jwks = json.dumps({"keys": [public_key]}).encode()

    class Keys(BaseHTTPRequestHandler):
        def do_GET(self):
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(jwks)))
            self.end_headers()
            self.wfile.write(jwks)

    with ThreadingHTTPServer(("127.0.0.1", 0), Keys) as server:
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        settings = Settings(TENANT, AUDIENCE, CLIENT, "https://fixture.example/mcp")
        try:
            with TestClient(
                create_app(settings, jwks_url=f"http://127.0.0.1:{server.server_port}/keys"),
                base_url="https://fixture.example",
            ) as client:
                yield client, key
        finally:
            server.shutdown()
            thread.join()


def token(key, **overrides):
    now = datetime.now(UTC)
    return jwt.encode(
        {
            "iss": f"https://login.microsoftonline.com/{TENANT}/v2.0",
            "aud": str(AUDIENCE),
            "iat": now,
            "nbf": now,
            "exp": now + timedelta(minutes=5),
            "tid": str(TENANT),
            "oid": USER_A,
            "azp": str(CLIENT),
            "scp": "Fixture.Access",
            "roles": ["Fixture.Reader"],
            **overrides,
        },
        key,
        algorithm="RS256",
        headers={"kid": "test-key"},
    )


def mcp(client, access_token, method, params):
    return client.post(
        "/mcp",
        headers={
            "Authorization": f"Bearer {access_token}",
            "Accept": "application/json, text/event-stream",
            "MCP-Protocol-Version": "2025-11-25",
        },
        json={"jsonrpc": "2.0", "id": 1, "method": method, "params": params},
    )


def protected_call(client, access_token):
    return mcp(client, access_token, "tools/call", {
        "name": "get_protected_resource", "arguments": {},
    })


def test_reader_can_get_the_protected_resource(fixture_client):
    client, key = fixture_client
    reply = protected_call(client, token(key))
    assert reply.status_code == 200
    result = reply.json()["result"]
    assert not result.get("isError")
    assert result["structuredContent"] == {"resource": "synthetic-release-notes"}


def test_reader_grant_does_not_leak_to_second_user(fixture_client):
    client, key = fixture_client
    reader = token(key)
    visitor = token(key, oid=USER_B, roles=["Fixture.Visitor"])
    assert not protected_call(client, reader).json()["result"].get("isError")
    denied = protected_call(client, visitor).json()["result"]
    assert denied["isError"]
    assert "Fixture.Reader is required" in denied["content"][0]["text"]
    assert "synthetic-release-notes" not in json.dumps(denied)

    subjects = [
        mcp(client, access, "tools/call", {"name": "whoami", "arguments": {}})
        .json()["result"]["structuredContent"]["subject"]
        for access in (reader, visitor, reader)
    ]
    assert subjects[0] == subjects[2] != subjects[1]
    assert USER_A not in subjects and USER_B not in subjects


def test_reader_is_denied_the_audit_report_without_auditor_role(fixture_client):
    client, key = fixture_client
    reader = token(key)
    auditor = token(key, roles=["Fixture.Reader", "Fixture.Auditor"])
    audit = {"name": "get_audit_report", "arguments": {}}

    denied = mcp(client, reader, "tools/call", audit).json()["result"]
    assert denied["isError"]
    assert "Fixture.Auditor is required" in denied["content"][0]["text"]
    assert "synthetic-audit-report" not in json.dumps(denied)

    allowed = mcp(client, auditor, "tools/call", audit).json()["result"]
    assert allowed["structuredContent"] == {"resource": "synthetic-audit-report"}


@pytest.mark.parametrize(("claims", "status"), [
    ({"aud": str(CLIENT)}, 401),
    ({"iss": "https://issuer.example/v2.0"}, 401),
    ({"azp": str(AUDIENCE)}, 401),
    ({"exp": 1}, 401),
    ({"idtyp": "app", "scp": ""}, 401),
    ({"scp": "Fixture.Access.Other"}, 403),
])
def test_invalid_claims_do_not_reach_the_tool(fixture_client, claims, status):
    client, key = fixture_client
    reply = protected_call(client, token(key, **claims))
    assert reply.status_code == status
    assert "synthetic-release-notes" not in reply.text


def test_token_signed_by_unknown_key_is_rejected(fixture_client):
    client, _ = fixture_client
    wrong_key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    assert protected_call(client, token(wrong_key)).status_code == 401
