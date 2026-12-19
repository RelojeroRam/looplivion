-- conf.lua
-- ============================================================
-- CONFIGURACIÓN UNIFICADA PARA PROTOTIPOS
-- Junta: ventana + sistema de vídeo escalado + fuente pixel
--
-- USO:
--   1. Pon este archivo como conf.lua en la raíz del proyecto
--   2. En main.lua:
--        local video = require "video"
--        local fp    = require "fuente_pixel"
--   3. Edita la tabla CONFIG para cada prototipo
-- ============================================================

-- ====== CONFIGURACIÓN (edita solo esto) ======
local CONFIG = {
    titulo          = "Mini Elite ZX",   -- título de la ventana
    ancho_ventana   = 640,               -- tamaño inicial de la ventana
    alto_ventana    = 480,
    ancho_interno   = 320,               -- resolución interna del "pixel art"
    alto_interno    = 240,
    min_ancho       = 320,               -- tamaño mínimo de ventana
    min_alto        = 240,
    resizable       = true,
    vsync           = true,
    consola         = false,             -- true si quieres ver la consola al debuguear
}

-- ====== CONFIGURACIÓN DE LÖVE ======
function love.conf(t)
    t.title              = CONFIG.titulo
    t.window.width       = CONFIG.ancho_ventana
    t.window.height      = CONFIG.alto_ventana
    t.window.minwidth    = CONFIG.min_ancho
    t.window.minheight   = CONFIG.min_alto
    t.window.resizable   = CONFIG.resizable
    t.window.vsync       = CONFIG.vsync
    t.console            = CONFIG.consola
end

-- ============================================================
-- MÓDULO: video (escalado pixel-perfect de 320x240 a la ventana)
-- ============================================================
package.preload["video"] = function()
    local video = {}
    video.internal_w = CONFIG.ancho_interno
    video.internal_h = CONFIG.alto_interno
    video.canvas    = nil
    video.scale     = 1
    video.offset_x  = 0
    video.offset_y  = 0
    video.window_w  = 0
    video.window_h  = 0

    function video.load()
        love.graphics.setDefaultFilter("nearest", "nearest")
        video.canvas = love.graphics.newCanvas(video.internal_w, video.internal_h)
        video.canvas:setFilter("nearest", "nearest")
        local w, h = love.graphics.getDimensions()
        video.resize(w, h)
    end

    function video.resize(w, h)
        if not w or not h then
            w, h = love.graphics.getDimensions()
        end
        video.window_w = w
        video.window_h = h
        local s = math.min(w / video.internal_w, h / video.internal_h)
        if s < 0.25 then s = 0.25 end
        video.scale    = s
        video.offset_x = math.floor((w - video.internal_w * s) / 2)
        video.offset_y = math.floor((h - video.internal_h * s) / 2)
    end

    -- Sondeo por si el evento de resize no llega
    function video.update()
        local w, h = love.graphics.getDimensions()
        if w ~= video.window_w or h ~= video.window_h then
            video.resize(w, h)
        end
    end

    function video.beginFrame()
        love.graphics.setCanvas(video.canvas)
        love.graphics.origin()
        love.graphics.clear(0, 0, 0, 1)
    end

    function video.endFrame()
        love.graphics.setCanvas()
        love.graphics.origin()
        love.graphics.clear(0, 0, 0, 1)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(video.canvas, video.offset_x, video.offset_y,
                           0, video.scale, video.scale)
    end

    function video.toggleFullscreen()
        local fs = love.window.getFullscreen()
        love.window.setFullscreen(not fs, "desktop")
        local w, h = love.graphics.getDimensions()
        video.resize(w, h)
    end

    return video
end

