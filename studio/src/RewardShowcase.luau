-- One result shot for all tables. The scene remains behind the display while the player inspects the prize.
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Showcase = {}
local WHITE = Color3.new(1,1,1)
local rgb = Color3.fromRGB
local V = Vector3.new

local function make(class, parent, properties)
	local obj = Instance.new(class)
	for key, value in properties do obj[key] = value end
	obj.Parent = parent
	return obj
end

local function text(parent, C, message, y, height, color, maxSize)
	local label = make("TextLabel", parent, {
		Size = UDim2.fromScale(.938,height), Position = UDim2.fromScale(.5,y), AnchorPoint = Vector2.new(.5,.5),
		BackgroundTransparency = 1, Text = message, TextScaled = true, TextColor3 = color,
		FontFace = C.UI.Font, TextWrapped = false,
	})
	make("UITextSizeConstraint", label, {MinTextSize=8, MaxTextSize=maxSize})
	return label
end

-- Solve distance for each centred bounding-box corner. This keeps ears and rings visible,
-- and avoids shrinking from an oversized sphere or a width-only camera adjustment.
local function fitReward(half, rotation, aspect, tangentY)
	local tangentX = tangentY * aspect
	local distance = .08
	for _, sx in {-1,1} do
		for _, sy in {-1,1} do
			for _, sz in {-1,1} do
				local pt = rotation:VectorToWorldSpace(V(sx*half.X,sy*half.Y,sz*half.Z))
				distance = math.max(distance, pt.Z + math.max(math.abs(pt.X)/tangentX, math.abs(pt.Y)/tangentY))
			end
		end
	end
	return distance
end

