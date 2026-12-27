
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local CUSTOM_RULES = false
local SHOW_THINKING_ON_ENEMY_TURN = false
local SHOW_THINKING_WHILE_SEARCHING = true

local function log(...)
    print("[ChessHelper]", ...)
end

local function warnLog(...)
    warn("[ChessHelper]", ...)
end

local chessUI = playerGui:WaitForChild("ChessUI", 30)
if not chessUI then warnLog("ChessUI not found"); return end

local root = chessUI:WaitForChild("Root", 10)
if not root then warnLog("Root not found"); return end

local boardFrame = root:WaitForChild("Board", 10)
if not boardFrame then warnLog("Board not found"); return end

local piecesFrame = boardFrame:WaitForChild("Pieces", 10)
if not piecesFrame then warnLog("Pieces not found"); return end

local PIECE_BY_IMG = {
    ["rbxassetid://108253639129512"] = "K",
    ["rbxassetid://128494764910602"] = "Q",
    ["rbxassetid://133288029788689"] = "R",
    ["rbxassetid://85269847273836"] = "B",
    ["rbxassetid://111025513068016"] = "N",
    ["rbxassetid://130108347060797"] = "P",
    ["rbxassetid://99364349373891"] = "k",
    ["rbxassetid://87797543393819"] = "q",
    ["rbxassetid://92908975354335"] = "r",
    ["rbxassetid://72796651173850"] = "b",
    ["rbxassetid://104573159846789"] = "n",
    ["rbxassetid://71167246324478"] = "p",
}

local VALUES = { P = 100, N = 320, B = 330, R = 500, Q = 900, K = 0 }
local PST = {
    P = {0,0,0,0,0,0,0,0, 50,50,50,50,50,50,50,50, 10,10,20,30,30,20,10,10, 5,5,10,25,25,10,5,5, 0,0,0,20,20,0,0,0, 5,-5,-10,0,0,-10,-5,5, 5,10,10,-20,-20,10,10,5, 0,0,0,0,0,0,0,0},
    N = {-50,-40,-30,-30,-30,-30,-40,-50, -40,-20,0,0,0,0,-20,-40, -30,0,10,15,15,10,0,-30, -30,5,15,20,20,15,5,-30, -30,0,15,20,20,15,0,-30, -30,5,10,15,15,10,5,-30, -40,-20,0,5,5,0,-20,-40, -50,-40,-30,-30,-30,-30,-40,-50},
    B = {-20,-10,-10,-10,-10,-10,-10,-20, -10,0,0,0,0,0,0,-10, -10,0,5,10,10,5,0,-10, -10,5,5,10,10,5,5,-10, -10,0,10,10,10,10,0,-10, -10,10,10,10,10,10,10,-10, -10,5,0,0,0,0,5,-10, -20,-10,-10,-10,-10,-10,-10,-20},
    R = {0,0,0,0,0,0,0,0, 5,10,10,10,10,10,10,5, -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5, 0,0,0,5,5,0,0,0},
    Q = {-20,-10,-10,-5,-5,-10,-10,-20, -10,0,0,0,0,0,0,-10, -10,0,5,5,5,5,0,-10, -5,0,5,5,5,5,0,-5, 0,0,5,5,5,5,0,-5, -10,5,5,5,5,5,0,-10, -10,0,5,0,0,0,0,-10, -20,-10,-10,-5,-5,-10,-10,-20},
    K = {-30,-40,-40,-50,-50,-40,-40,-30, -30,-40,-40,-50,-50,-40,-40,-30, -30,-40,-40,-50,-50,-40,-40,-30, -30,-40,-40,-50,-50,-40,-40,-30, -20,-30,-30,-40,-40,-30,-30,-20, -10,-20,-20,-20,-20,-20,-20,-10, 20,20,0,0,0,0,20,20, 20,30,10,0,0,10,30,20},
}

local KNIGHT_D = {{1,2},{2,1},{2,-1},{1,-2},{-1,-2},{-2,-1},{-2,1},{-1,2}}
local KING_D = {{1,0},{1,1},{0,1},{-1,1},{-1,0},{-1,-1},{0,-1},{1,-1}}
local BISHOP_D = {{1,1},{1,-1},{-1,1},{-1,-1}}
local ROOK_D = {{1,0},{-1,0},{0,1},{0,-1}}

local function fileOf(i) return i % 8 end
local function rankOf(i) return math.floor(i / 8) end
local function sq(f, r) return r * 8 + f end
local function isWhitePiece(p) return p ~= nil and p ~= "" and p:upper() == p end
local function colorOf(p) return isWhitePiece(p) and "w" or "b" end
local function enemySide(c) return c == "w" and "b" or "w" end
local function squareName(i)
    return string.char(97 + fileOf(i)) .. tostring(rankOf(i) + 1)
end

local Engine = {}

function Engine.NewState()
    return { b = {}, side = "w", castling = "KQkq", ep = -1 }
end

function Engine.IsAttacked(st, target, bySide)
    if target < 0 or target > 63 then return false end

    local b = st.b
    local tf, tr = fileOf(target), rankOf(target)
    local pr = bySide == "w" and (tr - 1) or (tr + 1)

    if pr >= 0 and pr < 8 then
        for _, df in ipairs({-1, 1}) do
            local nf = tf + df
            if nf >= 0 and nf < 8 and b[sq(nf, pr)] == (bySide == "w" and "P" or "p") then
                return true
            end
        end
    end

    for _, d in ipairs(KNIGHT_D) do
        local nf, nr = tf + d[1], tr + d[2]
        if nf >= 0 and nf < 8 and nr >= 0 and nr < 8
            and b[sq(nf, nr)] == (bySide == "w" and "N" or "n") then
            return true
        end
    end

    for _, d in ipairs(KING_D) do
        local nf, nr = tf + d[1], tr + d[2]
        if nf >= 0 and nf < 8 and nr >= 0 and nr < 8
            and b[sq(nf, nr)] == (bySide == "w" and "K" or "k") then
            return true
        end
    end

    for _, d in ipairs(BISHOP_D) do
        local nf, nr = tf + d[1], tr + d[2]
        while nf >= 0 and nf < 8 and nr >= 0 and nr < 8 do
            local p = b[sq(nf, nr)]
            if p ~= "" then
                if colorOf(p) == bySide then
                    local u = p:upper()
                    if u == "B" or u == "Q" then return true end
                end
                break
            end
            nf = nf + d[1]
            nr = nr + d[2]
        end
    end

    for _, d in ipairs(ROOK_D) do
        local nf, nr = tf + d[1], tr + d[2]
        while nf >= 0 and nf < 8 and nr >= 0 and nr < 8 do
            local p = b[sq(nf, nr)]
            if p ~= "" then
                if colorOf(p) == bySide then
                    local u = p:upper()
                    if u == "R" or u == "Q" then return true end
                end
                break
            end
            nf = nf + d[1]
            nr = nr + d[2]
        end
    end

    return false
end

local function addMove(moves, from, to, captured, promo, flags)
    table.insert(moves, {
        from = from,
        to = to,
        captured = captured or "",
        promo = promo or "",
        flags = flags or "",
    })
end

