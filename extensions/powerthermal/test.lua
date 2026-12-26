local ext = require("init")

return {
  ["loads thermal telemetry snapshot and renders valid screen"] = function(t)
    t.with_host(function(slice, method)
      if slice == "power.thermal" and method == "read_telemetry" then
        return { status = "ok", telemetry = { sconfig = 0, clusters = {}, sensors = {}, throttle = { kind = "none" } } }
      end
      return true
    end, function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.read_status, "ok")
      t.eq(host.view(ext).type, "screen")
    end)
  end,
}
