--!strict
-- Mobile-friendly RP chase camera and impact shake only.
-- Arcade destruction, casino coin, pursuit vignette, and floating-popup effects are retired.

local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local TweenService=game:GetService("TweenService")
local Workspace=game:GetService("Workspace")

local player=Players.LocalPlayer
local playerGui=player:WaitForChild("PlayerGui")
local fxGui=playerGui:WaitForChild("WorldOfDestructionFXGui") :: ScreenGui
local impactFlash=fxGui:WaitForChild("ImpactFlash") :: Frame
local flashTween: Tween?=nil

local trauma=0.0
local currentFov=70.0
local lastSpeed=0.0
local noiseClock=0.0
local smoothCamPos=Vector3.new(0,12,24)
local smoothLookTarget=Vector3.new(0,3,0)
local lastFinalChaseCFrame: CFrame?=nil
local hasSmoothCam=false
local occludedCameraParts: {[BasePart]:boolean}={}
local cameraOverlapParams=OverlapParams.new()
cameraOverlapParams.FilterType=Enum.RaycastFilterType.Exclude

local function addCameraTrauma(amount: number,flashAlpha: number?)
 trauma=math.clamp(trauma+amount,0,1)
 if flashAlpha and flashAlpha>0 then
  if flashTween then flashTween:Cancel() end
  impactFlash.BackgroundTransparency=math.clamp(1-flashAlpha,0.45,0.95)
  flashTween=TweenService:Create(impactFlash,TweenInfo.new(0.28,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{BackgroundTransparency=1})
  flashTween:Play()
 end
end

task.spawn(function()
 local remotes=ReplicatedStorage:WaitForChild("Remotes",10)
 local remote=remotes and remotes:FindFirstChild("CameraShake")
 if remote and remote:IsA("RemoteEvent") then
  remote.OnClientEvent:Connect(function(intensity: any)
   addCameraTrauma(tonumber(intensity) or 0.25,0.08)
  end)
 end
end)

local function isGroundOrRoadPart(part: BasePart): boolean
 local name=part.Name
 if name=="Baseplate" or name=="Road" or name=="Sidewalk" or name=="Crosswalk" or name=="Ground" or name=="PlazaFloor" or name=="Ocean" or name=="Grass" or name=="Terrain" then return true end
 return part.Size.Y<=2.6 and part.Position.Y<=2.2 and (part.Size.X>=24 or part.Size.Z>=24)
end

local function resolveSeatedVehicleRoot(char: Model?,humanoid: Humanoid?,fallbackRoot: BasePart?): (BasePart?,Model?)
 if humanoid and humanoid.SeatPart then
  local vehicle=humanoid.SeatPart:FindFirstAncestorOfClass("Model")
  if vehicle then
   local chassis=vehicle.PrimaryPart or (vehicle:FindFirstChild("Chassis") :: BasePart?)
   if chassis then return chassis,vehicle end
  end
  return humanoid.SeatPart,vehicle
 end
 if char then
  local parentModel=char.Parent
  if parentModel and parentModel:IsA("Model") and parentModel~=Workspace then
   local chassis=parentModel.PrimaryPart or (parentModel:FindFirstChild("Chassis") :: BasePart?)
   if chassis then return chassis,parentModel end
  end
 end
 return fallbackRoot,nil
end

local function runCameraAntiOcclusionPass(camPos: Vector3,vehicleRoot: BasePart?,vehicleModel: Model?,char: Model?)
 local newOccluded: {[BasePart]:boolean}={}
 local function markPartOccluded(part: BasePart)
  if isGroundOrRoadPart(part) or (vehicleModel and part:IsDescendantOf(vehicleModel)) or (char and part:IsDescendantOf(char)) then return end
  newOccluded[part]=true
  part.LocalTransparencyModifier=0.88
 end
 for _,part in ipairs(Workspace:GetPartBoundsInRadius(camPos,9,cameraOverlapParams)) do markPartOccluded(part) end
 if vehicleRoot then
  local toCar=vehicleRoot.Position-camPos
  local dist=toCar.Magnitude
  if dist>2.5 then
   local mid=camPos+toCar*0.45
   local boxCF=CFrame.lookAt(mid,vehicleRoot.Position)
   local parts=Workspace:GetPartBoundsInBox(boxCF,Vector3.new(5.5,4.5,math.max(2,dist-4)),cameraOverlapParams)
   for _,part in ipairs(parts) do markPartOccluded(part) end
  end
 end
 local function checkContainer(container: Instance?)
  if not container then return end
  for _,desc in ipairs(container:GetDescendants()) do
   if desc:IsA("BasePart") and (desc.Position-camPos).Magnitude<=9 then markPartOccluded(desc) end
  end
 end
 checkContainer(vehicleModel)
 checkContainer(char)
 for _,child in ipairs(Workspace:GetChildren()) do
  if child:IsA("BasePart") then
   if (child.Position-camPos).Magnitude<=9 then markPartOccluded(child) end
  elseif child:IsA("Model") and child~=char and child~=vehicleModel and child.Name~="RancakaraCity" then
   local primary=child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart")
   if primary and (primary.Position-camPos).Magnitude<=32 then checkContainer(child) end
  end
 end
 for previous in pairs(occludedCameraParts) do
  if not newOccluded[previous] and previous.Parent then previous.LocalTransparencyModifier=0 end
 end
 occludedCameraParts=newOccluded
end

RunService.RenderStepped:Connect(function(dt: number)
 local cam=Workspace.CurrentCamera
 if not cam then return end
 noiseClock+=dt*28
 local char=player.Character
 local root=char and (char:FindFirstChild("HumanoidRootPart") :: BasePart?)
 local humanoid=char and char:FindFirstChildOfClass("Humanoid")

 local speed=tonumber(player:GetAttribute("SpeedMPH")) or 0
 if root and speed==0 then speed=root.AssemblyLinearVelocity.Magnitude*0.68 end
 local speedDrop=lastSpeed-speed
 if speedDrop>38 then addCameraTrauma(math.clamp(speedDrop/105,0.16,0.55),0.10) end
 lastSpeed=speed

 local seated=(humanoid~=nil and (humanoid.Sit or humanoid.SeatPart~=nil)) or player:GetAttribute("IsDriving")==true or player:GetAttribute("InVehicle")==true
 local targetFov=seated and math.clamp(70+(speed/140)*18,70,88) or 70
 currentFov+=(targetFov-currentFov)*math.min(1,dt*8)
 cam.FieldOfView=currentFov

 local vehicleRoot,vehicleModel=resolveSeatedVehicleRoot(char,humanoid,root)
 if seated and vehicleRoot then
  local look=vehicleRoot.CFrame.LookVector
  local flat=Vector3.new(look.X,0,look.Z)
  flat=if flat.Magnitude>0.01 then flat.Unit else Vector3.new(0,0,-1)
  local desired=vehicleRoot.Position-flat*20+Vector3.new(0,7.8,0)
  local target=vehicleRoot.Position+flat*10+Vector3.new(0,2.2,0)
  if not hasSmoothCam or (smoothCamPos-desired).Magnitude>60 then
   smoothCamPos=desired; smoothLookTarget=target; hasSmoothCam=true
  else
   local alpha=math.clamp(dt*12,0,1)
   smoothCamPos=smoothCamPos:Lerp(desired,alpha)
   smoothLookTarget=smoothLookTarget:Lerp(target,alpha)
  end
  local rel=smoothCamPos-vehicleRoot.Position
  local horizontal=Vector3.new(rel.X,0,rel.Z)
  if horizontal.Magnitude<19 then
   local direction=if horizontal.Magnitude>0.1 then horizontal.Unit else -flat
   horizontal=direction*19
  end
  local y=math.max(smoothCamPos.Y,vehicleRoot.Position.Y+7.5)
  smoothCamPos=Vector3.new(vehicleRoot.Position.X+horizontal.X,y,vehicleRoot.Position.Z+horizontal.Z)
  cam.CFrame=CFrame.lookAt(smoothCamPos,smoothLookTarget)
 else
  hasSmoothCam=false
 end

 local shakeScale=tonumber(player:GetAttribute("CameraShakeScale")) or 1
 if trauma>0.001 and shakeScale>0 then
  local shake=trauma*trauma*shakeScale
  local dx=math.noise(noiseClock,1.3)*1.6*shake
  local dy=math.noise(1.3,noiseClock)*1.6*shake
  local roll=math.noise(noiseClock,noiseClock)*math.rad(5.5)*shake
  cam.CFrame=cam.CFrame*CFrame.new(dx,dy,0)*CFrame.Angles(dy*0.02,dx*0.02,roll)
  trauma=math.max(0,trauma-dt*1.45)
 elseif trauma>0.001 then
  trauma=0
 end

 lastFinalChaseCFrame=cam.CFrame
 runCameraAntiOcclusionPass(cam.CFrame.Position,vehicleRoot,vehicleModel,char)
end)

RunService:BindToRenderStep("RancakaraChaseCameraPostLock",Enum.RenderPriority.Camera.Value+1,function()
 local cam=Workspace.CurrentCamera
 if not cam then return end
 local char=player.Character
 local root=char and (char:FindFirstChild("HumanoidRootPart") :: BasePart?)
 local humanoid=char and char:FindFirstChildOfClass("Humanoid")
 local seated=(humanoid~=nil and (humanoid.Sit or humanoid.SeatPart~=nil)) or player:GetAttribute("IsDriving")==true or player:GetAttribute("InVehicle")==true
 if seated and hasSmoothCam and lastFinalChaseCFrame then
  local vehicleRoot,vehicleModel=resolveSeatedVehicleRoot(char,humanoid,root)
  cam.CFrame=lastFinalChaseCFrame
  runCameraAntiOcclusionPass(cam.CFrame.Position,vehicleRoot,vehicleModel,char)
 end
end)