local function genPseudo(st, capturesOnly)
    local b = st.b
    local side = st.side
    local moves = {}

    for i = 0, 63 do
        local p = b[i]
        if p ~= "" and colorOf(p) == side then
            local u = p:upper()
            local f, r = fileOf(i), rankOf(i)

            if u == "P" then
                local dir = side == "w" and 1 or -1
                local startRank = side == "w" and 1 or 6
                local promoRank = side == "w" and 7 or 0
                local oneR = r + dir

                if oneR >= 0 and oneR < 8 then
                    local one = sq(f, oneR)
                    if b[one] == "" then
                        if not capturesOnly then
                            if oneR == promoRank then
                                for _, pr in ipairs({"Q","R","B","N"}) do
                                    addMove(moves, i, one, "", side == "w" and pr or pr:lower(), "promo")
                                end
                            else
                                addMove(moves, i, one)
                            end
                        end

                        if r == startRank then
                            local two = sq(f, r + 2 * dir)
                            if b[two] == "" then addMove(moves, i, two, "", "", "double") end
                        end
                    end

                    for _, df in ipairs({-1, 1}) do
                        local nf = f + df
                        if nf >= 0 and nf < 8 then
                            local t = sq(nf, oneR)
                            local tp = b[t]

                            if tp ~= "" and colorOf(tp) ~= side then
                                if oneR == promoRank then
                                    for _, pr in ipairs({"Q","R","B","N"}) do
                                        addMove(moves, i, t, tp, side == "w" and pr or pr:lower(), "promo")
                                    end
                                else
                                    addMove(moves, i, t, tp)
                                end
                            elseif t == st.ep and tp == "" then
                                addMove(moves, i, t, side == "w" and "p" or "P", "", "ep")
                            end
                        end
                    end
                end
            elseif u == "N" or u == "K" then
                local dirs = u == "N" and KNIGHT_D or KING_D
                for _, d in ipairs(dirs) do
                    local nf, nr = f + d[1], r + d[2]
                    if nf >= 0 and nf < 8 and nr >= 0 and nr < 8 then
                        local t = sq(nf, nr)
                        local tp = b[t]
                        if tp == "" then
                            if not capturesOnly then addMove(moves, i, t) end
                        elseif colorOf(tp) ~= side then
                            addMove(moves, i, t, tp)
                        end
                    end
                end
            end

            if u == "B" or u == "R" or u == "Q" then
                local dirs = {}
                if u == "B" or u == "Q" then
                    for _, d in ipairs(BISHOP_D) do table.insert(dirs, d) end
                end
                if u == "R" or u == "Q" then
                    for _, d in ipairs(ROOK_D) do table.insert(dirs, d) end
                end

                for _, d in ipairs(dirs) do
                    local nf, nr = f + d[1], r + d[2]
                    while nf >= 0 and nf < 8 and nr >= 0 and nr < 8 do
                        local t = sq(nf, nr)
                        local tp = b[t]
                        if tp == "" then
                            if not capturesOnly then addMove(moves, i, t) end
                        else
                            if colorOf(tp) ~= side then addMove(moves, i, t, tp) end
                            break
                        end
                        nf = nf + d[1]
                        nr = nr + d[2]
                    end
                end
            end
        end
    end

    if not capturesOnly then
        local b2 = st.b
        local opp = enemySide(side)

        if side == "w" and b2[4] == "K" then
            if st.castling:find("K") and b2[5] == "" and b2[6] == "" and b2[7] == "R"
                and not Engine.IsAttacked(st, 4, opp)
                and not Engine.IsAttacked(st, 5, opp)
                and not Engine.IsAttacked(st, 6, opp) then
                addMove(moves, 4, 6, "", "", "castle")
            end
            if st.castling:find("Q") and b2[3] == "" and b2[2] == "" and b2[1] == "" and b2[0] == "R"
                and not Engine.IsAttacked(st, 4, opp)
                and not Engine.IsAttacked(st, 3, opp)
                and not Engine.IsAttacked(st, 2, opp) then
                addMove(moves, 4, 2, "", "", "castle")
            end
        elseif side == "b" and b2[60] == "k" then
            if st.castling:find("k") and b2[61] == "" and b2[62] == "" and b2[63] == "r"
                and not Engine.IsAttacked(st, 60, opp)
                and not Engine.IsAttacked(st, 61, opp)
                and not Engine.IsAttacked(st, 62, opp) then
                addMove(moves, 60, 62, "", "", "castle")
            end
            if st.castling:find("q") and b2[59] == "" and b2[58] == "" and b2[57] == "" and b2[56] == "r"
                and not Engine.IsAttacked(st, 60, opp)
                and not Engine.IsAttacked(st, 59, opp)
                and not Engine.IsAttacked(st, 58, opp) then
                addMove(moves, 60, 58, "", "", "castle")
            end
        end
    end

    return moves
end

function Engine.Make(st, m)
    local b = st.b
    local undo = {
        captured = b[m.to],
        cf = -1,
        castling = st.castling,
        ep = st.ep,
        moved = b[m.from],
    }
    local p = b[m.from]

    if m.flags == "ep" then
        local capSq = m.to + (st.side == "w" and -8 or 8)
        undo.captured = b[capSq]
        undo.cf = capSq
        b[capSq] = ""
    end

    b[m.to] = m.promo ~= "" and m.promo or p
    b[m.from] = ""

    if m.flags == "castle" then
        if m.to == 6 then b[5] = b[7]; b[7] = ""
        elseif m.to == 2 then b[3] = b[0]; b[0] = ""
        elseif m.to == 62 then b[61] = b[63]; b[63] = ""
        elseif m.to == 58 then b[59] = b[56]; b[56] = "" end
    end

    local c = st.castling
    if p == "K" then c = c:gsub("K", ""):gsub("Q", "")
    elseif p == "k" then c = c:gsub("k", ""):gsub("q", "") end
    if m.from == 7 or m.to == 7 then c = c:gsub("K", "") end
    if m.from == 0 or m.to == 0 then c = c:gsub("Q", "") end
    if m.from == 63 or m.to == 63 then c = c:gsub("k", "") end
    if m.from == 56 or m.to == 56 then c = c:gsub("q", "") end
    st.castling = c

    st.ep = -1
    if m.flags == "double" then st.ep = m.from + (st.side == "w" and 8 or -8) end
    st.side = enemySide(st.side)

    return undo
end

function Engine.Unmake(st, m, undo)
    local b = st.b
    st.side = enemySide(st.side)
    b[m.from] = undo.moved

    if undo.cf >= 0 then
        b[undo.cf] = undo.captured
        b[m.to] = ""
    else
        b[m.to] = undo.captured
    end

    if m.flags == "castle" then
        if m.to == 6 then b[7] = b[5]; b[5] = ""
        elseif m.to == 2 then b[0] = b[3]; b[3] = ""
        elseif m.to == 62 then b[63] = b[61]; b[61] = ""
        elseif m.to == 58 then b[56] = b[59]; b[59] = "" end
    end

    st.castling = undo.castling
    st.ep = undo.ep
end

local function findKing(st, side)
    local k = side == "w" and "K" or "k"
    for i = 0, 63 do
        if st.b[i] == k then return i end
    end
    return -1
end

function Engine.LegalMoves(st)
    local pseudo = genPseudo(st, false)
    local out = {}
    local mySide = st.side

    for _, m in ipairs(pseudo) do
        local undo = Engine.Make(st, m)
        if not Engine.IsAttacked(st, findKing(st, mySide), st.side) then
            table.insert(out, m)
        end
        Engine.Unmake(st, m, undo)
    end

    return out
end

local function mirrorW(i)
    return (7 - rankOf(i)) * 8 + fileOf(i)
end

local function hasNonPawn(st, side)
    for i = 0, 63 do
        local p = st.b[i]
        if p ~= "" and colorOf(p) == side then
            local u = p:upper()
            if u ~= "P" and u ~= "K" then return true end
        end
    end
    return false
end

