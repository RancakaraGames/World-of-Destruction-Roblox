--!strict
-- Permanent StarterGui binding only. All visual objects are authored by the place builder.
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local UserInputService=game:GetService("UserInputService")
local Workspace=game:GetService("Workspace")
local player=Players.LocalPlayer
local AvatarCatalog=require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AvatarCatalog"))
local Remotes=ReplicatedStorage:WaitForChild("Remotes")
local getWardrobe=Remotes:WaitForChild("GetAvatarWardrobe") :: RemoteFunction
local equipItem=Remotes:WaitForChild("EquipAvatarItem") :: RemoteFunction
local buyItem=Remotes:WaitForChild("PurchaseAvatarItem") :: RemoteFunction
local applyPreset=Remotes:WaitForChild("ApplyCharacterPreset") :: RemoteEvent
local updated=Remotes:WaitForChild("AvatarUpdated") :: RemoteEvent
local openEditor=Remotes:WaitForChild("OpenAvatarEditor") :: RemoteEvent
local loadout=AvatarCatalog.GetDefaultLoadout()
local unlocked={}
local category="Presets"
local showOnStartup=false
local yaw=22
local gui=player:WaitForChild("PlayerGui"):WaitForChild("WorldOfDestructionWardrobeGui")
local backdrop=gui:WaitForChild("CreatorModal")
local panel=backdrop:WaitForChild("MainPanel")
local scale=panel:WaitForChild("ModalAutoScale")
local status=panel:WaitForChild("StatusBanner")
local vip=panel:WaitForChild("VIPBundleBanner")
local close=panel:WaitForChild("CloseButton")
local preview=panel:WaitForChild("PreviewCard")
local mainViewport=preview:WaitForChild("CharacterViewport")
local mainCamera=mainViewport:WaitForChild("CharacterCamera")
local mainWorld=mainViewport:WaitForChild("CharacterWorld")
local perks=preview:WaitForChild("PerksLabel")
local tabs=panel:WaitForChild("CategoryTabs")
local grid=panel:WaitForChild("ItemGrid")
local tabButtons={}
for _,cat in ipairs(AvatarCatalog.Categories) do tabButtons[cat.Id]=tabs:WaitForChild("Tab_"..cat.Id) end
local slots={}
local actions={}
for i=1,12 do
 local card=grid:WaitForChild("Card"..string.format("%02d",i))
 local vp=card:WaitForChild("ItemViewport")
 local camera=vp:WaitForChild("ItemCamera")
 vp.CurrentCamera=camera
 slots[i]={Root=card,World=vp:WaitForChild("ItemWorld"),Camera=camera,Badge=card:WaitForChild("ItemBadge"),Title=card:WaitForChild("ItemTitle"),Desc=card:WaitForChild("ItemDescription"),Button=card:WaitForChild("ItemAction"),PreviewVersion=0}
 slots[i].Button.Activated:Connect(function() if actions[i] then actions[i]() end end)
end
mainViewport.CurrentCamera=mainCamera
local model=nil
local function updateScale()
 local cam=Workspace.CurrentCamera
 if cam then local v=cam.ViewportSize; scale.Scale=math.clamp(math.min(v.X/980,v.Y/620),0.48,1) end
end
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function() updateScale() end)
local function updateCamera()
 local focus=Vector3.new(0,0.25,0)
 if model then local torso=model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or model:FindFirstChild("HumanoidRootPart"); if torso then focus=torso.Position end end
 local r=math.rad(yaw)
 mainCamera.CFrame=CFrame.lookAt(focus+Vector3.new(math.sin(r)*6.2,0.7,-math.cos(r)*6.2),focus)
end
local function rebuild()
 if model then model:Destroy(); model=nil end
 if player.Character then
  local ok,clone=pcall(function() player.Character.Archivable=true; return player.Character:Clone() end)
  if ok and clone then
   for _,d in ipairs(clone:GetDescendants()) do
    if d:IsA("BaseScript") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then d:Destroy()
    elseif d:IsA("Humanoid") then d.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None end
   end
   clone:PivotTo(CFrame.new())
   for _,d in ipairs(clone:GetDescendants()) do if d:IsA("BasePart") then d.Anchored=true; d.CanCollide=false end end
   clone.Parent=mainWorld; AvatarCatalog.ApplyLoadoutToCharacter(clone,loadout); model=clone
  end
 end
 updateCamera()
 local p=AvatarCatalog.ComputePerks(loadout)
 perks.Text=string.format("Perks: Cash x%.2f | XP x%.2f | Speed x%.2f",p.CashMult,p.XPMult,p.SprintMult)
