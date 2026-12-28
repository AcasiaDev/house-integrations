local SHELL = "com.superlogical.terminal.shell"
local SELF, HOME = rex.args.self, rex.args.home

local function helper(...)
  local r = rex.exec({ SELF, ... }, { env = { REX_HOUSE_HOME = HOME }, timeout = 20 })
  return r and r.ok and r.stdout or nil
end

local function sessions()
  local found, any = {}, false
  for id, name in (helper("sessions") or ""):gmatch("(%S+) (%S+)") do
    found[id], any = name, true
  end
  return found, any
end

local function method(session_id, block_id, name)
  local answer = rex.call("block.method", { session_id = session_id, block_id = block_id, method = name })
  return type(answer) == "table" and answer or {}
end

local function login_shell(session_id, block_id)
  local seen = 0
  for _ = 1, 20 do
    local child = method(session_id, block_id, "process").child
    if child then
      if tostring(child.argv0 or ""):sub(1, 1) ~= "-" and child.name ~= "login" then return false end
      seen = seen + 1
      if seen == 3 then return true end
    end
    rex.sleep(0.1)
  end
  return false
end

local function plain_tab(session_id, ev, name)
  local block = ev
  if not ev.flavor then
    local answer = rex.call("session.describe_block", { session_id = session_id, block_id = ev.block_id })
    block = type(answer) == "table" and answer.block or {}
  end
  if block.host or block.flavor ~= SHELL then return false end
  if block.label == name or tostring(block.label or ""):find("^Building ") then return false end
  if ev.flavor and ev.options then return type(ev.options.command) ~= "table" end
  return login_shell(session_id, ev.block_id)
end

local function size_of(session_id, block_id)
  for _ = 1, 10 do
    local s = method(session_id, block_id, "size")
    if s.owner and s.rows and s.columns then return s.rows .. " " .. s.columns end
    rex.sleep(0.1)
  end
  return ""
end

local function put_beside(session_id, block_id, block)
  local made, err
  for _ = 1, 12 do
    made, err = rex.call("session.new_split", {
      session_id = session_id, anchor_id = block_id, direction = "horizontal", side = "after",
      focus = true, layout = { block = block },
    })
    if made then return made end
    local text = tostring(err)
    if not (text:find("reached") or text:find("not placed") or text:find("not in a window")) then break end
    rex.sleep(0.25)
  end
  return nil, err
end

rex.on("block_created", function(ctx, ev)
  local name = (sessions())[ctx.session_id]
  if not name or not plain_tab(ctx.session_id, ev, name) then return end
  local size = size_of(ctx.session_id, ev.block_id)
  local made, err
  for _, how in ipairs({ "auto", "ssh" }) do
    local block = rex.json.decode(helper("place", name, size, how) or "null")
    if type(block) == "table" then
      made, err = put_beside(ctx.session_id, ev.block_id, block)
      if made then break end
    end
  end
  if not made then
    rex.log("warn", ("rex-house: a tab of %s stays on this computer: %s"):format(name, tostring(err)))
    return
  end
  rex.call("block.close", { session_id = ctx.session_id, block_id = ev.block_id })
  local new = made.block_ids and made.block_ids[1]
  if new then rex.call("session.focus_block", { session_id = ctx.session_id, block_id = new }) end
end)

local empty = 0
rex.every(60, function()
  local mine = sessions()
  local list = rex.call("session.list", {})
  for _, s in ipairs(list and list.sessions or {}) do
    if mine[s.session_id] then
      empty = 0
      return
    end
  end
  empty = empty + 1
  if empty >= 2 then rex.stop(0) end
end)
