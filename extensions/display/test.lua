local ext = require("init")

return {
  ["loads current display readings and renders valid screen"] = function(t)
    t.with_host(function(slice, method)
      if slice == "display" and method == "read" then
        return {
          running = true,
          size = "1080x2400",
          density = "440",
          min_hz = "60",
          max_hz = "120",
          modes = { 60, 90, 120 },
        }
      elseif slice == "core" and method == "shizuku_status" then
        return { running = true, uid = 2000 }
      end
      return true
    end, function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.running, true)
      t.eq(st.size, "1080x2400")
      t.eq(st.density, "440")
      t.eq(host.view(ext).type, "screen")
    end)
  end,
}
