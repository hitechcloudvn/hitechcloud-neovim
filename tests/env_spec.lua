local h = require("tests.helpers")

describe("env", function()
  before_each(h.reset)

  it("builds URLs and strips the /api prefix", function()
    local env = require("hitechcloud.env")
    assert.equals(
      "https://api.hitechcloud.vn/api/service",
      env.build_url("https://api.hitechcloud.vn/api/", "/api/service")
    )
    assert.equals("https://api.hitechcloud.vn/details", env.build_url("https://api.hitechcloud.vn", "details"))
    assert.equals(
      "https://api.hitechcloud.vn/token?a=1&refresh_token=x%2By",
      env.build_url("https://api.hitechcloud.vn", "/token", { refresh_token = "x+y", a = 1 })
    )
  end)

  it("resolves the base URL with the documented precedence", function()
    local env = require("hitechcloud.env")
    assert.equals("https://api.hitechcloud.vn/api", env.resolve_base_url({}))
    assert.equals("https://ote.hitechcloud.vn/api", env.resolve_base_url({ environment = "ote" }))
    assert.equals("https://x.example", env.resolve_base_url({ env_var = "https://x.example/", environment = "ote" }))
    assert.equals(
      "https://y.example",
      env.resolve_base_url({ override = "https://y.example", env_var = "https://x.example" })
    )
    assert.equals("http://127.0.0.1:9", env.resolve_base_url({ override = "http://127.0.0.1:9" }))
    assert.has_error(function()
      env.resolve_base_url({ override = "http://api.example" })
    end)
  end)

  it("validates options", function()
    local config = require("hitechcloud.config")
    assert.has_error(function()
      config.setup({ token_env = "BAD NAME" })
    end)
    assert.has_error(function()
      config.setup({ timeout_ms = "soon" })
    end)
    config.setup({ environment = "ote" })
    assert.equals("ote", config.options.environment)
    assert.equals("HITECHCLOUD_TOKEN", config.options.token_env)
  end)
end)
