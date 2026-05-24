# TEE.Fail broke confidential compute. What is still safe to run in a TEE in 2026?

> Part of **The Intelligent Infrastructure Playbook**, a 36-article series on platform, AI, and
> security engineering for 2026.

**Category:** DevSecOps
**Slug:** `teefail-broke-confidential-compute`
**Author:** Subhanshu Mohan Gupta
**Canonical:** https://blogs.subhanshumg.com/teefail-broke-confidential-compute

---

## TL;DR

Side-channel extraction on SGX, TDX, and SEV-SNP. The workload-safety matrix, the attestation questions you must re-ask, and the cloud vendor response scorecard.

## What's in this repo

- [`article.md`](./article.md): the full essay, Hashnode-compatible
  front-matter, ready to publish.
- [`references.md`](./references.md): primary sources and further
  reading.
- [`diagrams/`](./diagrams/): Mermaid diagrams (`.mmd`) and the cover
  image (`cover.png`).
- [`code/`](./code/): runnable snippets, manifests, and helper
  scripts referenced from the article.
- [`publish.md`](./publish.md): how this article is published and
  cross-posted.

## Tags

`confidential-compute`, `tee`, `sgx`, `tdx`, `sev`

## Quickstart

```bash
# Render the cover (requires Pillow + the DejaVu / Poppins fonts).
# Run from the *main* playbook repo:
#   git clone git@github.com:SubhanshuMG/The-Intelligent-Infrastructure-Playbook.git
#   python3 tools/generate_all_covers.py C55
#
# The rendered cover is copied here as diagrams/cover.png.

# Render the diagrams (requires mermaid-cli).
for f in diagrams/*.mmd; do
    mmdc -i "$f" -o "${f%.mmd}.svg" -t dark -b transparent
done
```

## License

- **Prose (article.md, references.md, diagrams/*.md):**
  [Creative Commons Attribution 4.0 International](./LICENSE-prose)
  (CC BY 4.0). Reuse freely with attribution.
- **Code (code/*, any scripts):** [MIT License](./LICENSE-code).
- See [`LICENSE`](./LICENSE) for the combined notice.

## Citation

See [`CITATION.cff`](./CITATION.cff) for machine-readable citation
metadata.

---

[The Intelligent Infrastructure Playbook](https://blogs.subhanshumg.com) · by [Subhanshu Mohan Gupta](https://blogs.subhanshumg.com) · https://blogs.subhanshumg.com
