local ext = require("init")

return {
  ["loads apps and rotation modes and renders valid screen"] = function(t)
    t.with_host(function(slice, method)
      if slice == "apps.read" and method == "list_launchable" then
        return { { package_name = "com.example.a", label = "Alpha" } }
      elseif slice == "rotation" and method == "status" then
        return { supported = true, enabled = true, running = true, modes = { ["com.example.a"] = "portrait" } }
      elseif slice == "core" and method == "shizuku_status" then
        return { running = true, uid = 2000 }
      end
      return true
    end, function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.loading, false)
      t.eq(st.modes["com.example.a"], "portrait")
      t.eq(host.view(ext).type, "screen")
    end)
  end,
}
