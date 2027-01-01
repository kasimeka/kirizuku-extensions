local ext = require("init")

local ALPHA = "0:com.example.a"

local function answers(t, calls, gate)
  return function(namespace, name, args)
    if namespace == "core" then
      return name == "shizuku_status" and { running = true, uid = 2000 } or ""
    end
    calls[name] = args
    if name == "installed" then
      return t.page { { user_id = 0, package_name = "com.example.a", label = "Alpha" } }
    elseif name == "denied" then
      return t.page { { user_id = 0, package_name = "com.example.a" } }
    elseif name == "status" then
      return { op = "RUN_ANY_IN_BACKGROUND", gate_on = gate.on, blocked_count = 1 }
    elseif name == "set_gate" then
      gate.on = args.enabled
    elseif name == "list" then
      return t.page {}
    end
  end
end

local function rows_of(screen)
  local ids = {}
  for _, item in ipairs(screen.body.items) do
    if item.type == "app_row" then ids[#ids + 1] = item.id end
  end
  return ids
end

return {
  ["a chip for each user filters the list, and a user who is gone leaves it whole"] = function(t)
    local apps = {
      { user_id = 0, package_name = "com.example.a", label = "Alpha", user_name = "Owner" },
      { user_id = 10, package_name = "com.example.a", label = "Alpha", user_name = "Work" },
    }
    local basic = answers(t, {}, { on = true })
    local function reply(namespace, name, args)
      if name == "installed" then return t.page(apps) end
      return basic(namespace, name, args)
    end
    t.with_host(reply, function(host)
      host.mount(ext)
      t.deep_eq(rows_of(host.view(ext)), { "app:0:com.example.a", "app:10:com.example.a" })
      host.send(ext, { type = "click", id = "user:10" })
      t.deep_eq(rows_of(host.view(ext)), { "app:10:com.example.a" })
      apps = { apps[1] }
      host.send(ext, { type = "resume" })
      t.deep_eq(rows_of(host.view(ext)), { "app:0:com.example.a" })
    end)
  end,

  ["loads apps and denied autostart state and renders valid screen"] = function(t)
    local calls = {}
    t.with_host(answers(t, calls, { on = true }), function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.loading, false)
      t.eq(st.gate_on, true)
      t.eq(st.blocked[ALPHA], true)
      t.eq(calls.denied.op, "RUN_ANY_IN_BACKGROUND")
      t.eq(host.view(ext).type, "screen")
      host.send(ext, { type = "change", id = "toggle:" .. ALPHA, value = false })
      t.eq(calls.set_blocked.blocked, false)
      t.eq(host.get_state().blocked[ALPHA], nil)
    end)
  end,

  ["its switch answers with the state it is in afterwards"] = function(t)
    t.with_host(answers(t, {}, { on = true }), function()
      t.eq(ext.is_active(), true)
      t.eq(ext.switch_apply(false), false)
      t.eq(ext.switch_is_on(), false)
      t.eq(ext.switch_apply(true), true)
    end)
  end,
}
