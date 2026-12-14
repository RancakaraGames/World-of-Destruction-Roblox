--!strict
-- City Garage: all GUI instances are authored in StarterGui. This script only binds and updates them.
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local UserInputService=game:GetService("UserInputService")
local Workspace=game:GetService("Workspace")
local player=Players.LocalPlayer
local playerGui=player:WaitForChild("PlayerGui")
local VehicleCatalog=require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VehicleCatalog"))
local gui=playerGui:WaitForChild("WorldOfDestructionShopGui") :: ScreenGui
local modal=gui:WaitForChild("SpeedShopModal") :: Frame
local scale=modal:WaitForChild("ResponsiveScale") :: UIScale
local header=modal:WaitForChild("Header") :: Frame
local status=header:WaitForChild("StatusBanner") :: TextLabel
local close=header:WaitForChild("CloseBtn") :: TextButton
local tabs=modal:WaitForChild("TabBar") :: Frame
local vehiclesTab=tabs:WaitForChild("VehiclesTabBtn") :: TextButton
local upgradesTab=tabs:WaitForChild("UpgradesTabBtn") :: TextButton
local vehiclesPage=modal:WaitForChild("VehiclesPage") :: Frame
local upgradesPage=modal:WaitForChild("UpgradesPage") :: Frame
local vehicleList=vehiclesPage:WaitForChild("VehicleList") :: ScrollingFrame
local showroom=modal:WaitForChild("Showroom3DCard") :: Frame
local viewport=showroom:WaitForChild("Vehicle3DViewport") :: ViewportFrame
local camera=viewport:WaitForChild("PreviewCamera") :: Camera
viewport.CurrentCamera=camera
local world=viewport:WaitForChild("PreviewWorld") :: WorldModel
local previewTitle=showroom:WaitForChild("PreviewCarTitle") :: TextLabel
local tierText=(showroom:WaitForChild("VehicleClassBadge") :: Frame):WaitForChild("TierText") :: TextLabel
local partsBadge=showroom:WaitForChild("PreviewPartsBadge") :: TextLabel
local action=showroom:WaitForChild("ActionBtn") :: TextButton
local bars={}
for _,k in ipairs({"Speed","Handling","Armor","Utility"}) do bars[string.lower(k)]=((showroom:WaitForChild(k.."Bar") :: Frame):WaitForChild("Fill") :: Frame) end
local vehicleData={
 {id="Compact",name="SPARK COMPACT",price=0,speed=.55,handling=.88,armor=.40,utility=.35,tier="CITY COMPACT • EVERYDAY DRIVE",color=Color3.fromRGB(65,205,255)},
 {id="Sedan",name="CRUISER V8 SEDAN",price=1500,speed=.65,handling=.78,armor=.55,utility=.50,tier="CITY SEDAN • DAILY DRIVER",color=Color3.fromRGB(75,235,130)},
 {id="Muscle",name="APEX SPORT GT",price=4500,speed=.82,handling=.68,armor=.65,utility=.72,tier="SPORT COUPE • PERFORMANCE",color=Color3.fromRGB(110,245,150)},
 {id="SUV",name="TITAN 4X4 SUV",price=9000,speed=.70,handling=.65,armor=.82,utility=.80,tier="UTILITY SUV • HEAVY DUTY",color=Color3.fromRGB(255,200,50)},
 {id="Pickup",name="RANCH UTILITY PICKUP",price=15000,speed=.74,handling=.64,armor=.85,utility=.86,tier="UTILITY PICKUP • WORK READY",color=Color3.fromRGB(255,175,45)},
 {id="Sports",name="APEX HYPER GT",price=28000,speed=.98,handling=.94,armor=.58,utility=.65,tier="SPORTS CLASS • HIGH PERFORMANCE",color=Color3.fromRGB(255,150,40)},
 {id="MonsterTruck",name="TITAN XL 6X6",price=50000,speed=.78,handling=.60,armor=.94,utility=.96,tier="OFF-ROAD 6X6 • ALL TERRAIN",color=Color3.fromRGB(255,105,45)},
 {id="Bulldozer",name="GOLIATH WORK VEHICLE",price=95000,speed=.58,handling=.52,armor=1,utility=1,tier="WORK VEHICLE • CONSTRUCTION",color=Color3.fromRGB(255,65,85)}
}
local tracks={
 {id="Plow",name="FRONT UTILITY",benefit="+HEAVY-DUTY",cost=400,color=Color3.fromRGB(255,75,85)},
 {id="Engine",name="ENGINE",benefit="+TOP SPEED",cost=400,color=Color3.fromRGB(255,130,50)},
 {id="Armor",name="DURABILITY",benefit="+VEHICLE DURABILITY",cost=400,color=Color3.fromRGB(75,225,125)},
 {id="Nitro",name="BOOST",benefit="+ACCELERATION",cost=400,color=Color3.fromRGB(55,185,255)},
 {id="Magnet",name="SERVICE BONUS",benefit="+JOB CASH",cost=400,color=Color3.fromRGB(255,215,65)}
}
local costs={400,900,1800,3200,5500}
local selectedId=tostring(player:GetAttribute("SelectedVehicle") or player:GetAttribute("EquippedVehicle") or "Compact")
local focused=vehicleData[1]
local highlight=nil
local activeModel=nil
local yaw=28
local unlocked={Compact=true}
local rowBindings={}
local upgradeBindings={}
local function money(n) return tostring(math.floor(n)):reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","") end
local function cash()
 local n=player:GetAttribute("Cash")
 if typeof(n)=="number" then return n end
 local ls=player:FindFirstChild("leaderstats")
 local v=ls and ls:FindFirstChild("Cash")
 return v and tonumber(v.Value) or 0
