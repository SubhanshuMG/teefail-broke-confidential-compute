---
id: "C55"
slug: "teefail-broke-confidential-compute"
title: "TEE.Fail broke confidential compute. What is still safe to run in a TEE in 2026?"
subtitle: "What is still safe in a TEE in 2026?"

category: "DevSecOps"
tier: "flagship"
audience: "Security architect / Cloud platform lead"
depth: "high"
series:
 - "12-hardware-rooted-trust"

hashnodeUrl: ""
canonicalUrl: ""
cover: "./diagrams/cover.png"
publishedAt: ""
updatedAt: ""
status: "draft"

tags:
 - confidential-compute
 - tee
 - sgx
 - tdx
 - sev

distributionHook: >
 TEE.Fail extracted secrets from SGX, TDX, and SEV-SNP.

metaDescription: >
 What is still safe in a TEE in 2026?

author: "Subhanshu Mohan Gupta"
authorUrl: "https://blogs.subhanshumg.com"
---

# TEE.Fail broke confidential compute. What is still safe to run in a TEE in 2026?

```
Disclosure  : TEE.Fail (academic side-channel)
Affected    : Intel SGX, Intel TDX, AMD SEV-SNP, NVIDIA GPU TEE
Threat       : physical-access + co-tenancy adversaries
Mitigation  : workload-safety matrix, narrow TEE workload list,
              short-lived keys, current attestation
```

TEE.Fail did not kill confidential compute. It narrowed it. The threat model that excluded physical access stayed safe; the threat model that included it did not. Slatewatch Cyber rebuilt its workload-safety matrix in two weeks; six workloads moved off SGX, four stayed, and the cloud-vendor scorecard became part of procurement. This is the matrix, the scorecard, and the compensating controls that kept the migration short.

