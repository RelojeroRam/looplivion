-- ============================================================
-- main.lua · LOOPLIVION · Port de DIV Games Studio 2 a LÖVE
-- Marco como fondo, juguete procedural, intro sepia estilo Oblivion.
-- ============================================================
local video = require "video"
local fp    = require "fuente_pixel"

-- Gancho opcional: si existe sonido.lua (módulo procedural), se usa.
local tieneSonido, sonido = pcall(require, "sonido")
if not tieneSonido then sonido = nil end

-- ===================== CONSTANTES =====================
local TILE   = 20
local MAPW, MAPH = 100, 10
local MUNDO_W    = MAPW * TILE
local VIEW   = { x = 60, y = 20, w = 200, h = 200 }
local PASO_ANIM, PASO_COOL = 5 / 60, 10 / 60
local PARP_INTERVALO, PARP_DUR = 0.12, 0.96
local INTRO_DUR = 5.0

local T_TIERRA, T_ARB1, T_ARB2 = 100, 101, 102
local T_SUELO   = 103
local T_CIUDAD, T_IGLESIA, T_OBEL, T_POCION = 159, 142, 143, 144
local T_PORTAL, T_FINAL = 31, 199
local T_ENE1, T_ENE2, T_ENE3 = 205, 206, 207
local T_LLAVE_R, T_LLAVE_A, T_LLAVE_B = 33, 34, 35

local V_FOG = 1
local V_TIERRA, V_ARB1, V_ARB2 = 103, 102, 104
local V_CIUDAD, V_CIUDAD2, V_IGLESIA = 110, 111, 120
local V_PORTAL, V_OBEL, V_POCION, V_FINAL = 105, 121, 123, 140
local V_ENE1, V_ENE2, V_ENE3 = 106, 107, 108
local V_LLAVE_R, V_LLAVE_A, V_LLAVE_B = 130, 131, 132

local function clamp(v, a, b)
  if v < a then return a end
  if v > b then return b end
  return v
end

-- ===================== JUGUETE PROCEDURAL =====================
local GEN = {
  ciudad = 90, portal = 80,
  ene1 = 15, ene2 = 15, ene3 = 15,
  capilla = 29, obelisco = 30, pocion = 15,
  arbMed = 33, arbDen = 33,
}
local ROWS = {
  { txt = "PUEBLOS",      key = "ciudad",   max = 120 },
  { txt = "PORTALES",     key = "portal",   max = 120 },
  { txt = "MONSTRUOS 1",  key = "ene1",     max = 60 },
  { txt = "MONSTRUOS 2",  key = "ene2",     max = 60 },
  { txt = "MONSTRUOS 3",  key = "ene3",     max = 60 },
  { txt = "ABADIAS",      key = "capilla",  max = 60 },
  { txt = "OBELISCOS",    key = "obelisco", max = 60 },
  { txt = "POCIONES",     key = "pocion",   max = 60 },
  { txt = "ARB MEDIOS %", key = "arbMed",   max = 100 },
  { txt = "ARB DENSOS %", key = "arbDen",   max = 100 },
}
local ROW_Y0, ROW_H = 26, 18
local sel = 1

local function ajustar(row, d)
  GEN[row.key] = clamp(GEN[row.key] + d, 0, row.max)
end

-- Botón brillante estilo juguete
local function botonBrillante(x, y, w, h, r, g, b)
  love.graphics.setColor(r * 0.55, g * 0.55, b * 0.55)
  love.graphics.rectangle("fill", x, y, w, h)
  love.graphics.setColor(r, g, b)
  love.graphics.rectangle("fill", x, y, w, h - 3)
  love.graphics.setColor(math.min(1, r + 0.3), math.min(1, g + 0.3), math.min(1, b + 0.3))
  love.graphics.rectangle("fill", x + 1, y + 1, w - 2, 2)
end

