local h = require("tests.helpers")

describe("client", function()
  before_each(h.reset)

  it("explains how to sign in when no credentials exist", function()
    h.fake_http({})
    local err = h.await(function(cb)
      require("hitechcloud.client").get("/details", nil, cb)
    end)
    assert.truthy(err.message:find("HITECHCLOUD_TOKEN", 1, true))
  end)

  it("uses the token from the environment", function()
    vim.env.HITECHCLOUD_TOKEN = "hbuat_from_env"
    local calls = h.fake_http({ { status = 200, body = { services = {} } } })
    h.await(function(cb)
      require("hitechcloud.client").get("/service", nil, cb)
    end)
    assert.truthy(calls[1].config:find("Bearer hbuat_from_env", 1, true))
  end)

  it("uses token_cmd when the variable is empty", function()
    require("hitechcloud.config").setup({ token_cmd = { "printf", "hbuat_from_cmd" } })
    local token, source = require("hitechcloud.client").token()
    assert.equals("hbuat_from_cmd", token)
    assert.equals("token_cmd", source)
  end)

  it("logs in with 2FA and refreshes the session once on 401", function()
    local client = require("hitechcloud.client")
    local calls = h.fake_http({
      { status = 401, body = { error = "Two-factor code required", mfa = true } },
      { status = 200, body = { token = "jwt1", refresh = "r1" } },
      { status = 401, body = { error = "expired" } },
      { status = 200, body = { token = "jwt2" } },
      { status = 200, body = { client = { id = "7" } } },
    })
    local status = h.await(function(cb)
      client.login("a@b.vn", "pw", nil, cb)
    end)
    assert.equals("mfa_required", status)
    status = h.await(function(cb)
      client.login("a@b.vn", "pw", "123456", cb)
    end)
    assert.equals("ok", status)
    assert.truthy(calls[2].config:find('\\"mfa\\":\\"123456\\"', 1, true))
    local err, body = h.await(function(cb)
      client.get("/details", nil, cb)
    end)
    assert.is_nil(err)
    assert.equals("7", body.client.id)
    assert.truthy(calls[5].config:find("Bearer jwt2", 1, true))
    assert.equals("r1", client.session.refresh)
  end)
end)
