---         ><> TETRA ><>
---   github.com/nvillar/tetra/
---           (K1) Exit 
---   (K2) Ratchet (K3) Interval
---           (E1) Pitch
---     (E2) Volume  (E3) Send
--- Adjacent corners start/stop
---    Diagonal corners reset
---  (Arc) Times Send Volume Pitch
---          (Arc key) Loops



--- requires
UI = require("ui")
music = require("musicutil")
tab = require("tabutil")
nb = include("lib/nb/lib/nb")

--- list of shapes for tetras
shapes = {'O', 'I', 'T', 'S', 'Z', 'J', 'L'}

--- patterns for tetras of each shape
--- some shape have multiple orientations
patterns = {
  ["O0"]   = {{1,1}, {1,2}, {2,1}, {2,2}},    -- Square
  ["I0"]   = {{1,1}, {1,2}, {1,3}, {1,4}},    -- Line
  ["I90"]  = {{1,1}, {2,1}, {3,1}, {4,1}},
  ["Z0"]   = {{1,1}, {2,1}, {2,2}, {3,2}},    -- Z
  ["Z90"]  = {{1,1}, {1,2}, {0,2}, {0,3}},
  ["S0"]   = {{1,1}, {2,1}, {2,0}, {3,0}},    -- S
  ["S90"]  = {{1,1}, {1,2}, {2,2}, {2,3}},     
  ["T0"]   = {{1,1}, {2,1}, {3,1}, {2,2}},    -- T
  ["T90"]  = {{1,1}, {1,2}, {1,3}, {0,2}},
  ["T180"] = {{1,1}, {2,1}, {3,1}, {2,0}},  
  ["T270"] = {{1,1}, {1,2}, {1,3}, {2,2}},
  ["L0"]   = {{1,1}, {1,2}, {1,3}, {2,3}},    -- L
  ["L90"]  = {{1,1}, {2,1}, {3,1}, {1,2}},
  ["L180"] = {{1,1}, {2,1}, {2,2}, {2,3}},
  ["L270"] = {{1,1}, {2,1}, {3,1}, {3,0}},
  ["J0"]   = {{1,1}, {1,2}, {1,3}, {0,3}},    -- J
  ["J90"]  = {{1,1}, {2,1}, {3,1}, {3,2}},
  ["J180"] = {{1,1}, {2,1}, {1,2}, {1,3}},
  ["J270"] = {{1,1}, {2,1}, {3,1}, {1,0}},
}

--- list of grid keys
--- each key has the following states, which can be true or false:
--- pressed: true if the key is currently pressed
--- lit: true if the key light is lit
--- unclaimed: true if the key is lit and not part of a tetra
grid_keys = {}
--- list of tetras
tetras = {}
--- list of groups
groups = {}
--- currently focused tetra
focus_tetra = nil
--- list of notes in current scale
scale_notes = {}
--- max volume of a tetra
max_volume = 2.00
--- max interval value
max_interval = 4
--- max ratchet value
max_ratchet = 4
--- length of the notes played by tetras, in beats
note_length = 0.1
--- number of keys that need to be pressed simultaneously
--- on a tetra in order to delete it
delete_keypress = 3
--- number of midi voices for n.b. engine
nb.voice_count = 1
--- state of the sequencer playback
sequencer_playing = true
--- the next fraction of the beat to be played by the sequencer,
--- from 1 to max_ratchet
fractional_beat = 1
--- tetra waiting to be sustained again with new values
revoice_tetra = nil
revoice_clock_id = nil
--- minimum time between sustaining a tetra again, in seconds
--- (each new note of a percussive voice adds to the ones still decaying)
revoice_interval = 0.04
--- ui dials
dials = {}
--- enable screen anti-aliasing
screen.aa(1)
--- connect to the grid
g = grid.connect()
--- connect to the arc, which is optional
a = arc.connect()
--- number of arc encoder deltas needed for one step of each ring
--- (one full turn of an arc encoder is 1024 deltas)
arc_deltas_per_step = {64, 20, 20, 32}
--- deltas accumulated on each ring, until they add up to a step
arc_deltas = {0, 0, 0, 0}
--- state of the arc key
arc_key_hold = false
--- true if an arc ring was turned while the arc key was held
arc_key_turned = false
--- number of steps on the dial of a ring, leaving a notch of
--- (63 - arc_dial_size) leds between the start and the end of the dial
arc_dial_size = 60

-------------------------------------------------------------------------------
--- init() is automatically called by norns
-------------------------------------------------------------------------------

function init() 
  print("--- n.b. init ---")
  nb:init()

   --- sequencer params ---------------------
   params:add_group("sequencer_params", "SEQUENCER", 2)
   params:add{type = "number", id = "max_ratchet", name = "max ratchet",
   min = 1, max = 12, default = max_ratchet,
   action = function() update_seq_params() end}
   params:add{type = "number", id = "max_interval", name = "max interval",
   min = 1, max = 12, default = max_interval,
   action = function() update_seq_params() end}
  
  --- scales params ------------------------
  local scale_names = {}
  for i = 1, #music.SCALES do
    table.insert(scale_names, music.SCALES[i].name)
  end
  
  params:add_group("scale_params", "SCALE", 3)
  -- setting root notes using params
  params:add{type = "number", id = "root_note", name = "root note",
    min = 0, max = 127, default = 36, formatter = function(param) return music.note_num_to_name(param:get(), true) end,
    action = function() build_scale() end} 

  -- setting scale type using params
  params:add{type = "option", id = "scale", name = "scale",
    options = scale_names, default = 1,
    action = function() build_scale() end}
  
  -- setting how many octaves are included from the scale, starting from the root note
  params:add{type = "number", id = "scale_octaves", name = "octaves",
    min = 1, max = 7, default = 5,
    action = function() build_scale() end}

  build_scale()

  --- fx params ----------------------------
  params:add_group("fx_params", "FX", 1)
  --- which fx send of the fx mod is set by the send amount of each tetra
  params:add{type = "option", id = "fx_send", name = "fx send",
    options = {"send a", "send b"}, default = 1}

  --- save params --------------------------
  params:add_separator("state_params", "load + save")
  params:add{type = "option", id = "state_slot", name = "save #", options = {"1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12"}, default = 1,
             action = function() params:set("state_contents", get_slot_contents(params:get("state_slot"))) end}
  params:add{type = "text", id = "state_contents", name = "content", text=get_slot_contents("1"), 
            action = function() params:set("state_contents", get_slot_contents(params:get("state_slot"))) end}
  params:add{type = "trigger", id = "load_state", name = "load",  
             action = function() load_state(params:get("state_slot")) end}
  params:add{type = "trigger", id = "save_state", name = "save",  
             action = function() save_state(params:get("state_slot")) params:set("state_contents", get_slot_contents(params:get("state_slot"))) end}


  --- shapes params --------------------------
  params:add_separator("shape_params", "shapes")
  for i, shape in ipairs(shapes) do
    nb:add_param(shape, shape) 
  end
  
  --- voices params --------------------------
  params:add_separator("voice_params", "voices")
  nb:add_player_params()

  --- default params --------------------------
  --- the params are loaded once init() has finished, because some mods
  --- (e.g. fx mods) only add their params after it, and their saved
  --- values would not be loaded otherwise
  clock.run(function()
    clock.sleep(0)
    params:default()
    restart_fx()
  end)

  --- ui dials --------------------------------
  --- x, y, size, value, min_value, max_value, rounding, start_value, markers, units, title
  dials[1] = UI.Dial.new(10, 6, 22, 0, 0.0, 1.0, 0, 0, {},'','note')
  dials[2] = UI.Dial.new(59, 6, 22, 0, 0.0, 1.0, 0, 0, {},'','volume')
  dials[3] = UI.Dial.new(94, 6, 22, 0, 0.0, 1.0, 0, 0, {},'','send')  

  --- reset the state of the grid, stop all notes,
  --- clear all tetras, reset the grid_keys table
  reset()

  --- start the clocks
  screen_redraw_clock_id = clock.run(screen_redraw_clock)
  grid_redraw_clock_id = clock.run(grid_redraw_clock)
  arc_redraw_clock_id = clock.run(arc_redraw_clock)
  sequencer_clock_id = clock.run(sequencer_clock)

  --- ready!
  print("--- tetra init ---")
