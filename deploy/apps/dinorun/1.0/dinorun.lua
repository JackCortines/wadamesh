-- Dino Run for wadamesh (T-Deck)
-- W = jump, S = crouch. Trackball up/down also works; tap to jump.
local app = {}
local W, H, GY, cv, fg, bg
local DX, GRAV, JUMP, DUCK_MS = 24, 460, 300, 600
local LIGHT, DARK = 0xF7F7F7, 0x535353

local state = "ready"              -- "ready", "run" or "dead"
local y, vy, duck_until = 0, 0, 0
local obs, speed, dist, next_at = {}, 140, 0, 0
local last, died_at, hi, mark = 0, 0, 0, 0
local floor, rnd = math.floor, wada.sys.random

-- pixel art: each character is a 2x2 block, stored as horizontal runs
local function art(rows)
  local s = {}
  for r, line in ipairs(rows) do
    for a, b in line:gmatch("()#+()") do
      s[#s+1] = (a-1)*2; s[#s+1] = (r-1)*2; s[#s+1] = (b-a)*2
    end
  end
  return s
end

local function dino(legs)
  local t = {
    "........#######..", "........##.######", "........#########",
    "........#########", "........#####....", "....#.#.########.",
    "#..##########....", "##.##########.#..", "#############....",
    ".###########.....", "..##########.....", "...########......" }
  for _, l in ipairs(legs) do t[#t+1] = l end
  return art(t)
end

local function low(legs)
  local t = {
    "#....#.#.#....#######.", "##..##########.#.#####",
    "######################", ".#####################",
    "..############........", "...###########.####...",
    "....########.........." }
  for _, l in ipairs(legs) do t[#t+1] = l end
  return art(t)
end

local STAND = dino{"....###..##", "....##....#", "....#.....#", "....##....##"}
local RUN1 = dino{"....###..##", "....##....##", "....#", "....##"}
local RUN2 = dino{"....###..##", ".....##...#", "..........#", "..........##"}
local DUCK1 = low{"....##...##", "....#.....##", "....##"}
local DUCK2 = low{".....##..##", ".....#...#", ".........##"}

local SMALL = art{
  "..###..", "..###..", "..###.#", "#.###.#", "#.###.#", "#.###.#",
  "#.#####", "#####..", ".####..", "..###..", "..###..", "..###..", "..###.." }
local BIG = art{
  "...###...", "...###...", "...###...", "...###.##", "##.###.##",
  "##.###.##", "##.###.##", "##.###.##", "##.######", "##.#####.",
  "######...", ".#####...", "...###...", "...###...", "...###...",
  "...###...", "...###..." }
local UP = art{
  "......#", "......##", "......###", "..##..####", ".###..#####",
  "#############", "....##########", ".....######" }
local DOWN = art{
  "", "", "", "..##", ".###", "#############", "....##########",
  ".....######", "......###", "......##" }

local function rect(x, ry, w, h) cv:rect(x, ry, w, h, fg) end

local function sprite(s, x, sy)
  x, sy = floor(x), floor(sy)
  for i = 1, #s, 3 do rect(x + s[i], sy + s[i+1], s[i+2], 2) end
end

local function center(s, ty, size)
  cv:text(floor((W - wada.ui.text_w(s, size)) / 2), ty, s, fg, size)
end

local function ducking()
  return y == 0 and wada.sys.millis() < duck_until
end

local function awake(on)
  if wada.sys.keep_awake then wada.sys.keep_awake(on) end
end

local function draw()
  local now, score = wada.sys.millis(), floor(dist / 10)
  local night = floor(score / 700) % 2 == 1
  fg, bg = night and LIGHT or DARK, night and 0x202124 or LIGHT
  cv:fill(bg)

  for i = 0, 2 do  -- slow clouds
    local x = floor((i * 140 + 60 - dist * 0.2) % (W + 60)) - 40
    local cy = 28 + (i * 17) % 40
    rect(x + 8, cy, 14, 1); rect(x + 4, cy + 4, 6, 1)
    rect(x + 20, cy + 4, 12, 1); rect(x, cy + 9, 36, 1)
  end

  rect(0, GY - 3, W, 1)  -- ground and grit
  for i = 0, 15 do
    rect(floor((i * 43 - dist) % W), GY + 1 + (i * 7) % 11, 1 + i % 4, 1)
  end

  local frame = floor(now / 110) % 2 == 0
  if ducking() then
    sprite(frame and DUCK1 or DUCK2, DX, GY - 20)
  else
    local s = STAND
    if state == "run" and y == 0 then s = frame and RUN1 or RUN2 end
    sprite(s, DX, GY - 32 - y)
  end

  for _, o in ipairs(obs) do
    if o.bird then
      sprite(floor(now / 200) % 2 == 0 and UP or DOWN, o.x, GY - o.base - 16)
    else
      for i = 0, o.n - 1 do
        sprite(o.art, o.x + i * o.step, GY - o.h)
      end
    end
  end

  local text = string.format("HI %05d  %05d", hi, score)
  cv:text(W - wada.ui.text_w(text, 14) - 6, 4, text, fg, 14)
  if state == "ready" then
    center("Press W to play", 50, 14)
  elseif state == "dead" then
    center("G A M E   O V E R", 45, 16)
    center("Press W to retry", 72, 14)
  end
end

local function spawn()
  local o
  if dist > 1000 and rnd(1, 4) == 1 then
    o = { bird = true, w = 28, h = 10, base = rnd(1, 3) == 1 and 6 or 24 }
  else
    local big = rnd(1, 2) == 1
    local n = rnd(1, speed > 180 and 3 or 2)
    local step = big and 20 or 16
    o = { art = big and BIG or SMALL, n = n, step = step, base = 0,
          h = big and 34 or 26, w = (n - 1) * step + (big and 18 or 14) }
  end
  o.x = W + 5
  obs[#obs+1] = o
  next_at = dist + speed * rnd(155, 240) / 100
end

local function die()
  state, died_at = "dead", wada.sys.millis()
  awake(false)
  wada.sys.beep()
  local score = floor(dist / 10)
  if score > hi then
    hi = score
    wada.store.set("hi", tostring(hi))
  end
end

local function jump()
  if state ~= "run" then
    if state == "dead" and wada.sys.millis() - died_at < 500 then return end
    obs, speed, dist, next_at, mark = {}, 140, 0, 0, 0
    y, last, state = 0, wada.sys.millis(), "run"
    awake(true)
  end
  if y == 0 then duck_until, vy, y = 0, JUMP, 1 end
end

local function crouch()
  if state ~= "run" then return end
  duck_until = wada.sys.millis() + DUCK_MS
  if y > 0 then vy = math.min(vy, -300) end
end

function app.on_open(w, h)
  W, H, GY = w, h, h - 30
  cv = wada.ui.canvas(W, H)
  cv:pos(0, 0)
  hi = tonumber(wada.store.get("hi", "0")) or 0
  draw()
  wada.timer.every(33)
end

function app.on_tick()
  if state ~= "run" then return draw() end
  local now = wada.sys.millis()
  local dt = math.min((now - last) / 1000, 0.08)
  last = now
  speed = math.min(speed + 4 * dt, 300)
  dist = dist + speed * dt

  if floor(dist / 1000) > mark then  -- every 100 points
    mark = floor(dist / 1000)
    wada.sys.beep()
  end

  if y > 0 then
    vy = vy - GRAV * dt
    y = y + vy * dt
    if y <= 0 then
      y, vy = 0, 0
      if now < duck_until + 300 then duck_until = now + DUCK_MS end
    end
  end

  if dist >= next_at then spawn() end

  local duck = ducking()
  local left, right = DX + 6, DX + (duck and 40 or 28)
  local bottom, top = y + 2, y + (duck and 19 or 30)
  for i = #obs, 1, -1 do
    local o = obs[i]
    o.x = o.x - speed * dt
    if o.x + 2 < right and o.x + o.w - 2 > left
       and bottom < o.base + o.h and top > o.base then
      die()
    end
    if o.x + o.w < -5 then table.remove(obs, i) end
  end
  draw()
end

function app.on_input(ev)
  local k = ev.type == "key" and ev.key or ev.type == "swipe" and ev.dir
  if k == "w" or k == "W" or k == "up" or ev.type == "down" then jump()
  elseif k == "s" or k == "S" or k == "down" then crouch() end
end

function app.on_close() awake(false) end

return app
