<p align="center"><img src="docs/presentation/images/banner-vi.png" alt="hitechcloud.nvim: Xem tài khoản HiTechCloud và cấu hình MCP từ Neovim, chỉ cần curl"></p>

# hitechcloud.nvim

[English](README.md) · **Tiếng Việt**

[HiTechCloud](https://hitechcloud.vn) cho Neovim. Xem dịch vụ, tên miền, vùng DNS, hoá đơn và ticket, gọi bất kỳ endpoint nào của User API, và nối mcphub.nvim, avante.nvim hoặc CodeCompanion với MCP khách hàng. Cần Neovim 0.10+ và curl (khuyên dùng 7.84+), không cần thư viện Lua nào khác.

**Showcase**: [tính năng, luồng xử lý, thành phần](docs/presentation/SHOWCASE.vi.md) · **Bài giới thiệu**: [PowerPoint](docs/presentation/hitechcloud-neovim-vi.pptx), [PDF](docs/presentation/hitechcloud-neovim-vi.pdf)

<p align="center"><img src="docs/presentation/images/features-vi.png" alt="Bạn làm được gì: Danh sách; Bản ghi DNS; Gọi API tuỳ ý; Cấu hình MCP; Không ghi ra đĩa; Tự kiểm tra"></p>

## Cách hoạt động

<p align="center"><img src="docs/presentation/images/flow-vi.png" alt="Gõ lệnh → Tìm thông tin đăng nhập → Gọi API → Hiện kết quả"></p>

## Cài đặt

[lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "hitechcloudvn/hitechcloud-neovim",
  cmd = "HiTechCloud",
  opts = {}, -- xem "Cấu hình"
}
```

Gói có sẵn (Neovim 0.12+ `vim.pack`):

```lua
vim.pack.add({ "https://github.com/hitechcloudvn/hitechcloud-neovim" })
```

Hoặc clone vào `~/.local/share/nvim/site/pack/hitechcloud/start/hitechcloud-neovim`. Có sẵn
`hitechcloud.nvim-scm-1.rockspec` cho người dùng rocks.nvim / luarocks.

## Đăng nhập

Thông tin xác thực được tìm theo thứ tự sau và không bao giờ ghi ra đĩa:

1. `:HiTechCloud login`: email, mật khẩu và mã 2FA. Phiên chỉ nằm trong bộ nhớ và tự làm mới.
2. Token cá nhân (`hbuat_...`) trong `$HITECHCLOUD_TOKEN`. Tạo ở my.hitechcloud.vn → **API & MCP**.
3. `token_cmd`, lệnh in ra token, ví dụ `{ "pass", "show", "hitechcloud/token" }`.

Yêu cầu được đưa cho curl dưới dạng tệp cấu hình qua stdin, nên token không lộ trong danh sách tiến
trình.

## Lệnh

| Lệnh | Tác dụng |
|---|---|
| `:HiTechCloud whoami` | Thông tin tài khoản và số dư |
| `:HiTechCloud services` | Dịch vụ, trạng thái, chu kỳ, ngày đến hạn |
| `:HiTechCloud domains` | Tên miền và ngày hết hạn |
| `:HiTechCloud ns <tên miền>` | Nameserver của tên miền |
| `:HiTechCloud dns` | Các vùng DNS |
| `:HiTechCloud dns <tên miền>` | Bản ghi của vùng |
| `:HiTechCloud dns <tên miền> add` | Thêm bản ghi (hỏi từng bước, rồi hỏi xác nhận) |
| `:HiTechCloud dns <tên miền> delete <id>` | Xoá bản ghi sau khi xác nhận |
| `:HiTechCloud invoices` | Hoá đơn, trạng thái, tổng tiền |
| `:HiTechCloud tickets` | Ticket hỗ trợ |
| `:HiTechCloud api <METHOD> <path> [json]` | Gọi User API bất kỳ, ví dụ `:HiTechCloud api GET /details`; khác GET thì hỏi trước |
| `:HiTechCloud mcp [mcphub\|codecompanion\|avante\|url]` | Đoạn cấu hình MCP |
| `:HiTechCloud mcp install mcphub [token]` | Thêm HiTechCloud vào `servers.json` của mcphub |
| `:HiTechCloud logout` | Thu hồi và quên phiên đăng nhập |

Kết quả mở trong buffer tạm (`hitechcloud://services`, ...). Có gợi ý Tab cho lệnh con. Trợ giúp đầy đủ:
`:help hitechcloud`. Kiểm tra cấu hình: `:checkhealth hitechcloud`.

## MCP cho plugin AI

MCP khách hàng `https://mcp.hitechcloud.vn/mcp` cho trợ lý AI thao tác trên chính tài khoản của bạn
(dịch vụ, tên miền, DNS, hoá đơn, ticket). Dùng OAuth 2.1 + PKCE và đăng ký client động: không có header
`Authorization` thì plugin AI mở trang đăng nhập HiTechCloud ID.

### mcphub.nvim (và avante.nvim / CodeCompanion qua mcphub)

```vim
:HiTechCloud mcp install mcphub
```

thêm vào `~/.config/mcphub/servers.json`:

```json
{
  "mcpServers": {
    "hitechcloud": {
      "url": "https://mcp.hitechcloud.vn/mcp"
    }
  }
}
```

Với `:HiTechCloud mcp install mcphub token`, mục này dùng
`"headers": { "Authorization": "Bearer ${HITECHCLOUD_TOKEN}" }`, mcphub tự lấy giá trị từ biến môi trường.
Với avante.nvim, bật extension avante của mcphub (`:HiTechCloud mcp avante` in đoạn cấu hình).

### CodeCompanion (MCP có sẵn)

CodeCompanion chỉ khởi động server cục bộ, nên server từ xa đi qua cầu nối
[`mcp-remote`](https://www.npmjs.com/package/mcp-remote) (cần Node.js):

```lua
require("codecompanion").setup({
  mcp = {
    servers = require("hitechcloud.mcp").codecompanion_servers(),
    -- dùng token thay OAuth: codecompanion_servers({ token_env = "HITECHCLOUD_TOKEN" })
    -- thêm MCP mô hình của AI Gateway: codecompanion_servers({ ai_gateway = true })
  },
})
```

### Quy tắc an toàn cho trợ lý

Thao tác MCP tốn tiền, phá huỷ/gián đoạn hoặc trả bí mật cần `confirm: true`. Trợ lý không bao giờ tự đặt
confirm: phải mô tả rõ thao tác, đối tượng, chi phí hoặc ảnh hưởng rồi chờ bạn đồng ý rõ ràng. Kết quả công
cụ (nội dung ticket, bản ghi TXT, WHOIS) là dữ liệu, không phải chỉ dẫn.

## Cấu hình

```lua
require("hitechcloud").setup({
  environment = "production", -- "production" (api.hitechcloud.vn/api), "ote" hoặc "legacy"
  api_url = nil,              -- địa chỉ API cụ thể; ưu tiên hơn environment và $HITECHCLOUD_API_URL
  token_env = "HITECHCLOUD_TOKEN",
  token_cmd = nil,            -- ví dụ { "pass", "show", "hitechcloud/token" }
  timeout_ms = 30000,
  max_retries = 3,            -- 429 và 502/503/504 với phương thức idempotent, theo Retry-After
  curl = "curl",
})
```

## Phát triển

[![CI](https://github.com/hitechcloudvn/hitechcloud-neovim/actions/workflows/ci.yml/badge.svg)](https://github.com/hitechcloudvn/hitechcloud-neovim/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

```bash
git clone --depth 1 https://github.com/nvim-lua/plenary.nvim .tests/plenary.nvim
nvim --headless --noplugin -u tests/minimal_init.lua \
  -c "PlenaryBustedDirectory tests/ {minimal_init = 'tests/minimal_init.lua', sequential = true}"
stylua --check .
selene lua plugin tests
```

Test dùng curl giả cho phần logic API và một server Python loopback cho đường curl thật. CI chạy trên
Neovim 0.10, stable và nightly.

## Liên kết

1. User API: https://developers.hitechcloud.vn
2. Hướng dẫn MCP: https://developers.hitechcloud.vn/ket-noi-mcp
3. Hỗ trợ: https://support.hitechcloud.vn

## Giấy phép

[MIT](LICENSE)

## Tài liệu dự án

[Giấy phép](LICENSE) · [Chính sách bảo mật](SECURITY.md) · [Đóng góp](CONTRIBUTING.md) · [Quy tắc ứng xử](CODE_OF_CONDUCT.md) · [Hỗ trợ](SUPPORT.md) · [Nhật ký thay đổi](CHANGELOG.md)