end


-------------------------------------------------------------------------------
--- restart_fx() makes sure the effects of fx mods are running in the slots
--- loaded from the params: when a script is reloaded, an fx mod doesn't
--- restart an effect if its slot is the same as before, so each slot is
--- set to none, and then back to its value
-------------------------------------------------------------------------------
function restart_fx()
  for id, index in pairs(params.lookup) do
    if string.match(id, "^fx_.+_slot$") then
      local slot = params:get(id)
      if slot ~= 1 then
        params:set(id, 1)
        params:set(id, slot)
      end
    end
  end
end

-------------------------------------------------------------------------------
--- reset the state of the grid, stop all notes,
--- clear all tetras, reset the grid_keys table
-------------------------------------------------------------------------------
function reset()
  local w, h = g.cols, g.rows
  print("--- tetra reset ---")

  note_stop_all()

  grid_keys = {}
  focus_tetra = nil
  --- init grid_keys table
  for x = 1, w do
    for y = 1, h do
      if not grid_keys[x] then
        grid_keys[x] = {}
      end
      grid_keys[x][y] = {x = x, y = y, pressed = false, lit = false, unclaimed = false}
    end
  end
  tetras = {}
  groups = {}
  grid_dirty = true
  screen_dirty = true
end

-------------------------------------------------------------------------------
--- grid key event handler, called when a grid key is pressed or released
-------------------------------------------------------------------------------
function g.key(x, y, z)

  --- get the dimensions of the grid
  local w, h = g.cols, g.rows

  --- update the pressed state in the grid_keys table
  local pressed = false
  if z == 1 then
    pressed = true
  end 

  grid_keys[x][y].pressed = pressed
  
  --- check for special corner gestures
  --- these are only triggered by the press that completes a pair of corners,
  --- and take priority over any other use of the corner keys
  if pressed and (x == 1 or x == w) and (y == 1 or y == h) then

    --- reset if two diagonally opposite corners are pressed
    if grid_keys[w + 1 - x][h + 1 - y].pressed then
      reset()
      return
    end

    --- start/stop sequencer if two adjacent corners are pressed
    for i, corner in ipairs({grid_keys[w + 1 - x][y], grid_keys[x][h + 1 - y]}) do
      if corner.pressed then

        --- turn off the other corner key if it was lit when it was pressed
        if corner.lit and corner.unclaimed then
          corner.lit = false
          corner.unclaimed = false
        end

        sequencer_playing = not sequencer_playing

        if not sequencer_playing then
          note_stop_all()
        end

        focus_tetra = nil
        grid_dirty = true
        screen_dirty = true

        return
      end
    end
  end

    --- process keys that are pressed and determine if they are lit or unclaimed
  --- turn key off if: it is unclaimed, pressed and lit
  if grid_keys[x][y].lit 
        and grid_keys[x][y].unclaimed 
        and pressed then
    grid_keys[x][y].lit = false
    grid_keys[x][y].unclaimed = false --- unclaimable

  --- turn key on if is off and pressed, but only if 
  --- no tetras are pressed, otherwise be considered a translation,
  --- a condition that is handled further down the code
  elseif not grid_keys[x][y].lit 
      and #get_pressed_tetras() == 0
      and pressed then
    grid_keys[x][y].lit = true
    grid_keys[x][y].unclaimed = true
  end


  --- parse grid, look for new tetras and create them
  --- returns true if any tetras are created
  parse_tetras()
  
  --- check for interaction with tetras (pressing, deleting)
  update_tetras()
  
  --- get a list of tetras that are currently pressed
  local pressed_tetras = get_pressed_tetras()

  --- if only a single tetra is pressed, focus on it
  if pressed  
      and #pressed_tetras == 1
      and focus_tetra ~= pressed_tetras[1] then
    focus_tetra = pressed_tetras[1]
    --- trigger all encoders with no deltas to update the ui dials
    enc(0, 0)
    --- print("focus " .. pressed_tetras[1].pattern)
  end

  --- if a tetra is pressed and a available key is pressed, translate the tetra
  if pressed and #pressed_tetras == 1 and not grid_keys[x][y].lit then
    local tetra = pressed_tetras[1]
    if is_valid_location(tetra, grid_keys[x][y]) then
      translate_tetra(tetra, grid_keys[x][y])
    end
  --- if no tetras are pressed, reset the focus
  elseif pressed and #pressed_tetras == 0 then
    if focus_tetra ~= nil then
      focus_tetra = nil
      screen_dirty = true
    end
  end

  --- start sustaining pressed tetras if they are not already sustaining
  --- stop sustaining tetras that are not pressed
  for i, tetra in ipairs(tetras) do
    if tetra.pressed and not tetra.sustaining then
      note_on(tetra)
    elseif not tetra.pressed and tetra.sustaining then
      note_off(tetra)
    end
  end

  --- print_grid()
  grid_dirty = true
end

-------------------------------------------------------------------------------
--- note_play() plays a tetra with the n.b. engine associated 
--- with the tetra, if any, for the note length, then stops the note
-------------------------------------------------------------------------------
function note_play(tetra)
  local player = params:lookup_param(tetra.shape):get_player()

  if player ~= nil then
    with_send(tetra, player, function()
      --- n.b. expects the length in beats
      player:play_note(tetra.note, tetra.volume, note_length)
    end)
    tetra.playing = true
  end  
