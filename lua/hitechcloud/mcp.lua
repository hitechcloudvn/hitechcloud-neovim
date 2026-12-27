--- MCP configuration for Neovim AI plugins: mcphub.nvim (also used by avante.nvim and
--- CodeCompanion through mcphub extensions) and CodeCompanion's built-in MCP client.
---
--- Tokens are never embedded: OAuth is the default, and token mode references an environment
--- variable that the AI plugin expands at run time.
local env = require("hitechcloud.env")

local M = {}

M.SERVER_NAME = "hitechcloud"
M.AI_SERVER_NAME = "hitechcloud-ai-gateway"
M.MCP_REMOTE = "mcp-remote@0.20.0"
M.CLIENTS = { "mcphub", "codecompanion", "avante", "url" }

---@class hitechcloud.McpOptions
---@field token_env? string  Use a personal access token from this variable instead of OAuth
---@field ai_gateway? boolean Also add the AI Gateway model MCP (key from HITECHCLOUD_AI_API_KEY)

local function valid_env(name)
  if name ~= nil and not tostring(name):match("^[%a_][%w_]*$") then
    error(("hitechcloud: invalid environment variable name %q"):format(tostring(name)), 0)
  end
end

--- mcphub.nvim `servers.json` entries (`mcpServers`). mcphub expands `${VAR}` in headers and
--- performs OAuth with dynamic client registration when no Authorization header is set.
---@param opts? hitechcloud.McpOptions
---@return table<string, table>
function M.mcphub_servers(opts)
  opts = opts or {}
  valid_env(opts.token_env)
  local servers = {}
  local account = { url = env.MCP_URL }
  if opts.token_env then
    account.headers = { Authorization = "Bearer ${" .. opts.token_env .. "}" }
  end
  servers[M.SERVER_NAME] = account
  if opts.ai_gateway then
    servers[M.AI_SERVER_NAME] = {
      url = env.AI_GATEWAY_MCP_URL,
      headers = { Authorization = "Bearer ${HITECHCLOUD_AI_API_KEY}" },
    }
  end
  return servers
end

--- CodeCompanion `mcp.servers` entries. CodeCompanion starts local (stdio) servers, so the remote
--- server is reached through the `mcp-remote` bridge (needs Node.js).
---@param opts? hitechcloud.McpOptions
---@return table<string, table>
function M.codecompanion_servers(opts)
  opts = opts or {}
  valid_env(opts.token_env)
  local servers = {}
  local cmd = { "npx", "-y", M.MCP_REMOTE, env.MCP_URL, "--transport", "http-only" }
  if opts.token_env then
    vim.list_extend(cmd, { "--header", "Authorization: Bearer ${" .. opts.token_env .. "}", "--no-oauth" })
  end
  servers[M.SERVER_NAME] = { cmd = cmd }
  if opts.ai_gateway then
    servers[M.AI_SERVER_NAME] = {
      cmd = {
        "npx",
        "-y",
        M.MCP_REMOTE,
        env.AI_GATEWAY_MCP_URL,
        "--transport",
        "http-only",
        "--header",
        "Authorization: Bearer ${HITECHCLOUD_AI_API_KEY}",
        "--no-oauth",
      },
    }
  end
  return servers
end

local function json_string(s)
  local escaped = s:gsub('[%c"\\]', function(c)
    local map = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
    return map[c] or ("\\u%04x"):format(string.byte(c))
  end)
  return '"' .. escaped .. '"'
end

--- Pretty-print JSON with sorted keys and two-space indentation (works on Neovim 0.10+).
---@param value any
---@param indent? string
---@return string
function M.pretty(value, indent)
  indent = indent or ""
  local inner = indent .. "  "
  if type(value) == "table" and value ~= vim.NIL then
    local is_list = vim.islist(value) and next(value) ~= nil
    if next(value) == nil then
      return is_list and "[]" or "{}"
    end
    local parts = {}
    if is_list then
      for _, item in ipairs(value) do
        parts[#parts + 1] = inner .. M.pretty(item, inner)
      end
      return "[\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "]"
    end
    local keys = vim.tbl_keys(value)
    table.sort(keys, function(a, b)
      return tostring(a) < tostring(b)
    end)
    for _, key in ipairs(keys) do
      parts[#parts + 1] = inner .. json_string(tostring(key)) .. ": " .. M.pretty(value[key], inner)
    end
    return "{\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "}"
  end
  if type(value) == "string" then
    return json_string(value)
  end
  return vim.json.encode(value)
