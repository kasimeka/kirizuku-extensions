local ext = require("init")

return {
  ["loads wifi networks and renders valid screen"] = function(t)
    t.with_host(function(slice, method)
      if slice == "wifi" and method == "list_networks" then
        return {
          status = "ok",
          wifi_enabled = true,
          connected = "HomeNet",
          networks = { { ssid = "HomeNet", security = "WPA2", password = "secret" } },
        }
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
