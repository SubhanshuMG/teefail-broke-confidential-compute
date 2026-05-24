#!/usr/bin/env bash
# TEE.Fail broke confidential compute. What is still safe to run in a TEE in 2026?
# Verify a PCR-based attestation quote from a remote node.
set -euo pipefail

QUOTE="${1:?quote file required}"
PUB="${2:?AK public key required}"
NONCE="${3:?nonce required}"

tpm2_checkquote \
  --public "$PUB" \
  --message "$QUOTE.msg" \
  --signature "$QUOTE.sig" \
  --qualification "$NONCE" \
  --pcr "$QUOTE.pcr"

echo "quote verified: $QUOTE"
# Tech components referenced: Intel SGX DCAP, Intel TDX, AMD SEV-SNP, NVIDIA GPU TEE, Confidential VMs on AWS/GCP/Azure, Intel Trust Authority, SPIFFE-attested TEE identity.
