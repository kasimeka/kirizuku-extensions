local ext = require("init")

local function answers(t, calls, status)
  return function(namespace, name, args)
    if namespace == "core" then return args and args.key or "" end
    calls[name] = args
    if name == "launchable" then
      return t.page {
        { package_name = "com.example.a", label = "Alpha", also_in = {} },
        { package_name = "com.example.b", label = "Beta", also_in = {} },
      }
    elseif name == "status" then
      return status
    elseif name == "set_enabled" then
      status.enabled = args.enabled
    end
  end
end

local function status_of(enabled)
  return {
    enabled = enabled,
    applied = false,
    has_work = true,
    shizuku_running = true,
    apps = { "com.example.b" },
  }
end

return {
  ["loads apps and forcedark status and renders valid screen"] = function(t)
    local calls = {}
    t.with_host(answers(t, calls, status_of(true)), function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.loading, false)
      t.eq(st.gate_on, true)
      t.truthy(st.forced["com.example.b"])
      t.eq(host.view(ext).type, "screen")
      host.send(ext, { type = "change", id = "toggle:com.example.a", value = true })
      t.deep_eq(calls.set_forced, { package_name = "com.example.a", forced = true, restart = true })
    end)
  end,

  ["its switch answers with the state it is in afterwards"] = function(t)
    t.with_host(answers(t, {}, status_of(true)), function()
      t.eq(ext.is_active(), true)
      t.eq(ext.switch_apply(false), false)
      t.eq(ext.switch_is_on(), false)
    end)
  end,
}
