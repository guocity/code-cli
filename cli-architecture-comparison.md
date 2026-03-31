# CLI Architecture Comparison: Claude Code, Codex, GitHub Copilot CLI, Gemini CLI

## Scope

This report compares the CLI-related repositories present in this workspace through an architecture-review lens: runtime boundary, control plane, UI composition, state/config/auth, extensibility, packaging, and operational safety.

One important qualifier: the GitHub Copilot CLI repository here is not a source tree for the CLI runtime itself. It is an installer and release wrapper around binary artifacts, so its architecture is primarily distribution engineering rather than application architecture.

## Executive Summary

The four repos fall into four distinct architectural shapes.

Claude Code is the most monolithic and behavior-dense: a single TypeScript control plane owns startup, feature gating, command and tool discovery, and the custom Ink-based terminal UI. It optimizes for dynamic behavior and rapid feature composition, but pays for that flexibility with broad coupling and a large blast radius.

Codex is the most explicitly modular: a Rust workspace with a clap-based front controller, many focused crates, a separate TUI crate, and a thin npm launcher that resolves and runs the native binary. It optimizes for clear boundaries, compile-time structure, and packaged-native distribution, at the cost of more inter-crate coordination.

Gemini CLI sits in the middle: a TypeScript monorepo with a shared core package and a separate CLI package. Its control flow is more layered than Claude Code, with explicit interactive versus non-interactive paths, but it still runs in the JavaScript runtime and keeps the main orchestration logic in a few central modules.

Copilot CLI in this workspace is the thinnest surface of all. The repo is an installer script plus documentation that downloads a release tarball, validates it, and installs a binary. That means the interesting product architecture is not visible here.

## Architecture At A Glance

| Repo | Primary shape | Control plane | UI model | Packaging model | Main tradeoff |
| --- | --- | --- | --- | --- | --- |
| Claude Code | Monolithic TypeScript orchestration runtime | One dominant entrypoint drives startup, discovery, auth, and mode selection | Custom Ink/React terminal UI embedded in the same runtime | JavaScript runtime app | Maximum flexibility, maximum coupling |
| Codex | Rust workspace with front controller | clap dispatches to many focused subcommands and crates | Interactive TUI isolated in a dedicated crate | Native binary plus thin npm launcher | Strong boundaries, more coordination |
| GitHub Copilot CLI | Installer and release wrapper | Shell installer chooses platform, version, and tarball | Not represented in this repo | GitHub Releases tarballs and PATH install script | Minimal source visibility |
| Gemini CLI | Layered TypeScript monorepo | yargs front end fans out into interactive and headless paths | Ink UI in the CLI package, shared UI/core separation | npm workspace and bundled dist entrypoint | Better separation than a monolith, still JS-coupled |

## Claude Code

