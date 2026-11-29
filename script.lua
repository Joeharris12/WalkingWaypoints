-- Fast Walking Waypoint Controller V6
local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")
local player = Players.LocalPlayer
local waypoints = {}
local running, runId = false, 0
local activeHumanoid, originalSpeed
local autoJump, antiAFK, closed = true, true, false
local fileName = "WalkingWaypoints.json"
local parent = player:WaitForChild("PlayerGui")
local oldGui = parent:FindFirstChild("WalkingWaypoints")
if oldGui then oldGui:Destroy() end
local gui = Instance.new("ScreenGui")
gui.Name = "WalkingWaypoints"
gui.ResetOnSpawn = false
gui.Parent = parent
local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(320, 500)
frame.Position = UDim2.new(0.5, -160, 0.5, -250)
frame.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
frame.Active = true
frame.Draggable = true
frame.Parent = gui
Instance.new("UICorner", frame)

-- Creates a label.
local function label(text,x,y,w,h)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.fromOffset(w,h)
    l.Position = UDim2.fromOffset(x,y)
    l.BackgroundTransparency = 1
    l.TextColor3 = Color3.new(1,1,1)
    l.Font = Enum.Font.GothamBold
    l.TextSize = 14
    l.Text = text
    l.Parent = frame
    return l
end
-- Creates a clickable button.
local function button(text,x,y,w,h,callback)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(w,h)
    b.Position = UDim2.fromOffset(x,y)
    b.BackgroundColor3 = Color3.fromRGB(55,75,115)
    b.TextColor3 = Color3.new(1,1,1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 13
    b.Text = text
    b.Parent = frame
    Instance.new("UICorner",b)
    b.Activated:Connect(callback)
    return b
end
-- Creates an editable setting.
local function input(default,x,y,w,h)
    local b = Instance.new("TextBox")
    b.Size = UDim2.fromOffset(w,h)
    b.Position = UDim2.fromOffset(x,y)
    b.BackgroundColor3 = Color3.fromRGB(42,45,55)
    b.TextColor3 = Color3.new(1,1,1)
    b.TextSize = 14
    b.Text = default
    b.ClearTextOnFocus = false
    b.Parent = frame
    Instance.new("UICorner",b)
    return b
end
label("WALKING WAYPOINTS V6",10,5,260,35)
label("Walking Speed",10,45,145,25)
local speedBox = input("80",160,45,145,25)
label("Waypoint Wait Time",10,78,145,25)
local waitBox = input("0.5",160,78,145,25)
local status = label("Status: Idle",10,172,300,25)
status.TextSize = 12
local afkStatus = label("Anti-AFK: Starting...",10,198,300,20)
afkStatus.TextSize = 11
afkStatus.TextColor3 = Color3.fromRGB(100,220,150)
local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(10,255)
list.Size = UDim2.fromOffset(300,110)
list.BackgroundColor3 = Color3.fromRGB(34,36,44)
list.ScrollBarThickness = 5
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.Parent = frame
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0,4)
layout.Parent = list
-- Returns the character components.
local function getCharacter()
    local c = player.Character
    if not c then return nil,nil end
    return c:FindFirstChildOfClass("Humanoid"),c:FindFirstChild("HumanoidRootPart")
end
-- Stops movement and restores the previous speed.
local function stopWalking()
    running = false
    runId += 1
    if activeHumanoid and activeHumanoid.Parent then
        activeHumanoid.WalkSpeed = originalSpeed
        local root = activeHumanoid.Parent:FindFirstChild("HumanoidRootPart")
        if root then activeHumanoid:MoveTo(root.Position) end
        activeHumanoid:Move(Vector3.zero)
    end
    activeHumanoid = nil
    if not closed then status.Text = "Status: Stopped" end
end
-- Refreshes the list of recorded waypoints.
local function refreshList()
    for _,child in ipairs(list:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end
    for i,p in ipairs(waypoints) do
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1,-8,0,30)
        row.BackgroundColor3 = Color3.fromRGB(48,51,62)
        row.Parent = list
        local t = Instance.new("TextLabel")
        t.Size = UDim2.new(1,-35,1,0)
        t.BackgroundTransparency = 1
        t.TextColor3 = Color3.new(1,1,1)
        t.TextSize = 12
        t.Text = string.format("%d: (%.1f, %.1f, %.1f)",i,p.X,p.Y,p.Z)
        t.Parent = row
        local d = Instance.new("TextButton")
        d.Size = UDim2.fromOffset(28,26)
        d.Position = UDim2.new(1,-30,0,2)
        d.BackgroundColor3 = Color3.fromRGB(170,50,50)
        d.TextColor3 = Color3.new(1,1,1)
        d.Text = "X"
        d.Parent = row
        d.Activated:Connect(function()
            stopWalking()
            table.remove(waypoints,i)
            refreshList()
        end)
    end
