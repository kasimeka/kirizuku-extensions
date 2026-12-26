local ext = require("init")

return {
  ["mounts, filters services, and toggles auto_boot and service state"] = function(t)
    local calls = {}
    t.with_host(function(slice, method, args)
      calls[#calls + 1] = { slice = slice, method = method, args = args }
      if slice == "accessibility" and method == "list_services" then
        return {
          keep_alive = true,
          auto_boot = false,
          running = true,
          services = {
            { id = "com.a/.Svc", label = "TalkBack", app_label = "Android Accessibility", enabled = true },
            { id = "com.b/.Svc", label = "Macro", app_label = "Helper", enabled = false },
          },
        }
      elseif slice == "core" and method == "shizuku_status" then
        return { running = true, uid = 2000 }
      elseif slice == "core" and (method == "i18n" or method == "i18n_plural") then
        return args and args.key or ""
      end
      return true
    end, function(host)
      host.mount(ext)
      t.eq(host.get_state().loading, false)
      t.eq(#host.get_state().services, 2)
      t.eq(host.view(ext).type, "screen")

      host.send(ext, { type = "change", id = "auto_boot", value = true })
      t.eq(host.get_state().auto_boot, true)

      host.send(ext, { type = "change", id = "svc:com.b/.Svc", value = true })
      t.eq(host.get_state().services[2].enabled, true)

      host.send(ext, { type = "change", id = "search", value = "talk" })
      t.eq(host.get_state().query, "talk")
      t.eq(host.view(ext).type, "screen")
    end)
    t.truthy(#calls >= 3)
  end,
}
