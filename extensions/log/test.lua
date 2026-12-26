local ext = require("init")

return {
  ["mounts logcat viewer and renders valid screen"] = function(t)
    t.with_host(function(slice, method)
      if slice == "logcat" and method == "capture_state" then
        return { running = false, scope_label = "", bytes = 0, lines = {} }
      end
      return {}
    end, function(host)
      host.mount(ext)
      t.eq(host.view(ext).type, "screen")
    end)
  end,
}
