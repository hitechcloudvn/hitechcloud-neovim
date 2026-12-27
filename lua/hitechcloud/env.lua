--- API endpoints and URL helpers (same values as the HiTechCloud VS Code extension and CLI).
local M = {}

--- Named User API environments. The User API paths are identical on every base URL.
M.ENVIRONMENTS = {
  production = "https://api.hitechcloud.vn/api",
  ote = "https://ote.hitechcloud.vn/api",
  legacy = "https://api.hitechcloud.vn/api",
}

M.DEFAULT_ENVIRONMENT = "production"

--- Customer portal used for "open in browser" links.
M.PORTAL_URL = "https://my.hitechcloud.vn"

--- Customer MCP server (Streamable HTTP, OAuth 2.1 or personal access token).
M.MCP_URL = "https://mcp.hitechcloud.vn/mcp"

--- AI Gateway (OpenAI-compatible) and its model MCP server.
M.AI_GATEWAY_URL = "https://ai-hub.hitechcloud.vn/gateway/v1"
M.AI_GATEWAY_MCP_URL = "https://ai-hub.hitechcloud.vn/gateway/mcp"

---@param value string
---@return string
function M.strip_trailing_slash(value)
  return (value:gsub("/+$", ""))
end

--- Resolve the User API base URL.
--- Precedence: explicit override > HITECHCLOUD_API_URL > named environment > production.
---@param inputs { override?: string, env_var?: string, environment?: string }
---@return string
function M.resolve_base_url(inputs)
  for _, key in ipairs({ "override", "env_var" }) do
    local value = vim.trim(inputs[key] or "")
    if value ~= "" then
      if
        not (
          value:match("^https://")
          or value:match("^http://localhost[:/]")
          or value:match("^http://127%.0%.0%.1[:/]")
        )
      then
        error(("Unsupported API URL %q: use https:// (http only for localhost)"):format(value), 0)
      end
      return M.strip_trailing_slash(value)
    end
  end
  return M.ENVIRONMENTS[inputs.environment or ""] or M.ENVIRONMENTS[M.DEFAULT_ENVIRONMENT]
end

local function encode_component(value)
  return (tostring(value):gsub("[^%w%-%._~]", function(c)
    return ("%%%02X"):format(string.byte(c))
  end))
end

M.encode = encode_component

--- Join a base URL and a User API path. A leading `/api` prefix (as in the OpenAPI document) is
--- removed because every base URL already points at the API root.
---@param base_url string
---@param path string
---@param query? table<string, string|number|boolean>
---@return string
function M.build_url(base_url, path, query)
  local normalized = vim.trim(path)
  if normalized:sub(1, 1) ~= "/" then
    normalized = "/" .. normalized
  end
  if normalized == "/api" or normalized:sub(1, 5) == "/api/" then
    normalized = normalized:sub(5)
    if normalized == "" then
      normalized = "/"
    end
  end
  local url = M.strip_trailing_slash(base_url) .. normalized
  if query and next(query) then
    local keys = vim.tbl_keys(query)
    table.sort(keys)
    local parts = {}
    for _, key in ipairs(keys) do
      parts[#parts + 1] = encode_component(key) .. "=" .. encode_component(query[key])
    end
    url = url .. (url:find("?", 1, true) and "&" or "?") .. table.concat(parts, "&")
  end
  return url
end

return M
