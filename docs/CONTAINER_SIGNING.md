# Container Image Signing — Verification Guide

ai-net container images are signed with [cosign](https://github.com/sigstore/cosign) using keyless signing (Sigstore / OIDC). Every image pushed to GHCR for a release tag is signed automatically by the [SLSA Provenance](.github/workflows/slsa-provenance.yml) workflow.

## Prerequisites

Install cosign:

```bash
# macOS (Homebrew)
brew install cosign

# Linux (binary)
COSIGN_VERSION=$(curl -s https://api.github.com/repos/sigstore/cosign/releases/latest | \
  grep '"tag_name"' | cut -d'"' -f4)
curl -LO "https://github.com/sigstore/cosign/releases/download/${COSIGN_VERSION}/cosign-linux-amd64"
chmod +x cosign-linux-amd64 && sudo mv cosign-linux-amd64 /usr/local/bin/cosign

# Windows (winget)
winget install sigstore.cosign
```

## Verify a container image signature

Replace `<VERSION>` with the release tag (e.g. `v1.2.3`):

```bash
# Backend image
cosign verify \
  --certificate-identity-regexp "https://github.com/CodedSceptre/ai-net/.github/workflows/slsa-provenance.yml" \
  --certificate-oidc-issuer "https://token.actions.githubusercontent.com" \
  ghcr.io/codedSceptre/ai-net/backend:<VERSION>

# Frontend image
cosign verify \
  --certificate-identity-regexp "https://github.com/CodedSceptre/ai-net/.github/workflows/slsa-provenance.yml" \
  --certificate-oidc-issuer "https://token.actions.githubusercontent.com" \
  ghcr.io/codedSceptre/ai-net/frontend:<VERSION>
```

A successful response lists the verified signatures in JSON format.

## Verify SLSA provenance attestation

Download the `.intoto.jsonl` file from the GitHub Release assets, then:

```bash
# Install slsa-verifier
go install github.com/slsa-framework/slsa-verifier/v2/cli/slsa-verifier@latest

# Verify provenance
slsa-verifier verify-artifact checksums-<VERSION>.txt \
  --provenance-path provenance.intoto.jsonl \
  --source-uri github.com/CodedSceptre/ai-net \
  --source-tag <VERSION>
```

## Verify SBOM attestation

```bash
cosign verify-attestation \
  --type spdxjson \
  --certificate-identity-regexp "https://github.com/CodedSceptre/ai-net/.github/workflows/slsa-provenance.yml" \
  --certificate-oidc-issuer "https://token.actions.githubusercontent.com" \
  ghcr.io/codedSceptre/ai-net/backend:<VERSION>
```

## Transparency log

All signatures are recorded in the [Rekor](https://rekor.sigstore.dev) public transparency log. You can search for entries:

```bash
rekor-cli search --email <signer-email>
# or by artifact hash
rekor-cli search --sha <sha256-of-artifact>
```

## Troubleshooting

| Error                           | Likely cause                          | Fix                                                  |
| ------------------------------- | ------------------------------------- | ---------------------------------------------------- |
| `no matching signatures`        | Image not yet signed (pre-release)    | Pull from a release tag                              |
| `certificate identity mismatch` | Wrong `--certificate-identity-regexp` | Use the full workflow path shown above               |
| `oidc issuer mismatch`          | Using a custom OIDC issuer            | Verify against `token.actions.githubusercontent.com` |
