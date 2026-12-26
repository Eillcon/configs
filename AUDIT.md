# Stage 7 foundation audit — STOP / not ready for Stage 8

**Reference:** [Eillcon/old_configs @ ee8b9f35564eeae23382913fedd5ae265db2cc58](https://github.com/Eillcon/old_configs/tree/ee8b9f35564eeae23382913fedd5ae265db2cc58). Original plan: that snapshot's README.md, lines 44–288. Older source baseline: acd2ac735e31db34f9303690c33cab353586798c.

## Result

- 338 tracked blobs retrieved from the GitHub connection and compared against Git blob hashes; all match. 172 nonempty text files (3,908 lines), 163 zero-byte files, three WebP assets. Empty files are catalogued, not counted as working code.
- Static review of nonempty text grouped by file and contiguous functional line ranges; every tracked path accounted for in the file register. Binary assets are hash/decoding/metadata checked, not line-reviewed. No requirement is declared runtime-verified solely because code exists.
- Original check.sh: **61 discovered, 33 passed, 28 skipped, 0 failures** on Debian, not Arch. Twenty-seven Chezmoi integration test instances and the Lua compiler test skipped. Some inherited integration test cases are duplicates. The native binding mock ran using liblua5.4. Separate syntax checks compiled all 15 nonempty Lua files (including mock test) and checked all four nonempty shell scripts. Zsh syntax and ImageMagick palette tests passed.
- Five additional negative/edge-case probes found permissive validation and profile behavior; see verification.md. No real package transactions, Chezmoi apply, Qt6/Quickshell execution, live Hyprland, GPU acceleration or resource measurements were performed.
- All three wallpaper hashes exactly match the original saved snapshot. The 13 semantic colors per theme match the original custom palettes case-insensitively on inspection; this is not a pixel-level desktop comparison.
- No Stage 8 implementation; no changes to old_configs. This is a read-only review of the historical code, committed as documentation to the rework.

## Main blockers

1. Registry and resolver permit invalid/missing native bindings and unusable terminal role selections; empty monitor fallback can leave the required Lua module missing.
2. Deployment is not transactional and lacks a dependable recovery/rollback path for a damaged live compositor configuration. New applications do not automatically acquire deploy targets.
3. GPU selection and package verification need real Arch and multi-kernel testing; the VM profile can silently select software drivers on physical hardware.
4. Source-level stage-seven tests never instantiate or operate QML. Quickshell startup, preview sizing, focus, control states, live theme refresh and compositor blur must be verified.
5. The old installer expressly does not handle chosen kernel installation, service activation or Mise runtime installation; the new project's scope requires these without guessing hardware or changing bootloaders.
6. Package manifest includes future-feature dependencies, unresolved package/driver versions and no verified complete dependency closure; avoid confusing installed packages with working features.
7. Public redistribution of the wallpaper assets and copied prompt configuration requires provenance/licence review.

## Reading order

- [Original requirements / traceability](audit/requirements.md)
- [File-by-file source review and complete inventory](audit/files.md)
- [Git blob verification inventory](audit/inventory.tsv)
- [Package-by-package dependency review](audit/dependencies.md)
- [Prioritised defects, risks and corrections](audit/issues.md)
- [Test evidence and acceptance plan](audit/verification.md)
- [Exact test log](audit/test.log)
- [Additional probe results](audit/probes.log)

**Gate:** Do not proceed to Stage 8. Resolve high-priority defects in the new repository and verify clean Arch deployment plus live sessions before declaring the foundation solid. This report does not authorise any speculative architecture or feature changes.
