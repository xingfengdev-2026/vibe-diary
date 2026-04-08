# Repository Guidelines

## Project Structure & Module Organization
This repository is currently minimal: no application source, test suite, or asset folders are committed yet. Keep the top level limited to shared project files such as `AGENTS.md`, `README.md`, and future manifest files. When code is introduced, place runtime code in `src/`, automated tests in `tests/`, and static assets in `assets/` so contributors can find responsibilities quickly.

## Build, Test, and Development Commands
No build, run, or test commands are configured in the current workspace. Contributors should avoid adding ad hoc scripts at the repository root; instead, expose repeatable entry points through the project’s chosen toolchain and document them here. Until then, the only useful local inspection commands are repository maintenance commands such as `Get-ChildItem -Force` to inspect the tree and `rg --files` to list tracked files.

## Coding Style & Naming Conventions
Use UTF-8 text files and 4-space indentation unless a formatter for the chosen language says otherwise. Prefer descriptive names over abbreviations. Use `PascalCase` for types and classes, `camelCase` for functions and variables, and `kebab-case` for Markdown or configuration filenames. Keep modules small and focused; one file should usually map to one clear responsibility.

## Testing Guidelines
There is no test framework configured yet. When tests are added, keep them under `tests/` and mirror the source layout, for example `src/parser.js` with `tests/parser.test.js` or `tests/test_parser.py`. Add fast, deterministic tests first, then document the exact command used to run them and any expected coverage threshold.

## Commit & Pull Request Guidelines
No local Git history is available in this workspace, so there is no established commit convention to copy. Start with short, imperative commit subjects such as `Add initial parser module` or `Document setup steps`. Pull requests should explain the change, note any setup or migration impact, link related issues, and include screenshots only when UI behavior changes.

## Agent-Specific Notes
Before making structural changes, update this file so future contributors inherit the current layout, commands, and conventions instead of stale guidance.
