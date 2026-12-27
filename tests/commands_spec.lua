local h = require("tests.helpers")

describe(":HiTechCloud", function()
  before_each(function()
    h.reset()
    vim.env.HITECHCLOUD_TOKEN = "hbuat_test"
  end)

  local function wait_for(seen, key, n)
    assert(vim.wait(3000, function()
      return #seen[key] >= (n or 1)
    end, 10))
  end

  it("lists services as a table", function()
    h.fake_http({
      { status = 200, body = { services = { { id = 12, name = "VPS", domain = "a.vn", status = "Active" } } } },
    })
    local seen = h.fake_ui(true)
    require("hitechcloud").command({ "services" })
    wait_for(seen, "shown")
    assert.equals("services", seen.shown[1].name)
    assert.truthy(seen.shown[1].lines[1]:find("ID", 1, true))
    assert.truthy(seen.shown[1].lines[3]:find("12  VPS", 1, true))
  end)

  it("does not send a write request without confirmation", function()
    local calls = h.fake_http({})
    local seen = h.fake_ui(false)
    require("hitechcloud").command({ "api", "POST", "/tickets", "{}" }, 'api POST /tickets {"subject": "a b"}')
    assert.equals(1, #seen.confirms)
    assert.equals(0, #calls)
    assert.equals("Cancelled", seen.notes[1].msg)
  end)

  it("sends GET without confirmation and keeps spaces in JSON bodies", function()
    local calls = h.fake_http({ { status = 200, body = { ok = true } }, { status = 200, body = { id = 1 } } })
    local seen = h.fake_ui(true)
    local hc = require("hitechcloud")
    hc.command({ "api", "GET", "/details" }, "api GET /details")
    wait_for(seen, "shown")
    assert.equals(0, #seen.confirms)
    hc.command({ "api", "POST", "/tickets", '{"subject":', '"a', 'b"}' }, 'api POST /tickets {"subject": "a b"}')
    wait_for(seen, "shown", 2)
    assert.truthy(calls[2].config:find('\\"subject\\":\\"a b\\"', 1, true))
  end)

  it("deletes a DNS record only after confirmation", function()
    local calls = h.fake_http({
      { status = 200, body = { zones = { { domain_id = 5, service_id = 9, name = "example.vn" } } } },
      { status = 200, body = { success = true } },
      { status = 200, body = { records = {} } },
    })
    local seen = h.fake_ui(true)
    require("hitechcloud").command({ "dns", "example.vn", "delete", "77" })
    wait_for(seen, "shown")
    assert.truthy(seen.confirms[1]:find("#77", 1, true))
    assert.truthy(calls[2].config:find('request = "DELETE"', 1, true))
    assert.truthy(calls[2].config:find("/service/9/dns/5/records/77", 1, true))
  end)

  it("completes subcommands", function()
    local hc = require("hitechcloud")
    assert.same({ "dns", "domains" }, hc.complete("d", "HiTechCloud d"))
    assert.same({ "PATCH", "POST", "PUT" }, hc.complete("P", "HiTechCloud api P"))
  end)
end)

describe("mcp", function()
  before_each(h.reset)

  it("builds OAuth and token configs without embedding secrets", function()
    local mcp = require("hitechcloud.mcp")
    assert.same({ hitechcloud = { url = "https://mcp.hitechcloud.vn/mcp" } }, mcp.mcphub_servers())
    local s = mcp.mcphub_servers({ token_env = "HITECHCLOUD_TOKEN", ai_gateway = true })
    assert.equals("Bearer ${HITECHCLOUD_TOKEN}", s.hitechcloud.headers.Authorization)
    assert.equals("https://ai-hub.hitechcloud.vn/gateway/mcp", s["hitechcloud-ai-gateway"].url)
    local cc = mcp.codecompanion_servers({ token_env = "HITECHCLOUD_TOKEN" })
    assert.same("mcp-remote@0.20.0", cc.hitechcloud.cmd[3])
    assert.equals("--no-oauth", cc.hitechcloud.cmd[#cc.hitechcloud.cmd])
    assert.has_error(function()
      mcp.mcphub_servers({ token_env = "x; rm -rf" })
    end)
  end)

  it("merges into mcphub servers.json and preserves other servers", function()
    local mcp = require("hitechcloud.mcp")
    local text = assert(mcp.merge_mcphub('{"mcpServers":{"other":{"command":"x"}},"nativeMCPServers":{}}'))
    local doc = vim.json.decode(text)
    assert.equals("x", doc.mcpServers.other.command)
    assert.equals("https://mcp.hitechcloud.vn/mcp", doc.mcpServers.hitechcloud.url)
    assert.truthy(text:find('"url": "https://mcp.hitechcloud.vn/mcp"', 1, true))
    local bad, err = mcp.merge_mcphub("// comment\n{}")
    assert.is_nil(bad)
    assert.truthy(err)
  end)

  it("renders snippets for every client", function()
    local mcp = require("hitechcloud.mcp")
    for _, c in ipairs(mcp.CLIENTS) do
      local lines = mcp.snippet(c)
      assert.truthy(#lines > 0)
    end
    assert.has_error(function()
      mcp.snippet("nope")
    end)
  end)
end)
