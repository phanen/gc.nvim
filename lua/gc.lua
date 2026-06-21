local GRACE_PERIOD = 60 * 15 * 1000 -- ms

local timers = {} ---@type table<integer, uv.uv_timer_t?>

local excluded = { 'opencode_ls' }
local function is_excluded(client) return vim.tbl_contains(excluded, client.name) end

local function close_timer(client_id)
  local timer = timers[client_id]
  if not timer then return end
  timer:close()
  timers[client_id] = nil
end

local function arm(client_id)
  local timer = timers[client_id]
  if not timer then
    timer = assert(vim.uv.new_timer())
    timers[client_id] = timer
  end
  timer:start(
    GRACE_PERIOD,
    0,
    vim.schedule_wrap(function()
      local client = vim.lsp.get_client_by_id(client_id)
      if client and not client:is_stopped() then client:stop() end
      close_timer(client_id)
    end)
  )
end

local M = {}

M.enable = function()
  if vim.fn.exists('##LspRequest') == 0 or vim.fn.exists('##LspNotify') == 0 then return end
  vim.api.nvim_create_autocmd('LspAttach', {
    callback = function(ev)
      local client = vim.lsp.get_client_by_id(ev.data.client_id)
      if client and not is_excluded(client) then arm(client.id) end
    end,
  })

  vim.api.nvim_create_autocmd('LspDetach', {
    callback = function(ev) close_timer(ev.data.client_id) end,
  })

  vim.api.nvim_create_autocmd({ 'LspRequest', 'LspNotify' }, {
    callback = function(ev)
      local client_id = ev.data and ev.data.client_id
      if not client_id then return end
      local client = vim.lsp.get_client_by_id(client_id)
      if not client or is_excluded(client) then return end
      arm(client_id)
    end,
  })
end

return M
