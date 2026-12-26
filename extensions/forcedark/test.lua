local ext = require("init")

return {
  ["loads apps and forcedark status and renders valid screen"] = function(t)
    t.with_host(function(slice, method)
      if slice == "apps.read" and method == "list_launchable" then
        return {
          { package_name = "com.example.a", label = "Alpha" },
          { package_name = "com.example.b", label = "Beta" },
        }
      elseif slice == "forcedark" and method == "status" then
        return { enabled = true, running = true, apps = { "com.example.b" } }
      elseif slice == "core" and method == "shizuku_status" then
        return { running = true, uid = 2000 }
      end
      return true
    end, function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.loading, false)
      t.eq(st.gate_on, true)
      t.truthy(st.forced["com.example.b"])
      t.eq(host.view(ext).type, "screen")
    end)
  end,
}
