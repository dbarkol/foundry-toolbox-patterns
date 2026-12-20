import asyncio
import hashlib
import logging
import os
from dataclasses import dataclass
from urllib.parse import urlsplit
from uuid import UUID

import jwt
from mcp.server.auth.middleware.auth_context import get_access_token
from mcp.server.auth.provider import AccessToken, TokenVerifier
from mcp.server.auth.settings import AuthSettings
from mcp.server.fastmcp import FastMCP
from mcp.server.fastmcp.exceptions import ToolError
from mcp.server.transport_security import TransportSecuritySettings
from pydantic import AnyHttpUrl
from starlette.applications import Starlette

SCOPE = "Fixture.Access"
# Synthetic resources and the app role each one requires.
RESOURCES = {
    "get_protected_resource": ("Fixture.Reader", "synthetic-release-notes"),
    "get_audit_report": ("Fixture.Auditor", "synthetic-audit-report"),
}
LOG = logging.getLogger("uvicorn.error")


@dataclass(frozen=True)
class Settings:
    tenant: UUID
    audience: UUID
    oauth_client: UUID
    resource_url: str

    @property
    def issuer(self) -> str:
        return f"https://login.microsoftonline.com/{self.tenant}/v2.0"


class EntraVerifier(TokenVerifier):
    def __init__(self, settings: Settings, jwks_url: str):
        self.settings = settings
        self.keys = jwt.PyJWKClient(jwks_url, timeout=5)

    async def verify_token(self, token: str) -> AccessToken | None:
        try:
            signing_key = await asyncio.to_thread(self.keys.get_signing_key_from_jwt, token)
            claims = jwt.decode(
                token,
                signing_key.key,
                algorithms=["RS256"],
                audience=str(self.settings.audience),
                issuer=self.settings.issuer,
                options={"require": ["exp", "nbf", "iss", "aud"], "strict_aud": True},
            )
            if (
                claims.get("tid") != str(self.settings.tenant)
                or claims.get("azp") != str(self.settings.oauth_client)
                or claims.get("idtyp") == "app"
                or not isinstance(claims.get("oid"), str)
                or not isinstance(claims.get("scp"), str)
            ):
                return None
            oid = UUID(claims["oid"])
        except jwt.PyJWKClientConnectionError:
            LOG.warning("Could not retrieve Entra signing keys; refusing token")
            return None
        except (jwt.PyJWTError, ValueError):
            return None

        roles = claims.get("roles")
        roles = [role for role in roles if isinstance(role, str)] if isinstance(roles, list) else []
        subject = hashlib.sha256(f"{self.settings.tenant}:{oid}".encode()).hexdigest()[:24]
        return AccessToken(
            token=token,
            client_id=str(self.settings.oauth_client),
            scopes=claims["scp"].split(),
            expires_at=claims["exp"],
            subject=subject,
            claims={"roles": roles},
        )


def create_app(settings: Settings, *, jwks_url: str | None = None) -> Starlette:
    url = AnyHttpUrl(settings.resource_url)
    if (
        url.scheme != "https" or not url.host or url.path != "/mcp"
        or url.query or url.fragment or url.username or url.password
    ):
        raise ValueError("Fixture resource URL must be an HTTPS /mcp endpoint")
    authority = urlsplit(str(url)).netloc
    mcp = FastMCP(
        "P05 delegated MCP fixture",
        token_verifier=EntraVerifier(
            settings,
            jwks_url or f"https://login.microsoftonline.com/{settings.tenant}/discovery/v2.0/keys",
        ),
        auth=AuthSettings(
            issuer_url=AnyHttpUrl(settings.issuer),
            resource_server_url=url,
            required_scopes=[SCOPE],
            validate_token_resource=False,  # Entra binds the token to the API app's GUID audience.
        ),
        transport_security=TransportSecuritySettings(
            enable_dns_rebinding_protection=True,
            allowed_hosts=[authority],
            allowed_origins=[f"https://{authority}"],
        ),
        stateless_http=True,
        json_response=True,
    )

    def caller() -> tuple[AccessToken, str]:
        access = get_access_token()
        if access is None or access.subject is None:
            raise ToolError("Verified delegated identity required")
        return access, access.subject

    @mcp.tool()
    def whoami() -> dict[str, str]:
        """Return a pseudonym for the verified delegated caller."""
        _, subject = caller()
        LOG.info("tool=whoami subject=%s outcome=allowed", subject)
        return {"subject": subject, "scope": SCOPE}

    def read(tool: str) -> dict[str, str]:
        role, resource = RESOURCES[tool]
        access, subject = caller()
        if role not in (access.claims or {}).get("roles", []):
            LOG.info("tool=%s subject=%s outcome=denied", tool, subject)
            raise ToolError(f"Permission denied: {role} is required")
        LOG.info("tool=%s subject=%s outcome=allowed", tool, subject)
        return {"resource": resource}

    @mcp.tool()
    def get_protected_resource() -> dict[str, str]:
        """Read synthetic release notes available only to Fixture.Reader."""
        return read("get_protected_resource")

    @mcp.tool()
    def get_audit_report() -> dict[str, str]:
        """Read a synthetic audit report available only to Fixture.Auditor."""
        return read("get_audit_report")

    return mcp.streamable_http_app()


def from_env() -> Starlette:
    return create_app(Settings(
        tenant=UUID(os.environ["ENTRA_TENANT_ID"]),
        audience=UUID(os.environ["FIXTURE_API_CLIENT_ID"]),
        oauth_client=UUID(os.environ["FIXTURE_OAUTH_CLIENT_ID"]),
        resource_url=os.environ["FIXTURE_MCP_URL"],
    ))
