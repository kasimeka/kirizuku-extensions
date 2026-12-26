local ext = require("init")
local ops = require("ops")

return {
  ["curated ops table is non-empty and extension opens on per-permission tab"] = function(t)
    t.truthy(#ops > 0)
    t.with_host(function(slice, method)
      if slice == "apps.read" then
        return { { user_id = 0, package_name = "com.example.a", label = "Alpha" } }
      end
      return {}
    end, function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.tab, 0)
      t.eq(host.view(ext).type, "screen")
    end)
  end,
}