end
local function level(id) return math.clamp(tonumber(player:GetAttribute(id.."Level") or player:GetAttribute("Upgrade_"..id)) or 1,1,5) end
local function remote(names,...)
 local folder=ReplicatedStorage:FindFirstChild("Remotes")
 if not folder then return false,nil end
 for _,name in ipairs(names) do
  local r=folder:FindFirstChild(name)
  if r and r:IsA("RemoteFunction") then local ok,result=pcall(function(...) return r:InvokeServer(...) end,...); return ok,result end
  if r and r:IsA("RemoteEvent") then r:FireServer(...); return true,true end
 end
 return false,nil
end
local function isUnlocked(id)
 if unlocked[id] then return true end
 if string.find(tostring(player:GetAttribute("UnlockedVehicles") or ""),id,1,true) then unlocked[id]=true; return true end
 return false
end
local function rebuildPreview()
 if activeModel then activeModel:Destroy() end
 local upgrades={CFrame=CFrame.new(),EngineLevel=level("Engine")-1,ArmorLevel=level("Armor")-1,NitroLevel=level("Nitro")-1,PlowLevel=level("Plow")-1,MagnetLevel=level("Magnet")-1}
 if highlight then upgrades[highlight.."Level"]=math.max(3,upgrades[highlight.."Level"] or 0) end
 local model=VehicleCatalog.BuildVehicle(focused.id,upgrades)
 for _,d in ipairs(model:GetDescendants()) do if d:IsA("BasePart") then d.Anchored=true; d.CanCollide=false elseif d:IsA("ProximityPrompt") then d:Destroy() end end
 if highlight then
  local keys={Plow={"Plow","BulldozerBlade"},Engine={"EngineSupercharger","EngineIntake","Supercharger","Blower"},Armor={"ArmorSideBar","ArmorRoofCage"},Nitro={"NitroBottle","NitroGlowBand"},Magnet={"MagnetPedestal","MagnetGoldCoil"}}
  for _,d in ipairs(model:GetDescendants()) do if d:IsA("BasePart") then for _,key in ipairs(keys[highlight] or {}) do if string.find(d.Name,key,1,true) then d.Material=Enum.Material.Neon; d.Color=tracks[table.find({"Plow","Engine","Armor","Nitro","Magnet"},highlight)].color; break end end end end
 end
 local pedestal=Instance.new("Part"); pedestal.Name="ShowroomTurntable"; pedestal.Shape=Enum.PartType.Cylinder; pedestal.Size=Vector3.new(.4,21,21); pedestal.CFrame=CFrame.new(0,-2.4,0)*CFrame.Angles(0,0,math.rad(90)); pedestal.Color=Color3.fromRGB(22,30,48); pedestal.Material=Enum.Material.Metal; pedestal.Anchored=true; pedestal.CanCollide=false; pedestal.Parent=model
 model.Parent=world; activeModel=model
 partsBadge.Text=highlight and ("HIGHLIGHTING 3D PART: "..string.upper(highlight)) or "3D PARTS: STOCK"
