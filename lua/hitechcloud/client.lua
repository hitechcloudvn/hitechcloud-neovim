--- Authenticated User API client: resolves the base URL and credentials, refreshes JWT sessions.
---
--- Credentials, in order: a session started with `:HiTechCloud login` (kept in memory only), the
--- environment variable named by `token_env` (default HITECHCLOUD_TOKEN), then `token_cmd`.
--- Nothing is ever written to disk.
local config = require("hitechcloud.config")
local env = require("hitechcloud.env")
local http = require("hitechcloud.http")

local M = {}

---@class hitechcloud.Credentials
---@field kind "pat"|"jwt"
---@field token string
---@field refresh string|nil

---@type hitechcloud.Credentials|nil
M.session = nil

--- Read a token from the environment or `token_cmd` (replaced in tests).
---@return string|nil token, string|nil source
function M.external_token()
  local opts = config.options
  local value = vim.env[opts.token_env]
  if value and vim.trim(value) ~= "" then
    return vim.trim(value), "$" .. opts.token_env
  end
  if opts.token_cmd and #opts.token_cmd > 0 then
    local ok, result = pcall(function()
      return vim.system(opts.token_cmd, { text = true }):wait(10000)
    end)
    if ok and result.code == 0 and vim.trim(result.stdout or "") ~= "" then
      return vim.trim(result.stdout), "token_cmd"
    end
  end
  return nil, nil
end

---@return string
function M.base_url()
  local opts = config.options
  return env.resolve_base_url({
    override = opts.api_url,
    env_var = vim.env.HITECHCLOUD_API_URL,
    environment = opts.environment,
  })
end

---@return string|nil token, string|nil source
function M.token()
  if M.session then
    return M.session.token, M.session.kind == "jwt" and "login session" or "session"
  end
  return M.external_token()
end

local function raw(method, path, opts, token, callback)
  local o = config.options
  http.request({
    base_url = M.base_url(),
    method = method,
    path = path,
    query = opts.query,
    body = opts.body,
    token = token,
    timeout_ms = o.timeout_ms,
    max_retries = o.max_retries,
    curl = o.curl,
    retry = opts.retry,
  }, callback)
end

local function read_tokens(body)
  if type(body) ~= "table" or type(body.token) ~= "string" or body.token == "" then
    return nil
  end
  local refresh = body.refresh or body.refresh_token
  return { token = body.token, refresh = type(refresh) == "string" and refresh ~= "" and refresh or nil }
end

local MFA_WORDS = { "mfa", "2fa", "two.factor", "two_factor", "otp", "verification.code", "authenticator" }

---@param value any
---@return boolean
function M.looks_like_mfa(value)
  local function match(text)
    text = tostring(text):lower()
    for _, word in ipairs(MFA_WORDS) do
      if text:find(word) then
        return true
      end
    end
    return false
  end
  if type(value) == "string" then
    return match(value)
  end
  if type(value) ~= "table" then
    return false
  end
  for key, item in pairs(value) do
    if type(key) == "string" and match(key) and item ~= false and item ~= 0 and item ~= vim.NIL then
      return true
    end
    if type(item) == "string" and match(item) then
      return true
    end
  end
  return false
end

--- Refresh a JWT session once. Calls back with true on success.
local function refresh(callback)
  local current = M.session
  if not current or current.kind ~= "jwt" or not current.refresh then
    return callback(false)
  end
  raw(
    "POST",
    "/token",
    {
      query = { refresh_token = current.refresh },
      body = { refresh_token = current.refresh },
      retry = false,
    },
    nil,
    function(err, body)
      local tokens = not err and read_tokens(body)
      if tokens then
        M.session = { kind = "jwt", token = tokens.token, refresh = tokens.refresh or current.refresh }
      end
      callback(tokens and true or false)
    end
  )
end

--- Send an authenticated request.
---@param method string
---@param path string
---@param opts? { query?: table, body?: any }
---@param callback fun(err: hitechcloud.HttpError|nil, body: any)
function M.request(method, path, opts, callback)
  opts = opts or {}
  local token = M.token()
  if not token then
    return vim.schedule(function()
      callback({
        status = nil,
        message = ("Not signed in. Set $%s to a personal access token (my.hitechcloud.vn → API & MCP), "):format(
          config.options.token_env
        ) .. "configure token_cmd, or run :HiTechCloud login",
      })
    end)
  end
  raw(method, path, opts, token, function(err, body)
    if err and err.status == 401 and M.session and M.session.kind == "jwt" then
      return refresh(function(ok)
        if not ok then
          M.session = nil
          return callback(err)
        end
        raw(method, path, opts, M.session.token, callback)
      end)
    end
    callback(err, body)
  end)
end

---@param path string
---@param query table|nil
---@param callback fun(err: hitechcloud.HttpError|nil, body: any)
function M.get(path, query, callback)
  M.request("GET", path, { query = query }, callback)
end

--- `POST /login`. Calls back with ("ok"), ("mfa_required", message) or ("error", message).
---@param username string
---@param password string
---@param code string|nil
---@param callback fun(status: "ok"|"mfa_required"|"error", message: string|nil)
function M.login(username, password, code, callback)
  local body = { username = username, password = password }
  if code then
    body.code = code
    body.mfa = code
  end
  raw("POST", "/login", { body = body, retry = false }, nil, function(err, result)
    if err then
      if code == nil and M.looks_like_mfa(err.body) then
        return callback("mfa_required", err.message)
      end
      return callback("error", err.message)
    end
    local tokens = read_tokens(result)
    if tokens then
      M.session = { kind = "jwt", token = tokens.token, refresh = tokens.refresh }
      return callback("ok")
    end
    if M.looks_like_mfa(result) then
      return callback("mfa_required", http.error_message(result, ""))
    end
    callback("error", http.error_message(result, "Login response did not contain a token"))
  end)
end

--- Revoke a JWT session (best effort) and forget it.
---@param callback fun()
function M.logout(callback)
  local current = M.session
  if current and current.kind == "jwt" then
    return raw(
      "POST",
      "/revoke",
      { body = current.refresh and { refresh_token = current.refresh } or nil },
      current.token,
      function()
        M.session = nil
        callback()
      end
    )
  end
  M.session = nil
  vim.schedule(callback)
end

return M
