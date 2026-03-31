# Claude Code vs Codex CLI Architecture

## Scope

This report compares the CLI architecture in the two repositories present in this workspace:

- Claude Code: the TypeScript/Bun codebase under [claude-code](claude-code)
- Codex: the current Rust-based CLI in [codex/codex-rs](codex/codex-rs)

I also used [codex/codex-cli](codex/codex-cli) only to confirm that the TypeScript package is now a legacy launcher, not the main implementation.

## Executive Summary

Claude Code is organized as a single TypeScript application with one dominant startup path, runtime command/tool registries, and a custom Ink/React terminal UI. Codex is organized as a Rust workspace where the top-level CLI is mostly a clap-based dispatcher that forwards into dedicated crates for interactive TUI, non-interactive execution, app-server tooling, sandboxing, login, and packaging.

The practical difference is simple: Claude Code behaves like one large orchestrated runtime, while Codex behaves like a modular CLI platform built from smaller Rust crates.

## Side-by-Side Comparison

| Area | Claude Code | Codex | Architectural effect |
| --- | --- | --- | --- |
| Startup model | One large entrypoint in [main.tsx](claude-code/main.tsx#L1) does early bootstrapping, feature gating, and flow selection. | The top-level binary in [main.rs](codex/codex-rs/cli/src/main.rs#L1) parses args and dispatches to subcommands. | Claude Code concentrates startup logic in one place; Codex separates parsing from execution. |
| Command surface | Commands are assembled at runtime in [commands.ts](claude-code/commands.ts#L258) and [commands.ts](claude-code/commands.ts#L476). | Commands are expressed explicitly as clap subcommands in [main.rs](codex/codex-rs/cli/src/main.rs#L89). | Claude Code is more dynamic; Codex is more explicit and statically structured. |
| Tool surface | Tools are collected from a runtime registry in [tools.ts](claude-code/tools.ts#L161) and [tools.ts](claude-code/tools.ts#L193). | Execution capabilities are split across crates such as exec, mcp-server, app-server, sandboxing, and tui. | Claude Code centralizes tool selection; Codex decomposes capabilities into crate boundaries. |
| Interactive UI | The terminal UI is embedded in the TypeScript runtime via [ink.ts](claude-code/ink.ts#L1) and [interactiveHelpers.tsx](claude-code/interactiveHelpers.tsx#L1). | Interactive mode is delegated to the separate TUI crate through [tui/src/cli.rs](codex/codex-rs/tui/src/cli.rs#L9) and [tui/src/lib.rs](codex/codex-rs/tui/src/lib.rs#L587). | Claude Code keeps UI and orchestration tightly coupled; Codex isolates UI into its own Rust crate. |
| App state machine | The main app logic lives inside the TypeScript runtime and grows outward from [main.tsx](claude-code/main.tsx#L1). | The main app logic lives in a dedicated Rust state machine in [tui/src/app.rs](codex/codex-rs/tui/src/app.rs#L1). | Codex has a clearer app-layer boundary; Claude Code has a more monolithic control flow. |
| Packaging | The app is started directly from the Bun/Node TypeScript world. | The published [codex-cli](codex/codex-cli) package is a thin native launcher in [bin/codex.js](codex/codex-cli/bin/codex.js#L1), and its README marks the TypeScript CLI as legacy in [README.md](codex/codex-cli/README.md#L1). | Codex ships as a native-binary product; Claude Code is a JS runtime application. |
| Workspace shape | Fewer top-level language/runtime boundaries. | A Rust workspace rooted at [Cargo.toml](codex/codex-rs/Cargo.toml#L1) with many focused crates. | Codex is easier to evolve by subsystem, but cross-crate coordination is more explicit. |

## Main Findings

1. Claude Code is centered on a single TypeScript control plane. The startup, registry loading, UI rendering, and many feature gates all live in the same runtime path, starting from [main.tsx](claude-code/main.tsx#L1).
2. Codex is a layered Rust system. The root CLI in [main.rs](codex/codex-rs/cli/src/main.rs#L1) mainly routes work to specialized crates instead of holding the whole product in one file.
3. Claude Code uses runtime discovery extensively. Its commands and tools are memoized registries built from built-ins, plugins, skills, workflows, and feature flags in [commands.ts](claude-code/commands.ts#L476) and [tools.ts](claude-code/tools.ts#L193).
4. Codex favors compile-time structure and explicit subcommands. The user-facing command tree is visible in the clap Subcommand enum in [main.rs](codex/codex-rs/cli/src/main.rs#L89), and the interactive path is handed off to [tui/src/lib.rs](codex/codex-rs/tui/src/lib.rs#L587).
5. Codex has a clearer packaging story. The current CLI is the Rust implementation in [codex/codex-rs](codex/codex-rs), while [codex/codex-cli](codex/codex-cli) is just a launcher wrapper for the native binary.

## Interpretation

If you are trying to understand maintenance risk, Claude Code is more prone to broad, cross-cutting edits because one runtime owns so many responsibilities at once. If you are trying to understand subsystem boundaries, Codex is more modular: the TUI, execution engine, app-server, and packaging each live in their own crate or package, which reduces coupling at the cost of more cross-crate coordination.

## Evidence Anchors

- Claude Code entrypoint: [claude-code/main.tsx](claude-code/main.tsx#L1)
- Claude Code command registry: [claude-code/commands.ts](claude-code/commands.ts#L258), [claude-code/commands.ts](claude-code/commands.ts#L476)
- Claude Code tool registry: [claude-code/tools.ts](claude-code/tools.ts#L161), [claude-code/tools.ts](claude-code/tools.ts#L193)
- Codex workspace root: [codex/codex-rs/Cargo.toml](codex/codex-rs/Cargo.toml#L1)
- Codex CLI dispatcher: [codex/codex-rs/cli/src/main.rs](codex/codex-rs/cli/src/main.rs#L1), [codex/codex-rs/cli/src/main.rs](codex/codex-rs/cli/src/main.rs#L89)
- Codex interactive handoff: [codex/codex-rs/tui/src/cli.rs](codex/codex-rs/tui/src/cli.rs#L9), [codex/codex-rs/tui/src/lib.rs](codex/codex-rs/tui/src/lib.rs#L587)
- Codex TUI state machine: [codex/codex-rs/tui/src/app.rs](codex/codex-rs/tui/src/app.rs#L1)
- Codex launcher package: [codex/codex-cli/bin/codex.js](codex/codex-cli/bin/codex.js#L1), [codex/codex-cli/README.md](codex/codex-cli/README.md#L1)