end

-------------------------------------------------------------------------------
--- note_on() starts sustaining the note of a tetra while it is pressed,
--- with the n.b. engine associated with the tetra, if any
--- rests (ratchet 0) are not sustained
-------------------------------------------------------------------------------
function note_on(tetra)
  local player = params:lookup_param(tetra.shape):get_player()

  if player ~= nil and tetra.ratchet > 0 then
    with_send(tetra, player, function()
      player:note_on(tetra.note, tetra.volume)
    end)
    tetra.sustaining = true
  end
end

-------------------------------------------------------------------------------
--- note_off() stops the note of a tetra with the n.b. engine associated
--- with the tetra, if any
-------------------------------------------------------------------------------
function note_off(tetra)
  local player = params:lookup_param(tetra.shape):get_player()

  if player ~= nil then
    player:note_off(tetra.note)
  end
  tetra.sustaining = false
end

-------------------------------------------------------------------------------
--- with_send() calls start_note(), which starts the note of a tetra,
--- with the fx send of its voice (send a or send b, chosen by the fx send
--- parameter) set to the send amount of the tetra (0 to 1)
--- only emplaitress and polyperc have fx sends, which they read when each
--- note starts, so the send is set just for the start of the note,
--- then set back to the value of the voice
-------------------------------------------------------------------------------
function with_send(tetra, player, start_note)
  local name = player.name or ""
  local send = params:string("fx_send") == "send b" and "b" or "a"
  local emplait = string.match(name, "^emplait (%d+)$")
  local polyperc = string.match(name, "^polyperc (%d+)$")

  if emplait ~= nil then
    with_param("plaits_send_" .. send .. "_" .. emplait, tetra.send, start_note)
  elseif polyperc ~= nil then
    with_param("polyperc_send_" .. send .. "_" .. polyperc, tetra.send, start_note)
  else
    start_note()
  end
end

-------------------------------------------------------------------------------
--- with_param() calls fn() while the parameter with the given id
--- is set to value, and then sets it back to its previous value
--- if the parameter doesn't exist, fn() is called without changing it
-------------------------------------------------------------------------------
function with_param(id, value, fn)
  if params.lookup[id] == nil then
    fn()
    return
  end

  local previous = params:get(id)
  params:set(id, value, true)
  fn()
  params:set(id, previous, true)
end

-------------------------------------------------------------------------------
--- stop all notes on all players
-------------------------------------------------------------------------------
function note_stop_all()
  --- stop the sustained notes one by one first, rather than relying on
  --- the stop_all() of each voice (the emplaitress stop_all() fails after
  --- its first note, which would leave the other notes playing forever)
  for i, tetra in ipairs(tetras) do
    if tetra.sustaining then
      note_off(tetra)
    end
  end
  for i, voice_id in ipairs(shapes) do
    local player = params:lookup_param(voice_id):get_player()
    if player ~= nil then
      player:stop_all()
    end
  end
  for i, tetra in ipairs(tetras) do
    tetra.playing = false
    tetra.resting = false
    tetra.sustaining = false
  end
end

-------------------------------------------------------------------------------
--- revoice() sustains the note of a pressed tetra again, after its pitch,
--- send or volume has changed
--- when the values change quickly (e.g. turning an arc ring), the note
--- is sustained again at most once every revoice_interval, and once more
--- with the final values
-------------------------------------------------------------------------------
function revoice(tetra)
  revoice_tetra = tetra

  if revoice_clock_id == nil then
    revoice_clock_id = clock.run(function()
      while revoice_tetra ~= nil do
        local next_tetra = revoice_tetra
        revoice_tetra = nil
        --- only if the tetra is still pressed and focused (not deleted)
        if next_tetra.pressed and next_tetra == focus_tetra then
          if next_tetra.sustaining then
            note_off(next_tetra)
          end
          note_on(next_tetra)
        end
        clock.sleep(revoice_interval)
      end
      revoice_clock_id = nil
    end)
  end
end


-------------------------------------------------------------------------------
--- parse_groups() looks for and creates new groups
--- where a group is a set of of tetras that are connected by one or more keys
-------------------------------------------------------------------------------
function parse_groups(moved_tetra)

 local in_group = get_group(moved_tetra)

 --- if tetra was part of a group, delete the group
 --- so that it can be re-calculated
 if in_group ~= nil then
    --- print("deleted group")
    for i, group in ipairs(groups) do
      if group == in_group then
        table.remove(groups, i)
      end
    end
  end

  --- look for groups
  for i, tetra in ipairs(tetras) do
    for j, key in ipairs(tetra.keys) do
      for k, tetra2 in ipairs(tetras) do
        if tetra ~= tetra2 then
          for l, key2 in ipairs(tetra2.keys) do            
            if (math.abs(key.x - key2.x) == 1 and key.y == key2.y) 
                or (math.abs(key.y - key2.y) == 1 and key.x == key2.x) then
              in_group = get_group(tetra) 
              local in_group_2 = get_group(tetra2)
              if in_group == nil and in_group_2 == nil then
                --- print("created group with tetras " .. tetra.pattern .. " and " .. tetra2.pattern)
                local new_group = {}
                new_group.tetras = {tetra, tetra2}
                table.insert(groups, new_group)
              elseif in_group ~= nil and in_group_2 == nil then
                --- print("added tetra " .. tetra2.pattern .. " to existing group")
                table.insert(in_group.tetras, tetra2)
              elseif in_group == nil and in_group_2 ~= nil then
                --- print("added tetra " .. tetra.pattern .. " to existing group")
                table.insert(in_group_2.tetras, tetra)
              elseif in_group ~= nil and in_group_2 ~= nil then
                if in_group ~= in_group_2 then
                  --- print("merged groups")
                  for i, tetra in ipairs(in_group_2.tetras) do
                    table.insert(in_group.tetras, tetra)
                  end
                  for i, group in ipairs(groups) do
                    if group == in_group_2 then
                      table.remove(groups, i)
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
  end

  --- tetras that are no longer in a group are not played by the sequencer,
  --- so they can't still be playing or resting
  for i, tetra in ipairs(tetras) do
    if get_group(tetra) == nil then
      tetra.playing = false
      tetra.resting = false
    end
  end
  -- print_groups()
end


-------------------------------------------------------------------------------
--- get_group() returns the group that a tetra is in
--- if the tetra is not in a group, it returns nil
-------------------------------------------------------------------------------
function get_group(tetra)
  for i, group in ipairs(groups) do
    for j, group_tetra in ipairs(group.tetras) do
      if group_tetra == tetra then
        return group
      end
    end
  end
  return nil
end


