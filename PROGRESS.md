# Rework progress

Source of truth: AGENTS.md, historical audit and the work committed here. Original reference: Eillcon/old_configs @ ee8b9f35564eeae23382913fedd5ae265db2cc58. Preserve that repository unchanged.

## Checkpoint: Stage 1 — resolver and manifest foundation

Status: static/host tests passed, not install-ready. No Stage 8.

- Migrated exact historical desktop/laptop/VM package selections into central linux/packages.toml (64/62/60 native and 3 AUR each, before dynamic packages).
- Historical Hyprland/Foot/Zsh/Zed/Yazi/Brave and additional apps are **candidate** choices, not newly assumed final choices; no kernel choice assumed. Existing base package inventory includes later feature candidates and must be classified before actual installation.
- Independent app modules retain capability and command metadata. Linux owns shell metadata and all package mappings; hardware owns profile overrides and monitor configuration. This checkpoint does not migrate actual application dotfiles yet.
- A02: incompatible role selection rejected; terminal execution expressed as argv and explicit terminal prefix. Real terminal launches and future integration consumers still unverified.
- A03: shared monitor fallback must be present and nonempty; test override and missing/empty fallback. Actual compositor acceptance still unverified.
- Additional checks: exact module/profile mapping coverage, conflicts, duplicate package declarations, selected role exclusion rejected (intentional change from old silently retaining active role), separate native/AUR sets, unknown kernels rejected.
- Test fixture uses exact historical package sets, roles and selected apps from the audited snapshot, not rewritten defaults. 19 tests passed; no skips, no package or system modifications. See audit/stage1-rework-tests.log.
- A34 partially addressed by central Linux package manifest and Linux shell ownership. Kernel policy, actual install and hardware detection remain pending.

## Next gate: Stage 2

Implement Chezmoi selected target ownership, preflight and recoverable apply/verify (A04/A10/A15/A32); use resolver role/argv results and keep the stage boundary. Verify real Chezmoi in clean disposable home with existing files, failure recovery and repeated apply before declaring deployment complete. Do not enable or install anything on user's primary machine. Later stages retain historical functionality as the reference, not as blanket selection approval. A01, A05–A09 and all remaining findings are open; see audit/issues.md. No Stage 8 before full acceptance.
