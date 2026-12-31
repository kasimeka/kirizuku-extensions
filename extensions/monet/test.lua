local ext = require("init")

local function answers(calls, apply)
  return function(namespace, name, args)
    if namespace == "core" then return args and args.key or "" end
    calls[name] = args
    if name == "theme" then
      return { source = "preset", dark = true, hex = "FF0000", style = "VIBRANT" }
    elseif name == "styles" then
      return {
        {
          style = "VIBRANT",
          label = "Vibrant",
          roles = { primary = 1 },
          palettes = { primary = { ["90"] = 1 } },
        },
      }
    elseif name == "wallpaper_seed" then
      return { hex = "00FF00", argb = 0xFF00FF00, source = "system" }
    end
    return apply
  end
end

return {
  ["loads monet theme state and renders valid screen"] = function(t)
    local calls = {}
    t.with_host(answers(calls), function(host)
      host.mount(ext)
      local st = host.get_state()
      t.eq(st.loading, false)
      t.eq(st.running, true)
      t.eq(st.applied_text, "#FF0000 · VIBRANT")
      t.deep_eq(calls.styles, { hex = "FF0000", dark = true })
      t.eq(host.view(ext).type, "screen")
      host.send(ext, { type = "click", id = "from_wallpaper" })
      t.eq(host.get_state().seed_hex, "00FF00")
    end)
  end,

  ["coming back keeps the color being chosen, and shows what is applied by then"] = function(t)
    local theme = { source = "preset", dark = true, hex = "FF0000", style = "VIBRANT" }
    local calls = {}
    local answer = answers(calls)
    t.with_host(function(namespace, name, args)
      if name == "theme" then return theme end
      return answer(namespace, name, args)
    end, function(host)
      host.mount(ext)
      host.send(ext, { type = "change", id = "hex_field", value = "0000FF" })
      host.send(ext, { type = "change", id = "style", value = "EXPRESSIVE" })
      theme = { source = "preset", dark = false, hex = "00FF00", style = "RAINBOW" }
      host.send(ext, { type = "resume" })
      local st = host.get_state()
      t.eq(st.applied_text, "#00FF00 · RAINBOW")
      t.deep_eq(
        { st.seed_hex, st.hex_field, st.hue, st.style },
        { "0000FF", "0000FF", 240, "EXPRESSIVE" }
      )
      t.deep_eq(calls.styles, { hex = "0000FF", dark = false })
    end)
  end,

  ["the applied theme is taken over for as long as nothing was chosen"] = function(t)
    local theme = { source = "unavailable", dark = false }
    local answer = answers {}
    t.with_host(function(namespace, name, args)
      if name == "theme" then return theme end
      return answer(namespace, name, args)
    end, function(host)
      host.mount(ext)
      theme = { source = "preset", dark = true, hex = "00FF00", style = "RAINBOW" }
      host.send(ext, { type = "resume" })
      t.eq(host.get_state().seed_hex, "00FF00")
      t.eq(host.get_state().style, "RAINBOW")
    end)
  end,

  ["applying tells confirmed, unconfirmed and failed apart"] = function(t)
    for _, case in ipairs {
      {
        answer = { confirmed = true },
        text = "Applied. The system changes its colors in a moment.",
        error = false,
      },
      {
        answer = { confirmed = false },
        text = "Written, but the setting reads back as something else. Another app may have changed it.",
        error = true,
      },
      { answer = t.fail("failed"), text = "The shell couldn’t write the setting.", error = true },
    } do
      local calls = {}
      t.with_host(answers(calls, case.answer), function(host)
        host.mount(ext)
        host.send(ext, { type = "click", id = "apply" })
        t.deep_eq(calls.apply_preset, { hex = "FF0000", style = "VIBRANT" })
        t.deep_eq(host.get_state().notice, { text = case.text, error = case.error })
      end)
    end
  end,
}
