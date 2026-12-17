gtype = {} --: table

GameType = {} --: table

function GameType:new(o)
    o = o or {}
    local t = (o.gtype and gtype[o.gtype]) or self
    setmetatable(o, t)
    t.__index = t
    return o
end

function GameType:getName()
    return self.name
end

function GameType:getImages()
    return nil
end

Ship = GameType:new{gtype = "ship", spawnable = true} --:table

function Ship:getImages()
    local path = ASSET_ROOT .. "factions/" .. self.faction .. "/ships/" .. self.short .. "/"
    return {path .. "ship_board.png", path .. "image.png"}
end

function Ship:getTitleImages(name)
    local result
    for i, v in ipairs(self.titles) do
        if v.name == name then
            name = name:gsub(" ", "_"):gsub("'", ""):lower()
            local path = ASSET_ROOT .. "factions/" .. self.faction .. "/ships/" .. self.short .. "/title_" .. name
            result = {path .. "_front.png", path .. "_back.png"}
        end
    end
    return result
end

function Ship:toString()
    local result = "ship"
    for k, v in pairs(self) do
        result = result .. (type(v) == "string" and k~= "gtype" and " " .. v or "")
    end
    return result
end

function Ship:spawnObject(pos, rot, faction, title)
    faction = faction or self.faction
    pos = pos or Vector(0,0,0)
    rot = rot or Vector(0,0,0)
    local path = "assets/factions/" .. self.faction .. "/ships/" .. self.short .. "/"
    local ship_xml = Global.call("getFile", path .. self.short .. ".xml")
    local script = "default = \"" .. self.short .. "\"\n"
    script = script .. Global.call("getFile", "code/ships/ship.lua")
    local result = {
        data = {
            Name = "Custom_Model", Transform = {scaleX = 1, scaleY = 1, scaleZ = 1}, Nickname = self.name,
            CustomMesh = {
                MeshURL = ASSET_ROOT .. "misc/ship_board.obj",
                DiffuseURL = ROOT .. path .. "ship_board.png",
                MaterialIndex = 3, Convex = false
            },
            LuaScript = script, XmlUI = ship_xml, Tags = {"Ship"}
        },
        position = pos,
        rotation = rot
    }
    -- Spawn damage deck
    local back = ROOT .. path .. "crit_back.png"
    for i = 1, self.crit_deck_size do
        local front = ROOT .. path .. "crit_" .. i .. ".png"
        local offset = Vector(-6.25, 0, 6):rotateOver("y", rot.y)
        local card = spawnObject({type = "CardCustom", position = pos + offset, rotation = Vector(0, rot.y, 180)})
        card.setCustomObject({face = front, back = back, sound = false})
    end
    -- Spawn line officer
    local officers = Global.getTable("ASSETS").officers
    for i, officer in ipairs(officers) do
        if officer.line_officer and officer.factions[faction] then
            local offset = Vector(-3, 0, 6):rotateOver("y", rot.y)
            Officer:new(officer):spawnObject(pos + offset, Vector(0, rot.y, 180))
        end
    end
    -- Spawn title
    if title and title.name then
        local offset = Vector(-6.25, 0, -2):rotateOver("y", rot.y)
        Title:new(title):spawnObject(pos + offset, Vector(0, rot.y, 180))
    end
    return spawnObjectData(result)
end

function Ship:getTitles()
    local results = {}
    if self.titles then
        for _, title in pairs(self.titles) do
            local prefix = ASSETS.factions[self.faction].prefix
            local name = ((prefix and prefix .. " ") or "") ..  title.name
            table.insert(results, GameType:new({
                gtype = "title", name = name, class = self.name, faction = self.faction, role = self.role,
                size = self.size, short = self.short, images = self:getTitleImages(title.name),
                script = title.script, xml = title.xml, data = title.data
            }))
        end
    end
    return results
end

Auxiliary = Ship:new() --: table

function Auxiliary:getImages()
    local path = ASSET_ROOT .. "factions/" .. self.faction .. "/ships/" .. self.short .. "/"
    return {path .. self.short .. "_front.png", path .. self.short .. "_back.png"}
end

