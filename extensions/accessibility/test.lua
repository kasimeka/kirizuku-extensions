local ext = require("init")

local function answers(t, kept, calls)
  return function(namespace, name, args)
    if namespace == "core" then return args and args.key or "" end
    calls[#calls + 1] = { name = name, args = args }
    if name == "kept_on" then
      return kept
    elseif name == "get_any" then
      return t.page {
        {
          id = "com.a/com.a.Svc",
          label = "TalkBack",
          app_label = "Android Accessibility",
          package_name = "com.a",
          enabled = true,
        },
        {
          id = "com.b/com.b.Svc",
          label = "Macro",
          app_label = "Helper",
          package_name = "com.b",
          enabled = false,
        },
      }
    elseif args and args.id == "com.a/com.a.Svc" then
      return t.fail("failed", "Android did not take the change")
    end
  end
end

return {
  ["mounts, filters services, and keeps on a service that is switched on"] = function(t)
    local calls = {}
    local kept = { keeping = true, on_boot = false, services = { "com.a/com.a.Svc" } }
    t.with_host(answers(t, kept, calls), function(host)
      host.mount(ext)
      t.eq(host.get_state().loading, false)
      t.eq(host.get_state().auto_boot, false)
      t.eq(#host.get_state().services, 2)
      t.eq(host.view(ext).type, "screen")

      host.send(ext, { type = "change", id = "svc:com.b/com.b.Svc", value = true })
      t.eq(host.get_state().services[2].enabled, true)
      t.deep_eq(calls[#calls - 2], {
        name = "set_any_enabled",
        args = { id = "com.b/com.b.Svc", enabled = true },
      })
      t.deep_eq(calls[#calls], {
        name = "keep_any_on",
        args = { services = { "com.a/com.a.Svc", "com.b/com.b.Svc" }, on_boot = false },
      })
      t.eq(#host.toasts, 0)

      host.send(ext, { type = "change", id = "search", value = "talk" })
      t.eq(#host.view(ext).body.items, 3)
    end)
  end,

  ["starting on boot changes nothing else about what is kept on"] = function(t)
    local calls = {}
    local kept = { keeping = true, on_boot = false, services = { "com.a/com.a.Svc" } }
    t.with_host(answers(t, kept, calls), function(host)
      host.mount(ext)
      host.send(ext, { type = "change", id = "auto_boot", value = true })
      t.eq(host.get_state().auto_boot, true)
      t.deep_eq(calls[#calls], {
        name = "keep_any_on",
        args = { services = { "com.a/com.a.Svc" }, on_boot = true },
      })
    end)
  end,

  ["what is kept on is not lost when it may not be read"] = function(t)
    local calls = {}
    local kept = { keeping = true, on_boot = false, services = {} }
    t.with_host(answers(t, kept, calls), function(host)
      host.mount(ext)
      host.send(ext, { type = "change", id = "auto_boot", value = true })
      t.deep_eq(calls[#calls], { name = "keep_any_on", args = { on_boot = true } })
    end)
  end,

  ["a service that is switched off is only switched off"] = function(t)
    local calls = {}
    local kept = { keeping = true, on_boot = true, services = { "com.b/com.b.Svc" } }
    t.with_host(answers(t, kept, calls), function(host)
      host.mount(ext)
      host.send(ext, { type = "change", id = "svc:com.b/com.b.Svc", value = false })
      t.deep_eq(calls[#calls], {
        name = "set_any_enabled",
        args = { id = "com.b/com.b.Svc", enabled = false },
      })
    end)
  end,

  ["a service that cannot be switched is shown as it is again"] = function(t)
    local kept = { keeping = true, on_boot = false, services = {} }
    t.with_host(answers(t, kept, {}), function(host)
      host.mount(ext)
      host.send(ext, { type = "change", id = "svc:com.a/com.a.Svc", value = false })
      t.eq(host.toasts[1], "Could not change the service. Check that Shizuku is running.")
      t.eq(host.get_state().services[1].enabled, true)
    end)
  end,

  ["it is at work while it keeps services on"] = function(t)
    local kept = { keeping = true, on_boot = false, services = {} }
    t.with_host(answers(t, kept, {}), function()
      t.eq(ext.is_active(), true)
      kept.keeping = false
      t.eq(ext.is_active(), false)
    end)
  end,
}
