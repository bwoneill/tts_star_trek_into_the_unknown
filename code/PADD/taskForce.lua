xml_cache = {} --: table
sway = {} --: table

coreOfficers = {"command", "ops", "science", "spec1", "spec2"} --:string[]
allOfficers = {"command", "ops", "science", "spec1", "spec2", "trans1", "trans2", "trans3", "trans4", "trans5", "trans6"} --: string[]

dirTypes = {"combat", "diplomacy", "exploration"} --: string[]

defaultImages = {
    command = "ui/PADD/command.png",
    ops = "ui/PADD/ops.png",
    science = "ui/PADD/science.png",
    spec1 = "ui/PADD/officer.png",
    spec2 = "ui/PADD/officer.png",
    trans1 = "ui/PADD/officer.png",
    trans2 = "ui/PADD/officer.png",
    trans3 = "ui/PADD/officer.png",
    trans4 = "ui/PADD/officer.png",
    trans5 = "ui/PADD/officer.png",
    trans6 = "ui/PADD/officer.png",
    combat = "ui/PADD/combat.png",
    diplomacy = "ui/PADD/diplomacy.png",
    exploration = "ui/PADD/exploration.png",
    option1 = "ui/PADD/officer.png",
    option2 = "ui/PADD/officer.png",
    ship1 = "ui/PADD/capital.png",
    ship2 = "ui/PADD/non-capital.png",
    ship3 = "ui/PADD/non-capital.png",
    title1 = "ui/PADD/title.png",
    title2 = "ui/PADD/title.png",
    title3 = "ui/PADD/title.png"
} --: table

panelIds = {"fPanel", "stagingPanel", "vertCardSelector", "horCardSelector", "selectShip", "fleetStaging"} --: string[]

SAVE_VERSION = "1.1" --: string

build = nil --: table
cp = 0 --: number
fp = 0 --: number

function initTaskForce()
    if not LIBRARY then
        LIBRARY = Global.getTable("LIBRARY")
    end
    -- setup factions page
    local index = 1
    for name, faction in pairs(ASSETS.factions) do
        if faction.playable then
            local path = ASSET_ROOT .. "factions/" .. name .. "/logo.png"
            self.UI.setAttributes(string.format("fLogo%i", index), {
                image = path,
                onClick = "selectFaction(" .. name .. ")",
                tooltip = faction.displayName
            })
            self.UI.setAttributes(string.format("faction%i", index),{
                active = true,
                tooltip = faction.displayName
            })
            index = index + 1
        end
    end
    -- generate horizontal and vertical layouts
    local vcsXml = [[<GridLayout id = "vGridLayout" cellSize = "400 300" spacing = "10 10" colors = "Black" rectAlignment = "UpperLeft">]]
    local hcsXml = [[<GridLayout id = "hGridLayout" cellSize = "800 300" spacing = "5 5" colors = "Black" rectAlignment = "UpperLeft">]]
    local hLayoutFormat = [[<Panel id = "hcs%i" class = "horPanel" active = "false">
    <Image class = "horFront" image = "%s"/>
    <Image class = "horBack" image = "%s"/>
</Panel>]]
    local vLayoutFormat = [[<Panel id = "vcs%i"  class = "vertPanel" active = "false">
    <Image class = "vertFront" image = "%s"/>
    <Image class = "vertBack" image = "%s"/>
</Panel>]]
    for i, value in pairs(LIBRARY) do
        local obj = GameType:new(value)
        local images = obj:getImages()
        if obj.gtype == "directive" then
            hcsXml = hcsXml .. string.format(hLayoutFormat, i, images[1], images[2])
        elseif obj.gtype == "officer" or obj.gtype == "equipment" or obj.gtype == "title" then
            vcsXml = vcsXml .. string.format(vLayoutFormat, i, images[1], images[2])
        elseif value.gtype == "ship" then
            -- add to scsXml
        end
    end
    vcsXml = vcsXml .. "</GridLayout>"
    hcsXml = hcsXml .. "</GridLayout>"
    if not xml then
        xml = self.UI.getXml()
    end
    local start, _ = string.find(xml, [[<GridLayout id="vGridLayout"]])
    local _, stop = string.find(xml, [[</GridLayout>]], start)
    xml = string.sub(xml, 1, start -1) .. vcsXml .. string.sub(xml, stop + 1)
    start, _ = string.find(xml, [[<GridLayout id="hGridLayout"]])
    _, stop = string.find(xml, [[</GridLayout>]], start)
    xml = string.sub(xml, 1, start -1) .. hcsXml .. string.sub(xml, stop + 1)
    self.UI.setXml(xml)
    -- wait to enable spawning
    Wait.condition(function () self.UI.setAttribute("taskForceSpawn", "interactable", true) end, function () return spawnEnabled end)