function Auxiliary:spawnObject(pos, rot)
    pos = pos or Vector(0,0,0)
    rot = rot or Vector(0,0,0)
    local path = "assets/factions/" .. self.faction .. "/ships/" .. self.short .. "/"
    local ship_xml = Global.call("getFile", path .. self.short .. ".xml")
    local script = "default = \"" .. self.short .. "\"\n"
    script = script .. Global.call("getFile", "code/ships/ship.lua")
    local card = spawnObject({type = "CardCustom", position = pos, rotation = rot, scale = {1.47, 1, 1.47}})
    local images = self:getImages()
    card.setCustomObject({face = images[1], back = images[2], sound = false})
    card.setLuaScript(script)
    card.setName(self.name)
    card.UI.setXml(ship_xml)
    return card
end

Card = GameType:new{spawnable = true} --: table

function Card:new(o)
    o = o or {}
    setmetatable(o, self)
    self.__index = self
    return o
end

function Card:getImages()
    return self.images
end

function Card:spawnObject(pos, rot)
    local card = spawnObject({type = "CardCustom", position = pos, rotation = rot})
    local images = self:getImages()
    card.setCustomObject({face = images[1], back = images[2]})
    local data = card.getData()
    card.destroy()
    if self.xml then
        data.XmlUI = Global.call("getFile", self.xml)
    end
    if self.script then
        data.LuaScript = Global.call("getFile", self.script)
        if self.data then
            data.LuaScript = data.LuaScript .. "\n" .. self.data
        end
    end
    if self.token then
        local token_data = {data = ASSETS.tokens[self.token].data}
        local offset = Vector(-2, 0, 0):rotateOver("y", rot.y)
        token_data.rotation = rot
        token_data.position = pos + offset
        spawnObjectData(token_data)
    end
    return spawnObjectData({data = data})
end

function Card:toString()
    local result = ""
    for k, v in pairs(self) do
        result = result .. (type(v) == "string" and " " .. v or "")
    end
    return result
end

Title = Card:new{gtype = "title"} --: table

Officer = Card:new{gtype = "officer"} --: table

function Officer:new(o)
    o = o or {}
    setmetatable(o, self)
    self.__index = self
    return o
end

function Officer:getImages()
    local fullName = string.gsub(self.name .. (self.subtitle and "_" .. self.subtitle or ""), "%s", "_")
    local path = ASSET_ROOT .. "officers/" .. fullName:gsub("[^%w%d%s-_]", ""):gsub("%s", "_")
    local result = {path .. ".png", path .. "_back.png"}
    return result
end

function Officer:toString()
    local result = "officer"
    for k, v in pairs(self) do
        if k == "factions" or k == "sway" or k == "roles" or k == "abilities" or k == "skills" then
            result = result .. (k == "sway" and " sway" or "")
            for i, j in pairs(v) do
                result = result .. " " .. i
                if type(j) ~= "boolean" then
                    result = result .. "" .. j
                end
            end
        elseif k == "unique" then
            result = result .. (v and " unique" or "")
        elseif k == "line_officer" then
            result = result .. (v and " line officer" or "")
        elseif type(v) == "string" and k ~= "gtype" then
            result = result .. " " .. v
        end
    end
    return result
end

function Officer:getName()
    return self.name .. (self.subtitle and ", " .. self.subtitle or "")
end

Equipment = Card:new{gtype = "equipment"} --: table

function Equipment:getImages()
    local path = ASSET_ROOT .. "/equipment/" .. string.gsub(self.name, " ", "_")
    local result = {path .. ".png", path .. "_back.png"}
    return result
end

function Equipment:toString()
    local result = "equipment "
    for k, v in pairs(self) do
        result = result .. (type(v) == "string" and " " .. v or "")
    end
    if self.factions then
        for k, v in pairs(self.factions) do
            result = result .. (v and k or "")
        end 
    end
    return result
end

Directive = Card:new{gtype = "directive"} --: table

function Directive:getName()
    return self.names[1] .. "/" .. self.names[2]
end

function Directive:getImages()
    local path = ASSET_ROOT .. "/factions/" .. self.faction .. "/directives/"
    local result = {}
    for i, name in ipairs(self.names) do
        result[i] = string.gsub(string.gsub(path .. name .. ".png", " ", "_"), "'", "")
    end
    return result
end

function Directive:toString()
    return self:getName() .. Card.toString(self)
end

function Directive:spawnObject(pos, rot)
    pos = pos or Vector(0, 0, 0)
    rot = rot or Vector(0, 0, 0)
    local card = spawnObject({type = "CardCustom", position = pos, rotation = rot})
    local images = self:getImages()
    card.setCustomObject({face = images[1], back = images[2]})
    if self.teams then
        for _, team in ipairs(self.teams) do
            local path = ASSET_ROOT .. "/factions/" .. self.faction .. "/teams/team_"
            local team_card = spawnObject({
                type = "CardCustom",
                position = pos + Vector(-4, 0, 0.25):rotateOver("y", rot.y),
                rotation = rot,
                scale = Vector(1.33, 1, 1.33)
            })
            team_card.setCustomObject({face = path .. team[1] .. ".png", back = path .. team[2] .. ".png"})
        end
    end
    return card
