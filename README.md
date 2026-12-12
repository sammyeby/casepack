# CasePack

Turn incidents into audit-ready evidence packs — fast.

CasePack is a multi-tenant incident management, documentation and evidence platform for MSPs. It keeps the complete response record — incident details, timeline events, evidence, NIS2 milestones, reports, and audit history — in one workspace, then turns it into client-, insurer-, regulator-, and auditor-ready outputs. The private self-host preview supports Docker Compose or compatible Podman Compose; Kubernetes remains demand-gated.

## Features

- **Incident Management** — Create, search, filter, track, and resolve incidents with severity and status, affected-user counts, root cause, and lessons learned
- **Incident Timeline** — Build a chronological response record with categorized event, containment, eradication, recovery, and note entries
- **Evidence Vault** — Attach logs, screenshots, IOCs, emails, and other files to incidents in S3-compatible object storage
- **NIS2 Milestone Tracking** — Track early-warning, incident-notification, and final-report deadlines, with overdue visibility
- **Incident Reports** — Preview and generate initial triage, executive summary, final evidence pack, and NIS2 notification reports from structured incident data
- **Evidence Pack Export** — Produce PDF/ZIP deliverables with evidence, manifests, and audit history for clients, insurers, regulators, or auditors
- **PSA Webhook Intake** — Create incidents from ConnectWise, HaloPSA, Autotask, or generic PSA webhook workflows
- **Audit Log** — Keep a chronological record of incident, evidence, export, webhook, and milestone activity
- **Multi-Tenant Workspaces** — Manage multiple customer organizations with tenant isolation and role-based access for owners, members, and viewers
- **Identity and User Administration** — Authenticate through Keycloak/OIDC and manage users and tenant memberships from CasePack
- **Self-Hosted Design-Partner Preview** — Run the supported single-API Docker Compose/Podman profile on customer-operated PostgreSQL and S3-compatible storage

## Architecture

```
┌──────────────────────────────────────────────────────────────────┐
│                         CasePack Stack                           │
│                                                                  │
│  ┌────────────┐    ┌──────────────┐    ┌──────────────────────┐  │
│  │  CasePack  │    │   Keycloak   │    │     PostgreSQL       │  │
│  │    SPA     │───▶│   (OIDC)     │    │   (Data Store)       │  │
│  └─────┬──────┘    └──────┬───────┘    └──────────┬───────────┘  │
│        │                  │                       │              │
│        ▼                  │                       │              │
│  ┌─────────────┐          │                       │              │
│  │  CasePack   │◀─── OIDC auth ──────────────────┘              │
│  │    API      │──── JDBC ────────────────────────┘              │
│  └─────┬───────┘                                                 │
│        │                                                         │
│        ├──────────── HTML → PDF ───────────┐                    │
│        │                                   ▼                    │
│        │                             ┌─────────────┐             │
│        │                             │ Gotenberg   │             │
│        │                             │ PDF Render  │             │
│        │                             └─────────────┘             │
│        ▼                                                         │
│  ┌─────────────┐                                                 │
│  │  SeaweedFS  │                                                 │
│  │ (S3 Storage)│                                                 │
│  └─────────────┘                                                 │
└──────────────────────────────────────────────────────────────────┘
```

## Install

