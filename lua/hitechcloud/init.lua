--- HiTechCloud for Neovim.
---
--- :HiTechCloud whoami | services | domains | ns <domain> | dns [<domain> [add | delete <id>]]
---              invoices | tickets | api <METHOD> <path> [json] | login | logout
---              mcp [mcphub|codecompanion|avante|url] | mcp install mcphub [token]
local client = require("hitechcloud.client")
local config = require("hitechcloud.config")
local env = require("hitechcloud.env")
local http = require("hitechcloud.http")
local mcp = require("hitechcloud.mcp")
local models = require("hitechcloud.models")
local ui = require("hitechcloud.ui")

local M = {}

M.RECORD_TYPES = { "A", "AAAA", "CNAME", "MX", "TXT", "NS", "SRV", "CAA" }

---@param opts? table see :h hitechcloud-config
function M.setup(opts)
  config.setup(opts)
end

local function fail(err)
  local where = err.status and (" (HTTP " .. err.status .. ")") or ""
  ui.notify(err.message .. where, vim.log.levels.ERROR)
end

local function list_command(name, path, parse, format)
  return function()
    client.get(path, nil, function(err, body)
      if err then
        return fail(err)
      end
      local items = parse(body)
      if #items == 0 then
        return ui.show(name, { "No " .. name .. "." })
      end
      ui.show(name, format(items))
    end)
  end
end

M.services = list_command("services", "/service", models.services, models.format_services)
M.domains = list_command("domains", "/domain", models.domains, models.format_domains)
M.invoices = list_command("invoices", "/invoice", models.invoices, models.format_invoices)
M.tickets = list_command("tickets", "/tickets", models.tickets, models.format_tickets)