end
-- Records the current location.
local function addWaypoint()
    local _,root = getCharacter()
    if root then
        stopWalking()
        table.insert(waypoints,root.Position)
        refreshList()
        status.Text = "Saved waypoint "..#waypoints
    end
end
-- Measures horizontal distance.
local function horizontalDistance(a,b)
    return Vector3.new(a.X-b.X,0,a.Z-b.Z).Magnitude
end
-- Walks toward a path point.
local function moveToPoint(humanoid,root,point,currentRun)
    local reached,finished = false,false
    local connection = humanoid.MoveToFinished:Connect(function(success)
        reached,finished = success,true
    end)
    local configuredSpeed=math.clamp(tonumber(speedBox.Text) or 80,1,250)
    humanoid.WalkSpeed=math.min(configuredSpeed,math.max(3,horizontalDistance(root.Position,point)*4))
    humanoid:MoveTo(point)
    local startTime = os.clock()
    while not finished do
        if not running or currentRun ~= runId or not root.Parent or humanoid.Health <= 0 then
            connection:Disconnect()
            return false
        end
        humanoid.WalkSpeed = math.min(configuredSpeed,math.max(3,horizontalDistance(root.Position,point)*4))
        if horizontalDistance(root.Position,point)<2 and math.abs(root.Position.Y-point.Y)<5 then
            reached = true
            break
        end
        if os.clock()-startTime>5 then break end
        task.wait(0.03)
    end
    connection:Disconnect()
    return reached
end
-- Fine positioning using normal humanoid movement, without teleporting.
local function preciseArrival(humanoid,root,target,currentRun)
    local deadline = os.clock()+8
    local stableSince = nil
    while running and currentRun==runId and root.Parent and humanoid.Health>0 and os.clock()<deadline do
        local delta = target-root.Position
        local flat = Vector3.new(delta.X,0,delta.Z)
        local distance = flat.Magnitude
        local velocity = root.AssemblyLinearVelocity
        local horizontalSpeed = Vector3.new(velocity.X,0,velocity.Z).Magnitude
        if math.abs(delta.Y)>1 then
            humanoid:Move(Vector3.zero,false)
            return false
        end
        if distance<=0.5 then
            humanoid:Move(Vector3.zero,false)
            if horizontalSpeed<=0.5 and humanoid.FloorMaterial~=Enum.Material.Air then
                stableSince = stableSince or os.clock()
                if os.clock()-stableSince>=0.15 then return true end
            else
                stableSince=nil
            end
        else
            stableSince=nil
            local configuredSpeed=math.clamp(tonumber(speedBox.Text) or 80,1,250)
            humanoid.WalkSpeed=math.min(configuredSpeed,math.clamp(distance*3,1,8))
            humanoid:Move(flat.Unit,false)
        end
        task.wait()
    end
    if running and currentRun==runId and root.Parent then
        humanoid:Move(Vector3.zero,false)
    end
    return false
end

-- Computes and follows a walking route around obstacles.
local function walkToWaypoint(humanoid,root,target,currentRun)
    local attempts = 0
    while running and currentRun == runId do
        if not root.Parent or humanoid.Health<=0 then return false end
        if horizontalDistance(root.Position,target)<3 and math.abs(root.Position.Y-target.Y)<=1 then
            status.Text="Precision arrival..."
            if preciseArrival(humanoid,root,target,currentRun) then return true end
            if not running or currentRun~=runId then return false end
        end
        attempts += 1
        if attempts>8 then return false end
        local path = PathfindingService:CreatePath({AgentRadius=2,AgentHeight=5,AgentCanJump=autoJump,AgentCanClimb=false,WaypointSpacing=6})
        local success = pcall(function() path:ComputeAsync(root.Position,target) end)
        if not running or currentRun~=runId then path:Destroy(); return false end
        if not success or path.Status~=Enum.PathStatus.Success then
            path:Destroy()
            status.Text = "Recalculating path..."
            task.wait(0.3)
            continue
        end
        local blocked,currentIndex = false,1
        local connection = path.Blocked:Connect(function(index)
            if index>=currentIndex then blocked=true end
        end)
        for index,point in ipairs(path:GetWaypoints()) do
            currentIndex=index
            if not running or currentRun~=runId or blocked then break end
            if autoJump and point.Action==Enum.PathWaypointAction.Jump then humanoid.Jump=true end
            if not moveToPoint(humanoid,root,point.Position,currentRun) then blocked=true; break end
        end
        connection:Disconnect()
        path:Destroy()
        if not running or currentRun~=runId then return false end
        if blocked then status.Text="Avoiding obstacle..."; task.wait(0.1) end
    end
    return false