end

-- Faction Selection

function taskForce(player, value, id)
    build = {equipment = {}}
    self.UI.show("taskForce")
end

function selectFaction(player, value, id)
    build.faction = value
    showStaging()
end

-- Staging

function showStaging()
    for _, id in pairs(dirTypes) do
        if not build[id] or build[id].faction ~= build.faction then
            local directives = {}
            for _, dir in pairs(ASSETS.directives) do
                if dir.faction == build.faction and dir.type == id then
                    table.insert(directives, dir)
                end
            end
            if #directives == 1 then
                build[id] = directives[1]
            else
                build[id] = nil
            end
        end
    end
    updateImages()
    updateFlexPoints()
    updateSway()
    cp = 0
    for _, role in pairs(coreOfficers) do
        if build[role] then
            cp = cp + build[role].cp
        end
    end
    self.UI.setAttributes("cp", {text = string.format("%i/50", cp), color = cp <= 50 and "White" or "Red"})
    local text = " Sway:"
    if sway then
        for f, n in pairs(sway) do
            if f ~= build.faction and ASSETS.factions[f] then
                text = string.format("%s\n %s: %i", text, ASSETS.factions[f].displayName, n)
            end
        end
    end
    self.UI.setAttributes("sway", {text = text})
    self.UI.show("stagingPanel")
end

-- Officer Selection

function selectOff(player, value, id)
    -- Build list of available officers
    local filter = (id == "command" or id == "ops" or id == "science") and id or nil
    local transfer = string.match(id, "trans") and true or false
    local count = 0
    for i, officer in ipairs(LIBRARY) do
        local vcs = string.format("vcs%i", i)
        self.UI.setAttribute(vcs, "active", false)
        local available = officer.gtype == "officer"
        if available then
            available = officer.factions[build.faction]
            if transfer then
                for f, n in pairs(sway) do
                    available = available or (officer.factions[f] and (n >= 1) )
                end
            end
            available = available and (not filter or officer.roles[filter]) and not officer.line_officer
            if officer.unique and not (build[id] and officer.name == build[id].name) then
                for _, role in pairs(allOfficers) do
                    available = available and not (build[role] and officer.name == build[role].name)
                end
            end
        end
        self.UI.setAttribute(vcs, "onClick", string.format("offChoice(%s=%i)", id, i))
        self.UI.setAttribute(vcs, "active", available)
        count = count + (available and 1 or 0)
    end
    self.UI.setAttribute("vCardScrollPanel", "height", 310 * math.ceil(count / 2) - 10)
    self.UI.setAttribute("vGridLayout", "height", 310 * math.ceil(count / 2) - 10)
    self.UI.show("vertCardSelector")
end

function offChoice(player, value, id)
    local values = parseValues(value)
    for n, i in pairs(values) do
        build[n] = LIBRARY[i]
    end
    self.UI.hide("vertCardSelector")
    showStaging()
end

-- Directive Selection

function selectDir(player, value, id)
    local directives = ASSETS.directives
    local count = 0
    for i, directive in ipairs(LIBRARY) do
        local hcs = string.format("hcs%i", i)
        self.UI.setAttribute(hcs, "active", false)
        local available = directive.gtype == "directive" and directive.faction == build.faction and directive.type == id
        self.UI.setAttribute(hcs, "onClick", string.format("dirChoice(%s=%i)", id, i))
        self.UI.setAttribute(hcs, "active", available)
        count = count + (available and 1 or 0)
    end
    self.UI.setAttribute("hCardScrollPanel", "height", count * 305 - 5)
    self.UI.setAttribute("hGridLayout", "height", count * 305 - 5)
    log(count * 305 - 5)
    self.UI.show("horCardSelector")
