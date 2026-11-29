-- Local, short-lived cue energy. There is no collision geometry or world-wide flash.
local RunService=game:GetService("RunService")
local S={}
local V=Vector3.new
local tau=math.pi*2

local function line(parent,color)
	local p=Instance.new("Part")
	p.Name="Strike light"
	p.Anchored,p.CanCollide,p.CanTouch,p.CanQuery,p.CastShadow=true,false,false,false,false
	p.Material,p.Color,p.Transparency=Enum.Material.Neon,color,1
	p.Parent=parent
	return p
end

local function place(p,a,b,w,alpha)
	local d=b-a
	if d.Magnitude<.006 then p.Transparency=1; return end
	local up=math.abs(d.Unit.Y)>.96 and V(1,0,0) or V(0,1,0)
	p.CFrame=CFrame.lookAt((a+b)*.5,b,up)
	p.Size=V(w,w,d.Magnitude+.008)
	p.Transparency=math.clamp(alpha,0,1)
end

function S.Draw(parent,color,scale,power,tier)
	local rays={}
	local count = tier>=16 and 21 or 14
	for i=1,count do rays[i]=line(parent,color:Lerp(Color3.new(1,1,1),i%3==0 and .67 or .17)) end
	local strength=math.clamp(power or .5,0,1)
	return function(pose,time,charge,release)
		local spin=(time%62.831853)*1.6
		for i,p in rays do
			local u=(i-1)%7/7
			local lane=math.ceil(i/7)
			local angle=spin+lane*tau/(count/7)+u*3.1
			local radius=scale*(.34+.51*(1-u)*charge+.74*release)*(1+.09*math.sin(angle*1.5))
			local y=scale*(-3.8+8*u)
			local a=pose*V(radius*math.cos(angle),y,radius*math.sin(angle))
			local endAngle=angle+.43+.31*charge
			local b=pose*V(radius*math.cos(endAngle),y+scale*(.29+.25*charge+.29*release),radius*math.sin(endAngle))
			place(p,a,b,.027+.053*charge+.060*release,.80-.49*charge-.33*release-.08*strength)
		end
	end
end

function S.Contact(at,dir,color,power,tier)
	local holder=Instance.new("Folder")
	holder.Name="Cue contact pulse"
	holder.Parent=workspace
	local strong=tier>=23
	local rings=strong and 3 or 2
	local parts={}
	for i=1,rings*12 do parts[i]=line(holder,color:Lerp(Color3.new(1,1,1),i%2==0 and .54 or .12)) end
	local side=dir:Cross(V(0,1,0)).Unit
	local begun=os.clock()
	local conn
	conn=RunService.RenderStepped:Connect(function()
		local t=(os.clock()-begun)/.51
		if t>=1 then holder:Destroy();return end
		local ease=1-(1-t)^3
		local n=0
		for j=1,rings do
			local radius=.25+ease*(1.28+j*.53+power*.92)
			local center=at+dir*(.22+ease*(1.2+j*.85))
			local lift=.36+j*.17
			for i=1,12 do
				local a=(i-1)*tau/12+t*.72*(j%2==0 and -1 or 1)
				local b=a+tau/13
				local a0=center+side*(math.cos(a)*radius)+V(0,math.sin(a)*radius*lift,0)
				local b0=center+side*(math.cos(b)*radius)+V(0,math.sin(b)*radius*lift,0)
				n+=1
				place(parts[n],a0,b0,.020+.085*(1-t),.17+.83*t)
			end
		end
	end)
	holder.Destroying:Once(function() conn:Disconnect() end)
end
return S
