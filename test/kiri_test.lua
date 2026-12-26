-- Minimal hermetic Lua test & assertion library executed inside Kirizuku's NativeLuaVm.
local M = {}

local function fmt(v)
  if type(v) == "string" then
    return string.format("%q", v)
  end
  return tostring(v)
end

local function deep_equal(a, b, seen)
  if a == b then
    return true
  end
  if type(a) ~= "table" or type(b) ~= "table" then
    return false
  end
  seen = seen or {}
  if seen[a] and seen[a][b] then
    return true
  end
  seen[a] = seen[a] or {}
  seen[a][b] = true
  for k, va in pairs(a) do
    if not deep_equal(va, b[k], seen) then
      return false
    end
  end
  for k in pairs(b) do
    if a[k] == nil then
      return false
    end
  end
  return true
end

function M.eq(actual, expected, msg)
  if actual ~= expected then
    error((msg and (msg .. ": ") or "") .. "expected " .. fmt(expected) .. ", got " .. fmt(actual), 2)
  end
end

function M.ne(actual, unexpected, msg)
  if actual == unexpected then
    error((msg and (msg .. ": ") or "") .. "did not expect " .. fmt(unexpected), 2)
  end
end

function M.deep_eq(actual, expected, msg)
  if not deep_equal(actual, expected) then
    error((msg and (msg .. ": ") or "") .. "tables differ", 2)
  end
end

function M.truthy(v, msg)
  if not v then
    error((msg and (msg .. ": ") or "") .. "expected truthy value, got " .. fmt(v), 2)
  end
end

function M.falsy(v, msg)
  if v then
    error((msg and (msg .. ": ") or "") .. "expected falsy value, got " .. fmt(v), 2)
  end
end

function M.throws(fn, needle, msg)
  local ok, err = pcall(fn)
  if ok then
    error((msg and (msg .. ": ") or "") .. "expected error, but call succeeded", 2)
  end
  if needle and not tostring(err):find(needle, 1, true) then
    error((msg and (msg .. ": ") or "") .. "expected error containing " .. fmt(needle) .. ", got " .. fmt(err), 2)
  end
end

function M.has_tag(val, expected_tag, msg)
  local tag = type(val) == "table" and (val._tag or val.tag) or nil
  if tag ~= expected_tag then
    error((msg and (msg .. ": ") or "") .. "expected tag " .. fmt(expected_tag) .. ", got " .. fmt(tag), 2)
  end
end

function M.spy(fn)
  local calls = {}
  local wrapped = function(...)
    calls[#calls + 1] = { ... }
    if fn then
      return fn(...)
    end
    return nil
  end
  return wrapped, calls
end

function M.with_host(handler, fn)
  local prev_await = kiri.await
  local prev_spawn = kiri.spawn
  local prev_commit = kiri.commit
  local prev_state = kiri.state
  local prev_toast = kiri.toast
  local prev_sleep = kiri.sleep_ms
  local prev_open = kiri.open_extension

  local state = nil
  local toasts = {}
  local opened = {}
  local queue = {}
  local flushing = false

  local function flush()
    if flushing then
      return
    end
    flushing = true
    local guard = 0
    while #queue > 0 do
      guard = guard + 1
      if guard > 128 then
        flushing = false
        error("kiri_test: spawn queue exceeded 128 iterations", 2)
      end
      local work = table.remove(queue, 1)
      work()
    end
    flushing = false
  end

  local host = {
    toasts = toasts,
    opened = opened,
    flush = flush,
    get_state = function()
      return state
    end,
    set_state = function(s)
      state = s
    end,
    mount = function(ext)
      state = ext.init()
      flush()
      return state
    end,
    send = function(ext, ev)
      state = ext.update(state, ev)
      flush()
      return state
    end,
    view = function(ext)
      return ext.view(state)
    end,
  }

  kiri.await = function(slice, method, args)
    local contracts = __kiri_contracts
    if contracts and slice ~= nil then
      local methods = contracts[slice]
      if not methods then
        error("unknown capability slice: " .. tostring(slice), 2)
      end
      if not methods[method] then
        error("unknown " .. tostring(slice) .. " method: " .. tostring(method), 2)
      end
    end
    if handler then
      return handler(slice, method, args)
    end
    return nil
  end
  kiri.spawn = function(work)
    queue[#queue + 1] = work
  end
  kiri.commit = function(s)
    state = s
  end
  kiri.state = function()
    return state
  end
  kiri.toast = function(msg)
    toasts[#toasts + 1] = msg
  end
  kiri.sleep_ms = function()
    return false
  end
  kiri.open_extension = function(id)
    opened[#opened + 1] = id
  end

  local ok, err = pcall(function()
    fn(host)
  end)

  kiri.await = prev_await
  kiri.spawn = prev_spawn
  kiri.commit = prev_commit
  kiri.state = prev_state
  kiri.toast = prev_toast
  kiri.sleep_ms = prev_sleep
  kiri.open_extension = prev_open

  if not ok then
    error(err, 0)
  end
end

function M.run(suite)
  local names = {}
  for name, fn in pairs(suite) do
    if type(name) == "string" and type(fn) == "function" then
      names[#names + 1] = name
    end
  end
  table.sort(names)

  local results = {}
  local passed = 0
  local failed = 0
  for _, name in ipairs(names) do
    local ok, err = pcall(function()
      suite[name](M)
    end)
    if ok then
      passed = passed + 1
      results[#results + 1] = { name = name, ok = true }
    else
      failed = failed + 1
      results[#results + 1] = { name = name, ok = false, error = tostring(err) }
    end
  end
  return {
    passed = passed,
    failed = failed,
    results = results,
  }
end

return M
