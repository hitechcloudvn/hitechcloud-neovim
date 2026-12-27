if vim.g.loaded_hitechcloud then
  return
end
vim.g.loaded_hitechcloud = true

if vim.fn.has("nvim-0.10") ~= 1 then
  vim.notify("hitechcloud.nvim requires Neovim 0.10 or newer", vim.log.levels.ERROR)
  return
end

vim.api.nvim_create_user_command("HiTechCloud", function(cmd)
  require("hitechcloud").command(cmd.fargs, cmd.args)
end, {
  nargs = "*",
  desc = "HiTechCloud: services, domains, DNS, invoices, tickets, User API, MCP setup",
  complete = function(arglead, cmdline)
    return require("hitechcloud").complete(arglead, cmdline)
  end,
})
