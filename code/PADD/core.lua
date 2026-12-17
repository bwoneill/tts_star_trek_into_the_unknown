ROOT = Global.getVar("ROOT") --: string

ASSET_ROOT = Global.getVar("ASSET_ROOT") --: string

apps = {} --: table

spawnEnabled = false --: boolean

ASSETS = nil --: table

LIBRARY = nil --: table

function onLoad()
    Wait.condition(delayedStart, function() return Global.getVar("library_built") end)
end

function delayedStart()
    log("Starting PADD")
    ASSETS = Global.getTable("ASSETS")
    LIBRARY = Global.getTable("LIBRARY")
    for name, app in pairs(apps) do
        if app and app.init then
            app.init()
        end
    end
    self.UI.show("startPanel")
    Wait.condition(function () spawnEnabled = true end, function () return Global.call("checkConnections") end)
    start()
end

function start(player, value, id)
    for name, _  in pairs(apps) do
        self.UI.setAttribute(name, "active", false)
    end
    if apps[value] and apps[value].start then
        apps[value].start()
    end
end

function close(player, value, id)
    self.UI.setAttribute(value, "active", false)
end