-------------------------------------------------------------------------------
--- parse_tetras() is called when a key is pressed
--- it checks if a new tetra has been formed in the grid
--- by grid keys that lit and unclaimed (not already part of a tetra)
--- if a tetra is found, it is added to the list of tetras 
--- and the keys are marked as unclaimed = false (claimed by the tetra)
-------------------------------------------------------------------------------
function parse_tetras()

  local w, h = g.cols, g.rows

  --- check if a tetra is present in the grid
  for pattern_name, pattern in pairs(patterns) do

    for x = 1, w do
      for y = 1, h do
        local grid_key = grid_keys[x][y]
        --- a tetra can only be formed from unclaimed keys
        if grid_key.unclaimed then
          --- check if the pattern matches a set of lit, unclaimed keys
          for i, pattern_key in ipairs(pattern) do
            local pattern_x, pattern_y = pattern_key[1], pattern_key[2]
            local tetra_key_x, tetra_key_y = x - pattern_x + 1, y - pattern_y + 1
            
            --- if the key is not present in the grid, break
            if tetra_key_x < 1 or tetra_key_x > w or tetra_key_y < 1 or tetra_key_y > h then
              break
            end

            local tetra_key = grid_keys[tetra_key_x][tetra_key_y]

            --- if the key is not lit or claimed, break
            if tetra_key == nil or not tetra_key.unclaimed or not tetra_key.lit then
               break
            end
            --- if the last key in the pattern is found, create the tetra
            if i == #pattern then
              --- keep track of the keys that form the tetra
              tetra_keys = {}
              for i, pattern_key in ipairs(pattern) do
                local pattern_x, pattern_y = pattern_key[1], pattern_key[2]
                local tetra_key_x, tetra_key_y = x - pattern_x + 1, y - pattern_y + 1
                table.insert(tetra_keys, {x = tetra_key_x, y = tetra_key_y})
                --- mark the key as claimed
                grid_keys[tetra_key_x][tetra_key_y].unclaimed = false
              end
              --- create a new tetra
              create_tetra(pattern_name, tetra_keys)
              break        
            end
          end
        end
      end
    end
  end
end


-------------------------------------------------------------------------------
--- this defines the default values of the new tetra, and then creates it
--- a tetra is considered 'new' when it is first created, and up until it is 
--- first released. this 'new' state allows the tetra to be created by pressing 
--- multiple buttons simulataneously - a gesture normally reserved for deleting
--- so the tetra would be deleted immediately after it is created in this way
-------------------------------------------------------------------------------
function create_tetra(pattern_name, keys)

  local tetra = {}

  --- default across all tetras
  --- can be ovewritten by each tetra.pattern
  tetra.new = true
  tetra.pressed = false
  tetra.pattern = pattern_name
  tetra.shape = string.sub(tetra.pattern, 1, 1)
  tetra.keys = keys
  tetra.playing = false
  tetra.resting = false
  tetra.sustaining = false
  tetra.note = get_random_note_in_scale()
  tetra.send = 0
  tetra.volume = 1.0
  tetra.ratchet = 1
  tetra.interval = 1
  tetra.rotation = 0

  --- print("created tetra " .. tetra.pattern)

  table.insert(tetras, tetra)
  parse_groups(tetra)
end


-------------------------------------------------------------------------------
--- update_tetras() is called when a key is pressed
--- it checks if a tetra is pressed or deleted
-------------------------------------------------------------------------------
function update_tetras()
  --- use a while loop to iterate over the tetras instead of a for loop
  --- because we may need to delete tetras while iterating
  local i = 1
  while i <= #tetras do
    local tetra = tetras[i]
    local pressed_tetra_keys = 0
    for j, key in ipairs(tetra.keys) do
      --- count the number of keys in the tetra that are pressed
      if grid_keys[key.x][key.y].pressed then
        pressed_tetra_keys = pressed_tetra_keys + 1
      end
    end
    --- if one or more keys are pressed, process the tetra
    if pressed_tetra_keys >= 1 then
      --- if tetra is still new, don't delete it 
      if tetra.pressed and pressed_tetra_keys == delete_keypress and tetra.new == false then
        --- if a tetra was already pressed and another key of the same tetra is pressed, delete it
        for k, key in ipairs(tetra.keys) do
          grid_keys[key.x][key.y].lit = false
          grid_keys[key.x][key.y].unclaimed = false
        end
        --- tetra would have been focused, so reset focus
        focus_tetra = nil

        --- delete the tetra        
        --- print("deleting tetra " .. tetra.pattern)     
        note_off(tetra)   
        table.remove(tetras, i)  
        parse_groups(tetra)
        screen_dirty = true
        break
        
      else
        tetra.pressed = true
        i = i + 1
      end
    else
      --- if none keys belonging to the tetra are pressed
      --- the tetra is not pressed
      tetra.pressed = false
      --- a tetra is considered new until it is released
      --- the first time after it is created
      tetra.new = false
      i = i + 1
    end
  end
  grid_dirty = true  
end

-------------------------------------------------------------------------------
--- is_valid_location() checks if a tetra can be translated to a new location
--- by checking if the new location is within the boundaries of the grid
--- and if the new location is not occupied by another tetra or a lit+unclaimed key
-------------------------------------------------------------------------------
function is_valid_location(tetra, new_key)

  --- get the pressed keys 
  --- calculate the translation offsets
  local dx = new_key.x - get_pressed_tetra_key(tetra).x
  local dy = new_key.y - get_pressed_tetra_key(tetra).y
  for i, key in ipairs(tetra.keys) do
    --- calculate the new location for the key
    local new_x = key.x + dx
    local new_y = key.y + dy


    --- check if the new location is within the boundaries of the grid
    if new_x < 1 or new_x > g.cols or new_y < 1 or new_y > g.rows then
      --- print("out of bounds")
      return false
    end

    self_overlap = false
    --- allow the key to be placed on top of another key in the same tetra
    for j, tetra_key in ipairs(tetra.keys) do
      if tetra_key.x == new_x and tetra_key.y == new_y then
        --- print("self overlap")
        self_overlap = true
      end
    end

    --- check if the new location is not occupied by an lit/unclaimed key or another tetra,
    if (grid_keys[new_x][new_y].lit or grid_keys[new_x][new_y].unclaimed) and not self_overlap then
      --- print ("occupied")
      return false
    end
  
  end
  return true
end


