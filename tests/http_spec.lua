local h = require("tests.helpers")

describe("http", function()
  before_each(h.reset)

  local function opts(extra)
    return vim.tbl_extend("force", {
      base_url = "https://api.hitechcloud.vn",
      method = "GET",
      path = "/details",
      token = "hbuat_secret_value",
      timeout_ms = 1000,
      max_retries = 3,
      curl = "curl",
    }, extra or {})
  end

  it("keeps the token out of the command line", function()
    local calls = h.fake_http({ { status = 200, body = { client = { id = "1" } } } })
    local err, body = h.await(function(cb)
      require("hitechcloud.http").request(opts(), cb)
    end)
    assert.is_nil(err)
    assert.equals("1", body.client.id)
    assert.same({ "curl", "--config", "-" }, calls[1].cmd)
    assert.truthy(calls[1].config:find('header = "Authorization: Bearer hbuat_secret_value"', 1, true))
    assert.truthy(calls[1].config:find('url = "https://api.hitechcloud.vn/details"', 1, true))
  end)

  it("quotes values for curl config files", function()
    local http = require("hitechcloud.http")
    assert.equals('"a\\"b\\\\c\\nd"', http.quote('a"b\\c\nd'))
    local cfg =
      http.curl_config({ method = "POST", url = "https://x", body = { s = 'q"' }, timeout_ms = 1500, user_agent = "t" })
    assert.truthy(cfg:find('data-binary = "{\\"s\\":\\"q\\\\\\"\\"}"', 1, true))
    assert.truthy(cfg:find("max-time = 2", 1, true))
    assert.falsy(cfg:find("Authorization", 1, true))
  end)

  it("retries 429 and idempotent 503, not POST 503", function()
    local calls = h.fake_http({
      { status = 429, body = "", retry_after = "0" },
      { status = 503 },
      { status = 200, body = { ok = true } },
    })
    local err, body = h.await(function(cb)
      require("hitechcloud.http").request(opts(), cb)
    end)
    assert.is_nil(err)
    assert.is_true(body.ok)
    assert.equals(3, #calls)

    calls = h.fake_http({ { status = 503, body = { error = "busy" } } })
    err = h.await(function(cb)
      require("hitechcloud.http").request(opts({ method = "POST", body = {} }), cb)
    end)
    assert.equals(503, err.status)
    assert.equals("busy", err.message)
    assert.equals(1, #calls)
  end)

  it("reports network errors after retries", function()
    local calls = h.fake_http({ { code = 7 }, { code = 7 }, { code = 7 }, { code = 7 } })
    local err = h.await(function(cb)
      require("hitechcloud.http").request(opts(), cb)
    end)
    assert.is_nil(err.status)
    assert.truthy(err.message:find("network down", 1, true))
    assert.equals(4, #calls)
  end)

  it("extracts error messages", function()
    local http = require("hitechcloud.http")
    assert.equals("nope", http.error_message({ error = "nope" }, "x"))
    assert.equals("a; b", http.error_message({ errors = { "a", "b" } }, "x"))
    assert.equals("x", http.error_message("<html>", "x"))
    assert.equals(1500, http.parse_retry_after("1.5"))
    assert.is_nil(http.parse_retry_after("Wed, 21 Oct 2015"))
    assert.is_true(http.is_retryable(429, "POST"))
    assert.is_false(http.is_retryable(502, "POST"))
  end)
end)
