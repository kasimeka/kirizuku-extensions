local ext = require("init")

return {
  ["renders status screen and refreshes via host call"] = function(t)
    local prev_call = kiri.call
    local calls = 0
    kiri.call = function(slice, method)
      if slice == "ringer" and method == "status" then
        calls = calls + 1
        return { supported = true, enabled = true, locked = false, current_mode = "NORMAL", held_mode = "NONE", shizuku_running = true }
      end
      return false
    end
    local ok, err = pcall(function()
      local st = ext.init()
      t.eq(st.supported, true)
      t.eq(ext.view(st).type, "screen")
      st = ext.update(st, { type = "click", id = "refresh" })
      t.eq(calls, 2)
    end)
    kiri.call = prev_call
    if not ok then
      error(err, 0)
    end
  end,
}
