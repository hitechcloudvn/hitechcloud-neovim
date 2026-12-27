rockspec_format = "3.0"
package = "hitechcloud.nvim"
version = "scm-1"

source = {
  url = "git+https://github.com/hitechcloudvn/hitechcloud-neovim",
}

description = {
  summary = "HiTechCloud for Neovim: services, domains, DNS, invoices, tickets, User API and MCP setup",
  detailed = [[
    List HiTechCloud services, domains, DNS zones, invoices and support tickets, call the User API,
    and connect mcphub.nvim, avante.nvim and CodeCompanion to the HiTechCloud customer MCP server.
  ]],
  homepage = "https://github.com/hitechcloudvn/hitechcloud-neovim",
  license = "MIT",
  labels = { "neovim", "hitechcloud", "mcp" },
}

dependencies = {
  "lua >= 5.1",
}

build = {
  type = "builtin",
  copy_directories = { "doc", "plugin" },
}