end
-- Starts the continuous waypoint loop.
local function startWalking()
    if running then return end
    if #waypoints==0 then status.Text="Add a waypoint first!"; return end
    local humanoid,root=getCharacter()
    if not humanoid or not root then return end
    running=true
    runId+=1
    local currentRun=runId
    activeHumanoid=humanoid
    originalSpeed=humanoid.WalkSpeed
    humanoid.WalkSpeed=math.clamp(tonumber(speedBox.Text) or 80,1,250)
    task.spawn(function()
        local success,err=pcall(function()
            while running and currentRun==runId do
                for i,target in ipairs(waypoints) do
                    if not running or currentRun~=runId then return end
                    status.Text="Walking to waypoint "..i.."/"..#waypoints
                    if not walkToWaypoint(humanoid,root,target,currentRun) then
                        if currentRun==runId then stopWalking(); status.Text="Blocked or precision arrival failed" end
                        return
                    end
                    humanoid:Move(Vector3.zero,false)
                    status.Text="Reached waypoint "..i
                    task.wait(math.max(math.clamp(tonumber(waitBox.Text) or 0.5,0,60),0.03))
                end
                if currentRun==runId then status.Text="Restarting route..." end
            end
        end)
        if not success and currentRun==runId then stopWalking(); status.Text="Movement error"; warn(err) end
    end)
end
local routeBox=input("",10,415,300,30)
routeBox.PlaceholderText="Route export / import JSON"
routeBox.TextSize=11
-- Saves a route.
local function saveRoute()
    local data={}
    for _,p in ipairs(waypoints) do table.insert(data,{x=p.X,y=p.Y,z=p.Z}) end
    local json=HttpService:JSONEncode(data)
    routeBox.Text=json
    if type(writefile)=="function" and pcall(writefile,fileName,json) then
        status.Text="Route saved!"
        return
    end
    status.Text="Copy route text to save"
end
-- Loads a route.
local function loadRoute()
    local json=routeBox.Text
    if json=="" and type(readfile)=="function" then
        local success,content=pcall(readfile,fileName)
        if success then json=content end
    end
    local success,loaded=pcall(function()
        local data=HttpService:JSONDecode(json)
        local points={}
        assert(type(data)=="table")
        for _,p in ipairs(data) do
            assert(type(p.x)=="number" and type(p.y)=="number" and type(p.z)=="number")
            table.insert(points,Vector3.new(p.x,p.y,p.z))
        end
        return points
    end)
    if success then
        stopWalking()
        waypoints=loaded
        refreshList()
        status.Text="Route loaded!"
    else status.Text="Invalid saved route" end
end
local jumpButton
jumpButton=button("AUTO JUMP: ON",10,110,300,27,function()
    autoJump=not autoJump
    jumpButton.Text=autoJump and "AUTO JUMP: ON" or "AUTO JUMP: OFF"
    jumpButton.BackgroundColor3=autoJump and Color3.fromRGB(40,130,80) or Color3.fromRGB(150,50,50)
end)
jumpButton.BackgroundColor3=Color3.fromRGB(40,130,80)
local afkButton
local nextAFK=os.clock()+600
afkButton=button("ANTI-AFK: ON",10,142,300,27,function()
    antiAFK=not antiAFK
    nextAFK=os.clock()+600
    afkButton.Text=antiAFK and "ANTI-AFK: ON" or "ANTI-AFK: OFF"
    afkButton.BackgroundColor3=antiAFK and Color3.fromRGB(40,130,80) or Color3.fromRGB(150,50,50)
end)
afkButton.BackgroundColor3=Color3.fromRGB(40,130,80)
-- Attempts unsupported input simulation.
local function sendAntiAFKInput()
    local success=pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new(0,0))
    end)
    if success then print("Anti-AFK input attempted") else warn("Anti-AFK input failed") end
    return success
end
-- Updates the ten-minute timer.
task.spawn(function()
    while not closed do
        if antiAFK then
            local remaining=math.max(0,math.ceil(nextAFK-os.clock()))
            afkStatus.Text=string.format("Next Anti-AFK input: %02d:%02d",math.floor(remaining/60),remaining%60)
            if remaining<=0 then
                local success=sendAntiAFKInput()
                nextAFK=os.clock()+600
                afkStatus.Text=success and "Anti-AFK input attempted!" or "Anti-AFK input failed!"
                task.wait(2)
            end
        else afkStatus.Text="Anti-AFK disabled" end
        task.wait(1)
    end
end)
button("ADD WAYPOINT",10,222,300,28,addWaypoint)
button("START LOOP",10,375,145,32,startWalking)
button("STOP",165,375,145,32,stopWalking)
button("SAVE",10,455,95,30,saveRoute)
button("LOAD",112,455,95,30,loadRoute)
button("CLEAR",215,455,95,30,function()
    stopWalking()
    waypoints={}
    refreshList()
    status.Text="Waypoints cleared"
end)
local respawnConnection=player.CharacterRemoving:Connect(stopWalking)
button("X",280,8,28,28,function() gui:Destroy() end)
gui.Destroying:Connect(function()
    closed=true
    antiAFK=false
    stopWalking()
    respawnConnection:Disconnect()
end)
refreshList()
print("Walking Waypoint Controller V6 loaded!")
