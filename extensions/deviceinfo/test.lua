local ext = require("init")
local text = require("text")

local SNAPSHOT = {
  battery = {
    level = 80,
    charging = false,
    status = "discharging",
    health = "good",
    voltage_mv = 4012,
    current_ua = -1500,
  },
  drain = { { component = "scrn", mah = 12.34 } },
  history = {
    { level = 90, temperature_c = 30.5 },
    { level = 80 },
    { level = 80, temperature_c = 33.0 },
  },
  system = {
    model = "Pixel",
    android = "16",
    sdk = 36,
    kernel = "6.1",
    abi = "arm64-v8a",
    cpu_cores = 8,
    uptime_ms = 100000000,
    memory_used_mb = 2048,
    memory_total_mb = 8192,
  },
  thermal = { { name = "gpuss-0", temperature_c = 41.0 } },
  thermal_total = 30,
  cpu = { load = { 1.5, 0.5, 0.1 }, processes = { { name = "system_server", percent = 3.0 } } },
  shizuku = {
    running = true,
    uid = 2000,
    start_method = "adb",
    transport = "tls",
    watchdog = true,
    hiding_held = {},
  },
}

local function shown_text(node, out)
  for _, value in pairs(node) do
    if type(value) == "table" then
      shown_text(value, out)
    elseif type(value) == "string" then
      out[value] = true
    end
  end
  return out
end

return {
  ["the snapshot's numbers are shown as people read them"] = function(t)
    t.with_host(function(namespace, name, args)
      if namespace == "device" and name == "snapshot" then return SNAPSHOT end
      return args and args.key or ""
    end, function(host)
      host.mount(ext)
      local shown = shown_text(host.view(ext), {})
      for _, expected in ipairs {
        "80%",
        "Discharging · Not plugged in",
        "4.012 V",
        "-1.5 mA",
        "Screen",
        "12.3 mAh",
        "90% → 80%",
        "30–33 °C",
        "1 d 3 h 46 m",
        "2.0 GB / 8.0 GB",
        "— free of —",
        "GPUSS-0",
        "1.50 / 0.50 / 0.10",
        "3.0%",
        "Running as uid 2000",
        "Nothing",
      } do
        t.truthy(shown[expected], expected)
      end
    end)
  end,

  ["a snapshot that fails says why"] = function(t)
    t.with_host(function(namespace, _, args)
      return namespace == "device" and t.fail("failed", "no battery service")
        or (args and args.key or "")
    end, function(host)
      host.mount(ext)
      t.eq(host.view(ext).type, "screen")
      t.eq(host.toasts[1], "no battery service")
    end)
  end,

  ["uptime leaves out what is zero in front"] = function(t)
    t.eq(text.uptime(59999), "0 m")
    t.eq(text.uptime(3600000), "1 h 0 m")
    t.eq(text.uptime(86400000), "1 d 0 h 0 m")
  end,
}
