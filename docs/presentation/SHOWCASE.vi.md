<p align="center"><img src="images/banner-vi.png" alt="hitechcloud.nvim"></p>

# Showcase: hitechcloud.nvim

[English](SHOWCASE.md) · **Tiếng Việt** · [Về README](../../README.vi.md)

Xem tài khoản HiTechCloud và cấu hình MCP từ Neovim, chỉ cần curl.

Tải về: [PowerPoint](hitechcloud-neovim-vi.pptx) · [PDF](hitechcloud-neovim-vi.pdf)

## Dành cho người làm việc trong terminal

| Trước đây | Với dự án này |
| --- | --- |
| Mở trình duyệt để xem bản ghi DNS | :HiTechCloud dns example.vn mở ngay trong buffer |
| Để token API trong dotfile | Đọc từ biến môi trường hoặc trình quản lý mật khẩu |
| Viết cấu hình MCP cho từng plugin AI | Một lệnh in ra hoặc cài đúng đoạn cấu hình |

## Bạn làm được gì

<img src="images/features-vi.png" alt="Danh sách; Bản ghi DNS; Gọi API tuỳ ý; Cấu hình MCP; Không ghi ra đĩa; Tự kiểm tra">

## Một lệnh chạy thế nào

<img src="images/flow-vi.png" alt="Gõ lệnh → Tìm thông tin đăng nhập → Gọi API → Hiện kết quả">

## Trong repo có gì

| Thành phần | Nhiệm vụ |
| --- | --- |
| lua/hitechcloud/ | Client, xác thực, phần hiển thị và hàm MCP |
| plugin/ | Định nghĩa lệnh :HiTechCloud |
| doc/ | Các trang :help |
| tests/ | Bộ test chạy trên Neovim 0.10, stable và nightly trong CI |

## Cài bằng lazy.nvim

1. Thêm hitechcloudvn/hitechcloud-neovim vào danh sách plugin
2. Đặt HITECHCLOUD_TOKEN hoặc chạy :HiTechCloud login
3. Chạy :checkhealth hitechcloud
4. Mở :HiTechCloud services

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

## Điều cần biết

- **Đăng nhập theo phiên.** Dùng token cá nhân nếu không muốn đăng nhập lại mỗi lần mở
- **CodeCompanion cần Node.js.** MCP client của nó chỉ chạy máy chủ cục bộ nên phải nối qua mcp-remote
- **vim.pack cần Neovim 0.12.** Với 0.10 và 0.11, dùng lazy.nvim hoặc clone vào thư mục pack

## Xem trước bài giới thiệu

[<img src="images/deck-vi.png" alt="Xem trước bài giới thiệu">](hitechcloud-neovim-vi.pdf)
