local ext = require("init")

return {
  ["initializes shell session and renders valid screen"] = function(t)
    t.with_host(function(slice, method)
      if slice == "shell" and method == "init_session" then
        return {
          uid = 2000,
          running = false,
          shizuku_running = true,
          cwd = "/sdcard",
          cursor = 0,
          lines = {},
        }
      end
      return {}
    end, function(host)
      host.mount(ext)
      t.eq(host.view(ext).type, "screen")
    end)
  end,
}