-- ===================== ESTADO =====================
local estado = "titulo"
local mostrarGanador = false
local mapa, vis = {}, {}
local heroe = { x = 70, y = 90, vit = 99, mirar = 0, frame = 0 }
local puntos, finalportal = 1, 0
local llaves = { false, false, false }
local camX, titleCam, titleT, introCam = 0, 0, 0, 0
local anim = nil
local paso = { dir = nil, t = 0 }
local cool = 0
local clickDir = nil
local parpadeo = nil
local DEBUG = false

local G, SON = {}, {}
local VISIMG, LOGIMG = {}, {}
local FALTAN = {}
local sepia = nil

local BOTONES = {
  { dir = "der",  x = 305, y = 180 },
  { dir = "izq",  x = 278, y = 180 },
  { dir = "arri", x = 291, y = 158 },
  { dir = "abaj", x = 291, y = 200 },
}
local POLI = {
  arri = { 0, -8,  7, 4,  -7, 4 },
  abaj = { 0,  8,  7, -4, -7, -4 },
  izq  = { -8, 0,  4, 7,  4, -7 },
  der  = { 8,  0, -4, 7, -4, -7 },
}

-- ===================== CARGA DE RECURSOS =====================
local function damero()
  local c = love.graphics.newCanvas(TILE, TILE)
  love.graphics.setCanvas(c)
  for y = 0, TILE / 4 - 1 do
    for x = 0, TILE / 4 - 1 do
      if (x + y) % 2 == 0 then
        love.graphics.setColor(1, 0, 1, 1)
      else
        love.graphics.setColor(0, 0, 0, 1)
      end
      love.graphics.rectangle("fill", x * 4, y * 4, 4, 4)
    end
  end
  love.graphics.setCanvas()
  love.graphics.setColor(1, 1, 1, 1)
  return c
end

local function cargar2(candidatos)
  for _, f in ipairs(candidatos) do
    local ok, img = pcall(love.graphics.newImage, f)
    if ok then return img, true end
  end
  return nil, false
end

