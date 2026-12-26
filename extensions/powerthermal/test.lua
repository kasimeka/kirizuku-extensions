local ext = require("init")

return {
  ["loads thermal telemetry snapshot and renders valid screen"] = function(t)
    t.with_host(function(slice, method)
      if slice == "power.thermal" and method == "read_telemetry" then
        return { status = "ok", telemetry = { sconfig = 0, clusters = {}, sensors = {}, throttle = { kind = "none" } } }
      elseif slice == "core" and method == "shizuku_status" then
        return { running = true, uid = 2000 }
      elseif slice == "core" and (method == "i18n" or method == "i18n_plural") then
        return args and args.key or ""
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
