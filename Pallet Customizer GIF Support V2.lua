local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContentProvider = game:GetService("ContentProvider")

local localPlayer = Players.LocalPlayer

--------------------------------------------------------------------------------
-- 0. Повторный execute: выгружаем прошлую копию и закрываем старое меню
--------------------------------------------------------------------------------
local genv = (getgenv and getgenv()) or _G
if genv.__PalletCustomizer and type(genv.__PalletCustomizer.Unload) == "function" then
    pcall(genv.__PalletCustomizer.Unload)
end
genv.__PalletCustomizer = nil

-- Запасной вариант: убрать окно, оставшееся от версий без Unload
for _, getParent in ipairs({
    function() return CoreGui end,
    function() return localPlayer:FindFirstChild("PlayerGui") end,
}) do
    pcall(function()
        local parent = getParent()
        local old = parent and parent:FindFirstChild("PalletCustomizerGui")
        if old then old:Destroy() end
    end)
end

--------------------------------------------------------------------------------
-- Настройки
--------------------------------------------------------------------------------
local DEFAULT_COLOR = Color3.fromRGB(234, 215, 198)
local MENU_KEY = Enum.KeyCode.RightAlt -- скрыть / показать меню

local GUI_NAME_TOP = "PlayerEdgeGui_Top"
local GUI_NAME_BOTTOM = "PlayerEdgeGui_Bottom"
local GUI_NAME_FRAME_FRONT = "PlayerEdgeGui_Front"
local GUI_NAME_FRAME_BACK = "PlayerEdgeGui_Back"
local GUI_NAME_FRAME_LEFT = "PlayerEdgeGui_Left"
local GUI_NAME_FRAME_RIGHT = "PlayerEdgeGui_Right"
local IMAGE_NAME = "CustomImageLabel"
local EDGE_FRAME_NAME = "EdgeFrame"

local IMAGE_FOLDER = "PalletImages"
local CACHE_FOLDER = IMAGE_FOLDER .. "/_cache"
-- Stretch: картинка заполняет грань целиком. Crop: без искажений, но края обрезаются.
local IMAGE_SCALE_TYPE = Enum.ScaleType.Stretch

local GIF_MAX_SIZE = 256   -- кадры GIF уменьшаются до этого размера (по большей стороне)
local GIF_MAX_FRAMES = 100 -- если кадров больше, берётся каждый N-й (длительность суммируется)
local CACHE_VERSION = 1

local config = {
    Text = "",
    Color = DEFAULT_COLOR,
    ImageId = "",
    Anim = nil, -- { frames, delays, colors, index } для GIF
    FrameColor = Color3.fromRGB(255, 255, 255),
    FrameVisible = false,
    TransparentPallet = true, -- паллета прозрачная, пока применена картинка
    OnlyMyToys = true
}

local unloaded = false
local connections = {}
local allConnections = {}
local currentContainer = nil
local connectToken = 0

local originals = {}

local TEXT_POSITIONS = {
    Top = { Position = UDim2.new(0.5, 0, 0.15, 0), Rotation = 0 },
    Bottom = { Position = UDim2.new(0.5, 0, 0.85, 0), Rotation = 180 },
    Left = { Position = UDim2.new(0.15, 0, 0.5, 0), Rotation = -90 },
    Right = { Position = UDim2.new(0.85, 0, 0.5, 0), Rotation = 90 }
}

--------------------------------------------------------------------------------
-- 1. Поиск паллет
--------------------------------------------------------------------------------
local function isPalletModel(obj)
    if not obj:IsA("Model") then return false end
    local name = obj.Name:lower()
    return name:find("pallet") ~= nil or name:find("palette") ~= nil
end

local function getPalletRoot(obj, container)
    local root = nil
    local current = obj
    while current and current ~= container do
        if isPalletModel(current) then
            root = current
        end
        current = current.Parent
    end
    return root
end