local function cargar(candidatos)
  local img, ok = cargar2(candidatos)
  if ok then return img end
  local nombre = candidatos[1]
  local ya = false
  for _, f in ipairs(FALTAN) do if f == nombre then ya = true end end
  if not ya then FALTAN[#FALTAN + 1] = nombre end
  return damero()
end

local function cargarSon(f)
  local ok, s = pcall(love.audio.newSource, f, "static")
  if ok then return s end
  return nil
end

local function son(k)
  if sonido and sonido.sfx then
    sonido.sfx(k)
    return
  end
  local s = SON[k]
  if s then s:stop(); s:play() end
end

-- ===================== GENERACIÓN DE MUNDO (borramapa) ====
local function nuevoMapa()
  mapa, vis = {}, {}
  for x = 0, MAPW - 1 do
    mapa[x], vis[x] = {}, {}
    for y = 0, MAPH - 1 do
      local r = love.math.random(0, 99)
      if r < GEN.arbDen then
        mapa[x][y] = T_ARB2
      elseif r < GEN.arbDen + GEN.arbMed then
        mapa[x][y] = T_ARB1
      else
        mapa[x][y] = T_TIERRA
      end
      vis[x][y] = V_FOG
    end
  end
  local function poner(n, id, x0, x1)
    for _ = 1, n do
      mapa[love.math.random(x0, x1)][love.math.random(0, MAPH - 1)] = id
    end
  end
  poner(GEN.ciudad, T_CIUDAD, 0, 99)
  poner(GEN.portal, T_PORTAL, 0, 99)
  poner(GEN.ene1, T_ENE1, 0, 99)
  poner(GEN.capilla, T_IGLESIA, 0, 99)
  poner(GEN.ene2, T_ENE2, 60, 99)
  poner(GEN.ene3, T_ENE3, 35, 60)
  poner(GEN.obelisco, T_OBEL, 10, 90)
  poner(GEN.pocion, T_POCION, 50, 99)
  for i = 0, 2 do
    mapa[love.math.random(0, 99)][love.math.random(0, 9)] = 33 + i
  end
  heroe.x, heroe.y, heroe.vit, heroe.mirar, heroe.frame = 70, 90, 99, 0, 0
  mapa[math.floor(heroe.x / TILE)][math.floor(heroe.y / TILE)] = T_CIUDAD
  mapa[99][5] = T_FINAL
  puntos, finalportal = 1, 0
  llaves = { false, false, false }
  camX = clamp(heroe.x - 100, 0, MUNDO_W - VIEW.w)
  anim, paso.dir, cool, parpadeo = nil, nil, 0, nil
end

-- ===================== UTILIDADES =====================
local function buscarTile(cond)
  while true do
    local x = love.math.random(0, MAPW - 1)
    local y = love.math.random(0, MAPH - 1)
    if cond(x, y) then return x, y end
  end
end

local function spin(dur, cb)
  anim = { t = 0, dur = dur, cb = cb, spin = true }
end

local function actualizarCam()
  camX = clamp(heroe.x - 100, 0, MUNDO_W - VIEW.w)
end

local function irATitulo()
  estado = "titulo"
  if sonido and sonido.musica then sonido.musica("titulo") end
end

-- ===================== IMPRESIONENPANTALLA =====================
local function impresion()
  local tx = math.floor(heroe.x / TILE)
  local ty = math.floor(heroe.y / TILE)
  local t  = mapa[tx][ty]
  local function niebla() return vis[tx][ty] == V_FOG end
  local function ver(id) vis[tx][ty] = id end

  if t == T_TIERRA then
    if niebla() then ver(V_TIERRA) end
    heroe.vit = heroe.vit - 6
    son("paso")
  elseif t == T_ARB1 then
    if niebla() then ver(V_ARB1) end
    heroe.vit = heroe.vit - 8
    son("paso")
  elseif t == T_ARB2 then
    if niebla() then ver(V_ARB2) end
    heroe.vit = heroe.vit - 12
    son("paso")
  elseif t == T_CIUDAD then
    son("ciudad")
    if heroe.vit < 125 then heroe.vit = 125 end
    if niebla() then
      if love.math.random() < 0.5 then ver(V_CIUDAD) else ver(V_CIUDAD2) end
    end
  elseif t == T_IGLESIA then
    son("ciudad")
    heroe.vit = 150
    if niebla() then ver(V_IGLESIA) end
  elseif t == T_ENE1 then
    ver(V_ENE1)
    heroe.vit = heroe.vit - heroe.vit / 2
    son("enemigo")
  elseif t == T_ENE2 then
    ver(V_ENE2)
    heroe.vit = heroe.vit - heroe.vit / 2 - 10
    son("enemigo")
  elseif t == T_ENE3 then
    ver(V_ENE3)
    heroe.vit = heroe.vit - heroe.vit / 2 - 20
    son("enemigo")
  elseif t == T_FINAL then
    ver(V_FINAL)
    son("llave")
    spin(0.42, function()
      if finalportal >= 3 then
        mostrarGanador = true
        irATitulo()
      end
    end)
  elseif t == T_PORTAL then
    ver(V_PORTAL)
    spin(0.42, function()
      local nx, ny = buscarTile(function(x, y) return mapa[x][y] == T_PORTAL end)
      son("portal")
      heroe.x, heroe.y = nx * TILE + 10, ny * TILE + 10
      heroe.vit = heroe.vit - 7
      actualizarCam()
      spin(0.42, function()
        local x2 = math.floor(heroe.x / TILE)
        local y2 = math.floor(heroe.y / TILE)
        if vis[x2][y2] == V_FOG then puntos = puntos + 1 end
        vis[x2][y2] = V_PORTAL
      end)
    end)
  elseif t == T_OBEL then
    ver(V_OBEL)
    spin(0.42, function()
      local nx, ny = buscarTile(function(x, y)
        return mapa[x][y] == T_CIUDAD and vis[x][y] ~= V_FOG
      end)
      son("portal")
      heroe.x, heroe.y = nx * TILE + 10, ny * TILE + 10
      heroe.vit = 190
      actualizarCam()
    end)
  elseif t == T_POCION then
    mapa[tx][ty] = T_SUELO
    son("llave")
    heroe.vit = 290
    vis[tx][ty] = V_POCION
    parpadeo = { x = tx, y = ty, t = 0, dur = PARP_DUR }
  elseif t == T_LLAVE_R or t == T_LLAVE_A or t == T_LLAVE_B then
    local i = t - 32
    ver(V_LLAVE_R + i - 1)
    mapa[tx][ty] = T_SUELO
    son("llave")
    finalportal = finalportal + 1
    llaves[i] = true
  end
  if love.math.random(0, 50) == 0 then puntos = puntos - 1 end
end

-- ===================== PASOS (flechas / ratón / táctil) ====
local function ejecutarPaso(d)
  local mov = false
  if d == "der" and heroe.x < MUNDO_W - 10 then
    heroe.x = heroe.x + TILE; heroe.mirar = 0; mov = true
  elseif d == "izq" and heroe.x > 10 then
    heroe.x = heroe.x - TILE; heroe.mirar = 1; mov = true
  elseif d == "arri" and heroe.y > 10 then
    heroe.y = heroe.y - TILE; mov = true
  elseif d == "abaj" and heroe.y < MAPH * TILE - 10 then
    heroe.y = heroe.y + TILE; mov = true
  end
  if mov then
    local tx = math.floor(heroe.x / TILE)
    local ty = math.floor(heroe.y / TILE)
    if vis[tx][ty] == V_FOG then puntos = puntos + 1 end
    heroe.frame = 1 - heroe.frame
    impresion()
    actualizarCam()
  end
end

local function puntoInterno(px, py)
  return (px - video.offset_x) / video.scale, (py - video.offset_y) / video.scale
end

local function botonEn(mx, my)
  for _, b in ipairs(BOTONES) do
    if math.abs(mx - b.x) <= 10 and math.abs(my - b.y) <= 10 then
      return b.dir
    end
  end
  return nil
end

local function dirInput()
  if love.keyboard.isDown("right") then return "der" end
  if love.keyboard.isDown("left")  then return "izq" end
  if love.keyboard.isDown("up")    then return "arri" end
  if love.keyboard.isDown("down")  then return "abaj" end
  if love.mouse.isDown(1) then
    local mx, my = puntoInterno(love.mouse.getPosition())
    local d = botonEn(mx, my)
    if d then return d end
  end
  if clickDir and clickDir.t > 0 then
    local d = clickDir.dir
    clickDir = nil
    return d
  end
  return nil
end

local function empezar()
  nuevoMapa()
  estado = "intro"
  introCam = 0
  mostrarGanador = false
  if sonido and sonido.musica then sonido.musica("juego") end
end

-- ===================== LÖVE: CARGA =====================
function love.load()
  video.load()
  G.tierra  = cargar({ "tierra.png" })
  G.arb1    = cargar({ "arbolesBajos.png" })
  G.arb2    = cargar({ "arbolesDensos.png" })
  G.ciudad  = cargar({ "ciudad.png" })
  G.ciudad2 = cargar({ "TRES.png", "tres.png" })
  G.ene1    = cargar({ "enemigo1.png" })
  G.ene2    = cargar({ "enemigo2.png" })
  G.ene3    = cargar({ "enemigo3.png" })
  G.fog     = cargar({ "fog.png" })
  G.heroe   = cargar({ "heroe.png" })
  G.heroe2  = cargar({ "UNO.png", "uno.png" })
  G.portal  = cargar({ "portal.png" })
  G.lroja   = cargar({ "Lroja.png", "Iroja.png" })
  G.lazul   = cargar({ "Lazul.png", "Iazul.png" })
  G.lblanca = cargar({ "Lblanca.png", "Iblanca.png" })
  G.capilla     = cargar({ "capilla.png", "iglesia.png" })
  G.obelisco    = cargar({ "obelisco.png" })
  G.pocionVacia = cargar({ "pocion_vacia.png", "pocionVacia.png" })
  G.portalf     = cargar({ "portalf.png" })
  G.marco = cargar2({ "marco.png", "hud.png", "frame.png" })

  SON.paso    = cargarSon("paso.wav")
  SON.portal  = cargarSon("salto2.wav")
  SON.enemigo = cargarSon("escaraba.wav")
  SON.ciudad  = cargarSon("gota.wav")
  SON.llave   = cargarSon("pocion2.wav")

  local okS, sh = pcall(love.graphics.newShader, [[
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 pc) {
      vec4 c = Texel(tex, tc) * color;
      float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
      return vec4(g * vec3(1.00, 0.86, 0.62), c.a);
    }
  ]])
  if okS then sepia = sh end

  VISIMG[V_FOG]     = { img = G.fog }
  VISIMG[V_TIERRA]  = { img = G.tierra }
  VISIMG[V_ARB1]    = { img = G.arb1 }
  VISIMG[V_ARB2]    = { img = G.arb2 }
  VISIMG[V_CIUDAD]  = { img = G.ciudad }
  VISIMG[V_CIUDAD2] = { img = G.ciudad2 }
  VISIMG[V_IGLESIA] = { img = G.capilla }
  VISIMG[V_PORTAL]  = { img = G.portal }
  VISIMG[V_OBEL]    = { img = G.obelisco }
  VISIMG[V_POCION]  = { img = G.pocionVacia, base = G.tierra }
  VISIMG[V_ENE1]    = { img = G.ene1 }
  VISIMG[V_ENE2]    = { img = G.ene2 }
  VISIMG[V_ENE3]    = { img = G.ene3 }
  VISIMG[V_LLAVE_R] = { img = G.lroja }
  VISIMG[V_LLAVE_A] = { img = G.lazul }
  VISIMG[V_LLAVE_B] = { img = G.lblanca }
  VISIMG[V_FINAL]   = { img = G.portalf }

  LOGIMG[T_TIERRA]  = { img = G.tierra }
  LOGIMG[T_SUELO]   = { img = G.tierra }
  LOGIMG[T_ARB1]    = { img = G.arb1 }
  LOGIMG[T_ARB2]    = { img = G.arb2 }
  LOGIMG[T_CIUDAD]  = { img = G.ciudad }
  LOGIMG[T_IGLESIA] = { img = G.capilla }
  LOGIMG[T_PORTAL]  = { img = G.portal }
  LOGIMG[T_OBEL]    = { img = G.obelisco }
  LOGIMG[T_POCION]  = { img = G.pocionVacia, base = G.tierra }
  LOGIMG[T_ENE1]    = { img = G.ene1 }
  LOGIMG[T_ENE2]    = { img = G.ene2 }
  LOGIMG[T_ENE3]    = { img = G.ene3 }
  LOGIMG[T_LLAVE_R] = { img = G.lroja }
  LOGIMG[T_LLAVE_A] = { img = G.lazul }
  LOGIMG[T_LLAVE_B] = { img = G.lblanca }
  LOGIMG[T_FINAL]   = { img = G.portalf }

  nuevoMapa()
  if sonido and sonido.musica then sonido.musica("titulo") end
