-- Exercises the real curl path against a loopback server (skipped without python3/curl).
local h = require("tests.helpers")

local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h")

describe("curl integration", function()
  local proc, port

  before_each(function()
    h.reset()
    if vim.fn.executable("python3") ~= 1 or vim.fn.executable("curl") ~= 1 then
      pending("python3 and curl are required")
      return
    end
    local out = {}
    proc = vim.system({ "python3", "-I", root .. "/fixtures/server.py" }, {
      stdout = function(_, data)
        if data then
          out[#out + 1] = data
        end
      end,
    })
    assert(vim.wait(5000, function()
      return #out > 0
    end, 20))
    port = tonumber(vim.trim(table.concat(out)))
    require("hitechcloud.config").setup({ api_url = "http://127.0.0.1:" .. port, max_retries = 2 })
    vim.env.HITECHCLOUD_TOKEN = "hbuat_integration"
  end)

  after_each(function()
    if proc then
      proc:kill(15)
      proc = nil
    end
  end)

  it("sends the bearer token, retries 429 and posts JSON", function()
    if not port then
      return
    end
    local client = require("hitechcloud.client")
    local err, body = h.await(function(cb)
      client.get("/flaky", nil, cb)
    end)
    assert.is_nil(err)
    assert.equals("/flaky", body.path)
    assert.equals("hitechcloud-neovim/0.1.0", body.ua)

    err, body = h.await(function(cb)
      client.request("POST", "/api/tickets", { body = { subject = 'Xin chào "quoted"' } }, cb)
    end)
    assert.is_nil(err)
    assert.equals('Xin chào "quoted"', body.echo.subject)
    assert.equals("application/json", body.type)

    vim.env.HITECHCLOUD_TOKEN = "hbuat_wrong"
    err = h.await(function(cb)
      client.get("/details", nil, cb)
    end)
    assert.equals(401, err.status)
    assert.equals("unauthorized", err.message)
  end)
end)