end

--- Ready-to-paste snippet for a client.
---@param client string one of M.CLIENTS
---@param opts? hitechcloud.McpOptions
---@return string[] lines, string filetype
function M.snippet(client, opts)
  opts = opts or {}
  if client == "url" then
    return {
      "HiTechCloud customer MCP: " .. env.MCP_URL,
      "  Streamable HTTP, OAuth 2.1 + PKCE (dynamic client registration), or",
      "  Authorization: Bearer <personal access token from my.hitechcloud.vn → API & MCP>",
      "HiTechCloud AI Gateway model MCP: " .. env.AI_GATEWAY_MCP_URL .. " (Authorization: Bearer sk-...)",
      "Guide: https://developers.hitechcloud.vn/ket-noi-mcp",
    },
      "text"
  end
  if client == "mcphub" then
    local lines = { "// ~/.config/mcphub/servers.json (merge into mcpServers), or :HiTechCloud mcp install mcphub" }
    vim.list_extend(lines, vim.split(M.pretty({ mcpServers = M.mcphub_servers(opts) }), "\n"))
    return lines, "jsonc"
  end
  if client == "codecompanion" then
    local lines = {
      "-- CodeCompanion: built-in MCP client (stdio, via mcp-remote; needs Node.js)",
      'require("codecompanion").setup({',
      "  mcp = {",
      '    servers = require("hitechcloud.mcp").codecompanion_servers('
        .. (opts.token_env and ('{ token_env = "' .. opts.token_env .. '" }') or "")
        .. "),",
      "  },",
      "})",
      "-- Or use mcphub.nvim and its CodeCompanion extension with :HiTechCloud mcp mcphub.",
    }
    return lines, "lua"
  end
  if client == "avante" then
    return {
      "-- avante.nvim uses MCP through mcphub.nvim. First add HiTechCloud to mcphub",
      "-- (:HiTechCloud mcp install mcphub), then:",
      'require("mcphub").setup({ extensions = { avante = { make_slash_commands = true } } })',
      'require("avante").setup({',
      "  system_prompt = function()",
      '    local hub = require("mcphub").get_hub_instance()',
      '    return hub and hub:get_active_servers_prompt() or ""',
      "  end,",
      "  custom_tools = function()",
      '    return { require("mcphub.extensions.avante").mcp_tool() }',
      "  end,",
      "})",
    },
      "lua"
  end
  error(("hitechcloud: unknown MCP client %q (supported: %s)"):format(client, table.concat(M.CLIENTS, ", ")), 0)
end

--- Default mcphub servers.json path.
---@return string
function M.mcphub_path()
  local base = vim.env.XDG_CONFIG_HOME
  if not base or base == "" then
    base = vim.fs.joinpath(vim.env.HOME or vim.fn.expand("~"), ".config")
  end
  return vim.fs.joinpath(base, "mcphub", "servers.json")
end

--- Merge the HiTechCloud servers into existing mcphub servers.json text.
---@param existing string|nil
---@param opts? hitechcloud.McpOptions
---@return string|nil text, string|nil err
function M.merge_mcphub(existing, opts)
  local doc = {}
  if existing and vim.trim(existing) ~= "" then
    local ok, decoded = pcall(vim.json.decode, existing)
    if not ok or type(decoded) ~= "table" or vim.islist(decoded) and next(decoded) ~= nil then
      return nil, "servers.json is not a JSON object (comments are not supported); edit it by hand"
    end
    doc = decoded
  end
  if doc.mcpServers ~= nil and type(doc.mcpServers) ~= "table" then
    return nil, "mcpServers is not an object; edit the file by hand"
  end
  doc.mcpServers = doc.mcpServers or vim.empty_dict()
  for name, entry in pairs(M.mcphub_servers(opts)) do
    doc.mcpServers[name] = entry
  end
  return M.pretty(doc) .. "\n", nil
end

return M
