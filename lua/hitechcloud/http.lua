--- Minimal asynchronous HTTP client for the HiTechCloud User API, built on `vim.system` + curl.
---
--- Secrets never appear in the curl command line: the URL, headers (including Authorization) and
--- body are passed as a curl config file on stdin (`curl --config -`).
local env = require("hitechcloud.env")

local M = {}

M.MARKER = "__HITECHCLOUD__"

local IDEMPOTENT = { GET = true, HEAD = true, OPTIONS = true, PUT = true, DELETE = true }
M.METHODS = { "GET", "POST", "PUT", "PATCH", "DELETE" }

--- Quote a value for a curl config file.
---@param value string
---@return string
function M.quote(value)
  local escaped = value:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "\\r"):gsub("\t", "\\t")
  return '"' .. escaped .. '"'
end

---@param status integer
---@param method string
---@return boolean
function M.is_retryable(status, method)
  if status == 429 then
    return true
  end
  return (status == 502 or status == 503 or status == 504) and IDEMPOTENT[method] == true
end

--- Exponential backoff with jitter on the upper half: delay in [d/2, d].
---@param attempt integer
---@param random? fun(): number
---@return integer
function M.backoff(attempt, random)
  local exp = math.min(30000, 500 * 2 ^ attempt)
  return math.floor(exp / 2 + (exp / 2) * (random or math.random)() + 0.5)
end

---@param header string|nil
---@return integer|nil milliseconds
function M.parse_retry_after(header)
  local seconds = header and tonumber(vim.trim(header))
  if seconds and seconds >= 0 then
    return math.floor(seconds * 1000 + 0.5)
  end
  return nil
end

--- Extract a human readable message from typical User API error bodies.
---@param body any
---@param fallback string
---@return string
function M.error_message(body, fallback)
  if type(body) == "string" then
    local trimmed = vim.trim(body)
    if trimmed ~= "" and #trimmed <= 300 and trimmed:sub(1, 1) ~= "<" then
      return trimmed
    end
    return fallback
  end
  if type(body) ~= "table" then
    return fallback
  end
  for _, key in ipairs({ "error", "message", "info", "errors" }) do
    local value = body[key]
    if type(value) == "string" and vim.trim(value) ~= "" then
      return vim.trim(value)
    end
    if type(value) == "table" and vim.islist(value) then
      local parts = vim.tbl_filter(function(item)
        return type(item) == "string" and vim.trim(item) ~= ""
      end, value)
      if #parts > 0 then
        return table.concat(parts, "; ")
      end
    end
  end
  return fallback
end

--- Build the curl config text for a request.
---@param req { method: string, url: string, token?: string, body?: any, timeout_ms: integer, user_agent: string }
---@return string
function M.curl_config(req)
  local lines = {
    "silent",
    "show-error",
    "url = " .. M.quote(req.url),
    "request = " .. M.quote(req.method),
    "max-time = " .. tostring(math.max(1, math.ceil(req.timeout_ms / 1000))),
    "header = " .. M.quote("Accept: application/json"),
    "user-agent = " .. M.quote(req.user_agent),
    "write-out = " .. M.quote("\n" .. M.MARKER .. "%{http_code}|%header{retry-after}"),
  }
  if req.token and req.token ~= "" then
    lines[#lines + 1] = "header = " .. M.quote("Authorization: Bearer " .. req.token)
  end
  if req.body ~= nil and req.method ~= "GET" then
    lines[#lines + 1] = "header = " .. M.quote("Content-Type: application/json")
    lines[#lines + 1] = "data-binary = " .. M.quote(vim.json.encode(req.body))
  end
  return table.concat(lines, "\n") .. "\n"
end

--- Split curl stdout into body, status and Retry-After.
---@param stdout string
---@return string body, integer|nil status, string|nil retry_after
function M.parse_output(stdout)
  local start = stdout:find("\n" .. M.MARKER, 1, true)
  if not start then
    return stdout, nil, nil
  end
  local body = stdout:sub(1, start - 1)
  local tail = stdout:sub(start + #M.MARKER + 1)
  local status, retry = tail:match("^(%d+)|(.*)$")
  return body, tonumber(status), retry ~= "" and retry or nil
end

---@param text string
---@return any
function M.decode(text)
  if vim.trim(text) == "" then
    return nil
  end
  local ok, value = pcall(vim.json.decode, text, { luanil = { object = true, array = true } })
  if ok then
    return value
  end
  return text
end

--- Default process runner (replaced in tests).
---@param cmd string[]
---@param stdin string
---@param on_exit fun(code: integer, stdout: string, stderr: string)
function M.run(cmd, stdin, on_exit)
  local ok, err = pcall(vim.system, cmd, { stdin = stdin, text = true }, function(result)
    on_exit(result.code, result.stdout or "", result.stderr or "")
  end)
  if not ok then
    on_exit(127, "", tostring(err))
  end
end

--- Default timer (replaced in tests).
M.defer = function(fn, ms)
  vim.defer_fn(fn, ms)
end

---@class hitechcloud.HttpError
---@field status integer|nil  HTTP status, nil for network errors
---@field message string
---@field body any

---@param opts { base_url: string, method: string, path: string, query?: table, body?: any, token?: string, timeout_ms: integer, max_retries: integer, curl: string, retry?: boolean }
---@param callback fun(err: hitechcloud.HttpError|nil, body: any)
function M.request(opts, callback)
  local method = opts.method:upper()
  local url = env.build_url(opts.base_url, opts.path, opts.query)
  local config = M.curl_config({
    method = method,
    url = url,
    token = opts.token,
    body = opts.body,
    timeout_ms = opts.timeout_ms,
    user_agent = "hitechcloud-neovim/" .. M.version,
  })
  local max_retries = opts.retry == false and 0 or opts.max_retries
  local attempt = 0

  local function done(err, body)
    vim.schedule(function()
      callback(err, body)
    end)
  end

  local function try()
    M.run({ opts.curl, "--config", "-" }, config, function(code, stdout, stderr)
      local body_text, status, retry_after = M.parse_output(stdout)
      if code ~= 0 or not status or status == 0 then
        if IDEMPOTENT[method] and attempt < max_retries then
          attempt = attempt + 1
          M.defer(try, M.backoff(attempt - 1))
          return
        end
        local reason = vim.trim(stderr) ~= "" and vim.trim(stderr) or ("curl exited with code " .. code)
        return done({ status = nil, message = ("%s %s failed: %s"):format(method, opts.path, reason) })
      end
      if M.is_retryable(status, method) and attempt < max_retries then
        attempt = attempt + 1
        local wait = M.parse_retry_after(retry_after) or M.backoff(attempt - 1)
        M.defer(try, math.min(wait, 30000))
        return
      end
      local body = M.decode(body_text)
      if status >= 400 then
        return done({ status = status, message = M.error_message(body, "HTTP " .. status), body = body })
      end
      done(nil, body)
    end)
  end

  try()
end

M.version = "0.1.0"

return M