end
local function refresh()
 previewTitle.Text=focused.name; tierText.Text=focused.tier; tierText.TextColor3=focused.color
 bars.speed.Size=UDim2.fromScale(math.clamp(focused.speed+(level("Engine")-1)*.04,0,1),1)
 bars.handling.Size=UDim2.fromScale(focused.handling,1)
 bars.armor.Size=UDim2.fromScale(math.clamp(focused.armor+(level("Armor")-1)*.04,0,1),1)
 bars.utility.Size=UDim2.fromScale(focused.utility,1)
 local owned=isUnlocked(focused.id)
 action.Text=selectedId==focused.id and "EQUIPPED • RESPAWN" or (owned and "EQUIP & SPAWN" or "BUY & EQUIP • $"..money(focused.price))
 for _,v in ipairs(vehicleData) do
  local row=rowBindings[v.id]
  local own=isUnlocked(v.id)
  row.price.Text=selectedId==v.id and "EQUIPPED" or (own and "OWNED" or (v.price==0 and "FREE" or "$"..money(v.price)))
  row.price.TextColor3=own and Color3.fromRGB(95,230,150) or Color3.fromRGB(255,215,65)
  row.button.BackgroundColor3=focused.id==v.id and Color3.fromRGB(36,56,96) or Color3.fromRGB(26,32,48)
 end
 for _,t in ipairs(tracks) do
  local ui=upgradeBindings[t.id]; local lv=level(t.id)
  ui.label.Text=string.format("%s (LV. %d/5)",t.name,lv)
  for i,pip in ipairs(ui.pips) do pip.BackgroundColor3=i<=lv and t.color or Color3.fromRGB(35,40,56) end
  ui.button.Text=lv>=5 and "MAX LV. 5" or ("UPGRADE $"..money(costs[lv] or t.cost*lv))
 end
 rebuildPreview()
end
for _,v in ipairs(vehicleData) do
 local row=vehicleList:WaitForChild(v.id.."Row") :: TextButton
 rowBindings[v.id]={button=row,price=row:WaitForChild("PriceStatus") :: TextLabel}
 row.MouseButton1Click:Connect(function() focused=v; highlight=nil; refresh() end)
end
for _,t in ipairs(tracks) do
 local card=upgradesPage:WaitForChild(t.id.."Track") :: TextButton
 local pips={}
 for i=1,5 do pips[i]=card:WaitForChild("Pip"..i) :: Frame end
 local btn=card:WaitForChild("Upgrade"..t.id.."Btn") :: TextButton
 upgradeBindings[t.id]={label=card:WaitForChild("TrackLevelLabel") :: TextLabel,pips=pips,button=btn}
 card.MouseButton1Click:Connect(function() highlight=t.id; refresh() end)
 btn.MouseButton1Click:Connect(function()
  highlight=t.id; local lv=level(t.id); if lv>=5 then refresh(); return end
  local price=costs[lv] or t.cost*lv
  if cash()<price then status.Text="NEED $"..money(price).." FOR "..t.name; status.TextColor3=Color3.fromRGB(255,95,95); return end
  local ok,result=remote({"PurchaseUpgrade","BuyUpgrade","UpgradeVehicle"},t.id)
  if ok and result~=false then player:SetAttribute(t.id.."Level",lv+1); player:SetAttribute("Upgrade_"..t.id,lv+1); status.Text="UPGRADED "..t.name.." TO LV. "..(lv+1); status.TextColor3=Color3.fromRGB(115,255,150) end
  refresh()
 end)
