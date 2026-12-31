local ext = require("init")

local HOME = { ssid = "HomeNet", security = "wpa2", password = "secret" }

local function answers(t, calls, overrides)
  local values = {
    networks = t.page { HOME },
    status = { enabled = true, connected = "HomeNet" },
    backup_name = "wifi.json.gz",
    export_backup = { count = 1 },
  }
  for name, value in pairs(overrides or {}) do
    values[name] = value
  end
  return function(namespace, name, args)
    if namespace == "core" then
      return name == "shizuku_status" and { running = true, uid = 2000 } or nil
    end
    calls[name] = args
    return values[name]
  end
end

-- Answers the file picker that `kiri[picker]` opens with `uri`, until `t.with_host` puts the real one back.
local function pick(picker, uri)
  kiri[picker] = function()
    return uri
  end
end

return {
  ["loads wifi networks and renders valid screen"] = function(t)
    local calls = {}
    t.with_host(answers(t, calls), function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.loading, false)
      t.eq(st.status, "ok")
      t.eq(#st.networks, 1)
      t.eq(host.view(ext).type, "screen")
      host.send(ext, { type = "click", id = "connect:HomeNet" })
      t.deep_eq(calls.connect, HOME)
      t.eq(host.toasts[1], "Connected to HomeNet")
    end)
  end,

  ["more networks than an element can hold are listed and searched"] = function(t)
    local saved = {}
    for i = 1, 300 do
      saved[i] = { ssid = "Net" .. i, security = "open" }
    end
    t.with_host(answers(t, {}, { networks = t.page(saved) }), function(host)
      host.mount(ext)
      local body = host.view(ext).body
      t.eq(body.total, 300)
      t.eq(body.items[1].child.children[1].headline, "Net1")
      host.send(ext, { type = "change", id = "search", value = "net300" })
      body = host.view(ext).body
      t.eq(body.total, 1)
      t.eq(body.items[1].child.children[1].headline, "Net300")
    end)
  end,

  ["the radio being off is told apart from a network that refuses"] = function(t)
    for code, text in pairs {
      unavailable = "Wi-Fi is off. Turn it on and try again.",
      failed = "Action failed. Check the log for details.",
    } do
      t.with_host(answers(t, {}, { connect = t.fail(code) }), function(host)
        host.mount(ext)
        host.send(ext, { type = "click", id = "connect:HomeNet" })
        t.eq(host.toasts[1], text)
      end)
    end
  end,

  ["an encrypted backup asks for its password and is then read"] = function(t)
    local calls = {}
    t.with_host(answers(t, calls, { import_backup = { state = "needs_password" } }), function(host)
      pick("pick_open_document", "content://picked")
      host.mount(ext)
      host.send(ext, { type = "click", id = "import" })
      t.deep_eq(host.get_state().dialog, { kind = "import_password", uri = "content://picked" })
      host.send(ext, { type = "change", id = "import_pw:confirm", value = "pw" })
      t.deep_eq(calls.import_backup, { uri = "content://picked", password = "pw" })
    end)
  end,

  ["a backup without a password is written without one"] = function(t)
    local calls = {}
    t.with_host(answers(t, calls), function(host)
      pick("pick_create_document", "content://target")
      host.mount(ext)
      host.send(ext, { type = "change", id = "export_pw:confirm", value = "" })
      t.deep_eq(calls.export_backup, { uri = "content://target", compressed = true })
      t.eq(host.toasts[1], "Exported 1 network")
    end)
  end,
}