end

-- ===================== LÖVE: UPDATE =====================
function love.update(dt)
  video.update()
  titleT = titleT + dt
  if clickDir then clickDir.t = clickDir.t - dt end

  if parpadeo then
    parpadeo.t = parpadeo.t + dt
    if parpadeo.t >= parpadeo.dur then
      vis[parpadeo.x][parpadeo.y] = V_TIERRA
      parpadeo = nil
    else
      local fase = math.floor(parpadeo.t / PARP_INTERVALO) % 2
      if fase == 0 then
        vis[parpadeo.x][parpadeo.y] = V_POCION
      else
        vis[parpadeo.x][parpadeo.y] = V_TIERRA
      end
    end
  end

  if estado == "titulo" then
    titleCam = (titleCam + 30 * dt) % (MUNDO_W - VIEW.w)
    return
  end

  if estado == "intro" then
    introCam = introCam + (MUNDO_W - VIEW.w) / INTRO_DUR * dt
    if introCam >= MUNDO_W - VIEW.w then
      introCam = MUNDO_W - VIEW.w
      estado = "jugando"
    end
    return
  end

  if estado == "juguete" then
    return
  end

  if anim then
    anim.t = anim.t + dt
    if anim.t >= anim.dur then
      local cb = anim.cb
      anim = nil
      if cb then cb() end
    end
    return
  end

  if heroe.vit <= 0 then
    son("portal")
    spin(0.7, function()
      irATitulo()
    end)
    return
  end

  if paso.dir then
    paso.t = paso.t + dt
    if paso.t >= PASO_ANIM then
      ejecutarPaso(paso.dir)
      paso.dir = nil
      cool = PASO_COOL
    end
  elseif cool > 0 then
    cool = cool - dt
  else
    local d = dirInput()
    if d then
      paso.dir, paso.t = d, 0
    end
  end
