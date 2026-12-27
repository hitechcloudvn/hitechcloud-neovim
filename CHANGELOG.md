# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.0] - 2026-12-27

### Added

1. `:HiTechCloud` command: `whoami`, `services`, `domains`, `ns`, `dns` (list, show, add, delete with
   confirmation), `invoices`, `tickets`, `api <METHOD> <path> [json]` (non-GET asks first), `login`
   (email, password, 2FA; in-memory session with refresh), `logout`, `mcp`.
2. Personal access token from `$HITECHCLOUD_TOKEN` or `token_cmd`; tokens never written to disk and
   passed to curl through stdin, not the command line. Retries 429 and idempotent 5xx with
   `Retry-After`.
3. MCP configuration for mcphub.nvim (`:HiTechCloud mcp install mcphub`), CodeCompanion (through
   `mcp-remote` 0.20.0) and avante.nvim, OAuth by default, optional AI Gateway model MCP.
4. `:checkhealth hitechcloud`, vimdoc `:help hitechcloud`, rockspec, README in English and Vietnamese.
5. CI: plenary tests on Neovim 0.10, stable and nightly (fake curl runner plus loopback integration
   test), StyLua, selene, helptags, secret and public-content scans.

[Unreleased]: https://github.com/hitechcloudvn/hitechcloud-neovim/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/hitechcloudvn/hitechcloud-neovim/releases/tag/v0.1.0
