local ext = require("init")

return {
  ["loads apps and firewall state and renders valid screen"] = function(t)
    t.with_host(function(slice, method)
      if slice == "apps.read" and method == "list_installed" then
        return { { user_id = 0, package_name = "com.example.a", label = "Alpha" } }
      elseif slice == "firewall" and method == "read_state" then
        return { blocked = {}, mobile_only = {}, mobile_only_supported = true, gate_on = true }
      elseif slice == "pins" and method == "all" then
        return {}
      end
      return {}
    end, function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.loading, false)
      t.eq(st.gate_on, true)
      t.eq(host.view(ext).type, "screen")
    end)
  end,
}