end

-- ===================== LÖVE: ENTRADA =====================
function love.keypressed(k)
  if k == "escape" then love.event.quit() end
  if k == "f1" then DEBUG = not DEBUG end

  if estado == "titulo" then
    if k == "space" then empezar() end
    if k == "t" then estado = "juguete" end
  elseif estado == "juguete" then
    if k == "up" then
      sel = sel - 1
      if sel < 1 then sel = #ROWS end
    elseif k == "down" then
      sel = sel + 1
      if sel > #ROWS then sel = 1 end
    elseif k == "left" then
      ajustar(ROWS[sel], -1)
    elseif k == "right" then
      ajustar(ROWS[sel], 1)
    elseif k == "space" or k == "return" then
      empezar()
    elseif k == "q" then
      estado = "titulo"
    end
  elseif estado == "intro" then
    estado = "jugando"
  elseif estado == "jugando" then
    if k == "q" then irATitulo() end
  end
end

local function pulsar(px, py)
  local mx, my = puntoInterno(px, py)
  if estado == "titulo" then
    empezar()
    return
  end
  if estado == "intro" then
    estado = "jugando"
    return
  end
  if estado == "juguete" then
    for i, row in ipairs(ROWS) do
      local y = ROW_Y0 + (i - 1) * ROW_H
      if my >= y + 2 and my <= y + 14 then
        if mx >= 64 and mx <= 76 then
          sel = i
          ajustar(row, -1)
          return
        end
        if mx >= 196 and mx <= 208 then
          sel = i
          ajustar(row, 1)
          return
        end
        if mx >= 6 and mx <= 226 then
          sel = i
          return
        end
      end
    end
    return
  end
  local d = botonEn(mx, my)
  if d then clickDir = { dir = d, t = 0.25 } end