local function evaluate(st)
    local score = 0
    local b = st.b
    local wPawnFiles = {false,false,false,false,false,false,false,false}
    local bPawnFiles = {false,false,false,false,false,false,false,false}
    local wBishops, bBishops = 0, 0
    local wKing, bKing = -1, -1
    local wMat, bMat = 0, 0
    local wPawnAdv, bPawnAdv = 0, 0

    for i = 0, 63 do
        local p = b[i]
        if p ~= "" then
            local w = isWhitePiece(p)
            local u = p:upper()
            local baseVal = VALUES[u] or 0
            local pstIndex = (w and mirrorW(i) or i) + 1
            local v = baseVal + (PST[u] and PST[u][pstIndex] or 0)
            local f, r = fileOf(i), rankOf(i)

            if w then
                score = score + v
                if u == "P" then
                    wPawnFiles[f + 1] = true
                    wPawnAdv = wPawnAdv + r * 3
                elseif u == "B" then
                    wBishops = wBishops + 1
                elseif u == "K" then
                    wKing = i
                else
                    wMat = wMat + baseVal
                end
            else
                score = score - v
                if u == "P" then
                    bPawnFiles[f + 1] = true
                    bPawnAdv = bPawnAdv + (7 - r) * 3
                elseif u == "B" then
                    bBishops = bBishops + 1
                elseif u == "K" then
                    bKing = i
                else
                    bMat = bMat + baseVal
                end
            end
        end
    end

    score = score + wPawnAdv - bPawnAdv
    if wBishops >= 2 then score = score + 28 end
    if bBishops >= 2 then score = score - 28 end

    for f = 1, 8 do
        if wPawnFiles[f] and not (wPawnFiles[f - 1] or wPawnFiles[f + 1]) then
            score = score - 12
        end
        if bPawnFiles[f] and not (bPawnFiles[f - 1] or bPawnFiles[f + 1]) then
            score = score + 12
        end
    end

    if wKing >= 0 and wMat > 1200 then
        local kf, kr = fileOf(wKing) + 1, rankOf(wKing)
        if kr == 0 then
            local shield = 0
            if wPawnFiles[kf - 1] then shield = shield + 1 end
            if wPawnFiles[kf] then shield = shield + 1 end
            if wPawnFiles[kf + 1] then shield = shield + 1 end
            score = score + shield * 8
            if kf >= 3 and kf <= 6 and shield == 0 then score = score - 20 end
        end
    end

    if bKing >= 0 and bMat > 1200 then
        local kf, kr = fileOf(bKing) + 1, rankOf(bKing)
        if kr == 7 then
            local shield = 0
            if bPawnFiles[kf - 1] then shield = shield + 1 end
            if bPawnFiles[kf] then shield = shield + 1 end
            if bPawnFiles[kf + 1] then shield = shield + 1 end
            score = score - shield * 8
            if kf >= 3 and kf <= 6 and shield == 0 then score = score + 20 end
        end
    end

    return st.side == "w" and score or -score
end

local moveCounter = 0
local maxNodes = 0
local deadline = 0
local abortFn = nil
local killers = {}
local history = {}

local function sameMove(a, b)
    return a and b and a.from == b.from and a.to == b.to and (a.promo or "") == (b.promo or "")
end

local function outOfBudget()
    if abortFn and abortFn() then return true end
    return moveCounter >= maxNodes or os.clock() >= deadline
end

local function moveOrderScore(st, move, kList)
    if move.captured ~= "" then
        local victim = VALUES[move.captured:upper()] or 0
        local attacker = VALUES[(st.b[move.from] or "P"):upper()] or 0
        return 10000 + victim * 10 - attacker
    end
    if move.promo ~= "" then return 9000 + (VALUES[move.promo:upper()] or 0) end
    if kList and sameMove(kList[1], move) then return 8000 end
    if kList and sameMove(kList[2], move) then return 7900 end
    return history[move.from * 64 + move.to] or 0
end

local function quiesce(st, alpha, beta, qd)
    moveCounter = moveCounter + 1
    if abortFn and abortFn() then return alpha end
    if moveCounter % 4000 == 0 then task.wait() end

    local mySide = st.side
    local enemy = enemySide(mySide)
    local ksq = findKing(st, mySide)
    local inCheck = ksq >= 0 and Engine.IsAttacked(st, ksq, enemy) or false
    local stand = evaluate(st)

    if not inCheck then
        if qd >= 5 or stand >= beta or outOfBudget() then return stand end
        if stand > alpha then alpha = stand end
    elseif qd >= 7 or outOfBudget() then
        return stand
    end

    local moves = inCheck and genPseudo(st, false) or genPseudo(st, true)
    table.sort(moves, function(a, b)
        return moveOrderScore(st, a, nil) > moveOrderScore(st, b, nil)
    end)

    local anyLegal = false
    for _, m in ipairs(moves) do
        local undo = Engine.Make(st, m)
        local legal = not Engine.IsAttacked(st, findKing(st, mySide), st.side)

        if legal then
            anyLegal = true
            local score = -quiesce(st, -beta, -alpha, qd + 1)
            Engine.Unmake(st, m, undo)
            if abortFn and abortFn() then return alpha end
            if score >= beta then return beta end
            if score > alpha then alpha = score end
        else
            Engine.Unmake(st, m, undo)
        end

        if outOfBudget() then break end
    end

    if inCheck and not anyLegal then return -100000 + qd end
    return alpha
end

local function search(st, depth, alpha, beta, ply)
    moveCounter = moveCounter + 1
    if abortFn and abortFn() then return alpha end
    if moveCounter % 4000 == 0 then task.wait() end
    if outOfBudget() then return evaluate(st) end

    local mySide = st.side
    local enemy = enemySide(mySide)
    local inCheck = Engine.IsAttacked(st, findKing(st, mySide), enemy)

    if inCheck and ply < 10 then depth = depth + 1 end
    if depth <= 0 then return quiesce(st, alpha, beta, 0) end

    if depth >= 3 and not inCheck and ply > 0
        and math.abs(beta) < 90000 and hasNonPawn(st, mySide) then
        st.side = enemy
        local epSave = st.ep
        st.ep = -1
        local score = -search(st, depth - 3, -beta, -beta + 1, ply + 1)
        st.side = mySide
        st.ep = epSave
        if abortFn and abortFn() then return alpha end
        if score >= beta then return beta end
    end

    local moves = genPseudo(st, false)
    local kList = killers[ply]
    table.sort(moves, function(a, b)
        return moveOrderScore(st, a, kList) > moveOrderScore(st, b, kList)
    end)

    local anyLegal = false
    for _, m in ipairs(moves) do
        local undo = Engine.Make(st, m)
        local legal = not Engine.IsAttacked(st, findKing(st, mySide), st.side)

        if legal then
            anyLegal = true
            local score = -search(st, depth - 1, -beta, -alpha, ply + 1)
            Engine.Unmake(st, m, undo)

            if abortFn and abortFn() then return alpha end
            if score >= beta then
                if m.captured == "" and m.promo == "" then
                    if not killers[ply] then killers[ply] = {} end
                    if not sameMove(killers[ply][1], m) then
                        killers[ply][2] = killers[ply][1]
                        killers[ply][1] = m
                    end
                    local hk = m.from * 64 + m.to
                    history[hk] = (history[hk] or 0) + depth * depth
                end
                return beta
            end
            if score > alpha then alpha = score end
        else
            Engine.Unmake(st, m, undo)
        end

        if outOfBudget() then break end
    end

    if not anyLegal then
        if Engine.IsAttacked(st, findKing(st, mySide), enemy) then
            return -100000 + ply
        end
        return 0
    end
    return alpha
end

function Engine.BestMove(st, maxDepth, nodeCap, timeCap, checkAbort)
    abortFn = checkAbort
    maxNodes = nodeCap or 1500000
    deadline = os.clock() + (timeCap or 2.6)
    moveCounter = 0
    killers = {}
    history = {}

    local rootMoves = Engine.LegalMoves(st)
    if #rootMoves == 0 then abortFn = nil; return nil end
    if #rootMoves == 1 then abortFn = nil; return rootMoves[1] end

    table.sort(rootMoves, function(a, b)
        return moveOrderScore(st, a, nil) > moveOrderScore(st, b, nil)
    end)

    local bestOverall = rootMoves[1]
    for depth = 1, maxDepth do
        local localBest, localScore = nil, -1000000
        local alpha = -1000000
        local completed = true

        for _, m in ipairs(rootMoves) do
            if outOfBudget() then completed = false; break end

            local undo = Engine.Make(st, m)
            local score = -search(st, depth - 1, -1000000, -alpha, 1)
            Engine.Unmake(st, m, undo)

            if abortFn and abortFn() then
                abortFn = nil
                return nil
            end

            if score > localScore then
                localScore = score
                localBest = m
            end
            if score > alpha then alpha = score end
        end

        if completed and localBest then
            bestOverall = localBest
            for idx, m in ipairs(rootMoves) do
                if m == localBest then
                    table.remove(rootMoves, idx)
                    table.insert(rootMoves, 1, m)
                    break
                end
            end
        else
            break
        end

        if math.abs(localScore) > 90000 or outOfBudget() then break end
    end

    abortFn = nil

    for _, m in ipairs(rootMoves) do
        if sameMove(m, bestOverall) then
            return m
        end
    end
    return rootMoves[1]
