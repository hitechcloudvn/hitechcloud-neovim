--- User options.
local M = {}

---@class hitechcloud.Config
---@field environment "production"|"ote"|"legacy"
---@field api_url string|nil       Explicit User API base URL (overrides environment and HITECHCLOUD_API_URL)
---@field token_env string         Environment variable holding a personal access token (hbuat_...)
---@field token_cmd string[]|nil   Command that prints the token, e.g. { "pass", "show", "hitechcloud" }
---@field timeout_ms integer       Per-request timeout
---@field max_retries integer      Retries for 429 and (idempotent) 502/503/504
---@field curl string              curl executable
M.defaults = {
  environment = "production",
  api_url = nil,
  token_env = "HITECHCLOUD_TOKEN",
  token_cmd = nil,
  timeout_ms = 30000,
  max_retries = 3,
  curl = "curl",
}

---@type hitechcloud.Config
M.options = vim.deepcopy(M.defaults)

local function check(name, value, kind, optional)
  if value == nil and optional then
    return
  end
  if type(value) ~= kind then
    error(("hitechcloud: option %s must be a %s"):format(name, kind), 0)
  end
end

---@param opts? table
function M.setup(opts)
  opts = opts or {}
  check("opts", opts, "table")
  local merged = vim.tbl_deep_extend("force", vim.deepcopy(M.defaults), opts)
  check("environment", merged.environment, "string")
  check("api_url", merged.api_url, "string", true)
  check("token_env", merged.token_env, "string")
  check("token_cmd", merged.token_cmd, "table", true)
  check("timeout_ms", merged.timeout_ms, "number")
  check("max_retries", merged.max_retries, "number")
  check("curl", merged.curl, "string")
  if not merged.token_env:match("^[%a_][%w_]*$") then
    error("hitechcloud: token_env must be an environment variable name", 0)
  end
  M.options = merged
end

return M