end
-- Build authentic R15 clothing previews in a single background queue. This keeps
-- mobile devices from requesting many avatar rigs at the same time.
local previewQueue={}
local previewWorkerRunning=false
local function getPreviewClothing(itemId,cat)
 local outfitId=itemId
 local skinId="SkinWarmTan"
 if cat=="Presets" then
  for _,preset in ipairs(AvatarCatalog.Presets) do
   if preset.Id==itemId then outfitId=preset.Loadout.Outfit; skinId=preset.Loadout.SkinTone or skinId; break end
  end
 end
 local item=AvatarCatalog.Items[outfitId]
 if not item or not item.ShirtAssetId or not item.PantsAssetId then return nil end
 local skin=AvatarCatalog.Items[skinId] or AvatarCatalog.Items.SkinWarmTan
 local description=Instance.new("HumanoidDescription")
 description.Shirt=item.ShirtAssetId
 description.Pants=item.PantsAssetId
 description.HeadColor=skin.PrimaryColor
 description.LeftArmColor=skin.PrimaryColor
 description.RightArmColor=skin.PrimaryColor
 description.LeftLegColor=skin.PrimaryColor
 description.RightLegColor=skin.PrimaryColor
 description.TorsoColor=skin.PrimaryColor
 description.UseAvatarSettings=false
 return description
end
local function runPreviewQueue()
 if previewWorkerRunning then return end
 previewWorkerRunning=true
 task.spawn(function()
  while #previewQueue>0 do
   local job=table.remove(previewQueue,1)
   local slot=job.Slot
   local description=getPreviewClothing(job.ItemId,job.Category)
   local made: boolean=false
   local rig: Model?=nil
   if description then
    made,rig=pcall(function()
     return Players:CreateHumanoidModelFromDescriptionAsync(description,Enum.HumanoidRigType.R15)
    end)
    description:Destroy()
   end
   if made and rig then
    if slot.PreviewVersion==job.Version and slot.Root.Visible and backdrop.Visible then
     rig.Name="RealClothingPreview_"..job.ItemId
     rig:PivotTo(CFrame.new())
     for _,d in ipairs(rig:GetDescendants()) do
      if d:IsA("BasePart") then d.Anchored=true; d.CanCollide=false
      elseif d:IsA("Humanoid") then d.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None end
     end
     rig.Parent=slot.World
     slot.Camera.CFrame=CFrame.lookAt(Vector3.new(1.0,2.8,-7.2),Vector3.new(0,2.0,0))
    else
     rig:Destroy()
    end
   end
   task.wait(0.12)
  end
  previewWorkerRunning=false
  if #previewQueue>0 then runPreviewQueue() end
 end)
end
local function previewItem(slot,id,cat)
 slot.PreviewVersion+=1
 local version=slot.PreviewVersion
 for _,v in ipairs(slot.World:GetChildren()) do v:Destroy() end
 if cat=="Outfit" or cat=="Presets" then
  table.insert(previewQueue,{Slot=slot,Version=version,ItemId=id,Category=cat})
  runPreviewQueue()
  return
 end
 local m=AvatarCatalog.BuildItemPreviewModel(id); m.Parent=slot.World
 for _,d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then d.Anchored=true; d.CanCollide=false end end
 local offset=if cat=="Headgear" then Vector3.new(1.1,0.65,-2.8) elseif cat=="HeldGear" then Vector3.new(1.4,0.5,-2.9) else Vector3.new(1.5,0.6,-4.1)
 slot.Camera.CFrame=CFrame.lookAt(offset,Vector3.new(0,0.1,0))