function M.whoami()
  client.get("/details", nil, function(err, body)
    if err then
      return fail(err)
    end
    local c = type(body) == "table" and type(body.client) == "table" and body.client or {}
    local _, source = client.token()
    local lines = {
      "Account:  " .. vim.trim(models.str(c.firstname) .. " " .. models.str(c.lastname)),
      "Company:  " .. models.str(c.companyname),
      "Email:    " .. models.str(c.email),
      "Client #: " .. models.str(c.id),
      "API:      " .. client.base_url(),
      "Signed in with: " .. (source or "?"),
    }
    client.get("/balance", nil, function(berr, bbody)
      if not berr and type(bbody) == "table" and type(bbody.details) == "table" then
        local d = bbody.details
        lines[#lines + 1] = "Balance:  " .. vim.trim(models.str(d.acc_balance) .. " " .. models.str(d.currency))
      end
      ui.show("whoami", lines)
    end)
  end)
end

function M.nameservers(domain)
  if not domain or domain == "" then
    return ui.notify("Usage: :HiTechCloud ns <domain>", vim.log.levels.WARN)
  end
  client.get("/domain", nil, function(err, body)
    if err then
      return fail(err)
    end
    local match
    for _, d in ipairs(models.domains(body)) do
      if models.str(d.name):lower() == domain:lower() or models.str(d.domain):lower() == domain:lower() then
        match = d
      end
    end
    if not match then
      return ui.notify("Domain not found in this account: " .. domain, vim.log.levels.WARN)
    end
    client.get("/domain/" .. env.encode(models.str(match.id)) .. "/ns", nil, function(nerr, nbody)
      if nerr then
        return fail(nerr)
      end
      local ns = models.nameservers(nbody)
      ui.show("ns/" .. domain, #ns > 0 and ns or { "No nameservers returned for " .. domain .. "." })
    end)
  end)
end

--- Find the DNS zone of a domain, then call back with it.
local function with_zone(domain, callback)
  client.get("/dns", nil, function(err, body)
    if err then
      return fail(err)
    end
    for _, zone in ipairs(models.zones(body)) do
      if models.str(zone.name):lower() == domain:lower() then
        return callback(zone)
      end
    end
    ui.notify("No DNS zone named " .. domain .. " in this account", vim.log.levels.WARN)
  end)
end

local function records_path(zone)
  return ("/service/%s/dns/%s"):format(env.encode(models.str(zone.service_id)), env.encode(models.str(zone.domain_id)))
end

local function show_records(domain, zone)
  client.get(records_path(zone), nil, function(err, body)
    if err then
      return fail(err)
    end
    local records = models.records(body)
    local lines = { "DNS zone " .. domain .. " (service #" .. models.str(zone.service_id) .. ")", "" }
    vim.list_extend(lines, #records > 0 and models.format_records(records) or { "No records." })
    ui.show("dns/" .. domain, lines)
  end)
end

local function add_record(domain, zone)
  ui.select(M.RECORD_TYPES, "Record type", function(rtype)
    if not rtype then
      return
    end
    ui.input({ prompt = "Name (@ for apex): ", default = "@" }, function(name)
      if not name or vim.trim(name) == "" then
        return
      end
      ui.input({ prompt = "Content: " }, function(content)
        if not content or vim.trim(content) == "" then
          return
        end
        ui.input({ prompt = "TTL (seconds): ", default = "3600" }, function(ttl)
          if not ttl or not vim.trim(ttl):match("^%d+$") then
            return ui.notify("TTL must be a number of seconds", vim.log.levels.WARN)
          end
          local body = { name = vim.trim(name), type = rtype, content = vim.trim(content), ttl = tonumber(ttl) }
          local function send()
            local summary = ("%s %s %s (TTL %d)"):format(body.name, rtype, body.content, body.ttl)
            if not ui.confirm(("Add this DNS record to %s?\n%s"):format(domain, summary)) then
              return ui.notify("Cancelled")
            end
            client.request("POST", records_path(zone) .. "/records", { body = body }, function(err)
              if err then
                return fail(err)
              end
              ui.notify("DNS record added")
              show_records(domain, zone)
            end)
          end
          if rtype == "MX" or rtype == "SRV" then
            return ui.input({ prompt = "Priority: ", default = "10" }, function(priority)
              if not priority then
                return
              end
              body.priority = tonumber(priority) or 0
              send()
            end)
          end
          send()
        end)
      end)
    end)
  end)
end

local function delete_record(domain, zone, id)
  if not id or not id:match("^%w+$") then
    return ui.notify("Usage: :HiTechCloud dns <domain> delete <record id>", vim.log.levels.WARN)
  end
  if not ui.confirm(("Delete DNS record #%s from %s? This cannot be undone."):format(id, domain)) then
    return ui.notify("Cancelled")
  end
  client.request("DELETE", records_path(zone) .. "/records/" .. env.encode(id), nil, function(err)
    if err then
      return fail(err)
    end
    ui.notify("DNS record deleted")
    show_records(domain, zone)
  end)
end

function M.dns(domain, action, id)
  if not domain or domain == "" then
    return list_command("dns", "/dns", models.zones, models.format_zones)()
  end
  with_zone(domain, function(zone)
    if action == nil or action == "" then
      return show_records(domain, zone)
    elseif action == "add" then
      return add_record(domain, zone)
    elseif action == "delete" then
      return delete_record(domain, zone, id)
    end
    ui.notify("Unknown dns action: " .. action .. " (use add or delete)", vim.log.levels.WARN)
  end)
end

--- `:HiTechCloud api <METHOD> <path> [json]`. Non-GET requests need confirmation.
function M.api(method, path, json)
  method = (method or ""):upper()
  if not vim.tbl_contains(http.METHODS, method) or not path or path:sub(1, 1) ~= "/" then
    return ui.notify("Usage: :HiTechCloud api <GET|POST|PUT|PATCH|DELETE> </path> [json body]", vim.log.levels.WARN)
  end
  local body
  if json and vim.trim(json) ~= "" then
    local ok, decoded = pcall(vim.json.decode, json)
    if not ok then
      return ui.notify("Invalid JSON body", vim.log.levels.ERROR)
    end
    body = decoded
  end
  if
    method ~= "GET"
    and not ui.confirm(("%s %s may change data in your HiTechCloud account. Continue?"):format(method, path))
  then
    return ui.notify("Cancelled")
  end
  client.request(method, path, { body = body }, function(err, result)
    if err then
      result = { error = { status = err.status, message = err.message, body = err.body } }
    end
    local text = type(result) == "table" and mcp.pretty(result) or models.str(result)
    ui.show("api", vim.split(text, "\n"), "json")
  end)
end

function M.login()
  ui.input({ prompt = "HiTechCloud email: " }, function(username)
    if not username or vim.trim(username) == "" then
      return
    end
    ui.input({ prompt = "Password: ", secret = true }, function(password)
      if not password then
        return
      end
      local function attempt(code)
        client.login(vim.trim(username), password, code, function(status, message)
          if status == "ok" then
            return ui.notify("Signed in (session kept in memory only)")
          elseif status == "mfa_required" and not code then
            return ui.input({ prompt = "2FA code: ", secret = true }, function(c)
              if c then
                attempt(vim.trim(c))
              end
            end)
          end
          ui.notify("Sign-in failed: " .. (message or "unknown error"), vim.log.levels.ERROR)
        end)
      end
      attempt(nil)
    end)
  end)
end

function M.logout()
  client.logout(function()
    ui.notify("Signed out of the login session")
  end)
end

function M.mcp(sub, arg, arg2)
  if sub == "install" then
    if arg ~= "mcphub" then
      return ui.notify("Usage: :HiTechCloud mcp install mcphub [token]", vim.log.levels.WARN)
    end
    local opts = arg2 == "token" and { token_env = config.options.token_env } or {}
    local path = mcp.mcphub_path()
    local existing = vim.fn.filereadable(path) == 1 and table.concat(vim.fn.readfile(path), "\n") or nil
    local text, err = mcp.merge_mcphub(existing, opts)
    if not text then
      return ui.notify(err, vim.log.levels.ERROR)
    end
    if not ui.confirm(("Add the HiTechCloud MCP server to %s?"):format(path)) then
      return ui.notify("Cancelled")
    end
    vim.fn.mkdir(vim.fs.dirname(path), "p")
    vim.fn.writefile(vim.split(text, "\n", { trimempty = true }), path)
    return ui.notify("Updated " .. path .. (opts.token_env and "" or "; mcphub will open the HiTechCloud ID sign-in"))
  end
  local lines, ft = mcp.snippet(sub or "url", {})
  ui.show("mcp", lines, ft)
end

M.SUBCOMMANDS = {
  whoami = M.whoami,
  services = M.services,
  domains = M.domains,
  ns = M.nameservers,
  dns = M.dns,
  invoices = M.invoices,
  tickets = M.tickets,
  api = M.api,
  login = M.login,
  logout = M.logout,
  mcp = M.mcp,
}

--- Entry point of the :HiTechCloud user command.
---@param args string[]
---@param raw? string the raw argument string (keeps spaces inside a JSON body)
function M.command(args, raw)
  local sub = args[1]
  local fn = sub and M.SUBCOMMANDS[sub]
  if not fn then
    local names = vim.tbl_keys(M.SUBCOMMANDS)
    table.sort(names)
    return ui.notify("Usage: :HiTechCloud {" .. table.concat(names, "|") .. "}", vim.log.levels.WARN)
  end
  if sub == "api" then
    local json = raw and raw:match("^%s*%S+%s+%S+%s+%S+%s+(.+)$") or nil
    return fn(args[2], args[3], json)
  end
  return fn(args[2], args[3], args[4])
end

---@param arglead string
---@param cmdline string
---@return string[]
function M.complete(arglead, cmdline)
  local words = vim.split(vim.trim(cmdline), "%s+")
  local n = #words + (cmdline:match("%s$") and 1 or 0)
  local candidates = {}
  if n == 2 then
    candidates = vim.tbl_keys(M.SUBCOMMANDS)
  elseif n == 3 and words[2] == "api" then
    candidates = http.METHODS
  elseif n == 3 and words[2] == "mcp" then
    candidates = vim.list_extend({ "install" }, mcp.CLIENTS)
  elseif n == 4 and words[2] == "mcp" and words[3] == "install" then
    candidates = { "mcphub" }
  elseif n == 4 and words[2] == "dns" then
    candidates = { "add", "delete" }
  end
  table.sort(candidates)
  return vim.tbl_filter(function(c)
    return c:sub(1, #arglead) == arglead
  end, candidates)
end

return M
