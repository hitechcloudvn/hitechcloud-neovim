<p align="center"><img src="images/banner-en.png" alt="hitechcloud.nvim"></p>

# hitechcloud.nvim: showcase

**English** · [Tiếng Việt](SHOWCASE.vi.md) · [Back to README](../../README.md)

Browse your HiTechCloud account and set up MCP from Neovim, with only curl needed.

Download: [PowerPoint](hitechcloud-neovim-en.pptx) · [PDF](hitechcloud-neovim-en.pdf)

## Made for people who stay in the terminal

| Before | With this project |
| --- | --- |
| Open a browser to check a DNS record | :HiTechCloud dns example.vn opens it in a buffer |
| Keep an API token in a dotfile | Read it from the environment or your password manager |
| Write MCP settings for each AI plugin | A command prints or installs the right snippet |

## What you can do

<img src="images/features-en.png" alt="Account lists; DNS records; Any API call; MCP snippets; Nothing on disk; Health check">

## How a command runs

<img src="images/flow-en.png" alt="Type the command → Find credentials → Call the API → Show the result">

## What is in the repository

| Part | What it does |
| --- | --- |
| lua/hitechcloud/ | Client, authentication, views and MCP helpers |
| plugin/ | Defines the :HiTechCloud command |
| doc/ | The :help pages |
| tests/ | Specs run on Neovim 0.10, stable and nightly in CI |

## Install with lazy.nvim

1. Add hitechcloudvn/hitechcloud-neovim to your plugins
2. Export HITECHCLOUD_TOKEN or run :HiTechCloud login
3. Run :checkhealth hitechcloud
4. Open :HiTechCloud services

```vim
:HiTechCloud login
:HiTechCloud services
:HiTechCloud dns example.vn
:HiTechCloud dns example.vn add
:HiTechCloud invoices
:HiTechCloud api GET /details
:HiTechCloud mcp install mcphub
:checkhealth hitechcloud
```

## Good to know

- **Login lasts one session.** Use a personal token if you do not want to sign in after each restart
- **CodeCompanion needs Node.js.** Its MCP client starts local servers, so mcp-remote bridges the connection
- **vim.pack needs Neovim 0.12.** On 0.10 and 0.11 use lazy.nvim or clone into a pack folder

## Deck preview

[<img src="images/deck-en.png" alt="Deck preview">](hitechcloud-neovim-en.pdf)