end

local function getAssetId(image)
    if typeof(image) ~= "string" then return nil end
    local id = image:match("rbxassetid://(%d+)")
    return id and tonumber(id) or tonumber(image)
end

local function posToVisual(pieceObj)
    local boardPos = piecesFrame.AbsolutePosition
    local boardSize = piecesFrame.AbsoluteSize
    if boardSize.X <= 0 or boardSize.Y <= 0 then return nil end

    local center = pieceObj.AbsolutePosition + pieceObj.AbsoluteSize / 2
    local rx = (center.X - boardPos.X) / boardSize.X
    local ry = (center.Y - boardPos.Y) / boardSize.Y
    if rx < 0 or rx >= 1 or ry < 0 or ry >= 1 then return nil end

    return math.floor(rx * 8), math.floor(ry * 8)
end

local BACK_RANK_W = { "R", "N", "B", "Q", "K", "B", "N", "R" }
local BACK_RANK_B = { "r", "n", "b", "q", "k", "b", "n", "r" }

local function detectStartingOrientation(visual)
    local whiteOk, blackOk = true, true
    for x = 0, 7 do
        local backPiece = visual[x][7]
        local pawnPiece = visual[x][6]
        if backPiece ~= BACK_RANK_W[x + 1] or pawnPiece ~= "P" then
            whiteOk = false
        end
        if backPiece ~= BACK_RANK_B[x + 1] or pawnPiece ~= "p" then
            blackOk = false
        end
    end

    if whiteOk and not blackOk then return "w" end
    if blackOk and not whiteOk then return "b" end
    return nil
end

local function detectKingQueenOrientation(visual)
    local leftPiece = visual[3] and visual[3][7]
    local rightPiece = visual[4] and visual[4][7]

    local whiteMatch = (leftPiece == "Q" and rightPiece == "K")
    local blackMatch = (leftPiece == "k" and rightPiece == "q")

    if whiteMatch and not blackMatch then return "w" end
    if blackMatch and not whiteMatch then return "b" end
    return nil
end

local function detectOrientationFallback(visual)
    local startSide = detectStartingOrientation(visual)
    if startSide then return startSide end

    local kqSide = detectKingQueenOrientation(visual)
    if kqSide then return kqSide end

    local wSum, wCnt, bSum, bCnt = 0, 0, 0, 0
    for x = 0, 7 do
        for y = 0, 7 do
            local p = visual[x] and visual[x][y]
            if p and p ~= "" then
                if isWhitePiece(p) then
                    wSum = wSum + y; wCnt = wCnt + 1
                else
                    bSum = bSum + y; bCnt = bCnt + 1
                end
            end
        end
    end
    if wCnt > 0 and bCnt > 0 then
        return (bSum / bCnt) > (wSum / wCnt) and "b" or "w"
    end
    return nil
end

local lockedOrientation = nil
local roundId = 1
local endGameLock = { active = false, signature = nil, roundId = 0 }
local MIN_PLIES_BEFORE_END_LOCK = 4
local endLockArmed = true
local endLockSawClear = false

local function getGameStripLabel()
    local side = root:FindFirstChild("Side")
    local panel = side and side:FindFirstChild("Panel")
    local body = panel and panel:FindFirstChild("Body")
    local gameFolder = body and body:FindFirstChild("Game")
    local strip = gameFolder and gameFolder:FindFirstChild("Strip")
    return strip and strip:FindFirstChild("TextLabel")
end

local function getRoundEndSignature()
    local label = getGameStripLabel()
    if not label or not label:IsA("TextLabel") then return nil end
    local txt = (label.Text or ""):match("^%s*(.-)%s*$")
    if txt == "" then return nil end
    if txt:find("0-1  ·  Black won by checkmate", 1, true)
        or txt:find("won by", 1, true)
        or txt:find("checkmate", 1, true)
        or txt:find("stalemate", 1, true)
        or txt:find("draw", 1, true)
        or txt:find("resigned", 1, true)
        or txt:find("timeout", 1, true) then
        return txt
    end
    return nil
end

local function isRoundEnded()
    return getRoundEndSignature() ~= nil
end

local function isEndLockedForCurrentRound()
    if not endGameLock.active then return false end
    if endGameLock.roundId ~= roundId then
        endGameLock.active = false
        endGameLock.signature = nil
        return false
    end
    local sig = getRoundEndSignature()
    if not sig or sig ~= endGameLock.signature then
        endGameLock.active = false
        endGameLock.signature = nil
        return false
    end
    return true
end

local function getMoveListFolder()
    local rightCard = root:FindFirstChild("RightCard")
    local moves = rightCard and rightCard:FindFirstChild("Moves")
    return moves and moves:FindFirstChild("MoveList")
end

local function getPlyStats()
    local moveList = getMoveListFolder()
    if not moveList then return 0, 0, false end

    local maxPly = 0
    local plyCount = 0
    local hasRow1 = moveList:FindFirstChild("Row1") ~= nil

    for _, desc in ipairs(moveList:GetDescendants()) do
        local num = desc.Name:match("^Ply(%d+)$")
        if num then
            plyCount = plyCount + 1
            local n = tonumber(num)
            if n and n > maxPly then
                maxPly = n
            end
        end
    end
    return maxPly, plyCount, hasRow1
end

local function getMaxPly()
    local maxPly = select(1, getPlyStats())
    return maxPly
end

local function isMoveListClearedToRow1()
    local maxPly, plyCount, hasRow1 = getPlyStats()
    if maxPly == 0 and plyCount == 0 then
        if hasRow1 then return true end
        local moveList = getMoveListFolder()
        if moveList and #moveList:GetChildren() <= 1 then
            return true
        end
    end
    return false
end

local function countVisiblePieces()
    local count = 0
    for _, pieceObj in ipairs(piecesFrame:GetChildren()) do
        if pieceObj:IsA("ImageLabel") and pieceObj.Visible then
            local id = getAssetId(pieceObj.Image)
            if id and PIECE_BY_IMG["rbxassetid://" .. id] then
                count = count + 1
            end
        end
    end
    return count
end

local function readBoard(maxPlyOverride)
    local visual = {}
    for x = 0, 7 do visual[x] = {} end

    local boardSize = piecesFrame.AbsoluteSize
    if boardSize.X <= 0 or boardSize.Y <= 0 then
        return nil, "Pieces frame has zero size"
    end

    local whiteKingY, blackKingY
    local whiteHomeCount, blackHomeCount = 0, 0
    local whitePawnY, blackPawnY = 0, 0
    local whitePawnCount, blackPawnCount = 0, 0
    local whitePieces, blackPieces = 0, 0
    local recognized = 0

    for _, pieceObj in ipairs(piecesFrame:GetChildren()) do
        if pieceObj:IsA("ImageLabel") and pieceObj.Visible then
            local id = getAssetId(pieceObj.Image)
            local piece = id and PIECE_BY_IMG["rbxassetid://" .. id]

            if piece then
                recognized = recognized + 1
                local vx, vy = posToVisual(pieceObj)
                if vx == nil then return nil, "Recognized piece outside board bounds" end
                if visual[vx][vy] ~= nil then return nil, "Two pieces mapped to one square" end
                visual[vx][vy] = piece

                if piece == "K" then whiteKingY = vy
                elseif piece == "k" then blackKingY = vy end

                if isWhitePiece(piece) then
                    whitePieces = whitePieces + 1
                    if vy == 7 then whiteHomeCount = whiteHomeCount + 1 end
                    if piece == "P" then
                        whitePawnY = whitePawnY + vy
                        whitePawnCount = whitePawnCount + 1
                    end
                else
                    blackPieces = blackPieces + 1
                    if vy == 0 then blackHomeCount = blackHomeCount + 1 end
                    if piece == "p" then
                        blackPawnY = blackPawnY + vy
                        blackPawnCount = blackPawnCount + 1
                    end
                end
            end
        end
    end

    if recognized == 0 then return nil, "No recognized pieces found" end

    local maxPly = maxPlyOverride or getMaxPly()
    local orientation = lockedOrientation
    if maxPly <= 1 then
        local detected = detectOrientationFallback(visual)
        if detected then
            orientation = detected
            if lockedOrientation ~= detected then
                lockedOrientation = detected
                log("Detected/updated orientation on ply <= 1:", detected)
            end
        elseif not orientation then
            return nil, "Waiting for starting rows or King/Queen to detect team (ply <= 1)"
        end
    elseif not orientation then
        if whiteKingY and blackKingY and whiteKingY ~= blackKingY then
            orientation = whiteKingY > blackKingY and "w" or "b"
        elseif whiteHomeCount ~= blackHomeCount then
            orientation = whiteHomeCount > blackHomeCount and "w" or "b"
        elseif whitePawnCount > 0 and blackPawnCount > 0 then
            orientation = (whitePawnY / whitePawnCount) > (blackPawnY / blackPawnCount) and "w" or "b"
        else
            return nil, "Waiting for pieces to determine board orientation"
        end

        lockedOrientation = orientation
        log("Locked board orientation:", orientation, "maxPly=" .. tostring(maxPly))
    end

    local grid = {}
    for i = 0, 63 do grid[i] = "" end

    for vx = 0, 7 do
        for vy = 0, 7 do
            local p = visual[vx][vy]
            if p then
                local idx
                if orientation == "w" then
                    idx = (7 - vy) * 8 + vx
                else
                    idx = vy * 8 + (7 - vx)
                end
                grid[idx] = p
            end
        end
    end

    return grid, orientation, recognized, whitePieces, blackPieces
