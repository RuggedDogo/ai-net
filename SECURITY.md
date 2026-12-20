# Security Policy

## Responsible Disclosure

Please report suspected vulnerabilities privately instead of opening a public issue with exploit details.

- Email: security@example.com
- Include affected component, impact, reproduction steps, and any relevant logs or transaction ids.
- Do not access data that is not yours, modify production state, or interrupt network availability while validating a report.
- We acknowledge reports within 3 business days and provide a remediation status update within 10 business days.

## Severity Targets

| Severity | Examples                                                   | Target                              |
| -------- | ---------------------------------------------------------- | ----------------------------------- |
| Critical | Fund loss, private key exposure, remote code execution     | Patch or mitigation within 48 hours |
| High     | Auth bypass, task tampering, payment reconciliation bypass | Patch within 7 days                 |
| Medium   | Privilege confusion, sensitive metadata leakage            | Patch within 30 days                |
| Low      | Hardening gaps, low-impact information disclosure          | Next regular release                |

## Coordinated Release

Security fixes should include tests, migration notes when state changes, and a short advisory that avoids publishing exploit-ready payloads until users have had time to update.

## Artifact Verification

All release artifacts are signed and have SLSA Level 2 build provenance. See [docs/CONTAINER_SIGNING.md](docs/CONTAINER_SIGNING.md) for the full verification guide.

### Quick verification

```bash
# Verify container image (requires cosign)
cosign verify \
  --certificate-identity-regexp "https://github.com/CodedSceptre/ai-net/.github/workflows/slsa-provenance.yml" \
  --certificate-oidc-issuer "https://token.actions.githubusercontent.com" \
  ghcr.io/codedSceptre/ai-net/backend:<VERSION>

# Verify SLSA provenance (requires slsa-verifier)
slsa-verifier verify-artifact checksums-<VERSION>.txt \
  --provenance-path provenance.intoto.jsonl \
  --source-uri github.com/CodedSceptre/ai-net \
  --source-tag <VERSION>
```

Provenance attestations (`.intoto.jsonl`) are attached to every GitHub Release.