-------------------------------------------------------------------------------
--- translate_tetra() translates a tetra to a new location
-------------------------------------------------------------------------------
function translate_tetra(tetra, new_key)

  -- calculate the translation offsets
  local dx = new_key.x - get_pressed_tetra_key(tetra).x
  local dy = new_key.y - get_pressed_tetra_key(tetra).y

  -- calculate the new locations for each key in the tetra
  local new_locations = {}
  for i, key in ipairs(tetra.keys) do
    local new_x = key.x + dx
    local new_y = key.y + dy
    new_locations[i] = {x = new_x, y = new_y}
  end

  -- update the keys at the old locations
  for i, key in ipairs(tetra.keys) do
    grid_keys[key.x][key.y].lit = false
    grid_keys[key.x][key.y].unclaimed = false
  end

  -- update the keys at the new locations
  for i, key in ipairs(tetra.keys) do
    local new_location = new_locations[i]
    grid_keys[new_location.x][new_location.y].lit = true
    grid_keys[new_location.x][new_location.y].unclaimed = false
    key.x = new_location.x
    key.y = new_location.y
  end
  --- print("translated tetra  " .. tetra.pattern)
  parse_groups(tetra)
end


-------------------------------------------------------------------------------
--- get_pressed_tetras() returns a list of tetras that are currently pressed
-------------------------------------------------------------------------------
function get_pressed_tetras()
  local pressed_tetras = {}
  for i, tetra in ipairs(tetras) do
    if tetra.pressed then
      table.insert(pressed_tetras, tetra)
    end
  end
  return pressed_tetras
end


-------------------------------------------------------------------------------
--- get_pressed_tetra_key() returns the key that is pressed in a tetra
--- if multiple keys are pressed, it returns the first key that is pressed
-------------------------------------------------------------------------------
function get_pressed_tetra_key(tetra)
    if tetra.pressed then
      for j, key in ipairs(tetra.keys) do
        if grid_keys[key.x][key.y].pressed then
          return key
        end
      end
    end
  return nil
end


-------------------------------------------------------------------------------
--- get_tetra_coords() returns the x,y coordinate of the middle of a tetra
-------------------------------------------------------------------------------
function get_tetra_coords(tetra)
  local coord = {x = 0, y = 0}

  for i, key in ipairs(tetra.keys) do
    coord.x = coord.x + key.x
    coord.y = coord.y + key.y
  end
  coord.x = coord.x / #tetra.keys
  coord.y = coord.y / #tetra.keys

  if coord.x < g.cols  / 2 then
    coord.x = math.floor(coord.x)
  else
    coord.x = math.ceil(coord.x)
  end

  if coord.y < g.rows / 2 then
    coord.y = math.floor(coord.y)
  else
    coord.y = math.ceil(coord.y)
  end

  return coord
end


-------------------------------------------------------------------------------
--- build the scale
-------------------------------------------------------------------------------
function build_scale()
  scale_notes = music.generate_scale(params:get("root_note"), params:get("scale"), params:get("scale_octaves")) -- builds scale
  --- print all the notes in the scale
  -- print("--- scale notes ---")
  -- for i, note in ipairs(scale_notes) do
  --   print(music.note_num_to_name(note, true))
  -- end
end