function Showcase.Show(options)
	local C, it = options.config, options.item
	local reward = C.Balls[it.id]
	local rarity = C.Rarities[reward.rarity]
	local variant = C.Variants[it.v or 1]
	local accent = rarity[2]:Lerp(rgb(255,207,132), .4)
	local gui = make("ScreenGui", options.playerGui, {
		Name = "RewardShowcase", ResetOnSpawn = false, DisplayOrder = 11,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	options.onGui(gui)
	local card = make("Frame",gui,{
		AnchorPoint = Vector2.new(.5,1), Position = UDim2.fromScale(.5,.98),
		BackgroundColor3 = rgb(24,37,39), BackgroundTransparency = .07, BorderSizePixel = 0, ZIndex = 4,
	})
	make("UICorner", card, {CornerRadius=UDim.new(0,20)})
	make("UIStroke", card, {Color=accent,Transparency=.35,Thickness=1.5})
	make("UIGradient",card,{
		Rotation=90, Color=ColorSequence.new(rgb(255,255,255),rgb(188,213,214)),
	})
	local tag = variant.name == "Normal" and rarity[1] or variant.name .. "  /  " .. rarity[1]
	text(card,C,string.upper(tag),.15,.135,accent,20)
	text(card,C,C.DesignName(it),.37,.23,rgb(255,245,226),44)
	local odds = text(card,C,"1 in 1",.605,.14,rgb(255,222,169),22)
	local income = "$"..C.Short(C.ItemIncome(it)).."/s"
	local button = make("TextButton",card,{
		AnchorPoint=Vector2.new(.5,.5), Position=UDim2.fromScale(.5,.832), Size=UDim2.fromScale(.42,.23),
		BackgroundColor3=accent:Lerp(rgb(255,226,169),.58), BorderSizePixel=0,
		Text="CONTINUE",TextColor3=rgb(32,38,37),TextScaled=true,FontFace=C.UI.Font,AutoButtonColor=true,
		Selectable=true,
	})
	make("UICorner", button, {CornerRadius=UDim.new(1,0)})
	make("UITextSizeConstraint", button, {MinTextSize=11, MaxTextSize=19})
	local viewport = make("ViewportFrame",gui,{
		AnchorPoint=Vector2.new(.5,0), BackgroundTransparency=1, ZIndex=2,
		Ambient=rgb(205,211,224), LightColor=rgb(255,234,203), LightDirection=V(-.55,-.82,-1),
	})
	local viewportCamera = make("Camera",viewport,{FieldOfView=32})
	viewport.CurrentCamera = viewportCamera
	local shown
	pcall(function() shown = options.ballArt.Make(it,1) end)
	if not shown then
		local model = make("Model",viewport,{})
		local ball = make("Part",model,{Size=Vector3.one, Color=variant.color or reward.body, Shape=Enum.PartType.Ball, Anchored=true})
		model.PrimaryPart = ball
		shown = model
	else
		shown.Parent = viewport
	end
	local bounds, size = shown:GetBoundingBox()
	local center = shown:GetPivot():PointToObjectSpace(bounds.Position)
	local half = size * .5
	local aura = make("Frame",gui,{
		BackgroundTransparency=1,AnchorPoint=Vector2.new(.5,0),ZIndex=1,
	})
	local motes = {}
	for i=1,18 do
		local outer = make("Frame",aura,{
			Name="Spark",BackgroundColor3=i%3==0 and WHITE or accent,BorderSizePixel=0,
			AnchorPoint=Vector2.new(.5,.5),Rotation=45,BackgroundTransparency=1,
		})
		make("UICorner",outer,{CornerRadius=UDim.new(0,2)})
		motes[i]=outer
	end
	local fittedDistance = 5
	local function layout()
		local pixels=gui.AbsoluteSize
		local w,h=math.max(pixels.X,1),math.max(pixels.Y,1)
		local tall = w/h < 1
		local panelH=math.clamp(h*.267,math.min(112,h*.24),205)
		local panelW=math.min(w*.91, tall and 560 or 540)
		card.Size=UDim2.fromOffset(panelW,panelH)
		local top=math.floor(h*(tall and .02 or .005))
		local viewH=math.max(1,h*.965-panelH-top)
		local viewW=math.min(w*.96, viewH*(tall and 1.24 or 1.67))
		viewport.Position=UDim2.new(.5,0,0,top)
		viewport.Size=UDim2.fromOffset(viewW,viewH)
		aura.Position,aura.Size=viewport.Position,viewport.Size
		-- Fit the entire slow turn once. The stage and the prize never bob in and out.
		local aspect = math.max(.08,viewW/viewH)
		local tangent = math.tan(math.rad(16))*.91
		fittedDistance = 0
		for i=0,12 do
			local angle = -.62 + 1.24*i/12
			fittedDistance=math.max(fittedDistance, fitReward(half,CFrame.Angles(.055,angle,0),aspect,tangent))
		end
	end
	layout()
	local resize = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	local done = false
	local advance = button.Activated:Connect(function() done=true end)
	local accept = UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter) then done=true end
	end)
	local previous = GuiService.SelectedObject
	if UserInputService:GetLastInputType().Name:match("^Gamepad") then GuiService.SelectedObject=button end
	gui.Destroying:Once(function()
		if GuiService.SelectedObject==button then GuiService.SelectedObject=(previous and previous.Parent) and previous or nil end
		accept:Disconnect()
		advance:Disconnect()
		resize:Disconnect()
	end)
	local started=os.clock()
	local finalOdds=math.max(1,C.BallOdds(it))
	local oddsSuffix="   •   "..income
	while not done and not options.cancelled() and gui.Parent do
		local time=os.clock()-started
		local settle=1-(1-math.clamp(time/.64,0,1))^3
		local rotation=CFrame.Angles(.055,math.sin(time*.55)*.52-.23*(1-settle),0)
		shown:PivotTo(rotation*CFrame.new(-center))
		viewportCamera.CFrame=CFrame.new(0,0,fittedDistance*(1+.27*(1-settle)))
		-- Slow sparks at the perimeter accent the result without crossing the model.
		for i, mote in motes do
			local a=i*2.39996+time*.155
			local rx=.38+.038*(i%4)+.033*math.sin(time*.83+i)
			local ry=.40+.037*(i%3)
			mote.Position=UDim2.fromScale(.5+math.cos(a)*rx,.5+math.sin(a)*ry)
			local d=2+(i%4)*1.5
			mote.Size=UDim2.fromOffset(d,d)
			mote.BackgroundTransparency=.20+.66*(.5+.5*math.sin(time*1.8+i))
		end
		local t=math.clamp(time/.92,0,1)
		local shownOdds=t>=1 and finalOdds or finalOdds^(1-(1-t)^2)
		local value="1 in "..C.FullNumber(shownOdds)..oddsSuffix
		if odds.Text ~= value then odds.Text = value end
		options.renderStep:Wait()
	end
	if done and not options.cancelled() and gui.Parent and options.transition then
		options.transition(gui,card,aura,viewport,accent)
	end
	if gui.Parent then gui:Destroy() end
end

return Showcase