end

function love.mousepressed(x, y, b)
  if b == 1 then pulsar(x, y) end
end

function love.touchpressed(_, x, y)
  pulsar(x, y)
end

function love.resize(w, h)
  video.resize(w, h)
end

-- ===================== DIBUJO =====================
local function dibujarMundo(cam, logica)
  love.graphics.setScissor(VIEW.x, VIEW.y, VIEW.w, VIEW.h)
  love.graphics.push()
  love.graphics.translate(VIEW.x - cam, VIEW.y)
  local x0 = math.floor(cam / TILE)
  local x1 = math.ceil((cam + VIEW.w) / TILE)
  for cx = x0, x1 do
    if cx >= 0 and cx < MAPW then
      for cy = 0, MAPH - 1 do
        local e
        if logica then e = LOGIMG[mapa[cx][cy]] else e = VISIMG[vis[cx][cy]] end
        if e then
          love.graphics.setColor(1, 1, 1)
          if e.base then
            love.graphics.draw(e.base, cx * TILE, cy * TILE)
          end
          love.graphics.draw(e.img, cx * TILE, cy * TILE)
        end
      end
    end
  end
  if not logica then
    local img
    if heroe.frame == 0 then img = G.heroe else img = G.heroe2 end
    local ang = 0
    if anim and anim.spin then ang = (anim.t / anim.dur) * math.pi * 2 end
    local sx = 1
    if heroe.mirar == 1 then sx = -1 end
    love.graphics.setColor(1, 1, 1)
    love.graphics.draw(img, heroe.x, heroe.y, ang, sx, 1, 10, 10)
  end
  love.graphics.pop()
  love.graphics.setScissor()
  love.graphics.setColor(1, 1, 1)