Follow the [Self-Host Runbook](https://docs.casepack.app/self-host-runbook/): configuration, start-up,
enrollment, first sign-in, renewal and upgrades, step by step. This is a
design-partner preview: Docker Engine 28+ with Compose v2 or Podman Compose,
one API replica, one short-lived enrollment code per deployment slot, and
durable encrypted backups. The runbook lists what isn't validated yet, such as
your own domain with TLS, restore and rollback.

**HTTPS for your team.** By default the bundle serves plain HTTP, and browsers
can then sign in only on the server itself (`localhost`): sign-in uses PKCE,
which browsers allow only over HTTPS or on localhost. To serve your team's PCs,
use the HTTPS setup, `docker-compose.https.yml`: one DNS name, your certificate,
and a TLS front that is then the only thing published. Set `CASEPACK_HOSTNAME`
and `COMPOSE_FILE` in `.env` and put the certificate in `tls/` before the first
start (see `.env.example` and `tls/README.md`).

**What's reachable with the HTTPS setup:** CasePack on `443`, the API on `8443`,
sign-in on `8444` (only the `casepack` realm) and evidence uploads on `8445`,
all through the TLS front. The other services publish no ports.

**Pinned images.** The infrastructure images (PostgreSQL, Keycloak and its theme,
nginx, SeaweedFS, Gotenberg, curl) are pinned by digest, so every install runs the
exact images a release was verified with. `compatibility.yaml` lists every image
with its digest, CasePack's own included.

**Docker Engine 28 or later.** Before 28.0, hosts on the same network segment can
reach ports published only to `127.0.0.1`, such as the Keycloak admin console on
`8082`, by routing to the container's address
([moby/moby#45610](https://github.com/moby/moby/issues/45610)).

**What's reachable over plain HTTP:** the SPA (`3000`), the API (`8080`), the
S3 gateway for evidence uploads (`8333`), and sign-in on `8081`, where
`keycloak-edge` passes only the `casepack` realm. PostgreSQL isn't published.
The Keycloak admin console listens on `127.0.0.1:8082` only. From another
machine, use an SSH tunnel: `ssh -L 8082:localhost:8082 <server>`, then open
`http://localhost:8082/admin/`.

Enrollment reads the code from a hidden prompt (`./activate.sh`, then paste it)
or from a file only you can read (`./activate.sh --code-file PATH`, mode 600),
which it passes to the container on stdin. The code is never accepted as a
command-line value or stored in `.env`.

**Set realm-related values before the first start.** Keycloak imports the
`casepack` realm once, on its first start: the SMTP settings, the service-account
secret, `CASEPACK_SPA_ORIGIN`, the token lifetimes and the password policy. Later
changes to `.env` or to the realm file don't reach an existing install. When a
release changes the realm, `compatibility.yaml` lists it under `realmChanges` with
the console steps to apply it by hand.

The API image creates and exclusively owns the durable installation ID,
Ed25519 key, state checksum, and current credential in the `licensing-state`
volume. The first customer, workspace, and administrator are bootstrapped only
after that key-bound credential verifies.

### Kubernetes/Helm

The Connected pilot currently supports one API replica in the
Compose/Podman profile. Helm remains demand-gated until a design partner selects
that deployment profile and its state-volume, recovery, upgrade, and rollback
canary passes. Existing charts are not a promise of Connected-pilot support.

## License Renewal

Connected deployments refresh their key-bound credential every 24 hours with
per-deployment jitter. The [runbook](https://docs.casepack.app/self-host-runbook/#7-check-status-and-renewal)
shows how to check the status and renew immediately.

The API signs a fresh proof with its non-exported deployment key, strictly
verifies the returned EdDSA credential against the offline issuer trust set,
rejects sequence rollback, and atomically updates its protected state. This
preview does not claim air-gapped operation.

## Configuration

### Key Environment Variables (Docker Compose)

| Variable | Required | Description |
|---|---|---|
| `DB_PASS` | Yes | PostgreSQL superuser password (backups and maintenance) |
| `DB_APP_PASS` | Yes | Password of the API's own database role (`DB_APP_USER`, default `casepack_app`), created on the first start; generate it (`openssl rand -hex 32`). The API doesn't connect as the superuser |
| `CASEPACK_SPA_ORIGIN` | No | The address browsers open CasePack at (default `http://localhost:3000`); Keycloak allows sign-in redirects to it only. Set it before the first start |
| `KC_DB_PASS` | Yes | Keycloak database password |
| `KC_ADMIN_PASS` | Yes | Keycloak admin password |
| `KEYCLOAK_ADMIN_PORT` / `KEYCLOAK_ADMIN_URL` | No | Admin console port on `127.0.0.1` and its URL (default: `8082`, `http://localhost:8082`) |
| `CASEPACK_API_VERSION` | No | API image tag (default: the version in `.env.example`) |
| `CORS_ORIGINS` | No | Allowed CORS origins (default: `http://localhost:3000`) |
| `CASEPACK_RATE_LIMIT_GLOBAL` | No | API requests per minute per client IP (default: `1200`; all users behind one NAT or proxy share it) |
| `OIDC_ISSUER_URI` | No | Override for external Keycloak |
| `S3_ENDPOINT` | No | Internal S3 endpoint used by the API (default: bundled SeaweedFS) |
| `S3_PUBLIC_ENDPOINT` | No | Browser-facing S3 endpoint for presigned upload/download URLs |
| `GOTENBERG_URL` | No | Internal Gotenberg URL used by the API for PDF report rendering |
| `S3_ACCESS_KEY` | Yes | S3 access key; generate one per install (`openssl rand -hex 16`) |
| `S3_SECRET_KEY` | Yes | S3 secret key; generate one per install (`openssl rand -hex 32`) |
| `CASEPACK_KEYCLOAK_SA_CLIENT_SECRET` | Yes | Secret of the Keycloak service account that creates the first admin and invites users; generate one per install (`openssl rand -hex 32`) |

For production browser uploads, set `S3_PUBLIC_ENDPOINT` to a DNS name users can reach, for example `https://s3.casepack.example.com`. Leave `S3_ENDPOINT` pointed at the internal object-storage service when the API should use private networking.

### SMTP

Configure Keycloak SMTP before the first startup when deploying CasePack for multiple users. Keycloak uses it to deliver invitations, password-setup links, and password-reset emails.

Without SMTP, leave `KC_SMTP_HOST` empty. CasePack starts and the first administrator signs in with the initial password, but Keycloak can't send email, so CasePack refuses to invite more users until SMTP is configured: an invited user couldn't verify their email.

Add your SMTP provider settings to `.env`:

```dotenv
KC_SMTP_HOST=smtp.example.com
KC_SMTP_PORT=587
KC_SMTP_FROM=noreply@example.com
KC_SMTP_FROM_DISPLAY_NAME=CasePack
KC_SMTP_AUTH=true
KC_SMTP_USER=your-smtp-username
KC_SMTP_PASSWORD=your-smtp-password
KC_SMTP_STARTTLS=true
KC_SMTP_SSL=false
```

Keep the real SMTP password only in `.env` and do not commit that file to source control.

Port `587` with STARTTLS is the common configuration. For providers that require implicit TLS on port `465`, set `KC_SMTP_PORT=465`, `KC_SMTP_STARTTLS=false`, and `KC_SMTP_SSL=true`. For an unauthenticated private relay, set `KC_SMTP_AUTH=false` and leave the username and password blank. Do not enable STARTTLS and SSL at the same time.

These values are applied when the `casepack` realm is imported on its first startup. For an existing installation, open the Keycloak Admin Console (`http://localhost:8082/admin/`, through an SSH tunnel from another machine), select the **casepack** realm, go to **Realm settings → Email**, enter the same values, and use **Test connection**. See the [Keycloak email configuration guide](https://www.keycloak.org/docs/latest/server_admin/#configuring-email-for-a-realm) for provider-specific options.

Connected licensing and bootstrap variables are configured before enrollment:

| Variable | Description |
|---|---|
| `CASEPACK_DEPLOYMENT_MODE` | `self_host` (set by activate.sh) |
| `CASEPACK_LICENSE_PUBLIC_KEY` | Base64URL-encoded, pinned offline issuer JWK. `.env.example` has SamSoft's production key (`k1-prod-initial`, public) |
| `LICENSING_API_URL` | Single HTTPS Connected licensing origin (default: `https://licensing.samuelumeh.com`) |
| `CASEPACK_SELF_HOST_BOOTSTRAP_ENABLED` | Enables idempotent first-run customer/tenant/admin bootstrap |
| `CASEPACK_SELF_HOST_BOOTSTRAP_ADMIN_EMAIL` | First local CasePack admin email |
| `CASEPACK_SELF_HOST_BOOTSTRAP_ADMIN_INITIAL_PASSWORD` | One-time temporary password; generate it (`openssl rand -base64 18`). The realm requires at least 12 characters, not the username or email, for every password. You choose a new one at first sign-in |

See [.env.example](.env.example) for the full template.

### Helm Values (Engineering Reference Only)

The chart has not completed the Connected-pilot canary and is not a supported
customer profile. These values are retained for future engineering work:

| Parameter | Description |
|---|---|
| `postgresql.enabled` | Deploy bundled PostgreSQL (`true`) |
| `keycloak.enabled` | Deploy bundled Keycloak (`true`) |
| `gotenberg.enabled` | Deploy bundled internal Gotenberg PDF renderer (`true`) |
| `seaweedfs.enabled` | Deploy bundled SeaweedFS (`true`) |
| `casepack-api.config.deploymentMode` | `self_host` for self-hosted instances |
| `casepack-api.config.installationId` | Unique installation ID |
| `casepack-api.ingress.enabled` | Enable API Ingress (`false`) |
| `casepack-api.secrets.existingSecret` | Use pre-created K8s Secret |

See [casepack chart README](https://github.com/sammyeby/charts/tree/main/casepack#readme) for full parameter tables.

## Licensing

CasePack Connected V1 separates one commercial entitlement from up to two
deployment identities (primary and recovery/test). Credential refreshes are
internal revisions, not additional licenses. A proven-empty deployment without
an enrollment enters `SETUP`; a populated deployment with missing, corrupt,
expired, revoked, or unrestored state enters `RECOVERY_READ_EXPORT`, preserving
authenticated reads and complete export while ordinary writes are blocked.

Connected V1 contacts only the configured licensing origin and sends the
deployment identity, key thumbprint, proof/challenge metadata, product version,
and deployment profile. It does not send incidents, evidence, tenants, users,
IdP configuration, storage configuration, or workflow content. A valid
credential provides up to 30 days of continuity; revocation and cloned-volume
enforcement can therefore lag until that credential expires.

| Feature | Description |
|---|---|
| Incidents & Tenants | Multi-tenant incident tracking |
| Audit Log | Full mutation audit trail |
| Evidence Vault | S3-backed evidence storage |
| Evidence Pack Export | PDF/ZIP compliance export |
| Webhooks | PSA tool integration |
| NIS2 Timelines | Regulatory milestone tracking |
| Incident Timeline | Categorized chronological response record |
| Incident Reports | Template-based report preview and generation |

See [casepack.app/pricing](https://casepack.app/pricing) for plans and pricing.

## Standalone Charts (Not Part of the Connected Preview)

Charts may exist in the `sammyeby` repository, but their presence is not a
support or compatibility promise for Connected licensing. Repository and
installation commands stay unpublished until Helm passes its separate
supportability gate.

| Component | Chart Name |
|---|---|
| CasePack API | `sammyeby/casepack-api` |
| CasePack SPA | `sammyeby/casepack-spa` |
| Keycloak | `sammyeby/keycloak` |
| Gotenberg | `sammyeby/gotenberg` |
| SeaweedFS | `seaweedfs/seaweedfs` |
| PostgreSQL | `sammyeby/postgresql` |

## Documentation

| Resource | Link |
|---|---|
| Official Documentation | [CasePack Docs](https://docs.casepack.app) |
| Self-Host Runbook | [docs.casepack.app/self-host-runbook](https://docs.casepack.app/self-host-runbook/) |
| Deployment Architecture | [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) |
| Helm Chart Reference | [casepack chart README](https://github.com/sammyeby/charts/tree/main/casepack#readme) |
| SamSoft Charts | [sammyeby/charts](https://github.com/sammyeby/charts) |

## License

Proprietary. See [LICENSE](LICENSE) for details.