local okDecoders, Decoders = pcall(function()
    --------------------------------------------------------------------------------
    -- 1.5. Локальные декодеры: PNG (свой inflate), JPEG (DC-коэффициенты), GIF (LZW)
    --      Ничего не требует от executor'а: ни decompress, ни внешних API.
    --------------------------------------------------------------------------------
    local band, bor, bxor, lshift, rshift = bit32.band, bit32.bor, bit32.bxor, bit32.lshift, bit32.rshift
    local rbyte, wbyte = buffer.readu8, buffer.writeu8

    local Decoders = {}

    -- ============================ Доминирующий цвет ==============================
    -- samples = плоский массив {r,g,b, r,g,b, ...} (0..255).
    -- Бины 4 бита на канал; выигрывает бин с максимальным (количество * вес яркости цвета),
    -- чтобы насыщенный цвет побеждал серый фон при сравнимой доле. Возвращает r,g,b.
    function Decoders.dominantFromSamples(samples)
        local bins = {}
        local n = #samples
        for i = 1, n, 3 do
            local r, g, b = samples[i], samples[i + 1], samples[i + 2]
            local key = rshift(r, 4) * 256 + rshift(g, 4) * 16 + rshift(b, 4)
            local bin = bins[key]
            if not bin then
                bin = { 0, 0, 0, 0 }
                bins[key] = bin
            end
            bin[1] = bin[1] + 1
            bin[2] = bin[2] + r
            bin[3] = bin[3] + g
            bin[4] = bin[4] + b
        end

        local best, bestScore = nil, -1
        for _, bin in pairs(bins) do
            local c = bin[1]
            local r, g, b = bin[2] / c, bin[3] / c, bin[4] / c
            local mx = math.max(r, g, b)
            local mn = math.min(r, g, b)
            local sat = (mx > 0) and ((mx - mn) / mx) or 0
            local score = c * (0.4 + sat)
            if score > bestScore then
                bestScore = score
                best = { r, g, b }
            end
        end
        if not best then return nil end
        return math.floor(best[1] + 0.5), math.floor(best[2] + 0.5), math.floor(best[3] + 0.5)
    end

    -- Сэмплы из RGBA-буфера (пропуская прозрачные пиксели)
    function Decoders.samplesFromRGBA(buf, w, h, grid)
        grid = grid or 24
        local samples = {}
        local stepX = math.max(1, math.floor(w / grid))
        local stepY = math.max(1, math.floor(h / grid))
        local cnt = 0
        for y = 0, h - 1, stepY do
            for x = 0, w - 1, stepX do
                local o = (y * w + x) * 4
                if rbyte(buf, o + 3) >= 128 then
                    samples[cnt + 1] = rbyte(buf, o)
                    samples[cnt + 2] = rbyte(buf, o + 1)
                    samples[cnt + 3] = rbyte(buf, o + 2)
                    cnt = cnt + 3
                end
            end
        end
        return samples
    end

    -- ================================ INFLATE ====================================
    local LBASE = {3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258}
    local LEXT = {0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0}
    local DBASE = {1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577}
    local DEXT = {0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13}
    local CLORDER = {16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15}

    local function huffConstruct(lengths, start, n)
        local count = {}
        for i = 0, 15 do count[i] = 0 end
        for s = 0, n - 1 do
            local l = lengths[start + s]
            count[l] = count[l] + 1
        end
        local offs = { [1] = 0 }
        for l = 1, 14 do offs[l + 1] = offs[l] + count[l] end
        local symbol = {}
        for s = 0, n - 1 do
            local l = lengths[start + s]
            if l ~= 0 then
                symbol[offs[l]] = s
                offs[l] = offs[l] + 1
            end
        end
        return { count = count, symbol = symbol }
    end

    local fixedLit, fixedDist
    local function getFixed()
        if not fixedLit then
            local l = {}
            for s = 0, 143 do l[s] = 8 end
            for s = 144, 255 do l[s] = 9 end
            for s = 256, 279 do l[s] = 7 end
            for s = 280, 287 do l[s] = 8 end
            fixedLit = huffConstruct(l, 0, 288)
            local d = {}
            for s = 0, 29 do d[s] = 5 end
            fixedDist = huffConstruct(d, 0, 30)
        end
        return fixedLit, fixedDist
    end

    -- Распаковывает deflate-поток из inBuf (с inStart) в outBuf, максимум outLimit байт.
    -- Возвращает число записанных байт.
    function Decoders.inflate(inBuf, inStart, inEnd, outBuf, outLimit, yieldFn)
        local inPos = inStart
        local bitBuf, bitCnt = 0, 0
        local outPos = 0
        local lastYield = 0

        local function bits(need)
            local val = bitBuf
            while bitCnt < need do
                if inPos >= inEnd then error("inflate: неожиданный конец данных") end
                val = bor(val, lshift(rbyte(inBuf, inPos), bitCnt))
                inPos = inPos + 1
                bitCnt = bitCnt + 8
            end
            bitBuf = rshift(val, need)
            bitCnt = bitCnt - need
            return band(val, lshift(1, need) - 1)
        end

        local function decode(h)
            local count, symbol = h.count, h.symbol
            local code, first, index = 0, 0, 0
            for len = 1, 15 do
                if bitCnt == 0 then
                    if inPos >= inEnd then error("inflate: неожиданный конец данных") end
                    bitBuf = rbyte(inBuf, inPos)
                    inPos = inPos + 1
                    bitCnt = 8
                end
                code = bor(code, band(bitBuf, 1))
                bitBuf = rshift(bitBuf, 1)
                bitCnt = bitCnt - 1
                local c = count[len]
                if code - c < first then
                    return symbol[index + (code - first)]
                end
                index = index + c
                first = (first + c) * 2
                code = code * 2
            end
            error("inflate: неверный код")
        end

        local function codes(lit, dist)
            while true do
                local sym = decode(lit)
                if sym < 256 then
                    if outPos >= outLimit then return true end
                    wbyte(outBuf, outPos, sym)
                    outPos = outPos + 1
                elseif sym == 256 then
                    return false
                else
                    sym = sym - 256
                    local len = LBASE[sym] + bits(LEXT[sym])
                    local dsym = decode(dist) + 1
                    local d = DBASE[dsym] + bits(DEXT[dsym])
                    if d > outPos then error("inflate: расстояние за пределами") end
                    if outPos + len > outLimit then len = outLimit - outPos end
                    for _ = 1, len do
                        wbyte(outBuf, outPos, rbyte(outBuf, outPos - d))
                        outPos = outPos + 1
                    end
                    if outPos >= outLimit then return true end
                end
                if yieldFn and outPos - lastYield > 200000 then
                    lastYield = outPos
                    yieldFn()
                end
            end
        end

        local final
        repeat
            final = bits(1)
            local btype = bits(2)
            local stop = false
            if btype == 0 then
                bitBuf, bitCnt = 0, 0
                if inPos + 4 > inEnd then error("inflate: короткий блок") end
                local len = rbyte(inBuf, inPos) + rbyte(inBuf, inPos + 1) * 256
                inPos = inPos + 4
                if outPos + len > outLimit then len = outLimit - outPos; stop = true end
                if len > 0 then
                    buffer.copy(outBuf, outPos, inBuf, inPos, len)
                end
                inPos = inPos + len
                outPos = outPos + len
                if stop then return outPos end
            elseif btype == 1 then
                local lit, dist = getFixed()
                if codes(lit, dist) then return outPos end
            elseif btype == 2 then
                local nlen = bits(5) + 257
                local ndist = bits(5) + 1
                local ncode = bits(4) + 4
                local lengths = {}
                for i = 0, 18 do lengths[i] = 0 end
                for i = 1, ncode do lengths[CLORDER[i]] = bits(3) end
                local lencode = huffConstruct(lengths, 0, 19)
                local idx = 0
                local lens = {}
                while idx < nlen + ndist do
                    local sym = decode(lencode)
                    if sym < 16 then
                        lens[idx] = sym
                        idx = idx + 1
                    else
                        local prev, rep = 0, 0
                        if sym == 16 then
                            if idx == 0 then error("inflate: нет предыдущей длины") end
                            prev = lens[idx - 1]
                            rep = 3 + bits(2)
                        elseif sym == 17 then
                            rep = 3 + bits(3)
                        else
                            rep = 11 + bits(7)
                        end
                        for _ = 1, rep do
                            lens[idx] = prev
                            idx = idx + 1
                        end
                    end
                end
                local lit = huffConstruct(lens, 0, nlen)
                local dist = huffConstruct(lens, nlen, ndist)
                if codes(lit, dist) then return outPos end
            else
                error("inflate: неверный тип блока")
            end
        until final == 1
        return outPos
    end

    -- ================================== PNG ======================================
    local function u32be(s, i)
        local a, b, c, d = s:byte(i, i + 3)
        return ((a * 256 + b) * 256 + c) * 256 + d
    end

    local function paeth(a, b, c)
        local p = a + b - c
        local pa, pb, pc = math.abs(p - a), math.abs(p - b), math.abs(p - c)
        if pa <= pb and pa <= pc then return a end
        if pb <= pc then return b end
        return c
    end

    local MAX_RAW = 8000000 -- максимум распаковываемых байт (дальше берём верхнюю часть картинки)

    -- Возвращает samples или nil, причина
    function Decoders.pngSamples(data, yieldFn)
        if data:sub(1, 8) ~= "\137PNG\r\n\26\n" then return nil, "не PNG" end

        local pos = 9
        local width, height, bitDepth, colorType, interlace
        local idat = {}
        local plte, trns
        while pos + 8 <= #data do
            local len = u32be(data, pos)
            local ctype = data:sub(pos + 4, pos + 7)
            local bodyStart = pos + 8
            if ctype == "IHDR" then
                width = u32be(data, bodyStart)
                height = u32be(data, bodyStart + 4)
                bitDepth = data:byte(bodyStart + 8)
                colorType = data:byte(bodyStart + 9)
                interlace = data:byte(bodyStart + 12)
            elseif ctype == "PLTE" then
                plte = data:sub(bodyStart, bodyStart + len - 1)
            elseif ctype == "tRNS" then
                trns = data:sub(bodyStart, bodyStart + len - 1)
            elseif ctype == "IDAT" then
                idat[#idat + 1] = data:sub(bodyStart, bodyStart + len - 1)
            elseif ctype == "IEND" then
                break
            end
            pos = bodyStart + len + 4
        end
        if not width or width == 0 or height == 0 then return nil, "битый PNG" end
        if interlace ~= 0 then return nil, "interlaced PNG не поддерживается" end

        local channelsByType = { [0] = 1, [2] = 3, [3] = 1, [4] = 2, [6] = 4 }
        local channels = channelsByType[colorType]
        if not channels then return nil, "неизвестный тип PNG" end
        if colorType == 3 and not plte then return nil, "нет палитры" end

        local z = table.concat(idat)
        if #z < 3 then return nil, "пустой PNG" end
        local cmf = z:byte(1)
        if band(cmf, 15) ~= 8 then return nil, "неизвестное сжатие PNG" end

        local stride = math.ceil(width * channels * bitDepth / 8)
        local rowSize = stride + 1
        local rows = height
        if rowSize * rows > MAX_RAW then
            rows = math.max(1, math.floor(MAX_RAW / rowSize))
        end

        local raw = buffer.create(rowSize * rows)
        local zbuf = buffer.fromstring(z)
        local produced = Decoders.inflate(zbuf, 2, #z, raw, rowSize * rows, yieldFn)
        rows = math.min(rows, math.floor(produced / rowSize))
        if rows < 1 then return nil, "PNG не распаковался" end

        -- снятие фильтров на месте
        local bpp = math.max(1, math.floor(channels * bitDepth / 8))
        for y = 0, rows - 1 do
            local base = y * rowSize
            local f = rbyte(raw, base)
            local rs = base + 1
            local ps = rs - rowSize
            if f == 1 then
                for i = bpp, stride - 1 do
                    wbyte(raw, rs + i, (rbyte(raw, rs + i) + rbyte(raw, rs + i - bpp)) % 256)
                end
            elseif f == 2 then
                if y > 0 then
                    for i = 0, stride - 1 do
                        wbyte(raw, rs + i, (rbyte(raw, rs + i) + rbyte(raw, ps + i)) % 256)
                    end
                end
            elseif f == 3 then
                for i = 0, stride - 1 do
                    local left = (i >= bpp) and rbyte(raw, rs + i - bpp) or 0
                    local up = (y > 0) and rbyte(raw, ps + i) or 0
                    wbyte(raw, rs + i, (rbyte(raw, rs + i) + math.floor((left + up) / 2)) % 256)
                end
            elseif f == 4 then
                for i = 0, stride - 1 do
                    local left = (i >= bpp) and rbyte(raw, rs + i - bpp) or 0
                    local up = (y > 0) and rbyte(raw, ps + i) or 0
                    local ul = (i >= bpp and y > 0) and rbyte(raw, ps + i - bpp) or 0
                    wbyte(raw, rs + i, (rbyte(raw, rs + i) + paeth(left, up, ul)) % 256)
                end
            elseif f ~= 0 then
                return nil, "неверный фильтр PNG"
            end
            if yieldFn and y % 256 == 255 then yieldFn() end
        end

        -- сэмплирование
        local samples = {}
        local cnt = 0
        local stepX = math.max(1, math.floor(width / 32))
        local stepY = math.max(1, math.floor(rows / 32))
        local maxv = lshift(1, bitDepth) - 1

        for y = 0, rows - 1, stepY do
            local rs = y * rowSize + 1
            for x = 0, width - 1, stepX do
                local r, g, b, a = 0, 0, 0, 255
                if colorType == 2 then
                    if bitDepth == 8 then
                        local o = rs + x * 3
                        r, g, b = rbyte(raw, o), rbyte(raw, o + 1), rbyte(raw, o + 2)
                    else
                        local o = rs + x * 6
                        r, g, b = rbyte(raw, o), rbyte(raw, o + 2), rbyte(raw, o + 4)
                    end
                elseif colorType == 6 then
                    if bitDepth == 8 then
                        local o = rs + x * 4
                        r, g, b, a = rbyte(raw, o), rbyte(raw, o + 1), rbyte(raw, o + 2), rbyte(raw, o + 3)
                    else
                        local o = rs + x * 8
                        r, g, b, a = rbyte(raw, o), rbyte(raw, o + 2), rbyte(raw, o + 4), rbyte(raw, o + 6)
                    end
                elseif colorType == 4 then
                    local v, o
                    if bitDepth == 8 then
                        o = rs + x * 2
                        v, a = rbyte(raw, o), rbyte(raw, o + 1)
                    else
                        o = rs + x * 4
                        v, a = rbyte(raw, o), rbyte(raw, o + 2)
                    end
                    r, g, b = v, v, v
                else -- 0 (серый) или 3 (палитра)
                    local v
                    if bitDepth == 8 then
                        v = rbyte(raw, rs + x)
                    elseif bitDepth == 16 then
                        v = rbyte(raw, rs + x * 2)
                    else
                        local bitPos = x * bitDepth
                        local byte = rbyte(raw, rs + rshift(bitPos, 3))
                        local shift = 8 - bitDepth - (bitPos % 8)
                        v = band(rshift(byte, shift), maxv)
                    end
                    if colorType == 0 then
                        if bitDepth < 8 then v = math.floor(v * 255 / maxv) end
                        r, g, b = v, v, v
                    else
                        local po = v * 3 + 1
                        r, g, b = plte:byte(po, po + 2)
                        if not r then r, g, b = 0, 0, 0 end
                        if trns then a = trns:byte(v + 1) or 255 end
                    end
                end
                if a >= 128 then
                    samples[cnt + 1] = r
                    samples[cnt + 2] = g
                    samples[cnt + 3] = b
                    cnt = cnt + 3
                end
            end
        end
        return samples
    end

    -- ================================== JPEG =====================================
    local function buildJpegHuff(counts, symbols)
        local maxcode, valptr, mincode = {}, {}, {}
        local code, k = 0, 0
        for l = 1, 16 do
            valptr[l] = k
            mincode[l] = code
            code = code + counts[l]
            k = k + counts[l]
            maxcode[l] = (counts[l] > 0) and (code - 1) or -1
            code = code * 2
        end
        return { maxcode = maxcode, valptr = valptr, mincode = mincode, symbols = symbols }
    end

    -- Декодирует только DC-коэффициенты (средний цвет каждого блока 8x8): этого
    -- достаточно для доминирующего цвета и не требует IDCT. Baseline и progressive.
    function Decoders.jpegSamples(data, yieldFn)
        local len = #data
        if data:byte(1) ~= 0xFF or data:byte(2) ~= 0xD8 then return nil, "не JPEG" end

        local function u16(p)
            local a, b = data:byte(p, p + 1)
            return a * 256 + b
        end

        local pos = 3
        local qt, hts = {}, {}
        local comps, W, H, progressive
        local maxH, maxV, mcusX, mcusY
        local restartInterval = 0
        local adobeTransform = nil
        local decoded = {}
        local doneAll = false

        local function findMarker(from)
            local p = from
            while true do
                local f = data:find("\255", p, true)
                if not f then return len + 1 end
                local nb = data:byte(f + 1)
                if nb and nb ~= 0 and nb ~= 0xFF and not (nb >= 0xD0 and nb <= 0xD7) then
                    return f
                end
                p = f + 1
            end
        end

        local function decodeScan(start, scanComps, Ss, Se, Ah, Al)
            local bpos = start
            local bbuf, bcnt = 0, 0

            local function fillByte()
                local b = data:byte(bpos)
                if b == nil then return 0 end
                if b == 0xFF then
                    local b2 = data:byte(bpos + 1)
                    if b2 == 0 then
                        bpos = bpos + 2
                        return 0xFF
                    end
                    return 0 -- маркер: подаём нули
                end
                bpos = bpos + 1
                return b
            end
            local function getBit()
                if bcnt == 0 then
                    bbuf = fillByte()
                    bcnt = 8
                end
                bcnt = bcnt - 1
                return band(rshift(bbuf, bcnt), 1)
            end
            local function receive(n)
                local v = 0
                for _ = 1, n do v = v * 2 + getBit() end
                return v
            end
            local function decodeHuff(h)
                local code = 0
                for l = 1, 16 do
                    code = code * 2 + getBit()
                    local mc = h.maxcode[l]
                    if mc ~= -1 and code <= mc then
                        return h.symbols[h.valptr[l] + code - h.mincode[l]]
                    end
                end
                return 0
            end

            local isDCOnlyScan = progressive
            local preds = {}
            for i = 1, #scanComps do preds[i] = 0 end

            local mcuCount = 0
            local function restartCheck()
                if restartInterval > 0 and mcuCount > 0 and mcuCount % restartInterval == 0 then
                    bcnt, bbuf = 0, 0
                    while bpos < len do
                        local b, b2 = data:byte(bpos, bpos + 1)
                        if b == 0xFF and b2 and b2 >= 0xD0 and b2 <= 0xD7 then
                            bpos = bpos + 2
                            break
                        end
                        bpos = bpos + 1
                    end
                    for i = 1, #preds do preds[i] = 0 end
                end
                mcuCount = mcuCount + 1
            end

            local function decodeBlock(sc, si, bx, by)
                local comp = sc.comp
                local t = decodeHuff(hts[sc.dc])
                local diff = 0
                if t > 0 then
                    diff = receive(t)
                    if diff < lshift(1, t - 1) then diff = diff - lshift(1, t) + 1 end
                end
                preds[si] = preds[si] + diff
                local q0 = qt[comp.tq] or 1
                local dcv = preds[si] * (isDCOnlyScan and (2 ^ Al) or 1) * q0
                comp.plane[by * comp.stride + bx] = dcv
                if not isDCOnlyScan then
                    local ac = hts[sc.ac]
                    local k = 1
                    while k < 64 do
                        local rs = decodeHuff(ac)
                        local s = band(rs, 15)
                        local r = rshift(rs, 4)
                        if s == 0 then
                            if r < 15 then break end
                            k = k + 16
                        else
                            k = k + r
                            for _ = 1, s do getBit() end
                            k = k + 1
                        end
                    end
                end
            end

            if #scanComps == 1 then
                local sc = scanComps[1]
                local comp = sc.comp
                local bw = math.ceil(math.ceil(W * comp.h / maxH) / 8)
                local bh = math.ceil(math.ceil(H * comp.v / maxV) / 8)
                for by = 0, bh - 1 do
                    for bx = 0, bw - 1 do
                        restartCheck()
                        decodeBlock(sc, 1, bx, by)
                    end
                    if yieldFn and by % 32 == 31 then yieldFn() end
                end
            else
                for my = 0, mcusY - 1 do
                    for mx = 0, mcusX - 1 do
                        restartCheck()
                        for si, sc in ipairs(scanComps) do
                            local comp = sc.comp
                            for by = 0, comp.v - 1 do
                                for bx = 0, comp.h - 1 do
                                    decodeBlock(sc, si, mx * comp.h + bx, my * comp.v + by)
                                end
                            end
                        end
                    end
                    if yieldFn and my % 8 == 7 then yieldFn() end
                end
            end
        end

        while pos < len and not doneAll do
            if data:byte(pos) ~= 0xFF then
                pos = pos + 1
            else
                local m = data:byte(pos + 1)
                while m == 0xFF do
                    pos = pos + 1
                    m = data:byte(pos + 1)
                end
                if not m then break end
                pos = pos + 2
                if m == 0xD8 or m == 0x01 or m == 0 or (m >= 0xD0 and m <= 0xD7) then
                    -- маркеры без длины
                elseif m == 0xD9 then
                    break
                else
                    local segLen = u16(pos)
                    local segStart = pos + 2
                    local segEnd = pos + segLen
                    local nextPos = segEnd

                    if m == 0xDB then
                        local p = segStart
                        while p < segEnd do
                            local pq = data:byte(p)
                            local prec, id = rshift(pq, 4), band(pq, 15)
                            p = p + 1
                            if prec == 0 then
                                qt[id] = data:byte(p)
                                p = p + 64
                            else
                                qt[id] = u16(p)
                                p = p + 128
                            end
                        end
                    elseif m == 0xC4 then
                        local p = segStart
                        while p < segEnd do
                            local tc = data:byte(p)
                            local cls, id = rshift(tc, 4), band(tc, 15)
                            p = p + 1
                            local counts, total = {}, 0
                            for i = 1, 16 do
                                counts[i] = data:byte(p + i - 1)
                                total = total + counts[i]
                            end
                            p = p + 16
                            local symbols = {}
                            for i = 1, total do symbols[i - 1] = data:byte(p + i - 1) end
                            p = p + total
                            hts[cls * 4 + id] = buildJpegHuff(counts, symbols)
                        end
                    elseif m == 0xC0 or m == 0xC1 or m == 0xC2 then
                        progressive = (m == 0xC2)
                        H = u16(segStart + 1)
                        W = u16(segStart + 3)
                        local nc = data:byte(segStart + 5)
                        if data:byte(segStart) ~= 8 then return nil, "JPEG не 8 бит" end
                        if nc ~= 1 and nc ~= 3 then return nil, "JPEG (CMYK) не поддерживается" end
                        comps = {}
                        maxH, maxV = 1, 1
                        for i = 1, nc do
                            local o = segStart + 6 + (i - 1) * 3
                            local hv = data:byte(o + 1)
                            comps[i] = { id = data:byte(o), h = rshift(hv, 4), v = band(hv, 15), tq = data:byte(o + 2) }
                            maxH = math.max(maxH, comps[i].h)
                            maxV = math.max(maxV, comps[i].v)
                        end
                        mcusX = math.ceil(W / (8 * maxH))
                        mcusY = math.ceil(H / (8 * maxV))
                        for _, c in ipairs(comps) do
                            c.stride = mcusX * c.h
                            c.plane = {}
                        end
                    elseif (m >= 0xC3 and m <= 0xCF) and m ~= 0xC4 and m ~= 0xC8 and m ~= 0xCC then
                        return nil, "тип JPEG не поддерживается"
                    elseif m == 0xDD then
                        restartInterval = u16(segStart)
                    elseif m == 0xEE then
                        if data:sub(segStart, segStart + 4) == "Adobe" then
                            adobeTransform = data:byte(segStart + 11)
                        end
                    elseif m == 0xDA then
                        if not comps then return nil, "битый JPEG" end
                        local ns = data:byte(segStart)
                        local scanComps = {}
                        for i = 1, ns do
                            local o = segStart + 1 + (i - 1) * 2
                            local cid = data:byte(o)
                            local tt = data:byte(o + 1)
                            for ci, c in ipairs(comps) do
                                if c.id == cid then
                                    scanComps[#scanComps + 1] = { comp = c, ci = ci, dc = rshift(tt, 4), ac = 4 + band(tt, 15) }
                                end
                            end
                        end
                        local o = segStart + 1 + ns * 2
                        local Ss, Se = data:byte(o), data:byte(o + 1)
                        local ahal = data:byte(o + 2)
                        local Ah, Al = rshift(ahal, 4), band(ahal, 15)

                        local useScan = true
                        if progressive and not (Ss == 0 and Ah == 0) then useScan = false end
                        if useScan then
                            for _, sc in ipairs(scanComps) do
                                if not hts[sc.dc] or (not progressive and not hts[sc.ac]) then
                                    return nil, "нет таблиц Хаффмана"
                                end
                            end
                            decodeScan(segEnd, scanComps, Ss, Se, Ah, Al)
                            for _, sc in ipairs(scanComps) do decoded[sc.ci] = true end
                            local all = true
                            for ci = 1, #comps do
                                if not decoded[ci] then all = false end
                            end
                            if all then doneAll = true end
                        end
                        nextPos = findMarker(segEnd)
                    end
                    pos = nextPos
                end
            end
        end

        if not doneAll or not comps then return nil, "JPEG не декодирован" end

        -- сэмплирование
        local samples = {}
        local cnt = 0
        local stepX = math.max(1, math.floor(W / 32))
        local stepY = math.max(1, math.floor(H / 32))
        local function dcAt(comp, x, y)
            local cx = math.floor(x * comp.h / maxH)
            local cy = math.floor(y * comp.v / maxV)
            local v = comp.plane[math.floor(cy / 8) * comp.stride + math.floor(cx / 8)]
            return (v or 0) / 8 + 128
        end
        local function clamp(v)
            if v < 0 then return 0 end
            if v > 255 then return 255 end
            return math.floor(v + 0.5)
        end
        for y = 0, H - 1, stepY do
            for x = 0, W - 1, stepX do
                local r, g, b
                if #comps == 1 then
                    local v = clamp(dcAt(comps[1], x, y))
                    r, g, b = v, v, v
                else
                    local Y = dcAt(comps[1], x, y)
                    local cb = dcAt(comps[2], x, y)
                    local cr = dcAt(comps[3], x, y)
                    if adobeTransform == 0 then
                        r, g, b = clamp(Y), clamp(cb), clamp(cr)
                    else
                        r = clamp(Y + 1.402 * (cr - 128))
                        g = clamp(Y - 0.344136 * (cb - 128) - 0.714136 * (cr - 128))
                        b = clamp(Y + 1.772 * (cb - 128))
                    end
                end
                samples[cnt + 1] = r
                samples[cnt + 2] = g
                samples[cnt + 3] = b
                cnt = cnt + 3
            end
        end
        return samples
    end

    -- ================================== GIF ======================================
    local function readSubBlocks(data, pos)
        local parts = {}
        while true do
            local sz = data:byte(pos)
            pos = pos + 1
            if not sz or sz == 0 then break end
            parts[#parts + 1] = data:sub(pos, pos + sz - 1)
            pos = pos + sz
        end
        return table.concat(parts), pos
    end

    function Decoders.parseGif(data)
        if data:sub(1, 3) ~= "GIF" then return nil, "не GIF" end
        local function u16(p)
            local a, b = data:byte(p, p + 1)
            return a + b * 256
        end
        local W, H = u16(7), u16(9)
        local packed = data:byte(11)
        local pos = 14
        local gct = nil
        if band(packed, 0x80) ~= 0 then
            local n = lshift(2, band(packed, 7))
            gct = data:sub(pos, pos + n * 3 - 1)
            pos = pos + n * 3
        end

        local frames = {}
        local gce = nil
        while pos <= #data do
            local b = data:byte(pos)
            pos = pos + 1
            if b == 0x21 then
                local label = data:byte(pos)
                pos = pos + 1
                local blob
                blob, pos = readSubBlocks(data, pos)
                if label == 0xF9 and #blob >= 4 then
                    local pk = blob:byte(1)
                    gce = {
                        disposal = band(rshift(pk, 2), 7),
                        hasTrans = band(pk, 1) == 1,
                        delay = blob:byte(2) + blob:byte(3) * 256,
                        trans = blob:byte(4),
                    }
                end
            elseif b == 0x2C then
                local f = { x = u16(pos), y = u16(pos + 2), w = u16(pos + 4), h = u16(pos + 6) }
                local pk = data:byte(pos + 8)
                pos = pos + 9
                f.palette = gct
                if band(pk, 0x80) ~= 0 then
                    local n = lshift(2, band(pk, 7))
                    f.palette = data:sub(pos, pos + n * 3 - 1)
                    pos = pos + n * 3
                end
                f.interlace = band(pk, 0x40) ~= 0
                f.minCode = data:byte(pos)
                pos = pos + 1
                f.lzw, pos = readSubBlocks(data, pos)
                f.disposal = gce and gce.disposal or 0
                f.trans = (gce and gce.hasTrans) and gce.trans or nil
                f.delay = gce and gce.delay or 10
                gce = nil
                frames[#frames + 1] = f
            elseif b == 0x3B then
                break
            end
        end
        if #frames == 0 then return nil, "в GIF нет кадров" end
        return { width = W, height = H, frames = frames }
    end

    local function lzwDecode(minCode, lzw, count)
        local out = buffer.create(count)
        if minCode < 1 or minCode > 11 then return out end
        local clear = lshift(1, minCode)
        local eoi = clear + 1
        local codeSize = minCode + 1
        local nextCode = eoi + 1
        local prefix, suffix = {}, {}
        local stack = {}
        local bitBuf, bitCnt, pos = 0, 0, 1
        local prev = -1
        local firstChar = 0
        local outPos = 0
        local lzwLen = #lzw

        while outPos < count do
            while bitCnt < codeSize do
                if pos > lzwLen then break end
                bitBuf = bor(bitBuf, lshift(lzw:byte(pos), bitCnt))
                pos = pos + 1
                bitCnt = bitCnt + 8
            end
            if bitCnt < codeSize then break end
            local code = band(bitBuf, lshift(1, codeSize) - 1)
            bitBuf = rshift(bitBuf, codeSize)
            bitCnt = bitCnt - codeSize

            if code == clear then
                codeSize = minCode + 1
                nextCode = eoi + 1
                prev = -1
            elseif code == eoi then
                break
            else
                if prev == -1 then
                    if code < clear then
                        wbyte(out, outPos, code)
                        outPos = outPos + 1
                        firstChar = code
                    end
                    prev = code
                else
                    local sp = 0
                    local c = code
                    if code >= nextCode then
                        sp = 1
                        stack[1] = firstChar
                        c = prev
                    end
                    while c >= clear do
                        sp = sp + 1
                        stack[sp] = suffix[c]
                        c = prefix[c]
                    end
                    sp = sp + 1
                    stack[sp] = c
                    firstChar = c
                    for i = sp, 1, -1 do
                        if outPos < count then
                            wbyte(out, outPos, stack[i])
                            outPos = outPos + 1
                        end
                    end
                    if nextCode < 4096 then
                        prefix[nextCode] = prev
                        suffix[nextCode] = firstChar
                        nextCode = nextCode + 1
                        if nextCode == lshift(1, codeSize) and codeSize < 12 then
                            codeSize = codeSize + 1
                        end
                    end
                    prev = code
                end
            end
        end
        return out
    end

    -- Собирает кадры GIF в RGBA-буферы (с учётом disposal и прозрачности), уменьшая
    -- до maxSize. Каждый step-й кадр передаётся в onFrame(i, rgba, w, h, durationCs).
    function Decoders.renderGif(gif, maxSize, step, onFrame, yieldFn)
        local W, H = gif.width, gif.height
        if W == 0 or H == 0 then return nil, "пустой GIF" end
        local frames = gif.frames
        local n = #frames
        local canvasSize = W * H * 4
        local canvas = buffer.create(canvasSize)

        local scale = math.min(1, maxSize / math.max(W, H))
        local nW = math.max(1, math.floor(W * scale + 0.5))
        local nH = math.max(1, math.floor(H * scale + 0.5))
        local xmap, ymap = {}, {}
        for ox = 0, nW - 1 do xmap[ox] = math.floor(ox * W / nW) end
        for oy = 0, nH - 1 do ymap[oy] = math.floor(oy * H / nH) end

        local dur = {}
        for i = 1, n do
            local d = frames[i].delay
            if d <= 1 then d = 10 end
            dur[i] = d
        end

        local prevFrame, prevSnap = nil, nil
        local kept = 0
        for i = 1, n do
            local f = frames[i]

            if prevFrame then
                if prevFrame.disposal == 2 then
                    for y = prevFrame.y, math.min(H, prevFrame.y + prevFrame.h) - 1 do
                        for x = prevFrame.x, math.min(W, prevFrame.x + prevFrame.w) - 1 do
                            buffer.writeu32(canvas, (y * W + x) * 4, 0)
                        end
                    end
                elseif prevFrame.disposal == 3 and prevSnap then
                    buffer.copy(canvas, 0, prevSnap, 0, canvasSize)
                end
            end

            local snap = nil
            if f.disposal == 3 then
                snap = buffer.create(canvasSize)
                buffer.copy(snap, 0, canvas, 0, canvasSize)
            end

            local pal = f.palette
            if pal and f.w > 0 and f.h > 0 then
                local idx = lzwDecode(f.minCode, f.lzw, f.w * f.h)

                local pr, pg, pb = {}, {}, {}
                for c = 0, math.floor(#pal / 3) - 1 do
                    pr[c], pg[c], pb[c] = pal:byte(c * 3 + 1, c * 3 + 3)
                end

                local rowOf = nil
                if f.interlace then
                    rowOf = {}
                    local k = 0
                    for _, p in ipairs({ { 0, 8 }, { 4, 8 }, { 2, 4 }, { 1, 2 } }) do
                        for y = p[1], f.h - 1, p[2] do
                            rowOf[k] = y
                            k = k + 1
                        end
                    end
                end

                local trans = f.trans
                for k = 0, f.h - 1 do
                    local y = rowOf and rowOf[k] or k
                    local cy = f.y + y
                    if cy < H then
                        local rowBase = k * f.w
                        for col = 0, f.w - 1 do
                            local cx = f.x + col
                            if cx < W then
                                local ci = rbyte(idx, rowBase + col)
                                if ci ~= trans and pr[ci] then
                                    local o = (cy * W + cx) * 4
                                    wbyte(canvas, o, pr[ci])
                                    wbyte(canvas, o + 1, pg[ci])
                                    wbyte(canvas, o + 2, pb[ci])
                                    wbyte(canvas, o + 3, 255)
                                end
                            end
                        end
                    end
                end
            end

            if (i - 1) % step == 0 then
                local out = buffer.create(nW * nH * 4)
                for oy = 0, nH - 1 do
                    local sy = ymap[oy]
                    for ox = 0, nW - 1 do
                        buffer.writeu32(out, (oy * nW + ox) * 4, buffer.readu32(canvas, (sy * W + xmap[ox]) * 4))
                    end
                end
                local d = 0
                for j = i, math.min(n, i + step - 1) do d = d + dur[j] end
                kept = kept + 1
                onFrame(kept, out, nW, nH, d)
            end

            prevFrame, prevSnap = f, snap
            if yieldFn then yieldFn(i, n) end
        end
        return kept
    end

    -- ============================== PNG-кодировщик ===============================
    -- PNG с несжатым deflate (stored-блоки): Roblox его читает, а сжатие не нужно.
    local crcTable = nil
    local function crc32(buf, from, to)
        if not crcTable then
            crcTable = {}
            for nn = 0, 255 do
                local c = nn
                for _ = 1, 8 do
                    if band(c, 1) == 1 then
                        c = bxor(0xEDB88320, rshift(c, 1))
                    else
                        c = rshift(c, 1)
                    end
                end
                crcTable[nn] = c
            end
        end
        local c = 0xFFFFFFFF
        for i = from, to - 1 do
            c = bxor(crcTable[band(bxor(c, rbyte(buf, i)), 255)], rshift(c, 8))
        end
        return bxor(c, 0xFFFFFFFF)
    end

    local function writeBE32(buf, o, v)
        wbyte(buf, o, band(rshift(v, 24), 255))
        wbyte(buf, o + 1, band(rshift(v, 16), 255))
        wbyte(buf, o + 2, band(rshift(v, 8), 255))
        wbyte(buf, o + 3, band(v, 255))
    end

    function Decoders.encodePngRGBA(rgba, w, h)
        local rowBytes = w * 4
        local rawSize = (rowBytes + 1) * h
        local raw = buffer.create(rawSize)
        for y = 0, h - 1 do
            buffer.copy(raw, y * (rowBytes + 1) + 1, rgba, y * rowBytes, rowBytes)
        end

        local a, b = 1, 0
        local i = 0
        while i < rawSize do
            local e = math.min(i + 5552, rawSize)
            for j = i, e - 1 do
                a = a + rbyte(raw, j)
                b = b + a
            end
            a = a % 65521
            b = b % 65521
            i = e
        end
        local adler = b * 65536 + a

        local nBlocks = math.ceil(rawSize / 65535)
        local idatLen = 2 + rawSize + nBlocks * 5 + 4
        local total = 8 + 25 + (12 + idatLen) + 12
        local out = buffer.create(total)

        local sig = "\137PNG\r\n\26\n"
        for k = 1, 8 do wbyte(out, k - 1, sig:byte(k)) end

        local function chunkHeader(o, len, ctype)
            writeBE32(out, o, len)
            for k = 1, 4 do wbyte(out, o + 3 + k, ctype:byte(k)) end
        end

        -- IHDR
        local o = 8
        chunkHeader(o, 13, "IHDR")
        writeBE32(out, o + 8, w)
        writeBE32(out, o + 12, h)
        wbyte(out, o + 16, 8)  -- глубина
        wbyte(out, o + 17, 6)  -- RGBA
        writeBE32(out, o + 21, crc32(out, o + 4, o + 21))
        o = o + 25

        -- IDAT
        chunkHeader(o, idatLen, "IDAT")
        local p = o + 8
        wbyte(out, p, 0x78)
        wbyte(out, p + 1, 0x01)
        p = p + 2
        local src = 0
        while src < rawSize do
            local n = math.min(65535, rawSize - src)
            wbyte(out, p, (src + n >= rawSize) and 1 or 0)
            wbyte(out, p + 1, band(n, 255))
            wbyte(out, p + 2, rshift(n, 8))
            wbyte(out, p + 3, band(bxor(n, 0xFFFF), 255))
            wbyte(out, p + 4, rshift(bxor(n, 0xFFFF), 8))
            buffer.copy(out, p + 5, raw, src, n)
            p = p + 5 + n
            src = src + n
        end
        writeBE32(out, p, adler)
        p = p + 4
        writeBE32(out, p, crc32(out, o + 4, p))
        p = p + 4

        -- IEND
        chunkHeader(p, 0, "IEND")
        writeBE32(out, p + 8, crc32(out, p + 4, p + 8))

        return buffer.tostring(out)
    end

    return Decoders

end)
if not okDecoders then
    warn("[PalletCustomizer] декодеры недоступны: " .. tostring(Decoders))
    Decoders = nil
end

--------------------------------------------------------------------------------
-- 1.6. Загрузка изображений (ID, Roblox-ссылки и ЛЮБЫЕ ссылки из интернета)
--------------------------------------------------------------------------------
local httpRequest = (syn and syn.request) or (http and http.request) or http_request or request
local getAsset = getcustomasset or getsynasset

local function parseInput(input)
    input = (input or ""):match("^%s*(.-)%s*$")
    if input == "" then return nil end

    local id = input:match("^rbxassetid://(%d+)")
    if id then return "id", id end

    if input:match("^rbxasset://") or input:match("^rbxthumb://") then
        return "content", input
    end

    if input:match("^%d+$") then return "id", input end

    if input:match("^https?://") then
        local host = input:match("^https?://([^/]+)") or ""
        if host:lower():find("roblox%.com") then
            id = input:match("[?&]id=(%d+)")
                or input:match("/library/(%d+)")
                or input:match("/catalog/(%d+)")
                or input:match("/asset/(%d+)")
            if id then return "id", id end
        end
        return "url", input
    end

    return nil
end

-- Поддерживаются PNG, JPG и GIF (WebP Roblox не читает)
local function detectExt(data)
    if data:sub(1, 8) == "\137PNG\r\n\26\n" then return "png" end
    if data:sub(1, 3) == "\255\216\255" then return "jpg" end
    if data:sub(1, 3) == "GIF" then return "gif" end
    if data:sub(1, 4) == "RIFF" and data:sub(9, 12) == "WEBP" then
        return nil, "WebP не поддерживается, нужен PNG/JPG/GIF"
    end
    return nil, "по ссылке не PNG/JPG/GIF (возможно, страница или ошибка)"
end

local function hashString(s)
    local h = 5381
    for i = 1, #s do
        h = (h * 33 + s:byte(i)) % 4294967296
    end
    return string.format("%08x", h)
end

local function fetchBytes(url)
    local ok, data = pcall(function()
        if httpRequest then
            local res = httpRequest({ Url = url, Method = "GET" })
            if res and res.Body and (res.StatusCode == nil or res.StatusCode == 200) then
                return res.Body
            end
            error("HTTP " .. tostring(res and res.StatusCode))
        end
        return game:HttpGet(url)
    end)
    if not ok or type(data) ~= "string" or #data == 0 then
        return nil, "не скачалось: " .. tostring(data)
    end
    return data
end

local function ensureFolder(path)
    if not (isfolder and makefolder) then return false end
    if not isfolder(path) then pcall(makefolder, path) end
    return isfolder(path)
end

-- Папка кэша (workspace/PalletImages/_cache); "" если папки создать нельзя
local function cachePrefix()
    if ensureFolder(IMAGE_FOLDER) and ensureFolder(CACHE_FOLDER) then
        return CACHE_FOLDER .. "/"
    end
    return ""
end

local function toAsset(data, ext, key)
    if not (writefile and getAsset) then
        return nil, "executor без writefile/getcustomasset"
    end

    local path = cachePrefix() .. "img_" .. key .. "." .. ext
    if not (isfile and isfile(path)) then
        local ok, err = pcall(writefile, path, data)
        if not ok then return nil, "writefile: " .. tostring(err) end
    end

    local okA, asset = pcall(getAsset, path)
    if not okA or not asset or asset == "" then
        return nil, "getcustomasset не сработал"
    end
    return asset
end

local function testLoad(content)
    local probe = Instance.new("ImageLabel")
    probe.Image = content
    local status = nil
    local ok = pcall(function()
        ContentProvider:PreloadAsync({ probe }, function(_, s)
            status = s
        end)
    end)
    probe:Destroy()
    return ok and status == Enum.AssetFetchStatus.Success
end

--------------------------------------------------------------------------------
-- 1.7. Доминирующий цвет и GIF
--------------------------------------------------------------------------------
-- Слишком тёмные цвета осветляем, чтобы рамки были видны
local function adjustBrightness(color)
    local lum = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
    if lum < 0.15 then
        return color:Lerp(Color3.new(1, 1, 1), 0.45)
    elseif lum < 0.25 then
        return color:Lerp(Color3.new(1, 1, 1), 0.25)
    end
    return color
end

-- Локально, без API. ctx.yield() вызывается во время тяжёлых циклов.
local function dominantColor(data, ext, ctx)
    if not Decoders then return nil, "декодеры недоступны (нет buffer)" end
    local ok, samples, err = pcall(function()
        if ext == "png" then
            return Decoders.pngSamples(data, ctx.yield)
        elseif ext == "jpg" then
            return Decoders.jpegSamples(data, ctx.yield)
        end
        return nil, "формат не поддерживается"
    end)
    if not ok then
        if tostring(samples):find("__cancel", 1, true) then error("__cancel", 0) end
        return nil, tostring(samples)
    end
    if not samples then return nil, err end
    if #samples == 0 then return nil, "картинка полностью прозрачная" end

    local r, g, b = Decoders.dominantFromSamples(samples)
    if not r then return nil, "нет пикселей" end
    return adjustBrightness(Color3.fromRGB(r, g, b))
end

local function getAssetSafe(path)
    local ok, asset = pcall(getAsset, path)
    if ok and asset and asset ~= "" then return asset end
    return nil
end

-- Превращает GIF в набор PNG-кадров (кэш в PalletImages/_cache) и считает цвет каждого кадра.
-- Возвращает anim = { frames, delays, colors, index } или nil, причина
local function prepareGif(data, key, ctx)
    if not Decoders then return nil, "декодеры недоступны (нет buffer)" end
    if not (writefile and getAsset) then return nil, "executor без writefile/getcustomasset" end

    local prefix = cachePrefix()
    local metaPath = prefix .. "gif_" .. key .. ".json"
    local function framePath(i)
        return prefix .. "gif_" .. key .. "_" .. i .. ".png"
    end

    local frames, delays, colors = {}, {}, {}

    -- 1) Уже обработанный GIF берём из кэша
    if isfile and readfile and isfile(metaPath) then
        local ok, meta = pcall(function() return HttpService:JSONDecode(readfile(metaPath)) end)
        if ok and type(meta) == "table" and meta.v == CACHE_VERSION and meta.n and meta.n >= 1 then
            local complete = true
            for i = 1, meta.n do
                local asset = isfile(framePath(i)) and getAssetSafe(framePath(i))
                local c = meta.colors and meta.colors[i]
                if not asset or not c or not (meta.delays and meta.delays[i]) then
                    complete = false
                    break
                end
                frames[i] = asset
                delays[i] = meta.delays[i]
                colors[i] = adjustBrightness(Color3.fromRGB(c[1], c[2], c[3]))
            end
            if not complete then
                frames, delays, colors = {}, {}, {}
            end
        end
    end

    -- 2) Иначе декодируем сами
    if #frames == 0 then
        local gif, err = Decoders.parseGif(data)
        if not gif then return nil, err end

        local n = #gif.frames
        local step = math.max(1, math.ceil(n / GIF_MAX_FRAMES))
        local rawColors = {}
        local lastRaw = { 150, 150, 150 }
        local writeError = nil

        local ok, kept = pcall(Decoders.renderGif, gif, GIF_MAX_SIZE, step,
            function(i, buf, w, h, cs)
                local png = Decoders.encodePngRGBA(buf, w, h)
                local path = framePath(i)
                local okW, errW = pcall(writefile, path, png)
                if not okW then error("writefile: " .. tostring(errW), 0) end
                local asset = getAssetSafe(path)
                if not asset then error("getcustomasset не сработал", 0) end

                local r, g, b = Decoders.dominantFromSamples(Decoders.samplesFromRGBA(buf, w, h, 24))
                if r then lastRaw = { r, g, b } end

                frames[i] = asset
                delays[i] = cs / 100
                rawColors[i] = lastRaw
                colors[i] = adjustBrightness(Color3.fromRGB(lastRaw[1], lastRaw[2], lastRaw[3]))
            end,
            function(i, total)
                ctx.progress("GIF: кадр " .. i .. "/" .. total)
                ctx.yield()
            end)
        if not ok then
            if tostring(kept):find("__cancel", 1, true) then error("__cancel", 0) end
            return nil, "GIF: " .. tostring(kept)
        end
        if #frames == 0 then return nil, "в GIF нет кадров" end

        pcall(writefile, metaPath, HttpService:JSONEncode({
            v = CACHE_VERSION, n = #frames, delays = delays, colors = rawColors,
        }))
    end

    -- 3) Прогружаем все кадры заранее, чтобы смена кадров была без мерцания
    ctx.progress("GIF: загрузка кадров...")
    local probes = {}
    for i, asset in ipairs(frames) do
        local p = Instance.new("ImageLabel")
        p.Image = asset
        probes[i] = p
    end
    pcall(function() ContentProvider:PreloadAsync(probes) end)
    for _, p in ipairs(probes) do p:Destroy() end

    return { frames = frames, delays = delays, colors = colors, index = 1 }
end

-- Готовит картинку из байтов (PNG/JPG/GIF).
-- Возвращает { asset, anim, color, note } или nil, причина
local function prepareFromBytes(data, ext, key, ctx)
    if ext == "gif" then
        local anim, err = prepareGif(data, key, ctx)
        if not anim then return nil, err end
        return { asset = anim.frames[1], anim = anim, color = anim.colors[1] }
    end

    local asset, err = toAsset(data, ext, key)
    if not asset then return nil, err end

    ctx.progress("Анализ цвета...")
    local color, note = dominantColor(data, ext, ctx)
    return { asset = asset, color = color, note = note }
end

--------------------------------------------------------------------------------
-- 1.8. Локальные файлы (workspace/PalletImages)
--------------------------------------------------------------------------------
local function sanitizeName(name)
    name = (name or ""):gsub('[\\/:*?"<>|%c]', "")
    name = name:match("^%s*(.-)%s*$")
    local low = name:lower()
    if low:match("%.png$") or low:match("%.jpe?g$") or low:match("%.gif$") then
        name = name:gsub("%.%w+$", "")
    end
    name = name:gsub("^%.+", "")
    return name:sub(1, 64)
end

local function listImages()
    local result = {}
    if not (listfiles and isfolder and isfolder(IMAGE_FOLDER)) then return result end
    local ok, files = pcall(listfiles, IMAGE_FOLDER)
    if not ok or type(files) ~= "table" then return result end

    for _, path in ipairs(files) do
        local name = tostring(path):match("([^/\\]+)$")
        if name then
            local low = name:lower()
            if low:match("%.png$") or low:match("%.jpe?g$") or low:match("%.gif$") then
                table.insert(result, name)
            end
        end
    end
    table.sort(result, function(a, b) return a:lower() < b:lower() end)
    return result
end

local function saveImage(rawName, cur)
    if not (writefile and ensureFolder(IMAGE_FOLDER)) then
        return nil, "executor без writefile/makefolder"
    end

    local data, ext = cur.data, cur.ext
    if not data and cur.id then
        local bytes = fetchBytes("https://assetdelivery.roblox.com/v1/asset/?id=" .. cur.id)
        if bytes then
            local e = detectExt(bytes)
            if e then
                data, ext = bytes, e
                cur.data, cur.ext = bytes, e
            end
        end
        if not data then
            return nil, "ID скачать не удалось, используй ссылку на файл"
        end
    end
    if not data then
        return nil, "нет изображения: сначала вставь ссылку или ID"
    end

    local name = sanitizeName(rawName)
    if name == "" then
        name = "image_" .. os.date("%Y%m%d_%H%M%S")
    end

    local fileName = name .. "." .. ext
    local ok, err = pcall(writefile, IMAGE_FOLDER .. "/" .. fileName, data)
    if not ok then return nil, "writefile: " .. tostring(err) end
    return fileName
end

--------------------------------------------------------------------------------
-- 2. Кастомизация (6 граней: верх, низ, 4 бока)
--------------------------------------------------------------------------------
local sideFrames = setmetatable({}, { __mode = "k" }) -- [Frame] = true (цвет меняется при анимации)
local animLabels = setmetatable({}, { __mode = "k" }) -- [ImageLabel] = true (кадры GIF)
local lastAnimToken = nil

local function currentEdgeColor()
    local a = config.Anim
    if a and a.colors[a.index] then return a.colors[a.index] end
    return config.FrameColor
end

local function createSurfaceGui(face, guiName, isFrameOnly)
    local surfaceGui = Instance.new("SurfaceGui")
    surfaceGui.Name = guiName
    surfaceGui.Face = face
    surfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
    surfaceGui.PixelsPerStud = 70

    if isFrameOnly then
        local frame = Instance.new("Frame")
        frame.Name = EDGE_FRAME_NAME
        frame.Size = UDim2.new(1, 0, 1, 0)
        frame.BackgroundColor3 = currentEdgeColor()
        frame.BackgroundTransparency = config.FrameVisible and 0 or 1
        frame.BorderSizePixel = 0
        frame.Parent = surfaceGui
    else
        local imageLabel = Instance.new("ImageLabel")
        imageLabel.Name = IMAGE_NAME
        imageLabel.Size = UDim2.new(1, 0, 1, 0)
        imageLabel.AnchorPoint = Vector2.new(0.5, 0.5)
        imageLabel.Position = UDim2.new(0.5, 0, 0.5, 0)
        imageLabel.BackgroundTransparency = 1
        imageLabel.ImageTransparency = 0
        imageLabel.ScaleType = IMAGE_SCALE_TYPE
        imageLabel.Image = ""
        imageLabel.Visible = false
        imageLabel.Parent = surfaceGui

        for _, posConfig in pairs(TEXT_POSITIONS) do
            local f = Instance.new("Frame")
            f.Size = UDim2.new(1, 0, 0.4, 0)
            f.AnchorPoint = Vector2.new(0.5, 0.5)
            f.Position = posConfig.Position
            f.BackgroundTransparency = 1
            f.Rotation = posConfig.Rotation
            f.Parent = surfaceGui

            local textLabel = Instance.new("TextLabel")
            textLabel.Name = "CustomTextLabel"
            textLabel.Size = UDim2.new(1, 0, 1, 0)
            textLabel.AnchorPoint = Vector2.new(0.5, 0.5)
            textLabel.Position = UDim2.new(0.5, 0, 0.5, 0)
            textLabel.BackgroundTransparency = 1
            textLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
            textLabel.TextSize = 55
            textLabel.Font = Enum.Font.GothamBold
            textLabel.Parent = f
        end
    end

    return surfaceGui
end

local function snapshotOriginal(model)
    if originals[model] then return end
    local snap = { parts = {} }
    for _, d in ipairs(model:GetDescendants()) do
        if d:IsA("BasePart") then
            snap.parts[d] = { Color = d.Color, Transparency = d.Transparency }
        end
    end
    originals[model] = snap
end

local function revertModel(model)
    local snap = originals[model]
    if not snap then return end

    local guiNames = {GUI_NAME_TOP, GUI_NAME_BOTTOM, GUI_NAME_FRAME_FRONT, GUI_NAME_FRAME_BACK, GUI_NAME_FRAME_LEFT, GUI_NAME_FRAME_RIGHT}
    for _, d in ipairs(model:GetDescendants()) do
        if d:IsA("SurfaceGui") and table.find(guiNames, d.Name) then
            for _, child in ipairs(d:GetDescendants()) do
                if child:IsA("ImageLabel") then
                    animLabels[child] = nil
                elseif child:IsA("Frame") and child.Name == EDGE_FRAME_NAME then
                    sideFrames[child] = nil
                end
            end
            d:Destroy()
        end
    end
	
    originals[model] = nil
end

local function applyToModel(model)
    if not model.Parent then return end

    snapshotOriginal(model)
    local snap = originals[model]

    -- Пока применена картинка (и включён тумблер), вся паллета прозрачная
    local hide = config.TransparentPallet and config.ImageId ~= ""

    local mainPart = nil
    for _, d in ipairs(model:GetDescendants()) do
        if d:IsA("BasePart") then
            local orig = snap.parts[d]
            if not orig then
                -- деталь появилась после первого снимка: запоминаем её исходные значения
                orig = { Color = d.Color, Transparency = d.Transparency }
                snap.parts[d] = orig
            end
            d.Color = config.Color
            d.Transparency = hide and 1 or orig.Transparency
            if not mainPart or d.Size.Magnitude > mainPart.Size.Magnitude then
                mainPart = d
            end
        end
    end
    if not mainPart then return end

    local guis = {
        [GUI_NAME_TOP] = { face = Enum.NormalId.Top, frameOnly = false, obj = mainPart:FindFirstChild(GUI_NAME_TOP) },
        [GUI_NAME_BOTTOM] = { face = Enum.NormalId.Bottom, frameOnly = false, obj = mainPart:FindFirstChild(GUI_NAME_BOTTOM) },
        [GUI_NAME_FRAME_FRONT] = { face = Enum.NormalId.Front, frameOnly = true, obj = mainPart:FindFirstChild(GUI_NAME_FRAME_FRONT) },
        [GUI_NAME_FRAME_BACK] = { face = Enum.NormalId.Back, frameOnly = true, obj = mainPart:FindFirstChild(GUI_NAME_FRAME_BACK) },
        [GUI_NAME_FRAME_LEFT] = { face = Enum.NormalId.Left, frameOnly = true, obj = mainPart:FindFirstChild(GUI_NAME_FRAME_LEFT) },
        [GUI_NAME_FRAME_RIGHT] = { face = Enum.NormalId.Right, frameOnly = true, obj = mainPart:FindFirstChild(GUI_NAME_FRAME_RIGHT) }
    }

    local anim = config.Anim
    local shownImage = (anim and anim.frames[anim.index]) or config.ImageId

    for name, data in pairs(guis) do
        for _, d in ipairs(model:GetDescendants()) do
            if d.Name == name and d:IsA("SurfaceGui") and d ~= data.obj then
                d:Destroy()
            end
        end

        if not data.obj or not data.obj.Parent then
            data.obj = createSurfaceGui(data.face, name, data.frameOnly)
            data.obj.Parent = mainPart
        end

        if data.frameOnly then
            local frame = data.obj:FindFirstChild(EDGE_FRAME_NAME)
            if not frame then
                frame = Instance.new("Frame")
                frame.Name = EDGE_FRAME_NAME
                frame.Size = UDim2.new(1, 0, 1, 0)
                frame.BorderSizePixel = 0
                frame.Parent = data.obj
            end
            frame.BackgroundColor3 = currentEdgeColor()
            frame.BackgroundTransparency = config.FrameVisible and 0 or 1
            sideFrames[frame] = true
        else
            for _, d in ipairs(data.obj:GetDescendants()) do
                if d.Name == "CustomTextLabel" and d:IsA("TextLabel") then
                    d.Text = config.Text
                                elseif d.Name == IMAGE_NAME and d:IsA("ImageLabel") then
                    if config.ImageId ~= "" then
                        d.Image = shownImage
                        d.Visible = true
                        if anim then
                            animLabels[d] = true
                        else
                            animLabels[d] = nil
                        end
                    else
                        d.Image = ""
                        d.Visible = false
                        animLabels[d] = nil
                    end
                end
            end
        end
    end
end

-- Анимация GIF: переключает Image у всех подписанных ImageLabel и цвет рамок.
-- Кадры заранее прогружены, цикл замкнут (последний кадр -> первый) без пауз.
local animConn = nil

local function stopAnim()
    if animConn then
        animConn:Disconnect()
        animConn = nil
    end
    if animTask then
        task.cancel(animTask)
        animTask = nil
    end
    lastAnimToken = nil
    table.clear(animLabels)
    table.clear(sideFrames)
end

local function collectAnimTargets()
    table.clear(animLabels)
    table.clear(sideFrames)
    if not currentContainer or not config.Anim then return end

    for _, obj in ipairs(currentContainer:GetDescendants()) do
        if obj:IsA("ImageLabel") and obj.Name == IMAGE_NAME and config.ImageId ~= "" then
            animLabels[obj] = true
        elseif obj:IsA("Frame") and obj.Name == EDGE_FRAME_NAME then
            sideFrames[obj] = true
        end
    end
end

local function setAnimFrame(i)
    local a = config.Anim
    if not a or unloaded then return end

    local count = #a.frames
    if count == 0 then return end
    i = ((i - 1) % count) + 1
    a.index = i

    local hasLiveLabel = false
    for label in pairs(animLabels) do
        if label.Parent then
            hasLiveLabel = true
            break
        else
            animLabels[label] = nil
        end
    end

    if not hasLiveLabel and config.ImageId ~= "" then
        collectAnimTargets()
    end

    local img = a.frames[i]
    local col = a.colors[i] or config.FrameColor

    for label in pairs(animLabels) do
        if label.Parent then
            label.Image = img
        else
            animLabels[label] = nil
        end
    end

    for frame in pairs(sideFrames) do
        if frame.Parent then
            if config.FrameVisible then
                frame.BackgroundColor3 = col
            end
        else
            sideFrames[frame] = nil
        end
    end
end

local animTask = nil

local function startAnim()
    local a = config.Anim
    if not a or #a.frames < 2 then
        stopAnim()
        if animTask then
            task.cancel(animTask)
            animTask = nil
        end
        return
    end

    if animTask then
        task.cancel(animTask)
        animTask = nil
    end

    stopAnim()
    lastAnimToken = a
    collectAnimTargets()

    local token = a
    animTask = task.spawn(function()
        while not unloaded and config.Anim == token do
            local cur = config.Anim
            if not cur or #cur.frames < 2 then break end

            local nextIdx = (cur.index % #cur.frames) + 1
            local delaySec = math.max(0.03, cur.delays[cur.index] or 0.1)
            task.wait(delaySec)

            if unloaded or config.Anim ~= token then break end
            setAnimFrame(nextIdx)
        end
        animTask = nil
    end)
end

local pending = {}
local function schedule(model)
    if pending[model] then return end
    pending[model] = true
    task.defer(function()
        pending[model] = nil
        if not unloaded and model.Parent then
            applyToModel(model)
        end
    end)
end

local function refreshAllPallets()
    if not currentContainer then return end
    for _, obj in ipairs(currentContainer:GetDescendants()) do
        if isPalletModel(obj) and getPalletRoot(obj, currentContainer) == obj then
            applyToModel(obj)
        end
    end
    -- Если анимация должна идти, но Heartbeat отключён — перезапускаем
    if config.Anim and not animConn and not unloaded then
        startAnim()
    end
end

local function revertAll()
    for model, _ in pairs(originals) do
        if model and model.Parent then
            revertModel(model)
        end
    end
    table.clear(originals)
end

local function connectContainer()
    connectToken += 1
    local myToken = connectToken

    for _, conn in ipairs(connections) do
        conn:Disconnect()
    end
    table.clear(connections)

    revertAll()
    currentContainer = nil

    local container = Workspace
    if config.OnlyMyToys then
        local folderName = localPlayer.Name .. "SpawnedInToys"
        container = Workspace:FindFirstChild(folderName) or Workspace:WaitForChild(folderName, 5)
    end

    if unloaded or myToken ~= connectToken then return end
    if not container then return end

    currentContainer = container
    refreshAllPallets()

    table.insert(connections, container.DescendantAdded:Connect(function(obj)
        if obj:IsA("Model") or obj:IsA("BasePart") then
            local root = getPalletRoot(obj, container)
            if root then
                schedule(root)
            end
        end
    end))

    table.insert(connections, container.DescendantRemoving:Connect(function(obj)
        if originals[obj] then
            originals[obj] = nil
        end
    end))
end

--------------------------------------------------------------------------------
-- 3. Интерфейс
--------------------------------------------------------------------------------
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "PalletCustomizerGui"
screenGui.ResetOnSpawn = false
pcall(function() screenGui.Parent = CoreGui end)
if not screenGui.Parent then screenGui.Parent = localPlayer:WaitForChild("PlayerGui") end

local function createCorner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 6)
    c.Parent = parent
end

local function createBox(y, placeholder, text, textSize)
    local box = Instance.new("TextBox")
    box.Size = UDim2.new(0.9, 0, 0, 32)
    box.Position = UDim2.new(0.05, 0, 0, y)
    box.BackgroundColor3 = Color3.fromRGB(45, 45, 50)
    box.TextColor3 = Color3.fromRGB(255, 255, 255)
    box.PlaceholderText = placeholder
    box.Text = text or ""
    box.Font = Enum.Font.Gotham
    box.TextSize = textSize or 12
    box.ClearTextOnFocus = false
    createCorner(box)
    return box
end

local function createButton(x, y, w, h, text, color, textSize)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(w, 0, 0, h)
    btn.Position = UDim2.new(x, 0, 0, y)
    btn.BackgroundColor3 = color
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Text = text
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = textSize or 11
    createCorner(btn)
    return btn
end

local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 260, 0, 396)
mainFrame.Position = UDim2.new(0.05, 0, 0.2, 0)
mainFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.Draggable = true
mainFrame.Parent = screenGui
createCorner(mainFrame, 8)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 30)
title.BackgroundTransparency = 1
title.Text = "Pallet Customizer Pro  [" .. MENU_KEY.Name .. "]"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.Parent = mainFrame

local textInput = createBox(38, "Введите текст...", config.Text)
textInput.Parent = mainFrame

local imageInput = createBox(78, "ID или ссылка PNG/JPG/GIF, затем Enter", "", 10)
imageInput.Parent = mainFrame

local statusLabel = Instance.new("TextLabel")
statusLabel.Size = UDim2.new(0.9, 0, 0, 26)
statusLabel.Position = UDim2.new(0.05, 0, 0, 112)
statusLabel.BackgroundTransparency = 1
statusLabel.Text = ""
statusLabel.TextColor3 = Color3.fromRGB(180, 180, 180)
statusLabel.Font = Enum.Font.Gotham
statusLabel.TextSize = 10
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.TextYAlignment = Enum.TextYAlignment.Top
statusLabel.TextWrapped = true
statusLabel.Parent = mainFrame

local nameInput = createBox(142, "Имя для сохранения (без .png)", "", 11)
nameInput.Size = UDim2.new(0.9, 0, 0, 28)
nameInput.Parent = mainFrame

local dropdownBtn = createButton(0.05, 176, 0.9, 28, "", Color3.fromRGB(45, 45, 50), 11)
dropdownBtn.Font = Enum.Font.Gotham
dropdownBtn.TextTruncate = Enum.TextTruncate.AtEnd
dropdownBtn.Parent = mainFrame

local saveBtn = createButton(0.05, 210, 0.42, 28, "Сохранить", Color3.fromRGB(50, 150, 80), 11)
saveBtn.Parent = mainFrame

local loadBtn = createButton(0.53, 210, 0.42, 28, "Загрузить", Color3.fromRGB(70, 110, 200), 11)
loadBtn.Parent = mainFrame

local LIST_ROW = 24
local listFrame = Instance.new("ScrollingFrame")
listFrame.Size = UDim2.new(0.9, 0, 0, LIST_ROW)
listFrame.Position = UDim2.new(0.05, 0, 0, 206)
listFrame.BackgroundColor3 = Color3.fromRGB(38, 38, 44)
listFrame.BorderSizePixel = 0
listFrame.ScrollBarThickness = 4
listFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
listFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
listFrame.ZIndex = 50
listFrame.Visible = false
listFrame.Parent = mainFrame
createCorner(listFrame, 6)

local listLayout = Instance.new("UIListLayout")
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = listFrame

local colorInput = createBox(246, "RGB (например: 234, 215, 198)", "234, 215, 198")
colorInput.Parent = mainFrame

local toggleBtn = createButton(0.05, 286, 0.42, 30, "Only My Toys: ON", Color3.fromRGB(50, 150, 80), 10)
toggleBtn.Parent = mainFrame

local transBtn = createButton(0.53, 286, 0.42, 30, "Transparent: ON", Color3.fromRGB(50, 150, 80), 10)
transBtn.Parent = mainFrame

local resetBtn = createButton(0.05, 322, 0.42, 30, "Сбросить дефолт", Color3.fromRGB(180, 100, 50), 11)
resetBtn.Parent = mainFrame

local sidesBtn = createButton(0.53, 322, 0.42, 30, "Borders: ON", Color3.fromRGB(50, 150, 80), 11)
sidesBtn.Parent = mainFrame

local unloadBtn = createButton(0.05, 358, 0.9, 28, "Unload", Color3.fromRGB(170, 50, 50), 12)
unloadBtn.Parent = mainFrame

--------------------------------------------------------------------------------
-- 4. Логика UI
--------------------------------------------------------------------------------
local GRAY = Color3.fromRGB(180, 180, 180)
local GREEN = Color3.fromRGB(120, 200, 120)
local ORANGE = Color3.fromRGB(220, 140, 60)
local RED = Color3.fromRGB(220, 90, 90)

local function bind(signal, fn)
    local c = signal:Connect(fn)
    table.insert(allConnections, c)
    return c
end

local settingBox = false
local imageToken = 0

-- Текущая картинка: байты и расширение (для сохранения) либо ID
local current = { data = nil, ext = nil, id = nil }
local selectedName = nil

local function setStatus(text, color)
    statusLabel.Text = text
    statusLabel.TextColor3 = color or GRAY
end

-- Контекст долгих операций: уступает кадр и прерывает работу, если ввод сменился
local function makeCtx(token)
    local ctx = {}
    local lastYield = os.clock()
    ctx.yield = function()
        if os.clock() - lastYield < 0.02 then return end
        task.wait()
        lastYield = os.clock()
        if unloaded or token ~= imageToken then error("__cancel", 0) end
    end
    ctx.progress = function(text)
        if token == imageToken then setStatus(text, GRAY) end
    end
    return ctx
end

-- Выполняет fn в pcall: "cancel" при отмене, иначе результаты fn или nil, причина
local function guarded(fn, ...)
    local ok, a, b, c, d, e = pcall(fn, ...)
    if not ok then
        if tostring(a):find("__cancel", 1, true) then return "cancel" end
        return nil, tostring(a)
    end
    return a, b, c, d, e
end

local function setColor(color, updateBox)
    config.Color = color
    if updateBox then
        settingBox = true
        colorInput.Text = string.format("%d, %d, %d",
            math.round(color.R * 255),
            math.round(color.G * 255),
            math.round(color.B * 255))
        settingBox = false
    end
    refreshAllPallets()
end

local function clearImage()
    config.ImageId = ""
    config.Anim = nil
    config.FrameVisible = false
    config.FrameColor = Color3.fromRGB(255, 255, 255)
    stopAnim()   -- очищает animConn, lastAnimToken, animLabels, sideFrames
    current.data, current.ext, current.id = nil, nil, nil
end

local function applyImageResult(res)
    stopAnim()
    config.ImageId = res.asset
    config.Anim = res.anim
    if res.anim then res.anim.index = 1 end
    config.FrameVisible = true
    config.FrameColor = res.color or Color3.fromRGB(150, 150, 150)
    refreshAllPallets()
    if res.anim then
        startAnim()
    end
end


local function describe(res)
    if res.anim then
        return string.format("GIF · %d кадров · цвет рамок по кадрам", #res.anim.frames), GREEN
    end
    if res.color then
        local c = res.color
        return string.format("OK · цвет: %d, %d, %d",
            math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255)), GREEN
    end
    return "OK (цвет не определён: " .. tostring(res.note or "?") .. ")", ORANGE
end

-- ---------- Выпадающий список ----------
local function updateDropdownText()
    dropdownBtn.Text = "  " .. (selectedName or "Выбери файл...") .. "  ▼"
end

local function rebuildList()
    for _, c in ipairs(listFrame:GetChildren()) do
        if c:IsA("TextButton") or c:IsA("TextLabel") then
            c:Destroy()
        end
    end

    local files = listImages()

    if #files == 0 then
        local empty = Instance.new("TextLabel")
        empty.Size = UDim2.new(1, 0, 0, LIST_ROW)
        empty.BackgroundTransparency = 1
        empty.Text = "(папка пуста)"
        empty.TextColor3 = GRAY
        empty.Font = Enum.Font.Gotham
        empty.TextSize = 11
        empty.ZIndex = 51
        empty.Parent = listFrame
    end

    for i, name in ipairs(files) do
        local item = Instance.new("TextButton")
        item.Size = UDim2.new(1, 0, 0, LIST_ROW)
        item.LayoutOrder = i
        item.BackgroundColor3 = (name == selectedName) and Color3.fromRGB(60, 60, 75) or Color3.fromRGB(38, 38, 44)
        item.BorderSizePixel = 0
        item.Text = "  " .. name
        item.TextColor3 = Color3.fromRGB(255, 255, 255)
        item.Font = Enum.Font.Gotham
        item.TextSize = 11
        item.TextXAlignment = Enum.TextXAlignment.Left
        item.TextTruncate = Enum.TextTruncate.AtEnd
        item.ZIndex = 51
        item.Parent = listFrame

        item.MouseButton1Click:Connect(function()
            selectedName = name
            updateDropdownText()
            listFrame.Visible = false
        end)
    end

    listFrame.Size = UDim2.new(0.9, 0, 0, math.max(1, math.min(#files, 5)) * LIST_ROW)
end

bind(dropdownBtn.MouseButton1Click, function()
    if listFrame.Visible then
        listFrame.Visible = false
    else
        rebuildList()
        listFrame.Visible = true
    end
end)

updateDropdownText()

-- ---------- Загрузка картинки (ID / ссылка) ----------
local function resolveImage(input)
    imageToken += 1
    local myToken = imageToken
    local ctx = makeCtx(myToken)

    local kind, value = parseInput(input)
    if not kind then
        clearImage()
        refreshAllPallets()
        if input:match("%S") then
            setStatus("Не распознано: нужен ID или ссылка", ORANGE)
        else
            setStatus("", GRAY)
        end
        return
    end

    setStatus("Загрузка...", GRAY)

    task.spawn(function()
        local res, err, newData, newExt, newId = guarded(function()
            if kind == "content" then
                return { asset = value, note = "нет файла для анализа" }
            elseif kind == "url" then
                ctx.progress("Скачивание...")
                local data, e1 = fetchBytes(value)
                if not data then return nil, e1 end
                local ext, why = detectExt(data)
                if not ext then return nil, why end
                local r, e2 = prepareFromBytes(data, ext, hashString(value), ctx)
                if not r then return nil, e2 end
                return r, nil, data, ext
            else
                -- ID: сначала как изображение, затем как превью ассета
                -- (превью работает и с ID декалей, которые rbxassetid:// не грузит)
                local content
                for _, c in ipairs({
                    "rbxassetid://" .. value,
                    "rbxthumb://type=Asset&id=" .. value .. "&w=420&h=420",
                }) do
                    if testLoad(c) then
                        content = c
                        break
                    end
                end
                if not content then
                    return nil, "ассет не загрузился (неверный ID, модерация или не картинка)"
                end

                local r = { asset = content }
                ctx.progress("Анализ цвета...")
                local bytes = fetchBytes("https://assetdelivery.roblox.com/v1/asset/?id=" .. value)
                local ext = bytes and detectExt(bytes)
                if bytes and ext and ext ~= "gif" then
                    r.color, r.note = dominantColor(bytes, ext, ctx)
                    return r, nil, bytes, ext, value
                end
                r.note = "не удалось скачать файл по ID"
                return r, nil, nil, nil, value
            end
        end)

        if res == "cancel" or unloaded or myToken ~= imageToken then return end

        if res then
            current.data, current.ext, current.id = newData, newExt, newId
            applyImageResult(res)
            setStatus(describe(res))
        else
            clearImage()
            refreshAllPallets()
            setStatus(err or "ошибка", RED)
            warn("[PalletCustomizer] " .. tostring(err))
        end
    end)
end

-- ---------- Сохранить / Загрузить из PalletImages ----------
local function loadSelected()
    if not selectedName then
        setStatus("Выбери файл в списке", ORANGE)
        return
    end

    imageToken += 1
    local myToken = imageToken
    local ctx = makeCtx(myToken)
    setStatus("Чтение файла...", GRAY)

    task.spawn(function()
        local fileName = selectedName
        local path = IMAGE_FOLDER .. "/" .. fileName
        if not (isfile and readfile and isfile(path)) then
            setStatus("Файл не найден: " .. fileName, RED)
            return
        end

        local ok, data = pcall(readfile, path)
        if not ok or type(data) ~= "string" then
            setStatus("Не удалось прочитать файл", RED)
            return
        end

        local ext, why = detectExt(data)
        if not ext then
            setStatus(why, RED)
            return
        end

        local res, err = guarded(prepareFromBytes, data, ext, hashString(data) .. "_" .. #data, ctx)
        if res == "cancel" or unloaded or myToken ~= imageToken then return end

        if not res then
            setStatus(err or "ошибка", RED)
            return
        end

        current.data, current.ext, current.id = data, ext, nil
        applyImageResult(res)
        local text, color = describe(res)
        setStatus("Загружено: " .. fileName .. " · " .. text, color)
    end)
end

bind(saveBtn.MouseButton1Click, function()
    local fileName, err = saveImage(nameInput.Text, current)
    if fileName then
        selectedName = fileName
        updateDropdownText()
        setStatus("Сохранено: " .. IMAGE_FOLDER .. "/" .. fileName, GREEN)
    else
        setStatus(err, ORANGE)
    end
end)

bind(loadBtn.MouseButton1Click, loadSelected)

-- ---------- Остальные обработчики ----------
bind(textInput:GetPropertyChangedSignal("Text"), function()
    config.Text = textInput.Text
    refreshAllPallets()
end)

-- Картинка применяется по Enter / потере фокуса, чтобы не качать ссылку на каждую букву
bind(imageInput.FocusLost, function()
    resolveImage(imageInput.Text)
end)

bind(colorInput:GetPropertyChangedSignal("Text"), function()
    if settingBox then return end
    local r, g, b = colorInput.Text:match("(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
    if r and g and b then
        setColor(Color3.fromRGB(
            math.clamp(tonumber(r), 0, 255),
            math.clamp(tonumber(g), 0, 255),
            math.clamp(tonumber(b), 0, 255)
        ), false)
    end
end)

bind(toggleBtn.MouseButton1Click, function()
    config.OnlyMyToys = not config.OnlyMyToys
    if config.OnlyMyToys then
        toggleBtn.Text = "Only My Toys: ON"
        toggleBtn.BackgroundColor3 = Color3.fromRGB(50, 150, 80)
    else
        toggleBtn.Text = "Only My Toys: OFF"
        toggleBtn.BackgroundColor3 = Color3.fromRGB(150, 50, 50)
    end
    connectContainer()
end)

bind(transBtn.MouseButton1Click, function()
    config.TransparentPallet = not config.TransparentPallet
    if config.TransparentPallet then
        transBtn.Text = "Transparent: ON"
        transBtn.BackgroundColor3 = Color3.fromRGB(50, 150, 80)
    else
        transBtn.Text = "Transparent: OFF"
        transBtn.BackgroundColor3 = Color3.fromRGB(150, 50, 50)
    end
    refreshAllPallets()
end)

bind(resetBtn.MouseButton1Click, function()
    imageToken += 1
    setColor(DEFAULT_COLOR, true)
    textInput.Text = ""
    config.Text = ""
    imageInput.Text = ""
    clearImage()
    setStatus("", GRAY)
    refreshAllPallets()
end)

bind(sidesBtn.MouseButton1Click, function()
    config.FrameVisible = not config.FrameVisible
    if config.FrameVisible then
        sidesBtn.Text = "Borders: ON"
        sidesBtn.BackgroundColor3 = Color3.fromRGB(50, 150, 80)
    else
        sidesBtn.Text = "Borders: OFF"
        sidesBtn.BackgroundColor3 = Color3.fromRGB(150, 50, 50)
    end
    refreshAllPallets()
end)

-- ---------- Unload и клавиша меню ----------
local function unload()
    if unloaded then return end
    unloaded = true
    imageToken += 1
    stopAnim()

    for _, c in ipairs(allConnections) do pcall(function() c:Disconnect() end) end
    table.clear(allConnections)
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    table.clear(connections)

    -- возвращаем цвет и прозрачность паллет, удаляем все SurfaceGui
    pcall(revertAll)
    pcall(function() screenGui:Destroy() end)

    local g = (getgenv and getgenv()) or _G
    if g.__PalletCustomizer and g.__PalletCustomizer.Unload == unload then
        g.__PalletCustomizer = nil
    end
end

bind(unloadBtn.MouseButton1Click, unload)

bind(UserInputService.InputBegan, function(input)
    if input.KeyCode == MENU_KEY then
        mainFrame.Visible = not mainFrame.Visible
    end
end)

genv.__PalletCustomizer = { Unload = unload }

task.spawn(connectContainer)