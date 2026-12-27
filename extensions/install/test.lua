local ext = require("init")

local PACKAGE = { path = "/data/local/tmp/a.apk", name = "a.apk" }
local DETAILS = {
  title = "Alpha 2.0",
  package_name = "com.example.a",
  version_name = "2.0",
  version_code = 2,
  target_sdk = 36,
  android_name = "16",
  permissions = { "android.permission.INTERNET" },
  installed = { version_name = "1.0", version_code = 1 },
}

local function answers(calls, overrides)
  local values = {
    status = { state = "absent" },
    options = { replace = true, sdk = 36, user = { kind = "one", id = 10 }, location = "auto" },
    users = { { user = { kind = "current" } }, { user = { kind = "one", id = 10 }, name = "Work" } },
    take_inbox = { packages = { PACKAGE }, unread = {} },
    inspect = DETAILS,
    start = { job = 7 },
    job = {
      state = "done",
      results = { { state = "failed", message = "INSTALL_FAILED", name = "a.apk", output = "" } },
    },
  }
  for name, value in pairs(overrides or {}) do
    values[name] = value
  end
  return function(namespace, name, args)
    if namespace == "core" then
      return name == "shizuku_status" and { running = true, uid = 2000 } or (args and args.key or "")
    end
    calls[name] = args
    return values[name]
  end
end

local function holds(node, text)
  if type(node) ~= "table" then
    return node == text
  end
  for _, part in pairs(node) do
    if holds(part, text) then
      return true
    end
  end
  return false
end

-- Which of the screen's cards has `text` in it, as an id or as what it says.
local function position(items, text)
  for i, item in ipairs(items) do
    if holds(item, text) then
      return i
    end
  end
  return nil
end

return {
  ["a package that waits is shown with its details and installed"] = function(t)
    local calls = {}
    t.with_host(answers(calls), function(host)
      host.mount(ext)
      t.eq(host.get_state().inspect.state, "ready")
      t.eq(host.view(ext).type, "screen")
      host.send(ext, { type = "click", id = "install_go" })
      t.deep_eq(calls.start.packages, { PACKAGE })
      t.deep_eq(calls.job, { job = 7 })
      t.eq(host.get_state().running, false)
      t.eq(host.get_state().results[1].message, "INSTALL_FAILED")
      t.eq(host.view(ext).type, "screen")
    end)
  end,

  ["files opened from another app are staged, and those refused are named"] = function(t)
    local calls = {}
    local file = { uri = "content://mail/1", name = "a.apk" }
    t.with_host(
      answers(calls, {
        opened = { action = "view", files = { file }, refused = { "notes.bin" } },
        stage = { packages = { PACKAGE }, unread = {} },
      }),
      function(host)
        host.mount(ext)
        t.deep_eq(calls.stage, { uris = { "content://mail/1" } })
        t.eq(calls.take_inbox, nil)
        t.deep_eq(host.get_state().packages, { PACKAGE })
        t.deep_eq(host.get_state().unread, { "notes.bin" })
      end
    )
  end,

  ["the shown options follow the app's details, and the folded ones follow those"] = function(t)
    t.with_host(answers({}), function(host)
      host.mount(ext)
      local items = host.view(ext).body.items
      local details = position(items, "com.example.a")
      t.eq(position(items, "opt_user"), details + 1)
      t.eq(position(items, "toggle_options"), details + 2)
      t.eq(position(items, "open_from_apps"), nil)
    end)
  end,

  ["the install button stays below what scrolls, and becomes cancel while it runs"] = function(t)
    t.with_host(answers({}), function(host)
      host.mount(ext)
      local view = host.view(ext)
      t.eq(position(view.body.items, "install_go"), nil)
      t.eq(view.bottom_bar.buttons[1].id, "install_go")
      t.eq(view.bottom_bar.buttons[1].enabled, true)
      host.send(ext, { type = "click", id = "install_go" })
      view = host.view(ext)
      t.eq(view.bottom_bar.child.error, true)
      host.get_state().running = true
      t.eq(host.view(ext).bottom_bar.buttons[1].id, "install_cancel")
    end)
  end,

  ["without a package there is nothing to install"] = function(t)
    t.with_host(answers({}, { take_inbox = { packages = {}, unread = {} } }), function(host)
      host.mount(ext)
      t.eq(host.view(ext).bottom_bar.buttons[1].enabled, false)
    end)
  end,

  ["options are saved as the host reads them"] = function(t)
    local calls = {}
    t.with_host(answers(calls), function(host)
      host.mount(ext)
      host.send(ext, { type = "change", id = "opt_dexopt", value = "speed" })
      host.send(ext, { type = "change", id = "opt_user", value = "all" })
      t.eq(calls.save_options.dexopt_filter, "speed")
      t.deep_eq(calls.save_options.user, { kind = "all" })
      host.send(ext, { type = "change", id = "opt_user", value = "10" })
      host.send(ext, { type = "change", id = "opt_dexopt", value = "" })
      t.deep_eq(calls.save_options.user, { kind = "one", id = 10 })
      t.eq(calls.save_options.dexopt_filter, nil)
    end)
  end,

  ["a file that is no package says so"] = function(t)
    t.with_host(answers({}, { inspect = t.fail("unsupported") }), function(host)
      host.mount(ext)
      t.eq(host.get_state().inspect.state, "unreadable")
      t.eq(host.view(ext).type, "screen")
    end)
  end,
}