end

function dirChoice(player, value, id)
    local values = parseValues(value)
    for n, i in pairs(values) do
        build[n] = LIBRARY[i]
    end
    self.UI.hide("horCardSelector")
    showStaging()
end

-- Fleet Staging

function fleetStaging(player, value, id)
    updateImages()
    updateFlexPoints()
    local attributes = {text = string.format("%i/%i", fp, 50 - cp), color = fp <= (50 - cp) and "White" or "Red"}
    self.UI.setAttributes("fp", attributes)
    self.UI.setAttribute("fleetPanel", "height", 1005 + 300 * math.ceil((#build.equipment + 1) / 5))
    self.UI.show("fleetStaging")
end

-- Ship Selection

function selectShip(player, value, id)
    local count = 0
    local filters = id == "ship1" and {"capital"} or {"scout", "specialist", "support"}
    for i, ship in pairs(ASSETS.ships) do
        local available = false
        local swayable = (sway[ship.faction] or 0) >= (id == "ship1" and 3 or 2)
        for _, filter in pairs(filters) do
            available = available or ship.role == filter
        end
        available = available and (ship.faction == build.faction or swayable)
        if available then
            count = count + 1
            local attributes = {
                onClick = "shipChoice(" .. id .. "=" .. i .. ")",
                image = Ship:new(ship):getImages()[2],
                color = "White"
            }
            self.UI.setAttributes("s" .. count, attributes)
            self.UI.setAttribute("s" .. count, "active", true)
        end
    end
    for i = count + 1, 5 do
        local attributes = {image = "", color = "Black", onClick = ""}
        self.UI.setAttributes("s" .. i, attributes)
        self.UI.setAttribute("s" .. i, "active", false)
    end
    self.UI.setAttribute("shipScrollPanel", "height", 310 * math.ceil(count / 2) - 10)
    self.UI.show("selectShip")
end

function shipChoice(player, value, id)
    local values = parseValues(value)
    for index, i in pairs(values) do
        build[index] = ASSETS.ships[i]
        build["title" .. index:match"%d+"] = nil
    end
    self.UI.hide("selectShip")
    fleetStaging()
end

-- Equipment Selection

function updateEquipment(player, value, id)
    local index = tonumber(string.gmatch(id, "%d+")())
    build.equipment[index].n = tonumber(value)
    fleetStaging()
end

function selectEquip(player, value, id)
    local index = tonumber(string.gmatch(id, "%d+")())
    local this = build.equipment[index]
    local count = 0
    for i, e in ipairs(LIBRARY) do
        local vcs = string.format("vcs%i", i)
        self.UI.setAttribute(vcs, "active", false)
        local available = e.gtype == "equipment" and (not e.factions or e.factions[build.faction])
        if not (this and e.name == this.name) then
            for _, q in ipairs(build.equipment) do
                available = available and not (e.name == q.name)
            end
        end
        self.UI.setAttribute(vcs, "onClick", string.format("equipChoice(%i=%i)", index, i))
        self.UI.setAttribute(vcs, "active", available)
        count = count + (available and 1 or 0)
    end
    self.UI.setAttribute("vCardScrollPanel", "height", 310 * math.ceil(count / 2) - 10)
    self.UI.setAttribute("vGridLayout", "height", 310 * math.ceil(count / 2) - 10)
    log(310 * math.ceil(count / 2) - 10)
    self.UI.show("vertCardSelector")
end

function equipChoice(player, value, id)
    local values = parseValues(value)
    for n, i in pairs(values) do
        local index = tonumber(n) or 0
        build.equipment[index] = LIBRARY[i]
        build.equipment[index].n = 1
    end
    self.UI.hide("vertCardSelector")
    fleetStaging()
end

-- Title Selection

function selectTitle(player, value, id)
    local index = tonumber(id:match"%d+")
    local ship = build["ship" .. index]
    if ship then
        ship = Ship:new(ship)
    end
    local titles = ship:getTitles()
    local count = 0
    for i, obj in ipairs(LIBRARY) do
        local vcs = string.format("vcs%i", i)
        self.UI.setAttribute(vcs, "active", false)
        local available = obj.gtype == "title" and ship and obj.short == ship.short and ship.titles and ship.faction == build.faction
        if available then
            obj = GameType:new(obj)
            available = false
            for _, title in ipairs(titles) do
                available = available or obj.name == title.name
            end
            for j = 1, 3 do
                available = available and (j == index or build["title" .. j] ~= obj)
            end
        end
        count = count + (available and 1 or 0)
        self.UI.setAttribute(vcs, "onClick", string.format("titleChoice(%s=%i)", "title" .. index, i))
        self.UI.setAttribute(vcs, "active", available)
    end
    self.UI.setAttribute("vCardScrollPanel", "height", 310 * math.ceil(count / 2) - 10)
    self.UI.setAttribute("vGridLayout", "height", 310 * math.ceil(count / 2) - 10)
    self.UI.show("vertCardSelector")
end

function titleChoice(player, value, id)
    local values = parseValues(value)
    for index, i in pairs(values) do
        build[index] = LIBRARY[i]
    end
    self.UI.hide("vertCardSelector")
    fleetStaging()
end

function remove(player, value, id)
    local index = tonumber(id:match"%d+")
    if id:sub(1, 1) == "e" then
        table.remove(build.equipment, index)
    elseif id:sub(1, 1) == "t" then
        build["title" .. index] = nil
    elseif id:sub(1, 1) == "s" then
        build["ship" .. index] = nil
        build["title" .. index] = nil
    end
    fleetStaging()
end

-- Utility funcitons

function parseValues(values)
    local result = {}
    for line in string.gmatch(values, "%S+") do
        local temp = {}
        for x in string.gmatch(line, "([^=]+)") do
            temp[#temp + 1] = x
        end
        result[temp[1]] = tonumber(temp[2]) or temp[2]
    end
    return result
end

function getImage(id)
    local result = ""
    if build[id] then
        if isOfficer(id) then
            result = Officer:new(build[id]):getImages()[2]
        elseif isShip(id) then
            result = Ship:new(build[id]):getImages()[2]
        elseif isTitle(id) then
            result = Title:new(build[id]):getImages()[2]
        elseif isDirective(id) then
            result = Directive:new(build[id]):getImages()[1]
        elseif isEquipment(id) then
            result = Equipment:new(build[id]):getImages()
        end
    else
        result = ASSET_ROOT .. defaultImages[id]
    end
    return result
end

function isOfficer(id)
    local result = false
    for _, role in pairs(coreOfficers) do
        result = result or id == role
    end
    for i = 1, 6 do
        result = result or id == "trans" .. i
    end
    for i = 1, 2 do
        result = result or id == "option" .. i
    end
    return result
end

function isShip(id)
    return id:match"ship%d"
end

function isDirective(id)
    local result = false
    for _, dir in pairs(dirTypes) do
        result = result or id == dir
    end
    return result
end

function isEquipment(id)
    return id:match"ed%d"
end

function isTitle(id)
    return id:match"title%d"
end

function hideAll()
    for _, id in pairs(panelIds) do
        self.UI.hide(id)
    end
end

function updateImages()
    for type, path in pairs(defaultImages) do
        local image = getImage(type)
        self.UI.setAttribute(type, "image", image)
    end
    for i, equip in ipairs(build.equipment) do
        local images = Equipment:new(equip):getImages()
        self.UI.setAttributes("eq" .. i, {image = images.back or images[2], color = "White"})
        self.UI.setAttributes("ed" .. i, {value = build.equipment[i].n - 1, active = true})
        self.UI.setAttribute("ex" .. i, "active", true)
        self.UI.setAttribute("e" .. i, "active", true)
    end
    for i = 1, 3 do
        self.UI.setAttribute("tx" .. i, "active", build["title" .. i] and true or false)
        self.UI.setAttribute("sx" .. i, "active", build["ship" .. i] and true or false)
        self.UI.setAttribute("title" .. i, "active", build["ship" .. i] and build["ship" .. i].titles and true or false)
    end
    local index = #build.equipment + 1
    self.UI.setAttributes("eq" .. index, {image = ASSET_ROOT .. "ui/PADD/equipment.png", color = "White"})
    self.UI.setAttribute("ed" .. index, "active", false)
    self.UI.setAttribute("ex" .. index, "active", false)
    self.UI.setAttribute("e" .. index, "active", true)
    for i = #build.equipment + 2, 5 do
        self.UI.setAttribute("e" .. i, "active", false)
    end
end

function updateFlexPoints()
    fp = 0
    for i = 1, 3 do
        local ship = build["ship" .. i]
        if ship and ship.fp then
            fp = fp + ship.fp
        end
        local title = build["title" .. i]
        if title and title.fp then
            fp = fp + title.fp
        end
    end
    for i = 1, 2 do
        local transfer = build["option" .. i]
        local isSelected = build["select" .. i]
        if transfer and isSelected == "True" then
            fp = fp + transfer.fp
        end
    end
    for _, equip in pairs(build.equipment) do
        fp = fp + equip.n * equip.fp
    end
    checkSway()
end

function updateSway()
    sway = {}
    for _, id in ipairs(coreOfficers) do
        if build[id] and build[id].sway then
            for name, n in pairs(build[id].sway) do
                sway[name] = (sway[name] or 0) + n
            end
        end
    end
    checkSway()
end

function checkSway()
    local valid = true
    for f, value in pairs(sway) do
        local ntOfficers = 0 -- number of transfered officers
        for i = 1, 2 do
            local transfer = build["option" .. i]
            local isSelected = build["select" .. i]
            if transfer and isSelected and transfer.factions[f] and not transfer.factions[build.faction] then
                ntOfficers = ntOfficers + 1
            end
        end
        local ntCaps = build.ship1 and build.ship1.faction == f and 1 or 0 -- number of transfered captial ships
        local ntShips = 0 -- number of transfered non-capital ships
        for i = 2, 3 do
            local ship = build["ship" .. i]
            ntShips = ntShips + (ship and ship.faction == f and 1 or 0)
        end
        if value >= 5 then
            valid = valid and (ntCaps + ntShips <= 2)
        elseif value == 4 then
            valid = valid and (ntCaps + ntShips <= 1)
        elseif value == 3 then
            valid = valid and ((ntCaps <= 1 and ntShips < 1 and ntOfficers < 1) or (ntCaps < 1 and ntShips <=1 and ntOfficers <= 2))
        elseif value == 2 then
            valid = valid and ((ntCaps < 1 and ntShips <=1 and ntOfficers < 1) or (ntCaps < 1 and ntShips < 1 and ntOfficers <= 2))
        elseif value == 1 then
            valid = valid and (ntCaps < 1 and ntShips < 1 and ntOfficers <= 1)
        else
            valid = valid and (ntCaps < 1 and ntShips < 1 and ntOfficers < 1)
        end
    end
    -- Do something to show if sway is valid
end

function logTransfer(player, value, id)
    build[id] = value
    fleetStaging()
end

function reroll(player, value, id)
    local options = {math.random(6), math.random(5)}
    if options[2] >= options[1] then
        options[2] = options[2] + 1
    end
    build.option1 = build["trans" .. options[1]]
    build.option2 = build["trans" .. options[2]]
    fleetStaging()
end

function export(player, value, id)
    local save_data = {version = SAVE_VERSION, faction = build.faction}
    -- Officers
    for _, role in pairs(allOfficers) do
        local officer = build[role]
        if officer and officer.name then
            save_data[role] = {name = officer.name, subtitle = officer.subtitle}
        end
    end
    -- Directives
    for _, type in pairs(dirTypes) do
        if build[type] then
            save_data[type] = build[type].names[1]
        end
    end
    -- Ships
    for i = 1, 3 do
        local ship = "ship" .. i
        if build[ship] then
            save_data[ship] = build[ship].short
        end
        local title = "title" .. i
        if build[title] then
            save_data[title] = build[title].name
        end
    end
    -- Equipment
    if build.equipment and #build.equipment > 0 then
        save_data.equipment = {}
        for _, equip in pairs(build.equipment) do
            table.insert(save_data.equipment, {name = equip.name, n = equip.n})
        end
    end
    local data = {
        Name = "Custom_Token", LuaScriptState = JSON.encode(save_data), Nickname = "Isolinear Chip",
        Transform = {scaleX = 1, scaleY = 1, scaleZ = 1}, Tags = {"Save"},
        CustomImage = {
            ImageURL = ASSET_ROOT .. "factions/" .. build.faction .. "/save_token.png",
            CustomToken = {Thickness = 0.1, MergeDistancePixels = 1}
        }
    }
    local rot = self.getRotation().y
    spawnObjectData({
        data = data,
        position = self.getPosition() + Vector(-8.75, 0, 2):rotateOver("y", rot),
        rotation = Vector(0, rot + 180, 0)
    })
end

function import(player, value, id)
    local chips = getObjectsWithTag("Save")
    local distance = 1000
    local save = nil
    local pos = self.getPosition()
    build = {equipment = {}}
    for _, c in pairs(chips) do
        local d = (pos - c.getPosition()):magnitude()
        if d < distance then
            save = c
            distance = d
        end
    end
    if distance < 12 and save then
        local data = JSON.decode(save.script_state)
        if data.version ~= SAVE_VERSION then
            broadcastToColor("Save versions do not match, this may not work", player.color, Color.Red)
        end
        build.faction = data.faction
        -- Officers
        for _, role in pairs(allOfficers) do
            local temp = data[role]
            if temp then
                for _, officer in pairs(ASSETS.officers) do
                    if temp.name == officer.name and temp.subtitle == officer.subtitle then
                        build[role] = officer
                    end
                end
            end
        end
        -- Directives
        for _, type in pairs(dirTypes) do
            if data[type] then
                for _, dir in pairs(ASSETS.directives) do
                    if data[type] == dir.names[1] then
                        build[type] = dir
                    end
                end
            end
        end
        -- Ships
        for i = 1, 3 do
            local ship = "ship" .. i
            local title = "title" .. i
            if data[ship] then
                for _, shipData in pairs(ASSETS.ships) do
                    if data[ship] == shipData.short then
                        build[ship] = shipData
                    end
                    if data[title] and shipData.titles then
                        for _, titleData in pairs(shipData.titles) do
                            if data[title] == titleData.name then
                                build[title] = titleData
                            end
                        end
                    end
                end
            end
        end
        -- Equipment
        if data.equipment and #data.equipment > 0 then
            for i, equip in ipairs(data.equipment) do
                for _, eData in pairs(ASSETS.equipment) do
                    if equip.name == eData.name then
                        build.equipment[i] = eData
                        build.equipment[i].n = equip.n
                    end
                end
            end
        end
        showStaging()
    else
        broadcastToColor("No isolinear chips in range", player.color, Color.Red)
    end
end

function spawn(player, value, id)
    local pos = self.getPosition()
    local rot = self.getRotation()
    local cardPos = pos + Vector(10, 0, 0):rotateOver("y", rot.y)
    for _, type in pairs(dirTypes) do
        if build[type] then
            Directive:new(build[type]):spawnObject(pos + Vector(10, 0, 3.5):rotateOver("y", rot.y), Vector(0, rot.y + 180, 0))
        end
    end
    for _, role in pairs(coreOfficers) do
        if build[role] then
            Officer:new(build[role]):spawnObject(cardPos, Vector(0, rot.y + 180, 180))
        end
    end
    for i = 1, 2 do
        local transfer = build["option" .. i]
        local isSelected = build["select" .. i]
        if transfer and isSelected then
            Officer:new(transfer):spawnObject(cardPos, Vector(0, rot.y + 180, 180))
        end
    end
    for _, equip in pairs(build.equipment) do
        for i = 1, equip.n do
            Equipment:new(equip):spawnObject(cardPos, Vector(0, rot.y + 180, 180))
        end
    end
    for i = 1, 3 do
        local ship = build["ship" .. i]
        local title = build["title" .. i]
        if ship then
            GameType:new(ship):spawnObject(pos + Vector(15 * (i - 2), 0, 13):rotateOver("y", rot.y), Vector(0, rot.y + 180, 0), build.faction, title)
        end
    end
end

apps.taskForce = {start = taskForce, init = initTaskForce}