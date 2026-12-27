--- Loose parsing and plain-text formatting of User API responses. Unknown fields are ignored.
local M = {}

local function list(body, key)
  local items = type(body) == "table" and body[key] or nil
  if type(items) ~= "table" then
    return {}
  end
  local out = {}
  for _, item in ipairs(items) do
    if type(item) == "table" then
      out[#out + 1] = item
    end
  end
  return out
end

local function str(value)
  if value == nil or value == vim.NIL then
    return ""
  end
  if type(value) == "table" then
    local parts = {}
    for _, v in ipairs(value) do
      parts[#parts + 1] = str(v)
    end
    return table.concat(parts, " ")
  end
  return tostring(value)
end

M.str = str

function M.services(body)
  return list(body, "services")
end

function M.domains(body)
  return list(body, "domains")
end

function M.invoices(body)
  return list(body, "invoices")
end

function M.tickets(body)
  return list(body, "tickets")
end

function M.zones(body)
  return vim.tbl_filter(function(zone)
    return str(zone.domain_id) ~= "" and str(zone.service_id) ~= ""
  end, list(body, "zones"))
end

function M.records(body)
  return list(body, "records")
end

--- Nameservers come back either as an array or as ns1..ns4 fields.
function M.nameservers(body)
  if type(body) ~= "table" then
    return {}
  end
  for _, candidate in ipairs({
    body.nameservers,
    body.ns,
    type(body.domain) == "table" and body.domain.nameservers or nil,
  }) do
    if type(candidate) == "table" and vim.islist(candidate) then
      return vim.tbl_filter(function(v)
        return type(v) == "string" and v ~= ""
      end, candidate)
    end
  end
  local source = body
  if type(body.nameservers) == "table" then
    source = body.nameservers
  end
  local keys = {}
  for key, value in pairs(source) do
    if type(key) == "string" and key:match("^ns%d+$") and type(value) == "string" and value ~= "" then
      keys[#keys + 1] = key
    end
  end
  table.sort(keys)
  return vim.tbl_map(function(k)
    return source[k]
  end, keys)
end

--- Render rows as an aligned text table.
---@param headers string[]
---@param rows string[][]
---@return string[]
function M.table(headers, rows)
  local widths = {}
  for i, h in ipairs(headers) do
    widths[i] = vim.fn.strdisplaywidth(h)
  end
  for _, row in ipairs(rows) do
    for i = 1, #headers do
      widths[i] = math.max(widths[i], vim.fn.strdisplaywidth(row[i] or ""))
    end
  end
  local function line(cells)
    local parts = {}
    for i = 1, #headers do
      local cell = cells[i] or ""
      parts[i] = cell .. string.rep(" ", widths[i] - vim.fn.strdisplaywidth(cell))
    end
    return (table.concat(parts, "  "):gsub("%s+$", ""))
  end
  local out = { line(headers) }
  local sep = {}
  for i = 1, #headers do
    sep[i] = string.rep("-", widths[i])
  end
  out[#out + 1] = line(sep)
  for _, row in ipairs(rows) do
    out[#out + 1] = line(row)
  end
  return out
end

function M.format_services(items)
  local rows = {}
  for _, s in ipairs(items) do
    rows[#rows + 1] =
      { str(s.id), str(s.name), str(s.domain), str(s.status), str(s.billingcycle), str(s.next_due), str(s.total) }
  end
  return M.table({ "ID", "Name", "Domain", "Status", "Cycle", "Next due", "Total" }, rows)
end

function M.format_domains(items)
  local rows = {}
  for _, d in ipairs(items) do
    rows[#rows + 1] =
      { str(d.id), str(d.name ~= nil and d.name or d.domain), str(d.status), str(d.expires), str(d.next_due) }
  end
  return M.table({ "ID", "Domain", "Status", "Expires", "Next due" }, rows)
end

function M.format_invoices(items)
  local rows = {}
  for _, i in ipairs(items) do
    local number = str(i.number) ~= "" and str(i.number) or ("#" .. str(i.id))
    rows[#rows + 1] = {
      str(i.id),
      number,
      str(i.status),
      vim.trim(str(i.total) .. " " .. str(i.currency)),
      str(i.date),
      str(i.duedate),
    }
  end
  return M.table({ "ID", "Number", "Status", "Total", "Date", "Due" }, rows)
end

function M.format_tickets(items)
  local rows = {}
  for _, t in ipairs(items) do
    rows[#rows + 1] = { str(t.ticket_number), str(t.subject), str(t.status), str(t.deptname), str(t.lastreply) }
  end
  return M.table({ "Ticket", "Subject", "Status", "Department", "Last reply" }, rows)
end

function M.format_zones(items)
  local rows = {}
  for _, z in ipairs(items) do
    rows[#rows + 1] = { str(z.name), str(z.domain_id), str(z.service_id) }
  end
  return M.table({ "Zone", "Domain ID", "Service ID" }, rows)
end

function M.format_records(items)
  local rows = {}
  for _, r in ipairs(items) do
    rows[#rows + 1] =
      { str(r.id), str(r.name ~= nil and r.name or "@"), str(r.type), str(r.content), str(r.ttl), str(r.priority) }
  end
  return M.table({ "ID", "Name", "Type", "Content", "TTL", "Priority" }, rows)
end

return M