end

Mission = Card:new{gtype = "mission"} --: table

function Mission:spawnObject(pos, rot)
    local card = Card.spawnObject(self, pos, rot)
    card.setScale(Vector(1.474092, 1, 1.474092))
    card.setTags(self.tags)
    card.setGMNotes(self:getName())
    return card
end

function Mission:getImages()
    local path = ROOT .. "assets/cards/" .. self.gtype .. "/"
    local images = {
        string.gsub(path .. self.name .. ".png", " ", "_"), path .. "back.png"
    }
    return images
end

Overture = Mission:new{gtype = "overture"} --: table
Situation = Mission:new{gtype = "situation"} --: table
Complication = Mission:new{gtype = "complication"} --: table

function Complication:spawnObject(pos, rot)
    local card = Mission.spawnObject(self, pos, rot)
    card.setSnapPoints({
        {position = {-0.6, -0.2,  0.45}},
        {position = { 0.6, -0.2,  0.45}},
        {position = { 0.0, -0.2, -0.35}}
    })
    return card
end

Keyword = GameType:new{gtype = "keyword"} --: table

function Keyword:toString()
    local result = "keyword " .. self.name .. " " .. self.text
    return result
end

Feature = GameType:new{gtype = "feature", spawnable = true} --: table

function Feature:spawnObject(pos, rot)
    pos = pos or Vector(0, 0, 0)
    rot = rot or Vector(0, 0, 0)
    if not ASSETS then
        ASSETS = Global.getTable("ASSETS")
    end
    self.image = self.image or (ASSETS.tokens.features[self.type] and ASSETS.tokens.features[self.type].image)
    if self.type == "anomalies" then
        local data = {
            Name = "Custom_Model_Bag", Nickname = "Anomalies Bag",
            Transform = {scaleX = 1, scaleY = 1, scaleZ = 1},
            CustomMesh = {
                MeshURL = ROOT .. "assets/tokens/features/feature_mesh.obj",
                ColliderURL = ROOT .. "assets/tokens/features/feature_mesh.obj",
                DiffuseURL = ROOT .. "assets/tokens/features/anomalies.png",
                TypeIndex = 6
            },
            Bag = {Order = 2},
            ContainedObjects = {}
        }
        for i = 1, 8 do 
            data.ContainedObjects[i] = Feature:new({
                name = self.name, description = self.description, image = "anomaly_" .. i .. ".png"
            }):createData()
        end
        spawnObjectData({data = data, position = pos, rotation = rot})
    elseif self.image then
        spawnObjectData({data = self:createData(), position = pos, rotation = rot})
    end
end

function Feature:createData()
    local data = {
        Name = "Custom_Model", Nickname = self.name, Transform = {scaleX = 1, scaleY = 1, scaleZ = 1},
        Description = self.description,
        CustomMesh = {
            MeshURL = ROOT .. "assets/tokens/features/feature_mesh.obj",
            ColliderURL = ROOT .. "assets/tokens/features/feature_collider.obj",
            DiffuseURL = ROOT .. "assets/tokens/features/" .. self.image
        },
        LuaScript = Global.call("getFile", "code/geometry/ranges.lua") .. "\ngeometry = feat_geometry",
        XmlUI = Global.call("getFile", "code/geometry/feature.xml")
    }
    return data
end

Objective = Feature:new{gtype = "objective", spawnable = true} --: table

function Objective:spawnObject(pos, rot)
    pos = pos or Vector(0, 0, 0)
    rot = rot or Vector(0, 0, 0)
    if not ASSETS then
        ASSETS = Global.getTable("ASSETS")
    end
    self.image = self.image or (ASSETS.tokens.objectives[self.type] and ASSETS.tokens.objectives[self.type].image)
    if self.image then
        spawnObjectData({data = self:createData(), position = pos, rotation = rot})
    end
end

gtype = {
    ship = Ship, auxiliary = Auxiliary, officer = Officer, equipment = Equipment, keyword = Keyword,
    feature = Feature, objective = Objective, overture = Overture, situation = Situation, complication = Complication,
    directive = Directive, title = Title
}