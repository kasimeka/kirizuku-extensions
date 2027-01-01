local ext = require("init")

local SETTINGS = {
  package_name = "com.example.a",
  user_id = 0,
  own_user = true,
  label = "Alpha",
  activity_count = 1,
}
local MAIN = {
  package_name = "com.example.a",
  name = "com.example.a.Main",
  title = "Main",
  short_name = ".Main",
  exported = true,
}

local function answers(t, calls, overrides)
  local values = {
    apps = t.page { SETTINGS },
    list = t.page { MAIN },
    favorites = t.page { { package_name = MAIN.package_name, name = MAIN.name, title = "Main" } },
    flags = { { value = 268435456, label = "New task" } },
    targets = { { label = "Alpha", package_name = "com.example.a" } },
  }
  for name, value in pairs(overrides or {}) do
    values[name] = value
  end
  return function(namespace, name, args)
    if namespace == "core" then return args and args.key or "" end
    calls[name] = args
    return values[name]
  end
end

local function rows_of(screen)
  local ids = {}
  for _, item in ipairs(screen.tabs.items[1].content.items) do
    if item.type == "app_row" then ids[#ids + 1] = item.id end
  end
  return ids
end

return {
  ["a tap on a user's chip shows their apps alone, and a second brings all back"] = function(t)
    local work = {
      package_name = "com.example.a",
      user_id = 10,
      own_user = false,
      user_name = "Work",
      user_state = "running",
      label = "Alpha",
      activity_count = 1,
    }
    t.with_host(answers(t, {}, { apps = t.page { SETTINGS, work } }), function(host)
      host.mount(ext)
      t.deep_eq(rows_of(host.view(ext)), { "app:1", "app:2" })
      host.send(ext, { type = "click", id = "user:10" })
      t.deep_eq(rows_of(host.view(ext)), { "app:2" })
      host.send(ext, { type = "click", id = "user:10" })
      t.deep_eq(rows_of(host.view(ext)), { "app:1", "app:2" })
    end)
  end,

  ["an app's activities open and say why one does not"] = function(t)
    local calls = {}
    t.with_host(answers(t, calls, { launch = t.fail("not_found") }), function(host)
      host.mount(ext)
      t.eq(host.view(ext).type, "screen")
      host.send(ext, { type = "click", id = "app:1" })
      t.eq(#host.get_state().activities, 1)
      t.eq(host.view(ext).type, "screen")
      host.send(ext, { type = "click", id = "act_open:1" })
      t.deep_eq(
        calls.launch,
        { package_name = "com.example.a", name = "com.example.a.Main", user_id = 0 }
      )
      t.eq(host.get_state().error, "This activity is no longer installed.")
    end)
  end,

  ["the builder sends only the fields that are filled in"] = function(t)
    local calls = {}
    t.with_host(answers(t, calls), function(host)
      host.mount(ext)
      host.send(ext, { type = "click", id = "send_intent" })
      t.eq(calls.start, nil)
      t.eq(
        host.get_state().draft.message,
        "Give the intent an action, some data, a package or a component."
      )

      host.send(ext, { type = "change", id = "action", value = "android.intent.action.VIEW" })
      host.send(ext, { type = "click", id = "extra_add" })
      host.send(ext, { type = "click", id = "extra_add" })
      host.send(ext, { type = "change", id = "extra_key:1", value = "name" })
      host.send(ext, { type = "change", id = "extra_val:1", value = "kiri" })
      t.eq(#host.get_state().draft.targets, 1)
      host.send(ext, { type = "click", id = "send_intent" })
      t.deep_eq(calls.start, {
        intent = {
          action = "android.intent.action.VIEW",
          extras = { { key = "name", type = "string", value = "kiri" } },
          flags = {},
        },
      })
      t.eq(host.get_state().draft.message, nil)
    end)
  end,

  ["an intent uri fills the builder in"] = function(t)
    local parsed =
      { action = "a.b.C", flags = { 1 }, extras = { { key = "k", type = "int", value = "2" } } }
    t.with_host(answers(t, {}, { parse_uri = parsed }), function(host)
      host.mount(ext)
      host.send(ext, { type = "click", id = "uri_load" })
      t.eq(host.get_state().draft.action, "a.b.C")
      t.eq(host.get_state().draft.data, "")
      t.eq(#host.get_state().draft.extras, 1)
    end)
  end,
}
