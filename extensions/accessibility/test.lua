local ext = require("init")

local function answers(t, status, calls)
  return function(namespace, name, args)
    if namespace == "core" then return args and args.key or "" end
    calls[#calls + 1] = { name = name, args = args }
    if name == "status" then
      return status
    elseif name == "services" then
      return t.page {
        {
          id = "com.a/.Svc",
          label = "TalkBack",
          app_label = "Android Accessibility",
          package_name = "com.a",
          enabled = true,
        },
        {
          id = "com.b/.Svc",
          label = "Macro",
          app_label = "Helper",
          package_name = "com.b",
          enabled = false,
        },
      }
    elseif args.id == "com.a/.Svc" then
      return t.fail("failed", "Android kept the service as it was")
    end
  end
end

return {
  ["mounts, filters services, and toggles auto_boot and service state"] = function(t)
    local calls = {}
    local status =
      { keep_alive = true, auto_boot = false, pinned_count = 0, shizuku_running = true }
    t.with_host(answers(t, status, calls), function(host)
      host.mount(ext)
      t.eq(host.get_state().loading, false)
      t.eq(host.get_state().auto_boot, false)
      t.eq(#host.get_state().services, 2)
      t.eq(host.view(ext).type, "screen")

      host.send(ext, { type = "change", id = "auto_boot", value = true })
      t.eq(host.get_state().auto_boot, true)
      t.deep_eq(calls[#calls], { name = "set_auto_boot", args = { enabled = true } })

      host.send(ext, { type = "change", id = "svc:com.b/.Svc", value = true })
      t.eq(host.get_state().services[2].enabled, true)
      t.deep_eq(
        calls[#calls],
        { name = "set_enabled", args = { id = "com.b/.Svc", enabled = true } }
      )
      t.eq(#host.toasts, 0)

      host.send(ext, { type = "change", id = "search", value = "talk" })
      t.eq(#host.view(ext).body.items, 3)
    end)
  end,

  ["a service that cannot be switched is shown as it is again"] = function(t)
    local status =
      { keep_alive = true, auto_boot = false, pinned_count = 0, shizuku_running = true }
    t.with_host(answers(t, status, {}), function(host)
      host.mount(ext)
      host.send(ext, { type = "change", id = "svc:com.a/.Svc", value = false })
      t.eq(host.toasts[1], "Could not change the service. Check that Shizuku is running.")
      t.eq(host.get_state().services[1].enabled, true)
    end)
  end,

  ["it is at work while services are kept alive"] = function(t)
    local status =
      { keep_alive = true, auto_boot = false, pinned_count = 1, shizuku_running = true }
    t.with_host(answers(t, status, {}), function()
      t.eq(ext.is_active(), true)
      status.pinned_count = 0
      t.eq(ext.is_active(), false)
    end)
  end,
}