end

local function inferCastling(grid)
    local c = ""
    if grid[4] == "K" then
        if grid[7] == "R" then c = c .. "K" end
        if grid[0] == "R" then c = c .. "Q" end
    end
    if grid[60] == "k" then
        if grid[63] == "r" then c = c .. "k" end
        if grid[56] == "r" then c = c .. "q" end
    end
    return c
end

local function gridSig(grid)
    local chars = {}
    for i = 0, 63 do chars[i + 1] = grid[i] end
    return table.concat(chars)
end

local function selectedSide(orientation)
    return orientation
end

local function isOurTurn(side, maxPly)
    if maxPly <= 0 then
        return side == "w"
    end
    if side == "w" then
        return (maxPly % 2) == 0
    else
        return (maxPly % 2) == 1
    end
end

local oldThinking = playerGui:FindFirstChild("ChessHelperThinkingUI")
if oldThinking then oldThinking:Destroy() end

local thinkingGui = Instance.new("ScreenGui")
thinkingGui.Name = "ChessHelperThinkingUI"
thinkingGui.ResetOnSpawn = false
thinkingGui.IgnoreGuiInset = true
thinkingGui.ScreenInsets = Enum.ScreenInsets.None
thinkingGui.DisplayOrder = 999
thinkingGui.Parent = playerGui

local thinkingBackdrop = Instance.new("Frame")
thinkingBackdrop.Name = "Backdrop"
thinkingBackdrop.Size = UDim2.new(1, 0, 1, 0)
thinkingBackdrop.Position = UDim2.new(0, 0, 0, 0)
thinkingBackdrop.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
thinkingBackdrop.BackgroundTransparency = 0.6
thinkingBackdrop.BorderSizePixel = 0
thinkingBackdrop.Active = false
thinkingBackdrop.Visible = false
thinkingBackdrop.Parent = thinkingGui

local thinkingCenter = Instance.new("Frame")
thinkingCenter.Size = UDim2.new(0, 190, 0, 56)
thinkingCenter.Position = UDim2.new(0.5, 0, 0.5, 0)
thinkingCenter.AnchorPoint = Vector2.new(0.5, 0.5)
thinkingCenter.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
thinkingCenter.BackgroundTransparency = 0.18
thinkingCenter.BorderSizePixel = 0
thinkingCenter.Parent = thinkingBackdrop

local thinkingCorner = Instance.new("UICorner")
thinkingCorner.CornerRadius = UDim.new(0, 6)
thinkingCorner.Parent = thinkingCenter

local thinkingStroke = Instance.new("UIStroke")
thinkingStroke.Color = Color3.fromRGB(90, 96, 112)
thinkingStroke.Thickness = 1
thinkingStroke.Parent = thinkingCenter

local thinkingSpinner = Instance.new("Frame")
thinkingSpinner.Size = UDim2.new(0, 22, 0, 22)
thinkingSpinner.Position = UDim2.new(0, 18, 0.5, 0)
thinkingSpinner.AnchorPoint = Vector2.new(0, 0.5)
thinkingSpinner.BackgroundTransparency = 1
thinkingSpinner.Parent = thinkingCenter

local tBarA = Instance.new("Frame")
tBarA.Size = UDim2.new(0, 18, 0, 3)
tBarA.Position = UDim2.new(0.5, 0, 0.5, 0)
tBarA.AnchorPoint = Vector2.new(0.5, 0.5)
tBarA.BackgroundColor3 = Color3.fromRGB(152, 204, 162)
tBarA.BorderSizePixel = 0
tBarA.Parent = thinkingSpinner

local tBarB = Instance.new("Frame")
tBarB.Size = UDim2.new(0, 18, 0, 3)
tBarB.Position = UDim2.new(0.5, 0, 0.5, 0)
tBarB.AnchorPoint = Vector2.new(0.5, 0.5)
tBarB.Rotation = 90
tBarB.BackgroundColor3 = Color3.fromRGB(152, 204, 162)
tBarB.BorderSizePixel = 0
tBarB.Parent = thinkingSpinner

local thinkingLabel = Instance.new("TextLabel")
thinkingLabel.Size = UDim2.new(1, -54, 1, 0)
thinkingLabel.Position = UDim2.new(0, 48, 0, 0)
thinkingLabel.BackgroundTransparency = 1
thinkingLabel.Text = "Thinking..."
thinkingLabel.TextColor3 = Color3.fromRGB(238, 240, 246)
thinkingLabel.TextSize = 18
thinkingLabel.Font = Enum.Font.GothamBold
thinkingLabel.TextXAlignment = Enum.TextXAlignment.Left
thinkingLabel.Parent = thinkingCenter

local thinkingSpinConn = nil
local thinkingShownAt = 0
local lastThinkingStateKey = nil
local searchWorkerRunning = false

local function makeGameStateKey(sig, side, maxPly)
    return tostring(roundId) .. "|" .. tostring(sig or "") .. "|" .. tostring(side or "") .. "|ply" .. tostring(maxPly or 0)
end

local function setThinkingVisible(isVisible)
    if isVisible and isEndLockedForCurrentRound() then
        isVisible = false
    end
    if isVisible and not thinkingBackdrop.Visible then
        thinkingShownAt = os.clock()
    elseif not isVisible then
        thinkingShownAt = 0
    end
    thinkingBackdrop.Visible = isVisible
    if isVisible then
        if not thinkingSpinConn then
            thinkingSpinConn = RunService.RenderStepped:Connect(function(dt)
                thinkingSpinner.Rotation = (thinkingSpinner.Rotation + dt * 260) % 360
            end)
        end
    else
        if thinkingSpinConn then
            thinkingSpinConn:Disconnect()
            thinkingSpinConn = nil
        end
    end
end

local function setThinkingForState(isVisible, stateKey)
    if not isVisible or isEndLockedForCurrentRound() then
        lastThinkingStateKey = nil
        setThinkingVisible(false)
        return
    end
    if stateKey and stateKey == lastThinkingStateKey then
        return
    end
    lastThinkingStateKey = stateKey
    setThinkingVisible(true)
end

local function syncThinkingOverlay(side, maxPly, stateKey)
    if isEndLockedForCurrentRound() or not isOurTurn(side, maxPly) then
        if not SHOW_THINKING_ON_ENEMY_TURN or isEndLockedForCurrentRound() then
            lastThinkingStateKey = nil
            setThinkingVisible(false)
            return
        end
        setThinkingForState(true, stateKey)
        return
    end

    if SHOW_THINKING_WHILE_SEARCHING and searchWorkerRunning then
        setThinkingForState(true, stateKey)
    else
        lastThinkingStateKey = nil
        setThinkingVisible(false)
    end
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ChessHelperUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 1000
screenGui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Name = "TextPlate"
panel.Size = UDim2.new(0, 176, 0, 66)
panel.Position = UDim2.new(0, 20, 0, 80)
panel.BackgroundTransparency = 1
panel.BorderSizePixel = 0
panel.Active = true
panel.Parent = screenGui

