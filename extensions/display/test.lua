local ext = require("init")

local function answers(calls, status)
  return function(namespace, name, args)
    if namespace == "core" then
      return { running = true, uid = 2000 }
    end
    calls[#calls + 1] = { name = name, args = args }
    return name == "status" and status or nil
  end
end

return {
  ["loads current display readings and renders valid screen"] = function(t)
    local status = {
      size = { width = 1080, height = 2400 },
      density = 440,
      min_refresh_hz = 60.0,
      max_refresh_hz = 120.0,
      refresh_rates = { 60, 90, 120 },
    }
    t.with_host(answers({}, status), function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.running, true)
      t.eq(st.size, "1080x2400")
      t.eq(st.density, "440")
      t.eq(st.min_hz, "60")
      t.eq(host.view(ext).type, "screen")
    end)
  end,

  ["overrides are applied and reset by name"] = function(t)
    local calls = {}
    t.with_host(answers(calls, { refresh_rates = {} }), function(host)
      host.mount(ext)
      host.send(ext, { type = "change", id = "size_field", value = "720x1600" })
      host.send(ext, { type = "click", id = "size_apply" })
      t.deep_eq(calls[2], { name = "set_size", args = { width = 720, height = 1600 } })
      host.send(ext, { type = "click", id = "max_reset" })
      t.deep_eq(calls[4], { name = "reset", args = { override = "max_refresh" } })
      host.send(ext, { type = "change", id = "density_field", value = "99" })
      host.send(ext, { type = "click", id = "density_apply" })
      t.eq(host.toasts[#host.toasts], "Enter a valid value.")
      t.eq(#calls, 5)
    end)
  end,
}