Claude Code is organized around a single TypeScript orchestration layer. The main entrypoint in [main.tsx](claude-code/main.tsx#L585) is not just a bootstrap file; it is the coordinator for argv rewriting, feature gating, startup sequencing, session mode selection, and transition into the interactive runtime. That is the classic shape of a product that has grown many behaviors into one control plane rather than splitting them into separate binaries or crates.

Command discovery is runtime-driven. [commands.ts](claude-code/commands.ts#L476) loads commands from multiple sources, memoizes the expensive discovery path, and then re-evaluates availability on each call so session state changes can take effect without restarting. That is powerful, but it means the CLI surface is not fixed at compile time.

Tool assembly is also runtime-driven. [tools.ts](claude-code/tools.ts#L179) builds the default tool set by inspecting the current environment and enabled features. The architecture here is a registry model: command and tool availability are determined by the application at runtime, not by a narrow static command tree.

The terminal UI is embedded in the same runtime. [ink.ts](claude-code/ink.ts#L18) wraps Ink rendering, while [interactiveHelpers.tsx](claude-code/interactiveHelpers.tsx#L95) coordinates the render-and-run loop and various setup dialogs. In other words, the UI is not a separate process or a separately versioned crate; it is part of the same orchestration surface.

Architecturally, that gives Claude Code a very high-productivity shape. It is easy to attach new behavior to the central runtime, add feature-flagged branches, and compose features without crossing package boundaries. The cost is that startup order, environment state, auth state, and UI state all become coupled through the same execution path.

Key evidence:
- [main.tsx](claude-code/main.tsx#L585)
- [commands.ts](claude-code/commands.ts#L476)
- [tools.ts](claude-code/tools.ts#L179)
- [ink.ts](claude-code/ink.ts#L18)
- [interactiveHelpers.tsx](claude-code/interactiveHelpers.tsx#L95)

## Codex

Codex is built as a Rust workspace. The workspace root in [Cargo.toml](codex/codex-rs/Cargo.toml) defines a large number of crates for execution, sandboxing, app-server integration, state, login, terminal detection, skills, tools, and TUI concerns. That workspace shape matters: the system is intentionally broken up by subsystem, and those subsystem boundaries are represented in the build graph.

The main binary in [main.rs](codex/codex-rs/cli/src/main.rs#L609) is a front controller. It parses a top-level clap model and then dispatches into explicit subcommands such as exec, review, login, logout, MCP management, app-server, sandboxing, cloud tasks, apply, resume, fork, and feature inspection. The architecture is not one giant REPL; it is a multi-tool command platform with a narrow and explicit command surface.

Interactive behavior is isolated in the TUI crate. [lib.rs](codex/codex-rs/tui/src/lib.rs#L951) creates the ratatui-based terminal and hands control to the [App](codex/codex-rs/tui/src/app.rs) state machine. That separation is the opposite of Claude Code’s shape: the UI owns its own crate and its own application model instead of living inside the same top-level control loop as everything else.

Packaging is also layered. The npm package in [codex-cli/README.md](codex/codex-cli/README.md#L1) explicitly documents the TypeScript implementation as legacy, while [bin/codex.js](codex/codex-cli/bin/codex.js#L1) is a launcher that resolves the correct native binary for the current platform and forwards signals to it. The runtime architecture is therefore native-first, with JavaScript used only as a bootstrap and distribution wrapper.

That gives Codex the strongest separation of concerns in this comparison. The upside is maintainability, explicit interfaces, and a clear place to put OS-specific hardening. The downside is that every new capability has to be threaded through a larger crate graph and a more formalized command model.

Key evidence:
- [Cargo.toml](codex/codex-rs/Cargo.toml)
- [main.rs](codex/codex-rs/cli/src/main.rs#L609)
- [lib.rs](codex/codex-rs/tui/src/lib.rs#L951)
- [app.rs](codex/codex-rs/tui/src/app.rs)
- [codex.js](codex/codex-cli/bin/codex.js#L1)
- [codex-cli README](codex/codex-cli/README.md#L1)

## GitHub Copilot CLI

This repository is architecturally different from the others because it does not expose the CLI source code here. The visible surface is a shell installer in [install.sh](copilot-cli/install.sh#L5) plus a short README in [README.md](copilot-cli/README.md#L1). The installer picks a platform and architecture, builds a GitHub Releases download URL, optionally validates checksums, extracts the binary into the installation prefix, and adds PATH guidance if needed.

That means the repo’s architecture is distribution-centric. The actual product runtime is treated as an external binary artifact, so source-level analysis of the command tree, state machine, tool registry, or UI composition is not possible from this repository alone. From an architecture-review standpoint, that is a major distinction: the repo describes delivery mechanics, not application internals.

This is the thinnest surface in the comparison. That is not a weakness in itself, but it does mean this repo should be judged differently from the others. Its architecture success criteria are release integrity, platform detection, checksum validation, install ergonomics, and PATH setup, not subsystem modularity inside the CLI.

Key evidence:
- [README.md](copilot-cli/README.md#L1)
- [install.sh](copilot-cli/install.sh#L49)
- [install.sh](copilot-cli/install.sh#L100)
- [install.sh](copilot-cli/install.sh#L141)

## Gemini CLI

Gemini CLI is a TypeScript monorepo with a shared core package and a separate CLI package. The root [package.json](gemini-cli/package.json#L8) declares workspaces, and the root bin entry at [package.json](gemini-cli/package.json#L82) points to the bundled CLI entrypoint. The CLI package itself defines its own [main](gemini-cli/packages/cli/package.json#L11) and [bin](gemini-cli/packages/cli/package.json#L12) entries, which is the first signal that this repo separates library-like core logic from the outer command shell.

The control flow in [config.ts](gemini-cli/packages/cli/src/config/config.ts#L155) uses yargs to parse the CLI and register command modules for MCP, extensions, skills, and hooks. That is a more explicit command model than Claude Code’s runtime registry, but still much lighter than Codex’s fully typed Rust subcommand tree.

The orchestration module in [gemini.tsx](gemini-cli/packages/cli/src/gemini.tsx#L167) is the key runtime boundary. It initializes settings, auth, sandboxing, and session state, then bifurcates into either [startInteractiveUI](gemini-cli/packages/cli/src/gemini.tsx#L167) or [runNonInteractive](gemini-cli/packages/cli/src/gemini.tsx#L707) depending on whether the session is interactive. That split is important: Gemini explicitly models interactive and headless execution as two first-class runtime paths.

The interactive UI is implemented in [interactiveCli.tsx](gemini-cli/packages/cli/src/interactiveCli.tsx), while the headless execution path and slash-command handling are implemented in [nonInteractiveCli.ts](gemini-cli/packages/cli/src/nonInteractiveCli.ts) and [nonInteractiveCliCommands.ts](gemini-cli/packages/cli/src/nonInteractiveCliCommands.ts). The shared engine lives in [packages/core/src/index.ts](gemini-cli/packages/core/src/index.ts), which exports config, policy, scheduler, tools, MCP/OAuth, telemetry, agent, session, and IDE integration primitives.

Architecturally, Gemini is the cleanest JavaScript monorepo of the four. It has a clearer separation between core engine and outer CLI shell than Claude Code, and a more explicit interactive/headless split than Copilot CLI’s installer surface. It still carries the usual Node.js tradeoffs: large dependency surfaces, a central orchestrator module, and a lot of power concentrated in one runtime.

Key evidence:
- [package.json](gemini-cli/package.json#L8)
- [package.json](gemini-cli/package.json#L82)
- [packages/cli/package.json](gemini-cli/packages/cli/package.json#L11)
- [packages/cli/package.json](gemini-cli/packages/cli/package.json#L12)
- [config.ts](gemini-cli/packages/cli/src/config/config.ts#L155)
- [gemini.tsx](gemini-cli/packages/cli/src/gemini.tsx#L167)
- [gemini.tsx](gemini-cli/packages/cli/src/gemini.tsx#L707)
- [interactiveCli.tsx](gemini-cli/packages/cli/src/interactiveCli.tsx)
- [nonInteractiveCli.ts](gemini-cli/packages/cli/src/nonInteractiveCli.ts)
- [core/src/index.ts](gemini-cli/packages/core/src/index.ts)

## Comparative Assessment

| Dimension | Claude Code | Codex | GitHub Copilot CLI | Gemini CLI |
| --- | --- | --- | --- | --- |
| Control-plane clarity | One dominant runtime owns startup and mode selection | Front controller dispatches to explicit subcommands | Installer only, no runtime source in repo | Central orchestrator with explicit interactive and headless split |
| Boundary quality | Lowest; many behaviors meet in one runtime | Highest; crates partition the system | Not measurable from source here | Strong; core package is separated from CLI shell |
| Discovery model | Runtime command and tool discovery | Compile-time command tree and crate boundaries | N/A | yargs command registration plus shared command services |
| UI architecture | Embedded Ink renderer | Dedicated ratatui TUI crate | N/A | Ink UI in CLI package, not in core |
| Packaging strategy | JavaScript runtime application | Native binary plus lightweight launcher | Release tarball installer | npm workspace and bundled dist entrypoint |
| Operational hardening | Dynamic feature gating and runtime orchestration | Strong OS-specific hardening and signal-aware launcher | Checksum validation and installation guardrails | Settings, auth, sandbox, and session initialization in one flow |

## What This Means In Practice

If the metric is flexibility and rapid feature composition, Claude Code wins. Its runtime can absorb many different behaviors without formal subsystem boundaries, which is exactly why it feels like a single large product runtime.

If the metric is maintainability under long-term growth, Codex is the strongest architecture here. The Rust workspace, the front-controller binary, the isolated TUI crate, and the native distribution model all reduce ambiguity about where a given concern belongs.

If the metric is balance in a TypeScript codebase, Gemini CLI is the cleanest design. It keeps a shared core library, a CLI shell, and separate interactive versus non-interactive flows, which is a far healthier structure than a single mega-entrypoint.

If the metric is source-level inspectability of the runtime, Copilot CLI does not really participate in the same category. This repo is about installation and binary delivery, not about the internal CLI architecture.

## Bottom Line

The main architectural axis across these repos is where complexity is paid.

Claude Code pays complexity inside one runtime.

Codex pays complexity in crate boundaries, native packaging, and explicit subcommand plumbing.

Gemini CLI pays complexity in shared-core discipline and a layered Node.js monorepo.

Copilot CLI pays complexity in release engineering because the repo itself only manages installation and not the application source.