local aspectRatio = Instance.new("UIAspectRatioConstraint")
aspectRatio.AspectRatio = 16 / 6
aspectRatio.DominantAxis = Enum.DominantAxis.Width
aspectRatio.Parent = panel

local dragDetector = Instance.new("UIDragDetector")
dragDetector.Parent = panel

local shadow = Instance.new("Frame")
shadow.Size = UDim2.new(1, 0, 1, 0)
shadow.Position = UDim2.new(0, 3, 0, 4)
shadow.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
shadow.BackgroundTransparency = 0.35
shadow.BorderSizePixel = 0
shadow.ZIndex = 1
shadow.Parent = panel

local shadowCorner = Instance.new("UICorner")
shadowCorner.CornerRadius = UDim.new(0, 5)
shadowCorner.Parent = shadow

local plate = Instance.new("Frame")
plate.Size = UDim2.new(1, 0, 1, 0)
plate.BackgroundColor3 = Color3.fromRGB(43, 48, 46)
plate.BorderSizePixel = 0
plate.ZIndex = 2
plate.Parent = panel

local plateCorner = Instance.new("UICorner")
plateCorner.CornerRadius = UDim.new(0, 5)
plateCorner.Parent = plate

local plateOutline = Instance.new("UIStroke")
plateOutline.Color = Color3.fromRGB(126, 171, 135)
plateOutline.Thickness = 2
plateOutline.Parent = plate

local PLATE_TEXT = "Simple Chess engine by RaXs0"

local textShadow = Instance.new("TextLabel")
textShadow.Size = UDim2.new(1, -16, 1, -8)
textShadow.Position = UDim2.new(0, 9, 0, 5)
textShadow.BackgroundTransparency = 1
textShadow.Text = PLATE_TEXT
textShadow.TextColor3 = Color3.fromRGB(0, 0, 0)
textShadow.TextTransparency = 0.25
textShadow.TextSize = 16
textShadow.Font = Enum.Font.GothamBold
textShadow.TextWrapped = true
textShadow.ZIndex = 3
textShadow.Parent = plate

local plateText = Instance.new("TextLabel")
plateText.Size = UDim2.new(1, -16, 1, -8)
plateText.Position = UDim2.new(0, 8, 0, 4)
plateText.BackgroundTransparency = 1
plateText.Text = PLATE_TEXT
plateText.TextColor3 = Color3.fromRGB(152, 204, 162)
plateText.TextSize = 16
plateText.Font = Enum.Font.GothamBold
plateText.TextWrapped = true
plateText.TextStrokeColor3 = Color3.fromRGB(14, 18, 15)
plateText.TextStrokeTransparency = 0.35
plateText.ZIndex = 4
plateText.Parent = plate

local overlay = nil
local whiteSet = nil
local blackSet = nil

local function makeOverlaySet(parent, color)
    local from = Instance.new("Frame")
    from.Size = UDim2.new(0.125, 0, 0.125, 0)
    from.BackgroundColor3 = color
    from.BackgroundTransparency = 0.55
    from.BorderSizePixel = 3
    from.BorderColor3 = color
    from.ZIndex = 101
    from.Visible = false
    from.Parent = parent

    local to = Instance.new("Frame")
    to.Size = UDim2.new(0.08, 0, 0.08, 0)
    to.AnchorPoint = Vector2.new(0.5, 0.5)
    to.BackgroundColor3 = color
    to.BackgroundTransparency = 0.05
    to.BorderSizePixel = 0
    to.ZIndex = 102
    to.Visible = false
    to.Parent = parent

    return { from = from, to = to }
end

local function ensureOverlay()
    if not boardFrame or not boardFrame.Parent then
        boardFrame = root:FindFirstChild("Board")
        if boardFrame then
            piecesFrame = boardFrame:FindFirstChild("Pieces") or piecesFrame
        end
    end
    if not boardFrame then return end

    if not overlay or not overlay.Parent or overlay.Parent ~= boardFrame then
        local oldOverlay = boardFrame:FindFirstChild("ChessHelperOverlay")
        if oldOverlay then oldOverlay:Destroy() end

        overlay = Instance.new("Frame")
        overlay.Name = "ChessHelperOverlay"
        overlay.Size = UDim2.new(1, 0, 1, 0)
        overlay.BackgroundTransparency = 1
        overlay.ZIndex = 100
        overlay.Visible = true
        overlay.Parent = boardFrame

        whiteSet = makeOverlaySet(overlay, Color3.fromRGB(255, 215, 0))
        blackSet = makeOverlaySet(overlay, Color3.fromRGB(210, 80, 255))
    else
        overlay.Visible = true
    end
end

ensureOverlay()

local function engineToVisual(idx, orientation)
    local r, f = rankOf(idx), fileOf(idx)
    if orientation == "w" then return f, 7 - r end
    return 7 - f, r
end

local function placeSet(setObj, move, orientation)
    if not setObj then return end
    if not move then
        setObj.from.Visible = false
        setObj.to.Visible = false
        return
    end

    local fvx, fvy = engineToVisual(move.from, orientation)
    local tvx, tvy = engineToVisual(move.to, orientation)

    setObj.from.Position = UDim2.new(fvx * 0.125, 0, fvy * 0.125, 0)
    setObj.to.Position = UDim2.new((tvx + 0.5) * 0.125, 0, (tvy + 0.5) * 0.125, 0)
    setObj.from.Visible = true
    setObj.to.Visible = true
end

local currentOrientation = "w"
local prevGrid = nil
local latestGrid = nil
local latestSig = nil
local trackedMaxPly = 0
local lastPlyObserved = 0
local lastPlyChangeAt = os.clock()
local moveWaitSeq = 0
local moveAnimBlockUntil = 0
local searchData = nil
local boardVersion = 0
local renderSeq = 0
local pendingSearch = nil
local lastQueuedKey = nil
local lastSearchCompletedKey = nil
local lastSearchAttemptAt = 0
local lastRenderKey = nil
local lastBoardChange = os.clock()
local scheduleScan

local function bumpStateVersion(clearSearch)
    boardVersion = boardVersion + 1
    renderSeq = renderSeq + 1
    lastQueuedKey = nil
    lastSearchCompletedKey = nil
    if clearSearch then
        searchData = nil
        lastRenderKey = nil
    end
end

local function renderFromSearchData(orientation)
    ensureOverlay()
    local seq = renderSeq
    currentOrientation = orientation
    placeSet(whiteSet, nil, orientation)
    placeSet(blackSet, nil, orientation)

    if isEndLockedForCurrentRound() then
        setThinkingForState(false, nil)
        return
    end

    if seq ~= renderSeq then return end
    if not searchData or not searchData.bestMove then return end

    local ourSide = selectedSide(orientation)
    local maxPly = getMaxPly()
    if searchData.roundId ~= roundId or searchData.version ~= boardVersion or searchData.ply ~= maxPly then
        return
    end
    if searchData.side ~= ourSide or not isOurTurn(ourSide, maxPly) then
        return
    end

    local move = searchData.bestMove
    local key = tostring(roundId) .. "|" .. searchData.key .. "|ply" .. tostring(maxPly) .. "|v" .. tostring(boardVersion)
    if lastRenderKey ~= key then
        log("Rendering", searchData.side, squareName(move.from) .. squareName(move.to), "maxPly=" .. tostring(maxPly))
        lastRenderKey = key
    end

    if searchData.side == "b" then
        placeSet(blackSet, move, orientation)
    else
        placeSet(whiteSet, move, orientation)
    end
end