end

local function dibujarFondoHUD()
  love.graphics.setColor(0.08, 0.08, 0.14)
  love.graphics.rectangle("fill", 0, 0, 320, 20)
  love.graphics.rectangle("fill", 0, 220, 320, 20)
  if G.marco then
    love.graphics.setColor(1, 1, 1)
    love.graphics.draw(G.marco, 0, VIEW.y)
  else
    love.graphics.setColor(0.08, 0.08, 0.14)
    love.graphics.rectangle("fill", 0, 20, 60, 200)
    love.graphics.rectangle("fill", 260, 20, 60, 200)
  end
end

local function dibujarPad()
  for _, b in ipairs(BOTONES) do
    local s = 1
    if paso.dir == b.dir then
      s = math.max(0.1, 1 - paso.t / PASO_ANIM)
      love.graphics.setColor(1, 1, 0.4)
    else
      love.graphics.setColor(0.85, 0.85, 0.9)
    end
    love.graphics.push()
    love.graphics.translate(b.x, b.y)
    love.graphics.scale(s)
    local p = POLI[b.dir]
    love.graphics.polygon("fill", p[1], p[2], p[3], p[4], p[5], p[6])
    love.graphics.pop()
  end
  love.graphics.setColor(1, 1, 1)
end

local function dibujarFaltan()
  if #FALTAN > 0 then
    fp.print("FALTAN: " .. table.concat(FALTAN, ", "), 4, 234, 1, 1, 0.5, 0.5)
  end
end

local function dibujarJuguete()
  love.graphics.setColor(0.08, 0.08, 0.14)
  love.graphics.rectangle("fill", 0, 0, 320, 240)
  fp.centrado("JUGUETE PROCEDURAL", 160, 7, 1, 1, 1, 0.4)
  for i, row in ipairs(ROWS) do
    local y = ROW_Y0 + (i - 1) * ROW_H
    local act = (i == sel)
    if act then
      fp.print(row.txt, 6, y + 4, 1, 1, 1, 0.4)
    else
      fp.print(row.txt, 6, y + 4, 1, 0.6, 0.6, 0.6)
    end
    botonBrillante(64, y + 2, 12, 12, 0.75, 0.3, 0.3)
    love.graphics.setColor(0.15, 0.05, 0.05)
    love.graphics.rectangle("fill", 67, y + 7, 6, 2)
    love.graphics.setColor(0.35, 0.35, 0.35)
    love.graphics.rectangle("line", 82, y + 5, 110, 8)
    local w = math.floor(108 * GEN[row.key] / row.max)
    love.graphics.setColor(0.4, 0.9, 0.4)
    love.graphics.rectangle("fill", 83, y + 6, w, 6)
    botonBrillante(196, y + 2, 12, 12, 0.3, 0.75, 0.3)
    love.graphics.setColor(0.05, 0.15, 0.05)
    love.graphics.rectangle("fill", 199, y + 7, 6, 2)
    love.graphics.rectangle("fill", 201, y + 5, 2, 6)
    fp.print(tostring(GEN[row.key]), 214, y + 4, 1, 1, 1, 1)
  end
  fp.print("FLECHAS: ELEGIR/VARIAR  ESPACIO: JUGAR  Q: VOLVER", 4, 228, 1, 0.6, 0.6, 0.6)
  dibujarFaltan()