-- ============================================================
-- MÓDULO: fuente_pixel (fuente bitmap dibujada con rectángulos)
-- ============================================================
package.preload["fuente_pixel"] = function()
    local fp = {}

    local GL = {
        A = {".#.","#.#","###","#.#","#.#"},
        B = {"##.","#.#","##.","#.#","##."},
        C = {".##","#..","#..","#..",".##"},
        D = {"##.","#.#","#.#","#.#","##."},
        E = {"###","#..","##.","#..","###"},
        F = {"###","#..","##.","#..","#.."},
        G = {".##","#..","#.#","#.#",".##"},
        H = {"#.#","#.#","###","#.#","#.#"},
        I = {"###",".#.",".#.",".#.","###"},
        J = {"..#","..#","..#","#.#",".#."},
        K = {"#.#","#.#","##.","#.#","#.#"},
        L = {"#..","#..","#..","#..","###"},
        M = {"#...#","##.##","#.#.#","#...#","#...#"},
        N = {"#...#","##..#","#.#.#","#..##","#...#"},
        O = {".##","#.#","#.#","#.#",".##"},
        P = {"##.","#.#","##.","#..","#.."},
        Q = {".##","#.#","#.#",".##","..#"},
        R = {"##.","#.#","##.","#.#","#.#"},
        S = {".##","#..",".##","..#","##."},
        T = {"###",".#.",".#.",".#.",".#."},
        U = {"#.#","#.#","#.#","#.#","###"},
        V = {"#.#","#.#","#.#","#.#",".#."},
        W = {"#...#","#...#","#.#.#","##.##","#...#"},
        X = {"#.#","#.#",".#.","#.#","#.#"},
        Y = {"#.#","#.#",".#.",".#.",".#."},
        Z = {"###","..#",".#.","#..","###"},
        ["0"] = {".##","#.#","#.#","#.#",".##"},
        ["1"] = {".#.","##.",".#.",".#.","###"},
        ["2"] = {"##.","..#",".##","#..","###"},
        ["3"] = {"###","..#",".##","..#","###"},
        ["4"] = {"#.#","#.#","###","..#","..#"},
        ["5"] = {"###","#..","##.","..#","##."},
        ["6"] = {".##","#..","###","#.#",".##"},
        ["7"] = {"###","..#","..#",".#.",".#."},
        ["8"] = {".##","#.#",".##","#.#",".##"},
        ["9"] = {".##","#.#",".##","..#","..#"},
        ["."] = {"...","...","...","...",".#."},
        [","] = {"...","...","...",".#.",".#."},
        [":"] = {"...",".#.","...",".#.","..."},
        ["-"] = {"...","...","###","...","..."},
        ["+"] = {"...",".#.","###",".#.","..."},
        ["="] = {"...","###","...","###","..."},
        ["("] = {".#.","#..","#..","#..",".#."},
        [")"] = {".#.","..#","..#","..#",".#."},
        ["/"] = {"..#","..#",".#.","#..","#.."},
        ["!"] = {".#.",".#.",".#.","...",".#."},
        ["?"] = {"###","..#",".##","...",".#."},
        [" "] = {"...","...","...","...","..."},
    }

    local function normalizar(txt)
        txt = tostring(txt)
        return (txt:gsub("á","A"):gsub("é","E"):gsub("í","I")
                   :gsub("ó","O"):gsub("ú","U")
                   :gsub("Á","A"):gsub("É","E"):gsub("Í","I")
                   :gsub("Ó","O"):gsub("Ú","U")
                   :gsub("ñ","N"):gsub("Ñ","N"):upper())
    end

    local function ancho_texto(txt, px)
        local w = 0
        for i = 1, #txt do
            local g = GL[txt:sub(i, i)] or GL[" "]
            w = w + (#g[1] + 1)
        end
        return (w > 0 and (w - 1) or 0) * px
    end

    function fp.ancho(txt, px)
        return ancho_texto(normalizar(txt), px or 1)
    end

    function fp.print(txt, x, y, px, r, g, b)
        txt = normalizar(txt)
        px = px or 1
        if r then love.graphics.setColor(r, g, b, 1) end
        local cx = x
        for i = 1, #txt do
            local gl = GL[txt:sub(i, i)] or GL[" "]
            for fy = 1, 5 do
                local row = gl[fy] or "..."
                for fx = 1, #row do
                    if row:sub(fx, fx) == "#" then
                        love.graphics.rectangle("fill",
                            cx + (fx - 1) * px, y + (fy - 1) * px, px, px)
                    end
                end
            end
            cx = cx + (#gl[1] + 1) * px
        end
    end

    function fp.centrado(txt, cx, y, px, r, g, b)
        txt = normalizar(txt)
        px = px or 1
        fp.print(txt, cx - ancho_texto(txt, px) / 2, y, px, r, g, b)
    end

    return fp
end