local ext = require("init")

local function telemetry(mode)
  return {
    uid = 0,
    can_set_profile = true,
    mode = mode,
    charging = true,
    profile = 10,
    throttle = { kind = "mi_thermald", worst_cap_percent = 70 },
    clusters = {
      {
        label = { kind = "numbered", index = 2 },
        first_core = 0,
        last_core = 3,
        hardware_max_khz = 2000000,
        capped = false,
      },
    },
  }
end

local function answers(calls, overrides)
  return function(namespace, name, args)
    if namespace == "core" then return args and args.key or "" end
    calls[name] = args
    return overrides[name] or telemetry("balanced")
  end
end

-- The part of the page with this id, or nil.
local function find(node, id)
  if type(node) ~= "table" then return nil end
  if node.id == id then return node end
  for _, child in pairs(node) do
    local found = find(child, id)
    if found then return found end
  end
  return nil
end

return {
  ["loads thermal telemetry snapshot and renders valid screen"] = function(t)
    t.with_host(answers({}, {}), function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.read_status, "ok")
      t.eq(st.profile_field, "10")
      t.eq(host.view(ext).type, "screen")
    end)
  end,

  ["under root charging and the cores can be limited"] = function(t)
    local calls = {}
    local overrides = {
      charging = { supported = true, limit_percent = 80 },
      cpu = {
        supported = true,
        clusters = {
          {
            policy = 4,
            first_core = 4,
            last_core = 7,
            governor = "walt",
            governors = { "walt", "performance" },
            max_khz = 2000000,
            frequencies_khz = { 1000000, 2000000 },
          },
        },
      },
    }
    t.with_host(answers(calls, overrides), function(host)
      host.mount(ext)
      local shown = {}
      for _, id in ipairs { "charge_percent", "cpu_max:4", "cpu_governor:4" } do
        shown[id] = (find(host.view(ext), id) or {}).selected
      end
      t.deep_eq(
        shown,
        { charge_percent = "80", ["cpu_max:4"] = "2000000", ["cpu_governor:4"] = "walt" }
      )
      host.send(ext, { type = "change", id = "charge_percent", value = "65" })
      t.deep_eq(calls.set_charge_limit, { percent = 65 })
      host.send(ext, { type = "change", id = "charge_limit", value = false })
      t.deep_eq(calls.set_charge_limit, {})
      host.send(ext, { type = "change", id = "cpu_max:4", value = "1000000" })
      t.deep_eq(calls.set_cpu, { policy = 4, max_khz = 1000000 })
      host.send(ext, { type = "change", id = "cpu_governor:4", value = "performance" })
      t.deep_eq(calls.set_cpu, { policy = 4, governor = "performance" })
      host.send(ext, { type = "click", id = "cpu_reset" })
      t.ne(calls.reset_cpu, nil)
    end)
  end,

  ["a limit that is the phone's own is shown as it is"] = function(t)
    t.with_host(answers({}, { charging = { supported = true, limit_percent = 78 } }), function(host)
      host.mount(ext)
      local limit = assert(find(host.view(ext), "charge_percent"))
      t.eq(limit.selected, "78")
      t.eq(limit.options[1].value, "78")
    end)
  end,

  ["without root there is nothing to limit"] = function(t)
    local seen = telemetry("balanced")
    seen.uid = 2000
    t.with_host(answers({}, { telemetry = seen }), function(host)
      host.mount(ext)
      t.eq(find(host.view(ext), "charge_limit"), nil)
      t.eq(find(host.view(ext), "cpu_reset"), nil)
    end)
  end,

  ["without Shizuku it says what is missing"] = function(t)
    t.with_host(answers({}, { telemetry = t.fail("unavailable") }), function(host)
      host.mount(ext)
      t.eq(host.get_state().read_status, "no_shizuku")
      t.eq(host.view(ext).type, "screen")
    end)
  end,

  ["a mode and a profile say whether the device took them"] = function(t)
    local calls = {}
    local overrides = {
      set_mode = { confirmed = false, telemetry = telemetry("saver") },
      set_profile = { confirmed = true, telemetry = telemetry("saver") },
    }
    t.with_host(answers(calls, overrides), function(host)
      host.mount(ext)
      host.send(ext, { type = "click", id = "mode:performance" })
      t.deep_eq(calls.set_mode, { mode = "performance" })
      t.eq(host.get_state().notice.error, true)
      t.eq(host.get_state().telemetry.mode, "saver")
      host.send(ext, { type = "click", id = "profile_apply" })
      t.deep_eq(calls.set_profile, { profile = 10 })
      t.eq(host.get_state().notice.text, "sconfig written.")
    end)
  end,
}
