--- :checkhealth hitechcloud
local M = {}

function M.check()
  local health = vim.health
  local config = require("hitechcloud.config")
  local client = require("hitechcloud.client")
  local env = require("hitechcloud.env")

  health.start("hitechcloud: requirements")
  if vim.fn.has("nvim-0.10") == 1 then
    health.ok("Neovim " .. tostring(vim.version()))
  else
    health.error("Neovim 0.10 or newer is required (vim.system)")
  end

  local curl = config.options.curl
  if vim.fn.executable(curl) == 1 then
    local out = vim.system({ curl, "--version" }, { text = true }):wait(5000)
    local version = (out.stdout or ""):match("^curl (%d+%.%d+%.?%d*)") or "?"
    local major, minor = version:match("^(%d+)%.(%d+)")
    if major and (tonumber(major) > 7 or (tonumber(major) == 7 and tonumber(minor) >= 84)) then
      health.ok("curl " .. version)
    else
      health.warn("curl " .. version .. ": 7.84+ recommended (Retry-After support)")
    end
  else
    health.error(("curl executable %q not found"):format(curl))
  end

  health.start("hitechcloud: configuration")
  local ok, base = pcall(client.base_url)
  if ok then
    health.ok("User API: " .. base)
  else
    health.error(tostring(base))
  end
  local token, source = client.token()
  if token then
    health.ok("Credentials found (" .. source .. ")")
    if source and source:sub(1, 1) == "$" and not token:match("^hbuat_") then
      health.warn("The token does not look like a personal access token (hbuat_...)")
    end
  else
    health.warn(
      ("No credentials: set $%s, configure token_cmd, or run :HiTechCloud login"):format(config.options.token_env)
    )
  end
  health.info("Customer MCP server: " .. env.MCP_URL .. " (see :HiTechCloud mcp)")

  health.start("hitechcloud: MCP clients (optional)")
  for _, mod in ipairs({ "mcphub", "codecompanion", "avante" }) do
    if pcall(require, mod) then
      health.ok(mod .. " is installed; run :HiTechCloud mcp " .. (mod == "mcphub" and "install mcphub" or mod))
    else
      health.info(mod .. " not installed")
    end
  end
  if vim.fn.executable("npx") == 1 then
    health.ok("npx found (needed for CodeCompanion through mcp-remote)")
  else
    health.info("npx not found: only needed for CodeCompanion's stdio bridge")
  end
end

return M
