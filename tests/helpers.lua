local M = {}

--- Reload all hitechcloud modules so each test starts clean.
function M.reset()
  for name in pairs(package.loaded) do
    if name:match("^hitechcloud") then
      package.loaded[name] = nil
    end
  end
  vim.env.HITECHCLOUD_TOKEN = nil
  vim.env.HITECHCLOUD_API_URL = nil
end

--- Fake curl: `responses` is a list of { status, body, retry_after?, code? } consumed in order.
--- Returns the list of recorded calls { cmd, config }.
function M.fake_http(responses)
  local http = require("hitechcloud.http")
  local calls = {}
  http.defer = function(fn)
    fn()
  end
  http.run = function(cmd, stdin, on_exit)
    calls[#calls + 1] = { cmd = cmd, config = stdin }
    local r = table.remove(responses, 1) or { status = 500, body = "" }
    if r.code and r.code ~= 0 then
      return on_exit(r.code, "", r.stderr or "network down")
    end
    local body = type(r.body) == "table" and vim.json.encode(r.body) or (r.body or "")
    on_exit(0, body .. "\n" .. http.MARKER .. r.status .. "|" .. (r.retry_after or ""), "")
  end
  return calls
end

--- Wait for an async callback.
function M.await(fn)
  local done, a, b = false, nil, nil
  fn(function(x, y)
    a, b, done = x, y, true
  end)
  assert(
    vim.wait(5000, function()
      return done
    end, 10),
    "callback not called"
  )
  return a, b
end

--- Capture ui.show / ui.notify and answer ui.confirm.
function M.fake_ui(confirm_answer)
  local ui = require("hitechcloud.ui")
  local seen = { shown = {}, notes = {}, confirms = {} }
  ui.show = function(name, lines)
    seen.shown[#seen.shown + 1] = { name = name, lines = lines }
  end
  ui.notify = function(msg, level)
    seen.notes[#seen.notes + 1] = { msg = msg, level = level }
  end
  ui.confirm = function(msg)
    seen.confirms[#seen.confirms + 1] = msg
    return confirm_answer
  end
  return seen
end

return M
