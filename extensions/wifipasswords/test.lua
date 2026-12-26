local ext = require("init")

return {
  ["loads wifi networks and renders valid screen"] = function(t)
    t.with_host(function(slice, method, args)
      if slice == "wifi" and method == "list_networks" then
        return {
          status = "ok",
          wifi_enabled = true,
          connected = "HomeNet",
          networks = { { ssid = "HomeNet", security = "WPA2", password = "secret" } },
        }
      elseif slice == "core" and (method == "i18n" or method == "i18n_plural") then
        return args and args.key or ""
      end
      return { ok = true }
    end, function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.loading, false)
      t.eq(#st.networks, 1)
      t.eq(host.view(ext).type, "screen")
    end)
  end,
}
