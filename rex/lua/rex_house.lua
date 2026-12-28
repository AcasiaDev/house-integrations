local M = {}

M.defaults = {
  cli = "rex-house",
  category = "House",
  environment = nil,
  size = nil,
  from = nil,
  idle_minutes = nil,
  run = nil,
  ask_environment = false,
  keys = { new = false, sessions = false },
}

local HOME = os.getenv("HOME") or ""
local FOLDERS = { HOME .. "/.local/bin", "/opt/homebrew/bin", "/usr/local/bin", "/usr/bin" }

local function exists(path)
  local f = io.open(path, "r")
  if f then f:close() end
  return f ~= nil
end

local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

local function reason(r)
  local last = ""
  for line in (r.stderr ~= "" and r.stderr or r.stdout or ""):gmatch("[^\r\n]+") do
    if trim(line) ~= "" then last = trim(line) end
  end
  return last ~= "" and last or "rex-house: the command failed"
end

local STATES = {
  ready = { "Running", "bolt" },
  stopped = { "Asleep", "moon" },
  gone = { "Deleted on house.dev", "xmark" },
}

function M.setup(options)
  options = options or {}
  local cfg = {}
  for k, v in pairs(M.defaults) do cfg[k] = v end
  for k, v in pairs(options) do cfg[k] = v end
  local keys = {}
  for k, v in pairs(M.defaults.keys) do keys[k] = v end
  for k, v in pairs(options.keys or {}) do keys[k] = v end

  local function cli()
    if cfg.cli:find("/") then return cfg.cli end
    for _, folder in ipairs(FOLDERS) do
      if exists(folder .. "/" .. cfg.cli) then return folder .. "/" .. cfg.cli end
    end
    error("rex-house: the rex-house command is missing. Run its installer again.", 0)
  end

  local function run(args, late)
    local argv = { cli() }
    for _, a in ipairs(args) do argv[#argv + 1] = a end
    local r, err = rex.exec(argv, { timeout = 28 })
    if not r then error("rex-house: " .. tostring(err), 0) end
    if r.timed_out then error("rex-house: " .. (late or "that took too long. Try again in a moment."), 0) end
    if not r.ok then error(reason(r), 0) end
    local ok, answer = pcall(rex.json.decode, trim(r.stdout))
    return ok and type(answer) == "table" and answer or {}
  end

  local function show(answer)
    if answer.session_id then rex.client.queue("session.select", { session_id = answer.session_id }) end
    return answer
  end

  local function new(args)
    local argv = { "new" }
    if args.name and trim(args.name) ~= "" then argv[#argv + 1] = trim(args.name) end
    argv[#argv + 1] = "--in-tab"
    argv[#argv + 1] = "--json"
    local flags = {
      { "--environment", args.environment or cfg.environment }, { "--size", args.size or cfg.size },
      { "--from", args.from or cfg.from }, { "--idle", cfg.idle_minutes }, { "--run", args.run or cfg.run },
    }
    for _, flag in ipairs(flags) do
      if flag[2] and tostring(flag[2]) ~= "" then
        argv[#argv + 1] = flag[1]
        argv[#argv + 1] = tostring(flag[2])
      end
    end
    return show(run(argv))
  end

  local function open(name)
    return show(run({ "open", name, "--json" }, name .. " is still waking. Open it again in a moment."))
  end

  local function ask_new()
    local args = {}
    if cfg.ask_environment then
      local items = {}
      for _, e in ipairs(run({ "environments" }).environments or {}) do
        items[#items + 1] = { id = e.name, title = e.name, icon = "folder" }
      end
      items[#items + 1] = { id = "none", title = "No environment", icon = "terminal" }
      args.environment = rex.ui.pick{ title = "Environment", placeholder = "Filter environments", items = items }
      if not args.environment then return end
    end
    args.name = rex.ui.input{ title = "Session name", placeholder = "Like api-fix. Leave blank for a street address" }
    if args.name == nil then return end
    return new(args)
  end

  local function manage()
    local answer = run({ "list", "--json" })
    local items, session, mine = {}, {}, {}
    for _, s in ipairs(answer.sessions or {}) do
      local state = STATES[s.state] or { tostring(s.state), "cloud" }
      local where = s.house == s.name and "" or (" · " .. s.house)
      items[#items + 1] = { id = s.name, title = s.name, subtitle = state[1] .. where, icon = state[2] }
      session[s.name], mine[s.house] = s, true
    end
    for _, h in ipairs(answer.houses or {}) do
      if not mine[h.id] then
        local state = STATES[h.state] or { tostring(h.state), "cloud" }
        items[#items + 1] = { id = h.id, title = h.id, subtitle = state[1] .. " · not open in Rex", icon = state[2] }
      end
    end
    if #items == 0 then
      items[1] = { id = "", title = "No houses yet", subtitle = "Make one with House: New Session", icon = "plus" }
    end
    local name = rex.ui.pick{ title = "Houses", placeholder = "Filter houses", items = items }
    if not name or name == "" then return end
    if not session[name] then return open(name) end

    local actions = {}
    if session[name].state ~= "gone" then
      actions[1] = { id = "open", title = session[name].state == "ready" and "Open" or "Wake and open", icon = "terminal" }
      if session[name].state == "ready" then
        actions[2] = { id = "stop", title = "Stop", subtitle = "Programs end, the disk is kept", icon = "moon" }
      end
    end
    actions[#actions + 1] = { id = "delete", title = "Delete…", icon = "trash" }
    local action = rex.ui.pick{ title = name, placeholder = "What to do", items = actions }
    if action == "open" then return open(name) end
    if action == "stop" then return run({ "stop", name }) end
    if action ~= "delete" then return end
    local sure = rex.ui.pick{
      title = "Delete " .. name .. "?", placeholder = "Confirm",
      items = {
        { id = "keep", title = "Keep it", icon = "xmark" },
        { id = "delete", title = "Delete for good", subtitle = "Deletes " .. session[name].house .. " and every file in it", icon = "trash" },
      },
    }
    if sure == "delete" then return run({ "delete", name, "--yes" }) end
  end

  rex.action{
    name = "house_new",
    title = "House: New Session",
    category = cfg.category,
    keywords = "house.dev house sandbox cloud vm new create",
    args = { name = "string?", environment = "string?", size = "string?", from = "string?", run = "string?" },
    run = function(_, args)
      args = args or {}
      if next(args) == nil then return ask_new() end
      return new(args)
    end,
  }

  rex.action{
    name = "house_sessions",
    title = "House: Sessions…",
    category = cfg.category,
    keywords = "house.dev house sandbox cloud vm open wake stop sleep delete list",
    args = { name = "string?" },
    run = function(_, args)
      if args and args.name then return open(args.name) end
      return manage()
    end,
  }

  for name, key in pairs(keys) do
    if key then rex.bind(key, "house_" .. name) end
  end

  if rex.args == nil and rex.exec and rex.exec.start then
    pcall(function() rex.exec.start({ cli(), "tabs" }, { detach = true }) end)
  end
end

return M
