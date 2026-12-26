local ext = require("init")

local function answers(t, calls, set_mode)
  return function(namespace, name, args)
    if namespace == "core" then
      return args and args.key or ""
    end
    calls[name] = args
    if name == "launchable" then
      return t.page({ { package_name = "com.example.a", label = "Alpha", also_in = { 10 } } })
    elseif name == "status" then
      return {
        supported = true,
        enabled = true,
        has_work = true,
        shizuku_running = true,
        modes = { ["com.example.a"] = "portrait" },
      }
    end
    return set_mode
  end
end

return {
  ["loads apps and rotation modes and renders valid screen"] = function(t)
    t.with_host(answers(t, {}), function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.loading, false)
      t.eq(st.modes["com.example.a"], "portrait")
      t.eq(host.view(ext).type, "screen")
      t.eq(ext.is_active(), true)
    end)
  end,

  ["a mode the device refuses is said and shown as it is"] = function(t)
    local calls = {}
    t.with_host(answers(t, calls, t.fail("failed", "it did not change")), function(host)
      host.mount(ext)
      host.send(ext, { type = "click", id = "app:com.example.a" })
      host.send(ext, { type = "click", id = "mode:landscape" })
      t.deep_eq(calls.set_mode, { package_name = "com.example.a", mode = "landscape" })
      t.eq(host.toasts[1], "it did not change")
      t.eq(host.get_state().modes["com.example.a"], "portrait")
    end)
  end,
}