-------------------------------------------------------------------------------
--- given a note, return the the next note in the scale
-------------------------------------------------------------------------------
function get_next_note_in_scale(note)
  note = music.snap_note_to_array(note, scale_notes)
  for i, scale_note in ipairs(scale_notes) do
    if scale_note == note then
      --- if the note is the last note in the scale, return the last note
      if i == #scale_notes then
        return scale_notes[#scale_notes]
      else
        return scale_notes[i + 1]
      end
    end
  end
end
-------------------------------------------------------------------------------
--- given a note, return the the next note in the scale
-------------------------------------------------------------------------------
function get_previous_note_in_scale(note)
  note = music.snap_note_to_array(note, scale_notes)
  for i, scale_note in ipairs(scale_notes) do
    if scale_note == note then
      --- if the note is the first note in the scale, return the first note
      if i == 1 then
        return scale_notes[1]
      else
        return scale_notes[i - 1]
      end
    end
  end
end
-------------------------------------------------------------------------------
--- get a random note from the scale
-------------------------------------------------------------------------------
function get_random_note_in_scale()
  --- get a random note from the middle third section of the scale
  --- to avoid excessively high or low notes
  local start = math.floor(#scale_notes / 3)
  local stop = math.floor(2 * #scale_notes / 4)
  local note = scale_notes[math.random(start, stop)]
  return note
end
-------------------------------------------------------------------------------

-------------------------------------------------------------------------------
--- tetra_plays_at() returns true if a tetra plays on a fraction of the beat
--- (1 to max_ratchet) in a loop of its interval (1 to interval)
--- each loop is divided into max_ratchet steps, and the tetra plays on
--- (ratchet) consecutive steps, starting from the first step of the last
--- loop, moved by its rotation, and wrapping around to the first loop
-------------------------------------------------------------------------------
function tetra_plays_at(tetra, loop, fraction)
  local steps = tetra.interval * max_ratchet
  local first = ((tetra.interval - 1) * max_ratchet + tetra.rotation) % steps
  local step = (loop - 1) * max_ratchet + fraction - 1
  return (step - first) % steps < tetra.ratchet
end

-------------------------------------------------------------------------------
--- tetra_plays_in_loop() returns true if a tetra plays on any fraction
--- of the beat in a loop of its interval
-------------------------------------------------------------------------------
function tetra_plays_in_loop(tetra, loop)
  for fraction = 1, max_ratchet do
    if tetra_plays_at(tetra, loop, fraction) then
      return true
    end
  end
  return false
end

-------------------------------------------------------------------------------
--- go through all tetras and make sure their sequencer parameters 
--- (interval and ratchets) are within bounds
-------------------------------------------------------------------------------
function update_seq_params() 

  --- update max_interval and max_ratchet values
  max_interval = params:get("max_interval")
  max_ratchet = params:get("max_ratchet")

  --- check all tetras and update their values if they are greater than new max
  for i, tetra in ipairs(tetras) do
    if tetra.interval > max_interval then
      tetra.interval = max_interval
    end
    if tetra.ratchet > max_ratchet then
      tetra.ratchet = max_ratchet
    end
  end
  --- trigger all encoders with no deltas to update the ui dials
  enc(0, 0)
end

-------------------------------------------------------------------------------
--- norns controls event handlers
-------------------------------------------------------------------------------
--- enc() is automatically called by norns
--- calling enc() with a e value of 0 will force all dials to update 
-------------------------------------------------------------------------------
function enc(e, d) --------------- enc() is automatically called by norns
  if focus_tetra ~= nil then    
    
    if e == 0 or e == 1 then
        --- stop the sustained note before changing its pitch
        if d ~= 0 and focus_tetra.sustaining then
          note_off(focus_tetra)
        end

        for i = 1, math.abs(d) do
          if d > 0 then
            focus_tetra.note = get_next_note_in_scale(focus_tetra.note)
          else
            focus_tetra.note = get_previous_note_in_scale(focus_tetra.note)
          end
        end

        dials[1]:set_value(math.abs(focus_tetra.note - scale_notes[1]) / (scale_notes[#scale_notes] - scale_notes[1]))
        dials[1].title = music.note_num_to_name(focus_tetra.note, true)
    end 
    
    if e == 0 or e == 2 then      
      focus_tetra.volume = util.clamp(focus_tetra.volume + d * (max_volume / 50), 0, max_volume)
      --- TODO: update the default shape velocity so that new tetras have the same values   \
      --- normalize the value to 0-1 for the dial
      dials[2]:set_value(focus_tetra.volume / max_volume)
    end

    if e == 0 or e == 3 then
      --- fx send amount of the tetra, from 0 to 1
      focus_tetra.send = util.clamp(focus_tetra.send + d / 50, 0, 1)
      dials[3]:set_value(focus_tetra.send)
    end

    --- if focus_tetra is still pressed, preview the new values
    --- (not when only updating the dials, since the press already plays it)
    if focus_tetra.pressed and d ~= 0 then
      revoice(focus_tetra)
    end

    --- update the screen
    screen_dirty = true
  end
end


-------------------------------------------------------------------------------
--- keys 
-------------------------------------------------------------------------------

k2_hold = false
k3_hold = false
k2_reset = false
k3_reset = false

function key(k, z) ------------------ key() is automatically called by norns

  if z == 1 then --- key pressed

    if k == 2 then
      k2_hold = true
    elseif k == 3 then
      k3_hold = true
    end

    --- pressing k2 + k3 resets the ratchet, interval and rotation
    --- of the focused tetra
    if k2_hold and k3_hold then
      if focus_tetra ~= nil then
        focus_tetra.ratchet = 1
        focus_tetra.interval = 1
        focus_tetra.rotation = 0
      end
      k2_reset = true
      k3_reset = true
    end

  else
    if k == 2 then
      k2_hold = false
    elseif k == 3 then
      k3_hold = false
    end

    --- releasing a key after a reset does not change the ratchet or interval
    if k == 2 and k2_reset then
      k2_reset = false
    elseif k == 3 and k3_reset then
      k3_reset = false
    elseif focus_tetra ~= nil then
      if k == 2 then
        --- loops back to 0 (a rest) after the max ratchet
        focus_tetra.ratchet = focus_tetra.ratchet + 1
        if focus_tetra.ratchet > max_ratchet then
          focus_tetra.ratchet = 0
        end
      elseif k == 3 then
        focus_tetra.interval = focus_tetra.interval + 1
        if focus_tetra.interval > max_interval then
          focus_tetra.interval = 1
        end
      end
    end
  end

  screen_dirty = true
end


-------------------------------------------------------------------------------
--- arc controls event handlers
-------------------------------------------------------------------------------
--- arc_steps() adds the deltas of an arc ring to its accumulated deltas
--- and returns the number of whole steps they add up to
-------------------------------------------------------------------------------
function arc_steps(n, d)
  arc_deltas[n] = arc_deltas[n] + d
  local steps = math.floor(math.abs(arc_deltas[n]) / arc_deltas_per_step[n])
  if arc_deltas[n] < 0 then
    steps = -steps
  end
  arc_deltas[n] = arc_deltas[n] - steps * arc_deltas_per_step[n]
  return steps
end

-------------------------------------------------------------------------------
--- a.delta() is automatically called by norns when an arc ring is turned
--- ring 1 adjusts the ratchet (0 is a rest), or rotates the steps the
--- tetra plays on if the arc key is held, and rings 2-4 adjust the 
--- send, volume and pitch, like the norns encoders
-------------------------------------------------------------------------------
function a.delta(n, d)
  if focus_tetra == nil then
    return
  end

  if arc_key_hold then
    arc_key_turned = true
  end

  local steps = arc_steps(n, d)
  if steps == 0 then
    return
  end

  if n == 1 then
    if arc_key_hold then
      local total_steps = focus_tetra.interval * max_ratchet
      focus_tetra.rotation = (focus_tetra.rotation + steps) % total_steps
    else
      focus_tetra.ratchet = util.clamp(focus_tetra.ratchet + steps, 0, max_ratchet)
    end
    screen_dirty = true
  elseif n == 2 then
    enc(3, steps)
  elseif n == 3 then
    enc(2, steps)
  elseif n == 4 then
    enc(1, steps)
  end
end

-------------------------------------------------------------------------------
--- a.key() is automatically called by norns when the arc key is pressed
--- pressing and releasing it increases the interval of the focused tetra, 
--- and loops back to 1 after the max interval, like k3
--- holding it while turning ring 1 rotates the steps instead
-------------------------------------------------------------------------------
function a.key(n, z)
  if z == 1 then
    arc_key_hold = true
    arc_key_turned = false
  else
    arc_key_hold = false
    if not arc_key_turned and focus_tetra ~= nil then
      focus_tetra.interval = focus_tetra.interval + 1
      if focus_tetra.interval > max_interval then
        focus_tetra.interval = 1
      end
      screen_dirty = true
    end
  end
end


-------------------------------------------------------------------------------
--- arc display functions
-------------------------------------------------------------------------------
--- arc_dial_led() returns the led of a ring that shows a value from 0 to 1
--- on a dial that goes clockwise, like the dials on the norns screen,
--- leaving a small notch at the top of the ring between the start (0)
--- and the end (1)
-------------------------------------------------------------------------------
function arc_dial_led(value)
  value = util.clamp(value, 0, 1)
  local start = (64 - arc_dial_size) // 2
  return (start + math.floor(value * arc_dial_size + 0.5)) % 64 + 1
end

-------------------------------------------------------------------------------
--- arc_draw_track() draws a dim track along the dial of a ring
-------------------------------------------------------------------------------
function arc_draw_track(ring)
  for i = 0, arc_dial_size do
    a:led(ring, arc_dial_led(i / arc_dial_size), 1)
  end
end

-------------------------------------------------------------------------------
--- arc_draw_note() shows the pitch of the tetra within the scale,
--- with a mark on the root note of each octave
-------------------------------------------------------------------------------
function arc_draw_note(ring, tetra)
  local low, high = scale_notes[1], scale_notes[#scale_notes]

  arc_draw_track(ring)
  for i, note in ipairs(scale_notes) do
    if (note - low) % 12 == 0 then
      a:led(ring, arc_dial_led((note - low) / (high - low)), 5)
    end
  end

  --- the pitch is a bright led, with a soft glow on either side
  local led = arc_dial_led((tetra.note - low) / (high - low))
  a:led(ring, (led - 2) % 64 + 1, 6)
  a:led(ring, led % 64 + 1, 6)
  a:led(ring, led, 15)
end

-------------------------------------------------------------------------------
--- arc_draw_send() shows the fx send amount of the tetra,
--- as a fill with a bright led at its end
-------------------------------------------------------------------------------
function arc_draw_send(ring, tetra)
  arc_draw_track(ring)
  for i = 0, math.floor(tetra.send * arc_dial_size) do
    a:led(ring, arc_dial_led(i / arc_dial_size), 6)
  end
  a:led(ring, arc_dial_led(tetra.send), 15)
end

-------------------------------------------------------------------------------
--- arc_draw_volume() shows the volume of the tetra, 
--- getting brighter as it gets louder
-------------------------------------------------------------------------------
function arc_draw_volume(ring, tetra)
  local value = tetra.volume / max_volume

  arc_draw_track(ring)
  for i = 0, math.floor(value * arc_dial_size) do
    a:led(ring, arc_dial_led(i / arc_dial_size), 2 + math.floor(i / arc_dial_size * 13))
  end
end

-------------------------------------------------------------------------------
--- arc_draw_iteration() shows the ratchet, interval and rotation of the tetra
--- the ring is divided into a section for each loop of the interval,
--- going clockwise from the top of the ring, and each section has a mark
--- for each step the tetra plays on, out of the max ratchet steps
--- while the sequence is playing, the current loop is lit up,
--- and the marks light up as the tetra plays
--- a rest (ratchet 0) has no marks, and its current loop is not lit up
-------------------------------------------------------------------------------
function arc_draw_iteration(ring, tetra)
  local group = get_group(tetra)
  local section = 64 / tetra.interval

  --- the ratchet and interval only take effect when the tetra is in a group,
  --- so the marks are dimmer if it is not
  local mark_level = 4
  if group ~= nil then
    mark_level = 8
  end

  --- find the current loop, and how many fractions of the beat
  --- have been played if it is the turn of the tetra
  local current_loop = nil
  local played = 0
  if group ~= nil and sequencer_playing and group.tetra_sequence_index ~= nil then
    current_loop = (group.sequence_iteration - 1) % tetra.interval + 1
    if group.tetras[group.tetra_sequence_index] == tetra then
      played = (fractional_beat - 2) % max_ratchet + 1
    end
  end

  for loop = 1, tetra.interval do
    --- positions on the ring go from 0 (the top) to 63, clockwise
    local first = math.floor((loop - 1) * section + 0.5)
    local last = math.floor(loop * section + 0.5) - 1
    --- leave a gap of 3 leds centred on the start of each section,
    --- unless there is only one section
    if tetra.interval > 1 then
      first = first + 2
      last = last - 1
    end

    local level = 1
    if loop == current_loop and tetra.ratchet > 0 then
      level = 3
    end
    for x = first, last do
      a:led(ring, x % 64 + 1, level)
    end

    --- each mark is centred in its share of the section
    for fraction = 1, max_ratchet do
      if tetra_plays_at(tetra, loop, fraction) then
        local x = first + math.floor((fraction - 0.5) * (last - first + 1) / max_ratchet)
        if loop == current_loop and fraction <= played then
          a:led(ring, x % 64 + 1, 15)
        else
          a:led(ring, x % 64 + 1, mark_level)
        end
      end
    end
  end
end

-------------------------------------------------------------------------------
--- arc_redraw() shows the focused tetra on the arc rings,
--- or turns them off if no tetra is focused
--- ring 1 is next to the arc key, which controls the interval
-------------------------------------------------------------------------------
function arc_redraw()
  a:all(0)
  if focus_tetra ~= nil then
    arc_draw_iteration(1, focus_tetra)
    arc_draw_send(2, focus_tetra)
    arc_draw_volume(3, focus_tetra)
    arc_draw_note(4, focus_tetra)
  end
  a:refresh()
end

-------------------------------------------------------------------------------
--- arc_redraw_clock() redraws the arc while a tetra is focused,
--- to show the sequence as it plays, and once more when the focus is lost
-------------------------------------------------------------------------------
function arc_redraw_clock()
  local arc_lit = false
  while true do
    if focus_tetra ~= nil or arc_lit then
      arc_redraw()
      arc_lit = focus_tetra ~= nil
    end
    clock.sleep(1/30)
  end
end


-------------------------------------------------------------------------------
--- grid display functions
-------------------------------------------------------------------------------
function grid_redraw()

  local w, h = g.cols, g.rows
  
  g:all(0)

  --- draw the tetras
  for i, tetra in ipairs(tetras) do
    for j, key in ipairs(tetra.keys) do
      --- print state of the tetra: pressed, playing, resting, focus
      if tetra.pressed then
        tetra.level = 15
      elseif tetra.playing then
           tetra.level = 12
      elseif tetra.resting then
         tetra.level = 2
      elseif tetra == focus_tetra then
        tetra.level = 10 
      else 
        tetra.level = 3
      end
      g:led(key.x, key.y, tetra.level)
    end
  end
  
  --- draw the unclaimed keys and pressed locations
  for x = 1, w do
    for y = 1, h do
      local grid_key = grid_keys[x][y]
      local pressed, lit, unclaimed = grid_key.pressed, grid_key.lit, grid_key.unclaimed
      if lit then
        if unclaimed then
          g:led(x, y, 15)
        end
      else
        g:led(x, y, 0)
      end
    end
  end

  g:refresh()

end
-------------------------------------------------------------------------------
function sequencer_clock()

  while true do
    --- sync to the clock
    clock.sync(1/max_ratchet)    
    if sequencer_playing then
      
      for i, group in ipairs(groups) do

        --- if the group is new, initialize the sequence
        if group.tetra_sequence_index == nil then
          group.tetra_sequence_index = 1
          group.sequence_iteration = 1
        --- advance the sequence if the fractional beat is 1   
        elseif fractional_beat == 1 then         
          --- advance by 1, loop back if at the end of the sequence
          group.tetra_sequence_index = group.tetra_sequence_index + 1
          if group.tetra_sequence_index > #group.tetras then
            group.tetra_sequence_index = 1
      
            --- advance the sequence iteration
            --- it keeps counting up, rather than looping back, so that
            --- a tetra plays every (interval) loops for any interval value
            group.sequence_iteration = group.sequence_iteration + 1
          end
        end

        local tetra = group.tetras[group.tetra_sequence_index]
              
        if not tetra.pressed then
          tetra.playing = false
          tetra.resting = false
        end

        --- check whether the tetra should be played in this fraction of the beat,
        --- and show it as resting in the loops it doesn't play in
        --- (a ratchet of 0 is a rest, which is never played)
        local loop = (group.sequence_iteration - 1) % tetra.interval + 1
        if tetra_plays_at(tetra, loop, fractional_beat) then
          note_play(tetra)
        elseif not tetra_plays_in_loop(tetra, loop) then
          tetra.playing = false
          tetra.resting = true
        end

        if fractional_beat == max_ratchet and not tetra.pressed then
          tetra.playing = false
          tetra.resting = false
        end

        grid_dirty = true
      end

      fractional_beat = fractional_beat + 1
      if fractional_beat > max_ratchet then
        fractional_beat = 1
      end

    end
  end
end

-------------------------------------------------------------------------------
--- grid_redraw_clock() is called whenever grid_dirty == true
-------------------------------------------------------------------------------
function grid_redraw_clock()
  while true do
    if grid_dirty then
      grid_redraw()
      grid_dirty = false
    end
    clock.sleep(1/30)
  end
end

-------------------------------------------------------------------------------
--- screen display functions
-------------------------------------------------------------------------------
function screen_redraw_clock() ----- a clock that draws space
  while true do ------------- "while true do" means "do this forever"
    clock.sleep(1/15) ------- pause for a fifteenth of a second (aka 15fps)
    if screen_dirty then ---- only if something changed
      redraw() -------------- redraw space
      screen_dirty = false -- and everything is clean again
    end
  end
end

-------------------------------------------------------------------------------
--- redraw() is called by screen_redraw_clock()
--- and also automatically by norns when the script comes back into focus
--- after exiting the norns menu, it also prevents it from being called
--- while in the menu
-------------------------------------------------------------------------------
function redraw()
  --- print("redraw")
  screen.clear()
  screen.font_face(1)
  screen.update()

  if focus_tetra ~= nil then        
  
    screen.stroke()
    screen.level(15)
    screen.font_size(8) 
    screen.line_width(1)

    --- draw the dials
    for i = 1,3 do
      dials[i]:redraw()
    end
    
    --- draw the interval and ratchet buttons
    screen.line_width(0.5)
    
    screen.move(8, 54)
    screen.text_center("play")
    screen.stroke()

    screen.circle(26, 52, 6)
    screen.move(26, 54)
    screen.text_center(focus_tetra.ratchet)
    if k2_hold and not k3_hold then
      screen.fill()
    else
      screen.stroke()
    end

    screen.move(60, 54)
    screen.text_center("times every")
    screen.stroke()

    screen.circle(96, 52, 6)
    screen.move(96, 54)
    screen.text_center(focus_tetra.interval)

    if k3_hold and not k2_hold then
      screen.fill()
    else
      screen.stroke()
    end

    screen.move(117, 54)
    screen.text_center("loops")
    screen.stroke()
  
  else
    screen.level(15)
    screen.font_size(19) 
    screen.move(45, 37) 
    screen.text_center("TETRA")
    screen.line_width(2.5)
    screen.move(80, 26)
    screen.line_rel(15, 10)
    screen.line_rel(8, -5)
    screen.line_rel(-8, -5)
    screen.line_rel(-15, 10)
    if not sequencer_playing then
      screen.stroke()
    end
  end
  
  screen.fill() 
  screen.update()
end
-------------------------------------------------------------------------------

-------------------------------------------------------------------------------
--- save_state() and load_state() save and load the state of the script
-------------------------------------------------------------------------------
function save_state(slot)
  local filename = norns.state.data..slot.."_save_tetra.txt"

  local state = {}
  state.tetras = tetras
  state.groups = groups
  state.grid_keys = grid_keys
  state.focus_tetra = focus_tetra
  state.scale_notes = scale_notes
  state.sequencer_playing = sequencer_playing
  state.contents = #tetras .. " tetras, " .. #groups .. " groups"
  tab.save(state, filename)
end
-------------------------------------------------------------------------------
function load_state(slot)
  local filename = norns.state.data..slot.."_save_tetra.txt"
  local file_exists = util.file_exists(filename)

  if not file_exists then
    return
  end

  local state = tab.load(filename)

  if state == nil then
    return
  end

  reset()
  tetras = state.tetras
  groups = state.groups
  grid_keys = state.grid_keys
  focus_tetra = state.focus_tetra
  scale_notes = state.scale_notes
  sequencer_playing = state.sequencer_playing

  for i, tetra in ipairs(tetras) do
    update_loaded_tetra(tetra)
  end

  grid_dirty = true
  screen_dirty = true
end
-------------------------------------------------------------------------------
--- update_loaded_tetra() updates a tetra loaded from a save slot,
--- so that tetras saved by older versions of the script can be played
-------------------------------------------------------------------------------
function update_loaded_tetra(tetra)
  --- tetras used to have a length (and then a modulation) instead of
  --- a send, and a length of 0 was a rest, which is now a ratchet of 0
  if tetra.send == nil then
    tetra.send = 0
  end
  if tetra.rotation == nil then
    tetra.rotation = 0
  end
  tetra.modulation = nil
  if tetra.length_beats ~= nil then
    if tetra.length_beats == 0 then
      tetra.ratchet = 0
    end
    tetra.length_beats = nil
  end

  --- a loaded tetra is not pressed or playing
  tetra.pressed = false
  tetra.playing = false
  tetra.resting = false
  tetra.sustaining = false
end

function get_slot_contents(slot)
  local filename = norns.state.data..slot.."_save_tetra.txt"
  local file_exists = util.file_exists(filename)

  if not file_exists then
    return "empty"
  end
  
  local state = tab.load(filename)

  if state == nil or state.contents == nil then
    return "empty"
  end

  return state.contents
end
-------------------------------------------------------------------------------
--- debug functions
-------------------------------------------------------------------------------
--- print the state of the grid, with a visual representation of the key state
--- 'a' for lit false, 'A' for lit true, 
--- 'p' for pressed false, 'P' for pressed true
--- 'f' for unclaimed false, 'F' for unclaimed true
-------------------------------------------------------------------------------
function print_grid()
  local w, h = g.cols, g.rows
  for y = 1, h do
    local line = ""
    for x = 1, w do
      local key = grid_keys[x][y]
      if key.lit then
          line = line .. "A"
      else
          line = line .. "a"
      end
      if key.pressed then
        line = line .. "P"
      else
        line = line .. "p"
      end
      if key.unclaimed then
        line = line .. "U"
      else
        line = line .. "u"
      end
      line = line .. " "
    end
    print(line)
  end
end
-------------------------------------------------------------------------------
--- print out groups and their tetras
-------------------------------------------------------------------------------
function print_groups()
  print ('--- groups ---')
  for i, group in ipairs(groups) do
    print("group " .. i)
    for j, group_tetra in ipairs(group.tetras) do
      print("  " .. group_tetra.pattern)
    end
  end
  print ('--------------')
end
-------------------------------------------------------------------------------
--- execute r() in the repl to quickly rerun this script
-------------------------------------------------------------------------------
function r() 
  norns.script.load(norns.state.script) 
end
-------------------------------------------------------------------------------


-------------------------------------------------------------------------------
--- cleanup() is automatically called by norns on script exit
-------------------------------------------------------------------------------
function cleanup()
  reset()
  clock.cancel(screen_redraw_clock_id)
  clock.cancel(grid_redraw_clock_id)
  clock.cancel(arc_redraw_clock_id)
  clock.cancel(sequencer_clock_id)
  a:all(0)
  a:refresh()
end