end

function love.draw()
  video.beginFrame()

  if estado == "titulo" then
    dibujarMundo(titleCam, true)
    love.graphics.setColor(0, 0, 0, 0.65)
    love.graphics.rectangle("fill", VIEW.x, VIEW.y, VIEW.w, VIEW.h)
    if mostrarGanador then
      fp.centrado("GANADOR!", 160, 70, 3, 1, 1, 0.2)
      fp.centrado("PTS " .. puntos, 160, 110, 2, 1, 1, 1)
    else
      local px = 3
      if math.sin(titleT * 2) > 0.6 then px = 4 end
      fp.centrado("LOOPLIVION", 160, 90 - px * 3, px, 0.6, 1, 0.6)
    end
    if titleT % 1 < 0.65 then
      fp.centrado("PULSA ESPACIO O TOCA", 160, 150, 1, 1, 1, 1)
    end
    fp.centrado("T: JUGUETE PROCEDURAL", 160, 165, 1, 0.7, 0.7, 0.5)
    fp.centrado("PORT DE DIV2 A LOVE", 160, 228, 1, 0.6, 0.6, 0.6)
    dibujarFaltan()
    video.endFrame()
    return
  end

  if estado == "juguete" then
    dibujarJuguete()
    video.endFrame()
    return
  end

  if estado == "intro" then
    dibujarFondoHUD()
    if sepia then love.graphics.setShader(sepia) end
    dibujarMundo(introCam, true)
    love.graphics.setShader()
    fp.centrado("EL MUNDO DE LOOPLIVION", 160, 205, 1, 0.95, 0.85, 0.6)
    if titleT % 1 < 0.65 then
      fp.centrado("PULSA UNA TECLA", 160, 228, 1, 0.7, 0.6, 0.45)
    end
    video.endFrame()
    return
  end

  -- ===== jugando =====
  dibujarFondoHUD()
  dibujarMundo(camX, false)

  fp.centrado("LOOPLIVION", 160, 7, 1, 0.6, 1, 0.6)
  fp.print("PTS " .. puntos, 10, 30, 1, 1, 1, 1)
  fp.print("VIT " .. math.floor(math.max(0, heroe.vit)), 272, 30, 1, 1, 0.5, 0.5)

  fp.centrado("LLAVES", 30, 100, 1, 1, 1, 0.6)
  local imgs = { G.lroja, G.lazul, G.lblanca }
  for i = 1, 3 do
    local y = 110 + (i - 1) * 30
    if llaves[i] then
      love.graphics.setColor(1, 1, 1)
    else
      love.graphics.setColor(0.25, 0.25, 0.25)
    end
    love.graphics.draw(imgs[i], 15, y)
    love.graphics.setColor(0.5, 0.5, 0.5)
    love.graphics.rectangle("line", 15, y, 20, 20)
  end
  love.graphics.setColor(1, 1, 1)

  love.graphics.setColor(0.4, 0.4, 0.4)
  love.graphics.rectangle("fill", 272, 75, 40, 1)
  love.graphics.setColor(1, 1, 0)
  love.graphics.rectangle("fill", 272 + heroe.x / 50 - 1, 67, 3, 9)
  love.graphics.setColor(1, 1, 1)

  dibujarPad()

  fp.print("FLECHAS O RATON: MOVER  Q: TITULO", 4, 228, 1, 0.6, 0.6, 0.6)
  if DEBUG then
    local tx = math.floor(heroe.x / TILE)
    local ty = math.floor(heroe.y / TILE)
    fp.print(string.format("X%d Y%d T%d", heroe.x, heroe.y, mapa[tx][ty]),
             180, 228, 1, 0, 1, 0)
  end
  dibujarFaltan()
  video.endFrame()
end