end
local render
render=function()
 for id,b in pairs(tabButtons) do local yes=id==category; b.BackgroundColor3=yes and Color3.fromRGB(56,189,248) or Color3.fromRGB(30,41,59); b.TextColor3=yes and Color3.fromRGB(15,23,42) or Color3.fromRGB(226,232,240) end
 for i=1,12 do slots[i].Root.Visible=false; actions[i]=nil; slots[i].PreviewVersion+=1 end
 table.clear(previewQueue)
 local entries={}
 if category=="Presets" then for _,v in ipairs(AvatarCatalog.Presets) do table.insert(entries,{Preset=v}) end
 else for _,v in ipairs(AvatarCatalog.GetItemsByCategory(category)) do table.insert(entries,{Item=v}) end end
 for i,e in ipairs(entries) do
  local s=slots[i]; if not s then break end
  s.Root.Visible=true
  if e.Preset then
   local p=e.Preset; s.Badge.Text=p.Badge; s.Title.Text=p.Name; s.Desc.Text="Complete character preset"; previewItem(s,p.Id,"Presets")
   s.Button.Text="APPLY PRESET"; s.Button.BackgroundColor3=Color3.fromRGB(56,189,248); s.Button.TextColor3=Color3.fromRGB(15,23,42)
   actions[i]=function() loadout=table.clone(p.Loadout); rebuild(); applyPreset:FireServer(p.Id); status.Text="Preset applied: "..p.Name; render() end
  else
   local v=e.Item; local owned=unlocked[v.Id] or v.Currency=="Free"; local equipped=((loadout :: any)[v.Category]==v.Id)
   s.Badge.Text=string.upper(v.Rarity.." • "..v.Currency); s.Title.Text=v.Name; s.Desc.Text=v.PerkLabel or v.Description; previewItem(s,v.Id,v.Category)
   if equipped then s.Button.Text="EQUIPPED"; s.Button.BackgroundColor3=Color3.fromRGB(34,197,94)
   elseif owned then s.Button.Text="EQUIP"; s.Button.BackgroundColor3=Color3.fromRGB(56,189,248)
   elseif v.Currency=="Cash" then s.Button.Text=string.format("BUY $%d",v.Price); s.Button.BackgroundColor3=Color3.fromRGB(16,185,129)
   else s.Button.Text=string.format("BUY %d R$",v.Price); s.Button.BackgroundColor3=Color3.fromRGB(250,204,21) end
   s.Button.TextColor3=Color3.fromRGB(15,23,42)
   actions[i]=function()
    (loadout :: any)[v.Category]=v.Id; rebuild()
    local result=if owned then equipItem:InvokeServer(v.Id) else buyItem:InvokeServer(v.Id)
    if result and result.Message then status.Text=result.Message end
    render()
   end
  end
 end
end
for _,cat in ipairs(AvatarCatalog.Categories) do tabButtons[cat.Id].Activated:Connect(function() category=cat.Id; render() end) end
local function toggle(force)
 backdrop.Visible=if force~=nil then force else not backdrop.Visible
 if backdrop.Visible then updateScale(); rebuild(); render() end
end
preview:WaitForChild("RotateLeftButton").Activated:Connect(function() yaw-=30; updateCamera() end)
preview:WaitForChild("RotateRightButton").Activated:Connect(function() yaw+=30; updateCamera() end)
preview:WaitForChild("RandomizeButton").Activated:Connect(function()
 local p=AvatarCatalog.Presets[math.random(1,#AvatarCatalog.Presets)]; loadout=table.clone(p.Loadout); rebuild(); applyPreset:FireServer(p.Id); status.Text="Random look: "..p.Name; render()
end)
vip.Activated:Connect(function() local r=buyItem:InvokeServer(AvatarCatalog.VIPAvatarMegaBundle.Id); if r and r.Message then status.Text=r.Message end end)
preview:WaitForChild("StartupToggleButton").Activated:Connect(function() showOnStartup=not showOnStartup; preview.StartupToggleButton.Text=showOnStartup and "[✓] Show Creator on Startup" or "[ ] Show Creator on Startup" end)
local function closeEditor() applyPreset:FireServer("MarkCustomized"); toggle(false) end
close.Activated:Connect(closeEditor); preview:WaitForChild("SavePlayButton").Activated:Connect(closeEditor)
UserInputService.InputBegan:Connect(function(input,gp) if not gp and input.KeyCode==Enum.KeyCode.C then toggle() end end)
player:GetAttributeChangedSignal("ToggleAvatarUI"):Connect(function() toggle() end)
openEditor.OnClientEvent:Connect(function() toggle(true) end)
updated.OnClientEvent:Connect(function(data) if data.Loadout then loadout=data.Loadout end; if data.Unlocked then unlocked=data.Unlocked end; if backdrop.Visible then rebuild(); render() end end)
player.CharacterAdded:Connect(function() if backdrop.Visible then task.defer(rebuild) end end)
task.spawn(function()
 local ok,data=pcall(function() return getWardrobe:InvokeServer() end)
 if ok and data then loadout=data.Loadout or loadout; unlocked=data.Unlocked or unlocked; render(); if showOnStartup and not data.HasCustomized then toggle(true) end end
end)