end
local function switchTab(name)
 local vehicles=name=="Vehicles"; vehiclesPage.Visible=vehicles; upgradesPage.Visible=not vehicles
 vehiclesTab.BackgroundColor3=vehicles and Color3.fromRGB(45,130,235) or Color3.fromRGB(32,38,54)
 upgradesTab.BackgroundColor3=not vehicles and Color3.fromRGB(45,130,235) or Color3.fromRGB(32,38,54)
 highlight=vehicles and nil or "Plow"; refresh()
end
local function setOpen(open)
 modal.Visible=open
 if open then for _,v in ipairs(vehicleData) do if v.id==selectedId then focused=v; break end end; refresh() end
end
action.MouseButton1Click:Connect(function()
 if not isUnlocked(focused.id) then
  if cash()<focused.price then status.Text="NEED $"..money(focused.price).." FOR "..focused.name; return end
  remote({"SelectVehicle","UnlockVehicle","PurchaseVehicle"},focused.id); unlocked[focused.id]=true
 else remote({"SelectVehicle","EquipVehicle","SpawnVehicle"},focused.id) end
 selectedId=focused.id; player:SetAttribute("SelectedVehicle",selectedId); player:SetAttribute("EquippedVehicle",selectedId); refresh()
end)
vehiclesTab.MouseButton1Click:Connect(function() switchTab("Vehicles") end)
upgradesTab.MouseButton1Click:Connect(function() switchTab("Upgrades") end)
close.MouseButton1Click:Connect(function() setOpen(false) end)
UserInputService.InputBegan:Connect(function(input,processed)
 if processed then return end
 if input.KeyCode==Enum.KeyCode.B then setOpen(not modal.Visible)
 elseif modal.Visible and input.KeyCode==Enum.KeyCode.ButtonL1 then switchTab("Vehicles")
 elseif modal.Visible and input.KeyCode==Enum.KeyCode.ButtonR1 then switchTab("Upgrades") end
end)
player:GetAttributeChangedSignal("ToggleShopUI"):Connect(function() setOpen(not modal.Visible) end)
player.AttributeChanged:Connect(function(attr)
 if attr=="SelectedVehicle" or attr=="EquippedVehicle" then selectedId=tostring(player:GetAttribute("SelectedVehicle") or player:GetAttribute("EquippedVehicle") or "Compact") end
 if modal.Visible then refresh() end
end)
task.spawn(function()
 local remotes=ReplicatedStorage:WaitForChild("Remotes",10); if not remotes then return end
 local open=remotes:FindFirstChild("OpenSpeedShop"); if open and open:IsA("RemoteEvent") then open.OnClientEvent:Connect(function() setOpen(true) end) end
 local toggle=remotes:FindFirstChild("SpeedShopToggle"); if toggle and toggle:IsA("RemoteEvent") then toggle.OnClientEvent:Connect(function(value) setOpen(value~=false) end) end
end)
local function scaleUpdate()
 local cam=Workspace.CurrentCamera; if cam then local vp=cam.ViewportSize; if vp.X>0 and vp.Y>0 then scale.Scale=math.clamp(math.min(vp.X/940,vp.Y/580),.58,1) end end
end
if Workspace.CurrentCamera then Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(scaleUpdate) end
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(scaleUpdate)
RunService.RenderStepped:Connect(function(dt)
 if not modal.Visible or not activeModel then return end
 yaw=(yaw+dt*28)%360; local dist=(focused.id=="MonsterTruck" or focused.id=="Bulldozer") and 21.5 or 17.5
 camera.CFrame=CFrame.lookAt(Vector3.new(math.sin(math.rad(yaw))*dist,6.2,-math.cos(math.rad(yaw))*dist),Vector3.new(0,1,0))
end)
refresh()