local function runSearch(request)
    if isEndLockedForCurrentRound() or request.roundId ~= roundId or not isOurTurn(request.side, request.maxPly) then
        setThinkingForState(false, nil)
        return
    end

    log("Search started", "side=" .. request.side, "ply=" .. tostring(request.maxPly), "version=" .. request.version)

    local st = Engine.NewState()
    for i = 0, 63 do st.b[i] = request.grid[i] end
    st.castling = inferCastling(st.b)
    st.side = request.side

    local function shouldAbort()
        return boardVersion ~= request.version or roundId ~= request.roundId or isEndLockedForCurrentRound()
    end

    local bestMove = Engine.BestMove(st, 8, 1500000, 2.6, shouldAbort)
    if shouldAbort() then
        log("Search cancelled because board/ply/round changed or round ended")
        lastQueuedKey = nil
        return
    end

    local key = request.sig .. "|" .. request.side .. "|ply" .. tostring(request.maxPly)
    searchData = {
        side = request.side,
        bestMove = bestMove,
        sig = request.sig,
        key = key,
        version = request.version,
        roundId = request.roundId,
        ply = request.maxPly,
    }
    lastSearchCompletedKey = key

    if bestMove then
        log("Search complete", request.side,
            squareName(bestMove.from) .. squareName(bestMove.to),
            "nodes=" .. moveCounter)
    else
        warnLog("No legal move returned for", request.side)
    end

    if boardVersion == request.version and roundId == request.roundId and getMaxPly() == request.maxPly and not isEndLockedForCurrentRound() then
        renderFromSearchData(request.orientation)
    end
end

local function startSearchWorker()
    if searchWorkerRunning then return end
    if isEndLockedForCurrentRound() or not pendingSearch then
        setThinkingForState(false, nil)
        return
    end
    if pendingSearch.roundId ~= roundId or not isOurTurn(pendingSearch.side, pendingSearch.maxPly) then
        pendingSearch = nil
        setThinkingForState(false, nil)
        return
    end

    searchWorkerRunning = true
    if SHOW_THINKING_WHILE_SEARCHING then
        setThinkingForState(true, makeGameStateKey(pendingSearch.sig, pendingSearch.side, pendingSearch.maxPly))
    else
        setThinkingForState(false, nil)
    end
    log("Search worker started")

    task.spawn(function()
        while pendingSearch and not isEndLockedForCurrentRound() do
            local request = pendingSearch
            pendingSearch = nil

            if request.roundId ~= roundId or not isOurTurn(request.side, request.maxPly) then
                continue
            end

            local ok, err = pcall(function()
                runSearch(request)
            end)
            if not ok then
                warnLog("Search error:", tostring(err))
                lastQueuedKey = nil
            end
        end

        pendingSearch = nil
        searchWorkerRunning = false
        setThinkingForState(false, nil)
        log("Search worker idle")
        if pendingSearch and not isEndLockedForCurrentRound() then startSearchWorker() end
    end)
end

local function queueSearch(grid, orientation, sig, maxPly, bumpVersion)
    if isEndLockedForCurrentRound() then
        pendingSearch = nil
        setThinkingForState(false, nil)
        return
    end
    if bumpVersion then bumpStateVersion(false) end

    local side = selectedSide(orientation)
    if not isOurTurn(side, maxPly) then
        setThinkingForState(false, nil)
        return
    end

    local key = tostring(roundId) .. "|" .. sig .. "|" .. side .. "|ply" .. tostring(maxPly)
    if key == lastQueuedKey and not bumpVersion then return end

    lastQueuedKey = key
    lastSearchAttemptAt = os.clock()
    pendingSearch = {
        grid = grid,
        orientation = orientation,
        sig = sig,
        side = side,
        maxPly = maxPly,
        version = boardVersion,
        roundId = roundId,
    }

    log("Queued search", "side=" .. side, "ply=" .. tostring(maxPly), "version=" .. boardVersion, "round=" .. roundId)
    startSearchWorker()
end

local function hideCurrentMove()
    searchData = nil
    lastRenderKey = nil
    renderFromSearchData(currentOrientation)
end

local function lockEndForSignature(sig)
    if not sig then return end
    if endGameLock.active and endGameLock.signature == sig and endGameLock.roundId == roundId then
        return
    end
    endGameLock.active = true
    endGameLock.signature = sig
    endGameLock.roundId = roundId
    pendingSearch = nil
    lastThinkingStateKey = nil
    bumpStateVersion(true)
    hideCurrentMove()
    setThinkingVisible(false)
    log("End-game lock engaged for round", roundId, ":", sig)
end

local function unlockRound(reason)
    roundId = roundId + 1
    endGameLock.active = false
    endLockArmed = false
    endLockSawClear = false
    endGameLock.signature = nil
    endGameLock.roundId = 0
    lockedOrientation = nil
    prevGrid = nil
    latestGrid = nil
    latestSig = nil
    trackedMaxPly = getMaxPly()
    lastPlyObserved = trackedMaxPly
    lastPlyChangeAt = os.clock()
    moveWaitSeq = moveWaitSeq + 1
    moveAnimBlockUntil = 0
    pendingSearch = nil
    lastThinkingStateKey = nil
    lastQueuedKey = nil
    lastSearchCompletedKey = nil
    lastSearchAttemptAt = 0
    lastBoardChange = os.clock()
    bumpStateVersion(true)
    ensureOverlay()
    setThinkingVisible(false)
    hideCurrentMove()
    log("Round unlocked (" .. tostring(reason) .. "); new roundId=" .. tostring(roundId))
end

local function syncEndLockWithGameState()
    local endSig = getRoundEndSignature()
    local maxPly = getMaxPly()

    if endSig then
        if isMoveListClearedToRow1() and maxPly == 0 then
            if endGameLock.active then
                unlockRound("movelist_cleared_row1")
            end
            return false
        end

        if not endLockArmed then
            return false
        end

        lockEndForSignature(endSig)
        return true
    end

    if endGameLock.active then
        unlockRound("strip_cleared")
    end

    if not endLockArmed then
        endLockSawClear = true
        if endLockSawClear and maxPly >= MIN_PLIES_BEFORE_END_LOCK then
            endLockArmed = true
            log("End-game detection armed at ply", maxPly)
        end
    end

    return false
end

local function recheckBoardState(reason)
    if syncEndLockWithGameState() then
        return nil
    end

    local maxPly = getMaxPly()
    local ok, grid, orientation, recognized, whiteCount, blackCount = pcall(readBoard, maxPly)
    if not ok or not grid then
        return nil
    end

    local sig = gridSig(grid)
    local side = selectedSide(orientation)
    local stateKey = makeGameStateKey(sig, side, maxPly)

    return {
        reason = reason,
        maxPly = maxPly,
        grid = grid,
        orientation = orientation,
        sig = sig,
        side = side,
        stateKey = stateKey,
        recognized = recognized,
        whiteCount = whiteCount,
        blackCount = blackCount,
    }
end

local function forceRecalculate(reason)
    unlockRound("force_" .. tostring(reason))
    local maxPly = getMaxPly()
    if syncEndLockWithGameState() then
        return false
    end

    local ok, grid, orientation, recognized, whiteCount, blackCount = pcall(readBoard, maxPly)
    if not ok or not grid then
        warnLog("Recalculation could not read board:", tostring(orientation))
        setThinkingForState(false, nil)
        return false
    end

    latestGrid = grid
    latestSig = gridSig(grid)
    currentOrientation = orientation

    log("Recalculating:", reason,
        "side=" .. selectedSide(orientation),
        "maxPly=" .. tostring(maxPly),
        "recognized=" .. tostring(recognized),
        "white=" .. tostring(whiteCount),
        "black=" .. tostring(blackCount))

    if isOurTurn(selectedSide(orientation), maxPly) then
        queueSearch(grid, orientation, latestSig, maxPly, false)
    else
        setThinkingForState(false, nil)
    end
    return true
end

local MOVE_ANIM_WAIT = 0.25
local SETTLE_TIME = 0.04
local MAX_PLY_SYNC_WAIT = 0.15
local FALLBACK_POLL_INTERVAL = 0.4
local MAX_THINKING_WATCHDOG = 4.5
local scanScheduled = false
local pieceConns = {}
local moveListConns = {}
local gameStripConn = nil

