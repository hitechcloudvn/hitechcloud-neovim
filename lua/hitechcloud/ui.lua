--- Small UI helpers (replaced in tests).
local M = {}

--- Show lines in a scratch buffer named hitechcloud://<name>.
---@param name string
---@param lines string[]
---@param filetype? string
---@return integer bufnr
function M.show(name, lines, filetype)
  local bufname = "hitechcloud://" .. name
  local buf = vim.fn.bufnr(bufname)
  if buf == -1 then
    buf = vim.api.nvim_create_buf(true, true)
    vim.api.nvim_buf_set_name(buf, bufname)
    vim.bo[buf].buftype = "nofile"
    vim.bo[buf].bufhidden = "hide"
    vim.bo[buf].swapfile = false
  end
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].filetype = filetype or "hitechcloud"
  if #vim.api.nvim_list_uis() > 0 then
    local win = vim.fn.bufwinid(buf)
    if win == -1 then
      vim.cmd("botright split")
      vim.api.nvim_win_set_buf(0, buf)
    else
      vim.api.nvim_set_current_win(win)
    end
  end
  return buf
end

---@param message string
---@param level? integer
function M.notify(message, level)
  vim.notify(message, level or vim.log.levels.INFO, { title = "HiTechCloud" })
end

--- Ask for confirmation. Defaults to "No".
---@param message string
---@return boolean
function M.confirm(message)
  return vim.fn.confirm(message, "&Yes\n&No", 2, "Warning") == 1
end

---@param opts { prompt: string, default?: string, secret?: boolean }
---@param callback fun(value: string|nil)
function M.input(opts, callback)
  if opts.secret then
    local ok, value = pcall(vim.fn.inputsecret, opts.prompt)
    vim.schedule(function()
      callback(ok and value ~= "" and value or nil)
    end)
    return
  end
  vim.ui.input({ prompt = opts.prompt, default = opts.default }, callback)
end

---@param items string[]
---@param prompt string
---@param callback fun(choice: string|nil)
function M.select(items, prompt, callback)
  vim.ui.select(items, { prompt = prompt }, callback)
end

return M