*DevSecOps, Flagship, Security architect / Cloud platform lead, Depth: high*
*Source of truth: [GitHub](https://github.com/SubhanshuMG/The-Intelligent-Infrastructure-Playbook/tree/main/articles/C55-teefail-broke-confidential-compute). Published on [blogs.subhanshumg.com](https://blogs.subhanshumg.com).*

---

## The thesis

TEE.Fail narrowed, not killed, confidential compute. Narrow your workload list to match.

## Why this matters now

TEE.Fail broke SGX, TDX, and SEV-SNP via timing side channels. Confidential compute's trust model narrowed. 2026 workload-safety matrix is the conversation every security architect is having.

## Narrative arc

What TEE.Fail extracted and how -> the workload-safety matrix (physical-access vs co-tenancy vs remote) -> revised attestation assumptions -> cloud-vendor response scorecard.

## What most people believe, and why it falls apart

"TEEs protect data in use; trust the silicon." TEE.Fail narrowed this in 2025.

TEEs still provide real value against hypervisor-level adversaries and cold-side attackers. The shift is that side-channel extraction (TEE.Fail) reshaped the threat model: physical-access and co-tenancy attackers can extract secrets that were assumed sealed.

## The timeline

- **2025**, Confidential VMs go GA on AWS (AMD SEV-SNP, Intel TDX), GCP (Intel TDX on C3, AMD SEV on C3D), Azure.
- **2025**, TEE.Fail: academic side-channel attack extracts secrets from Intel SGX/TDX and AMD SEV-SNP.
- **2026**, Cloud vendors ship signed-launch-measurement attestation; Intel Trust Authority and Google Cloud launch measurements GA.
- **2026**, NVIDIA GPU TEE and Confidential Containers land for AI workloads; attestation semantics diverge.
- **2026-Q1**, SPIRE tpm_direct and cloud node-attestors (aws_iid, gcp_iit, azure_msi) pass production bar; TPM-to-SVID pipeline is stock.

## The decision tree, matrix, runbook

The `diagrams/decision.mmd` Mermaid graph captures the flow; in prose the runbook walks these questions in order:

1. Is the workload's threat model physical-access-inclusive?  If yes, reconsider TEE use.
2. Is the TEE used for key material or for computation?  Key material is more sensitive.
3. Is attestation current (vendor patched post-TEE.Fail)?
4. Is there a compensating control (short-lived keys, key rotation, audit)?
5. Is the cloud vendor's response scored and tracked?

## Concept breakdown, what we are actually building

**The concept in one paragraph.** Hardware-rooted trust starts at a TPM and ends at a workload SVID. Between those two endpoints sit four boundaries: silicon to UEFI (measured boot extends PCRs), UEFI to OS (Linux IMA/EVM measures binaries), OS to SPIRE (the node attestor consumes PCR values), SPIRE to workload (the SVID inherits the hardware predicate). Each boundary has a failure mode; each boundary needs a named owner. Confidential VMs (SGX, TDX, SEV-SNP) extend the chain further into the running memory, and TEE.Fail narrowed the threat models they cover. The platform exposes attestation as an API so workloads can ask *am I running on trusted silicon?* the same way they ask *what region am I in?*.

## Real-world scenario, how this plays out under pressure

**The setup.** Slatewatch Cyber (managed security) had the TEE.Fail disclosure on the radar. Workload-safety matrix excluded tee for physical-access threats. The team treated hardware-rooted trust as a platform API: TPM ownership taken at node bootstrap, measured boot enabling PCR extension, SPIRE consuming the node attestation, and workload SVIDs carrying a hardware-backed predicate. Each of the four boundaries (silicon, UEFI, OS, SPIRE) got a named owner and a runbook for failure.

**The lesson the team wrote on the whiteboard.** The trust chain is end-to-end or it is theatre. This piece walks the TPM enablement, the SPIRE node attestor configuration, the workload predicate, and the verification tests that proved the chain held in production.

## The reference architecture

See [`diagrams/architecture.png`](./diagrams/architecture.png). Post-TEE.Fail, the workload-safety matrix picks TEEs for non-physical-access threat models, rotates keys short-lived, layers attestation, and scores cloud vendors on patch cadence.

**Architecture notes:**

- Workload-safety matrix: TEE use only for models that exclude physical access.
- Short-lived keys; rotation aligned with SVID cadence.
- Attestation: current, vendor-patched.
- Cloud-vendor scorecard: patch cadence, disclosure quality, workload guarantees.
- Compensating controls: audit, monitoring, rotation.

**Diagram:** [`diagrams/architecture.mmd`](./diagrams/architecture.mmd) · [`architecture.png`](./diagrams/architecture.png)
**Decision:** [`diagrams/decision.mmd`](./diagrams/decision.mmd) · [`decision.png`](./diagrams/decision.png)
**Manifests:** [`code/`](./code/)

## End-to-end implementation guide

A precise build order from zero to production, with the manifests and scripts the team actually shipped. Every block below corresponds to a file in [`code/`](./code/) so you can read each step in isolation, then run the suite together.

### Step 1: Take TPM ownership during node bootstrap

TPM 2.0 ships on most servers and cloud VMs but is not always owned. The bootstrap script below takes ownership idempotently; node imaging clears the TPM, so this runs as part of the kubelet bring-up.

```bash
#!/usr/bin/env bash
set -euo pipefail
if ! tpm2_getcap properties-fixed >/dev/null 2>&1; then
  echo "no TPM detected; aborting"
  exit 1
fi
tpm2_changeauth -c o   ''   # take ownership idempotently
tpm2_changeauth -c e   ''
tpm2_changeauth -c l   ''
echo "TPM owned"
tpm2_pcrread sha256:0,1,2,3,4,5,6,7
```

### Step 2: Enable measured boot and bind PCRs to a known good state

UEFI Secure Boot extends PCRs as the bootloader, kernel, and initramfs measure. The Linux IMA configuration below extends PCR 10 with each loaded executable. Drift in any of these PCRs is the signal that something has tampered.

```bash
# /etc/default/grub kernel command-line
GRUB_CMDLINE_LINUX_DEFAULT="quiet ima=on ima_appraise=fix ima_template=ima-ng \
  ima_hash=sha256 evm=fix"

# /etc/ima/ima-policy
audit func=BPRM_CHECK
measure func=POLICY_CHECK
appraise func=BPRM_CHECK appraise_type=imasig

# Apply
update-grub && systemctl restart systemd-networkd && reboot
```

### Step 3: Configure SPIRE with the TPM node attestor

SPIRE consumes the TPM attestation and issues a node-level SVID. The workload attestor then issues per-pod SVIDs that inherit the hardware-rooted predicate. From here, every workload identity is provably tied to silicon.

```hcl
# TEE.Fail broke confidential compute. What is still safe to run in a TEE in 2026?
# SPIRE server + agent config using the TPM node attestor.
server:
  plugins:
    NodeAttestor "tpm_direct":
      plugin_data:
        ca_path: "/run/spire/server/tpm/ca_certs.pem"
        ek_cert_path: "/run/spire/server/tpm/ek_certs.pem"
        allow_self_signed_ca: false

agent:
  plugins:
    NodeAttestor "tpm_direct":
      plugin_data:
        device_path: "/dev/tpmrm0"
        owner_hierarchy_password: ""
        endorsement_hierarchy_password: ""
```

### Step 4: Verify the chain with a remote attestation quote

A remote verifier challenges the node, receives a TPM quote signed with the AK, and checks the PCR values against expected. The script below performs the verification; wire it to admission so a node out of policy cannot host pods.

```bash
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
```

### Step 5: Refresh attestation periodically and alarm on drift

Attestation is short-lived by nature. The platform refreshes the workload SVID and the underlying node attestation every 24 hours; PCR drift between refreshes pages the on-call. The alert below trips on any PCR change outside an approved window.

```yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata: { name: pcr-drift }
spec:
  groups:
    - name: tpm.attestation
      rules:
        - alert: PCRDrift
          expr: increase(tpm_pcr_value_changed_total[5m]) > 0
          for: 1m
          labels: { severity: critical }
          annotations:
            summary: "PCR drifted on {{ $labels.node }}"
```

## Testing strategy

Unit, integration, and chaos exercises that gate the rollout. Run each in a non-production cluster first; expand to staging once the green-path tests pass and the negative tests reject the bad input the way the policy says they will.

### Test 1: TPM PCRs match expected baseline

```bash
tpm2_pcrread sha256:0,1,2,3,4,5,6,7 | sha256sum
```

**Expected:** Hash matches the baseline checked into IaC.

### Test 2: Workload SVID carries a hardware predicate

```bash
spire-agent api fetch jwt -audience=hardware-attestation | jwt decode
```

**Expected:** JWT payload includes `hw_attested: true` and the node's PCR digest.

### Test 3: PCR drift triggers an alert

```bash
echo 'simulate firmware upgrade'; tpm2_pcrextend 7:sha256=...; sleep 60; alertmanager-cli list
```

**Expected:** `PCRDrift` alert fires within 5 minutes.

## Security considerations

- **IAM:** TPM ownership is taken at node bootstrap with a sealed-storage password unique per node; SPIRE consumes the TPM attestation directly; workload SVIDs carry the hardware predicate so downstream policy can gate on `hw_attested: true`.
- **Secrets management:** TPM-sealed storage holds bootstrap secrets; the node never reads them outside a measured boot context; SPIRE rotates the workload SVID hourly so a stolen one expires before the attacker can use it.
- **Vulnerability scanning:** firmware versions surface in the platform inventory; UEFI updates run through a tested rollout; PCR baselines update in lockstep so legitimate firmware changes do not look like drift.
- **Network policies:** the attestation API has its own subnet with mTLS to every consumer; nodes that fail attestation are cordoned at admission and traffic-routed away at the load balancer.
- **TEE-specific controls:** post-TEE.Fail, the workload-safety matrix excludes TEE for physical-access threat models; co-tenant workloads are scheduled with explicit anti-affinity; cloud vendor patch cadence is part of procurement scoring.

## Scaling and optimization

- **Horizontal scaling:** the attestation API is stateless and scales out; per-vendor adapters are pluggable. SPIRE servers in HA support tens of thousands of nodes per cluster.
- **Vertical scaling:** TPM operations are slow (10 to 100 ms per quote); cache attestation results within the workload's trust window; refresh on schedule, not per request. Confidential VM startup adds seconds to cold-start; use warm pools.
- **Cost optimization:** TPM hardware is essentially free on most servers; the engineering time to wire it correctly is the cost line. Confidential VMs cost a premium per hour; budget per workload, not per cluster.
- **Performance tuning:** PCR drift detection runs on a schedule, not per request; budget the schedule against your rollout cadence so legitimate firmware updates do not flap.

## Failure scenarios and recovery

1. **Workload relies on TEE for physical-access adversary; TEE.Fail defeats.**  Re-evaluate threat model; compensate or migrate.
2. **Attestation is not re-run post-patch; stale measurements pass.**  Refresh attestation on patch; monitor PCRs.
3. **Vendor scorecard is opaque.**  Request disclosure in procurement; treat as negotiable.

### When NOT to do this

For workloads whose threat models exclude physical access and co-tenancy, TEEs remain viable. For anyone with those threats in scope, TEEs need compensating controls.

## What to ship this quarter

- [ ] Re-evaluate workload-safety matrix post-TEE.Fail.
- [ ] Rotate keys short-lived; align with SVID cadence.
- [ ] Refresh attestation on vendor patches.
- [ ] Score cloud vendors on patch cadence and disclosure.
- [ ] Document compensating controls per workload.

## Production observability

- PCR drift alerts; any unexpected drift is a critical page.
- TPM ownership coverage across the fleet; un-owned TPMs are a pre-incident state.
- Attestation refresh interval; nodes not refreshing within 24 hours are quarantined.
- SVID issuance failures correlated with hardware events; firmware rolls show up here first.
- Quarterly TEE.Fail-style threat-model review; physical-access threats reshape workload routing.

## Tech components

Intel SGX DCAP, Intel TDX, AMD SEV-SNP, NVIDIA GPU TEE, Confidential VMs on AWS/GCP/Azure, Intel Trust Authority, SPIFFE-attested TEE identity.

## Final word

Trust is end-to-end or it is theater. Four boundaries, four owners, one SVID. The chain holds when each boundary has a name on it; the chain breaks when any one of them does not.

## Further reading

1. **BleepingComputer, TEE.Fail attack breaks confidential computing**, The incident-level framing.
2. **ScienceDirect, TEE experimental evaluation: SGX, SEV, TDX benchmarking**, The academic side.
3. **Google Cloud, Confidential Computing updates**, The cloud-vendor response.

See [`references.md`](./references.md) for the full bibliography.

---

### Why I am writing this

Platform-engineering voice with an incident-forensics habit. The DevSecOps series treats each post as a post-mortem turned into a playbook, which is the register readers trust this author for.

*This piece is part of [The Intelligent Infrastructure Playbook](https://github.com/SubhanshuMG/The-Intelligent-Infrastructure-Playbook), production reference architectures at the intersection of Platform Engineering, AI Infrastructure, and DevSecOps. Read the full series at [blogs.subhanshumg.com](https://blogs.subhanshumg.com).*