local function processBoardScan(ignoreAnimBlock)
    ensureOverlay()
    if syncEndLockWithGameState() then
        return
    end

    if not ignoreAnimBlock and os.clock() < moveAnimBlockUntil then
        return
    end

    local snap = recheckBoardState("scan")
    if not snap then
        return
    end

    local maxPly = snap.maxPly
    local grid = snap.grid
    local orientation = snap.orientation
    local sig = snap.sig
    local side = snap.side
    local stateKey = snap.stateKey
    local orientationChanged = orientation ~= currentOrientation

    if maxPly ~= lastPlyObserved then
        lastPlyObserved = maxPly
        lastPlyChangeAt = os.clock()
        bumpStateVersion(true)
        hideCurrentMove()
    end

    if sig ~= latestSig then
        prevGrid = latestGrid
        latestGrid = grid
        latestSig = sig
        lastBoardChange = os.clock()
        pendingSearch = nil
        currentOrientation = orientation
        bumpStateVersion(true)
        hideCurrentMove()

        log("Board changed", "orientation=" .. orientation,
            "maxPly=" .. tostring(maxPly),
            "recognized=" .. tostring(snap.recognized),
            "white=" .. tostring(snap.whiteCount),
            "black=" .. tostring(snap.blackCount),
            "version=" .. boardVersion)
    elseif orientationChanged then
        currentOrientation = orientation
        renderFromSearchData(orientation)
        log("Orientation changed to", orientation)
    end

    if not isOurTurn(side, maxPly) then
        if searchWorkerRunning or pendingSearch then
            pendingSearch = nil
            bumpStateVersion(true)
        end
        hideCurrentMove()
        syncThinkingOverlay(side, maxPly, stateKey)
        return
    end

    if prevGrid and maxPly > 0 and (os.clock() - lastPlyChangeAt) > MAX_PLY_SYNC_WAIT then
        local expectedPly = (side == "w") and 2 or 1
        if maxPly < expectedPly then
            return
        end
    end

    if latestGrid and latestSig and os.clock() - lastBoardChange >= SETTLE_TIME then
        local fresh = recheckBoardState("pre_search")
        if not fresh or fresh.sig ~= latestSig or fresh.maxPly ~= maxPly then
            return
        end

        local key = fresh.stateKey
        if key ~= lastQueuedKey then
            queueSearch(fresh.grid, fresh.orientation, fresh.sig, fresh.maxPly, false)
        elseif lastSearchCompletedKey == (fresh.sig .. "|" .. fresh.side .. "|ply" .. tostring(fresh.maxPly)) then
            syncThinkingOverlay(fresh.side, fresh.maxPly, key)
            renderFromSearchData(fresh.orientation)
        elseif not searchWorkerRunning and not pendingSearch
            and os.clock() - lastSearchAttemptAt >= 0.6 then
            warnLog("Search appears unfinished; retrying", "side=" .. side)
            queueSearch(fresh.grid, fresh.orientation, fresh.sig, fresh.maxPly, true)
        end
    end
end

scheduleScan = function(delayOverride)
    if scanScheduled then return end
    scanScheduled = true
    local waitTime = delayOverride or SETTLE_TIME
    task.delay(waitTime, function()
        scanScheduled = false
        processBoardScan(false)
    end)
end

local function disconnectPiece(obj)
    local list = pieceConns[obj]
    if not list then return end
    for _, conn in ipairs(list) do
        conn:Disconnect()
    end
    pieceConns[obj] = nil
end

local function watchPiece(obj)
    if not obj:IsA("ImageLabel") then return end
    disconnectPiece(obj)
    pieceConns[obj] = {
        obj:GetPropertyChangedSignal("Image"):Connect(function()
            if os.clock() >= moveAnimBlockUntil then scheduleScan() end
        end),
        obj:GetPropertyChangedSignal("Position"):Connect(function()
            if os.clock() >= moveAnimBlockUntil then scheduleScan() end
        end),
        obj:GetPropertyChangedSignal("Visible"):Connect(function()
            if os.clock() >= moveAnimBlockUntil then scheduleScan() end
        end),
    }
end

for _, child in ipairs(piecesFrame:GetChildren()) do
    watchPiece(child)
end

piecesFrame.ChildAdded:Connect(function(child)
    watchPiece(child)
    if os.clock() >= moveAnimBlockUntil then scheduleScan() end
end)

piecesFrame.ChildRemoved:Connect(function(child)
    disconnectPiece(child)
    if os.clock() >= moveAnimBlockUntil then scheduleScan() end
end)

local function onMoveListMutated()
    local newMaxPly = getMaxPly()

    if isMoveListClearedToRow1() and (endGameLock.active or lockedOrientation ~= nil or trackedMaxPly > 0) then
        unlockRound("movelist_cleared_row1")
        scheduleScan(0.05)
        return
    end

    if newMaxPly < trackedMaxPly and newMaxPly <= 1 then
        unlockRound("ply_rewound_to_" .. tostring(newMaxPly))
    end

    if newMaxPly == trackedMaxPly then
        syncEndLockWithGameState()
        return
    end

    trackedMaxPly = newMaxPly
    lastPlyObserved = newMaxPly
    lastPlyChangeAt = os.clock()
    moveWaitSeq = moveWaitSeq + 1
    local waitToken = moveWaitSeq
    moveAnimBlockUntil = os.clock() + MOVE_ANIM_WAIT
    pendingSearch = nil
    bumpStateVersion(true)
    hideCurrentMove()

    if syncEndLockWithGameState() then
        return
    end

    local side = selectedSide(currentOrientation)
    if not isOurTurn(side, newMaxPly) then
        syncThinkingOverlay(side, newMaxPly, nil)
    end

    task.spawn(function()
        task.wait(MOVE_ANIM_WAIT)
        if waitToken ~= moveWaitSeq then return end
        if syncEndLockWithGameState() then
            return
        end
        local fresh = recheckBoardState("post_move")
        if fresh then
            syncThinkingOverlay(fresh.side, fresh.maxPly, fresh.stateKey)
        end
        processBoardScan(true)
    end)
end

local function hookMoveList(moveList)
    for _, conn in ipairs(moveListConns) do
        conn:Disconnect()
    end
    table.clear(moveListConns)

    if not moveList then return end
    trackedMaxPly = getMaxPly()
    table.insert(moveListConns, moveList.ChildAdded:Connect(onMoveListMutated))
    table.insert(moveListConns, moveList.ChildRemoved:Connect(onMoveListMutated))
    table.insert(moveListConns, moveList.DescendantAdded:Connect(onMoveListMutated))
    table.insert(moveListConns, moveList.DescendantRemoved:Connect(onMoveListMutated))
end

local function hookGameStrip()
    local label = getGameStripLabel()
    if not label or not label:IsA("TextLabel") then return end
    if gameStripConn then gameStripConn:Disconnect() end
    gameStripConn = label:GetPropertyChangedSignal("Text"):Connect(function()
        if not syncEndLockWithGameState() then
            scheduleScan(0.05)
        end
    end)
    syncEndLockWithGameState()
end

task.spawn(function()
    hookGameStrip()
    local moveList = getMoveListFolder()
    if not moveList then
        local rightCard = root:FindFirstChild("RightCard")
        local moves = rightCard and rightCard:FindFirstChild("Moves")
        if moves then
            moveList = moves:WaitForChild("MoveList", 30)
        end
    end
    hookMoveList(moveList)
    renderFromSearchData(currentOrientation)
end)

log("Started; CUSTOM_RULES=" .. tostring(CUSTOM_RULES))
scheduleScan()

task.spawn(function()
    while true do
        task.wait(FALLBACK_POLL_INTERVAL)
        hookGameStrip()
        ensureOverlay()
        if syncEndLockWithGameState() then
            continue
        end
        if thinkingBackdrop.Visible and not searchWorkerRunning and not pendingSearch
            and (os.clock() - thinkingShownAt) > MAX_THINKING_WATCHDOG then
            warnLog("Thinking watchdog triggered; forcing recalc")
            setThinkingForState(false, nil)
            forceRecalculate("thinking_watchdog")
        end
        renderFromSearchData(currentOrientation)
        processBoardScan(false)
    end
end)
