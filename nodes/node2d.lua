---@type AdoreInit
local Adore = require ""
local Common = Adore.Common

local Node = Adore.Nodes("Node")
local Vec2 = Common("Vec2")
local Rect2 = Common("Rect2")

---@class Node2d: Node
---@field super Node2d
---@overload fun(x: number?, y: number?): Node2d
local Node2d = Node:extend()
Node2d.CLASS_NAME = "Node2d"
---@type integer[] # The color of this Node2d
Node2d.albedo = {1, 1, 1, 1}
---@type love.BlendMode # [Default: "alpha"] How this Node2d blends with existing pixels
Node2d._blendMode = "alpha"

local DEFAULT_TRANSFORM = love.math.newTransform(0, 0)
local PI = math.pi
local PI2 = PI * 2
local atan2 = math.atan2

---@param x number?
---@param y number?
function Node2d:new(x, y)
	Node2d.super.new(self)
	x, y =
		x or 0,
		y or 0

	---@type love.Transform # The result of making a position
	self._localTransform = love.math.newTransform(x, y)
	---@type love.Transform # The result of the previous transforms by ancestors plus this one
	self._globalTransform = love.math.newTransform()
	---@type boolean
	self._transformRelativeToParent = true

	---@type Vec2 # Relative position, use :getPosition() instead
	self._position = Vec2(x, y)
	---@type Vec2 # Relative scale
	self._scale = Vec2(1, 1)

	---@type number # Relative rotation in radians, use :getRotation() instead
	self._rotation = 0
	---@type number # The sum of the parent's rotation and its ancestor rotation
	self._ancestorRotation = 0

	---@type Rect2 # The local Rect2 of this Node2d, which contains the untransformed Node2d in local space
	self._localContentRect = Rect2(0, 0, 0, 0)
	---@type Rect2 # The global Rect2 of this Node2d, which contains the transformed Node2d in global space
	self._globalContentRect = Rect2(0, 0, 0, 0)

	self._blendMode = self._blendMode
end

---Returns the global transform of the parent, if it exists
---@return love.Transform
function Node2d:getParentGlobalTransform()
	local parent = self.parent
	if self._transformRelativeToParent and parent and parent:is(Node2d) then
		---@cast parent Node2d
		return parent._globalTransform
	else
		return DEFAULT_TRANSFORM
	end
end

---Resets the transform to the parent's transform
---@generic T: Node2d
---@param self T | Node2d
---@return T
function Node2d:resetToGlobal()
	self._localTransform:reset()
	self._globalTransform:setMatrix("row", self:getParentGlobalTransform():getMatrix())
	self:_onLocalTransformUpdated()
	return self
end

---Returns the world position and rotation from the current global transformation
---@return number x
---@return number y
---@return number angle
function Node2d:getWorldPositionAndRotation()
	local gx, gy = self._globalTransform:transformPoint(0, 0)
	return gx, gy, (self._rotation + self._ancestorRotation) % PI2
end

---Called via emit when the parent's global transform updates
---@param parentGlobalTransform love.Transform
function Node2d:_eParentGlobalTransformUpdated(parentGlobalTransform)
	if self._transformRelativeToParent then
		self._globalTransform:setMatrix(parentGlobalTransform:getMatrix())
			:apply(self._localTransform)
		---@type Node
		local parent = self.parent
		local pAncestorRotation = rawget(parent, "_ancestorRotation")
		if pAncestorRotation then
			---@cast parent Node2d
			self._ancestorRotation = (parent._rotation + pAncestorRotation) % PI2
		else
			self._ancestorRotation = 0
		end
		self:_onGlobalTransformChanged()
	else
		-- Transform INDEPENDENT, not related to the parent
		self._position.x, self._position.y =
			self._localTransform:setMatrix(parentGlobalTransform:inverse():getMatrix())
				:apply(self._globalTransform)
				:transformPoint(0, 0)
	end
end

---Called whenever the global axis-aligned bounds of the content inside this Node2d *should* change.
---Can occur when:
---* Local bounds change
---* This Node2d moves in global space
function Node2d:_updateGlobalBounds()
	self._globalContentRect:iCopyRect(self._localContentRect):iTransformBox(self._globalTransform)
end

---Called whenever this Node2d's global transform changes/moves AT ALL. (Not from an emit)
---Remember to do super._onGlobalTransformChanged() if you're overriding it to pass the transform downwards.
function Node2d:_onGlobalTransformChanged()
	self:_updateGlobalBounds()
	self:shallowEmit("_eParentGlobalTransformUpdated", self._globalTransform)
end

---Called when this Node2d's local transform updates, which, in turn, updates the global transform. (Not from an emit)
---If you're looking to check when this Node2d moves at all, use :_onGlobalTransformChanged()
function Node2d:_onLocalTransformUpdated()
	self._localTransform:setTransformation(self._position.x, self._position.y, self._rotation, self._scale.x, self._scale.y)
	self._globalTransform:setMatrix(self:getParentGlobalTransform():getMatrix()):apply(self._localTransform)
	self:_onGlobalTransformChanged()
end

---Translates this Node2d locally
---@generic T: Node2d
---@param self T | Node2d
---@param x number
---@param y number
---@return T
function Node2d:translate(x, y)
	self._position.x, self._position.y =
		self._position.x + x,
		self._position.y + y
	self:_onLocalTransformUpdated()
	return self
end

---Translates this Node2d in world space
---@generic T: Node2d
---@param self T | Node2d
---@param x number
---@param y number
---@return T
function Node2d:worldTranslate(x, y)
	local gx, gy = self:getWorldPosition()
	self:setWorldPosition(gx + x, gy + y)
	return self
end

---Sets the relative position
---@generic T: Node2d
---@param self T | Node2d
---@param x number
---@param y number
---@return T
function Node2d:setPosition(x, y)
	self._position.x, self._position.y =
		x, y
	self:_onLocalTransformUpdated()
	return self
end

---Copies the values of the passed Vec2 into the position
---@generic T: Node2d
---@param self T | Node2d
---@param vector Vec2
---@return T
function Node2d:setPositionVector(vector)
	self._position:iCopyVector(vector)
	self:_onLocalTransformUpdated()
	return self
end

---Sets the world position of this Node2d
---@generic T: Node2d
---@param self T | Node2d
---@param gx number
---@param gy number
---@return T
function Node2d:setWorldPosition(gx, gy)
	self:setPosition(self:getParentGlobalTransform():inverseTransformPoint(gx, gy))
	return self
end

---Sets the world position of this Node2d to the passed Vec2
---@generic T: Node2d
---@param self T | Node2d
---@param vector Vec2
---@return T
function Node2d:setWorldPositionVector(vector)
	self:setPosition(self:getParentGlobalTransform():inverseTransformPoint(vector.x, vector.y))
	return self
end

---Gets the local position of this Node2d
---@return number x
---@return number y
function Node2d:getPosition()
	return self._position.x, self._position.y
end

---Gets the world position of this Node2d
---@return number gx
---@return number gy
function Node2d:getWorldPosition()
	return self._globalTransform:transformPoint(0, 0)
end

---Gets the world position of this Node2d as a Vec2
---@return Vec2 worldPos
function Node2d:getWorldPositionVector()
	return Vec2(self._globalTransform:transformPoint(0, 0))
end

---Sets the relative scale
---@generic T: Node2d
---@param self T | Node2d
---@param x number
---@param y number
---@return T
function Node2d:setScale(x, y)
	self._scale.x, self._scale.y =
		x, y
	self:_onLocalTransformUpdated()
	return self
end

---Copies the values of the passed Vec2 into the scale
---@generic T: Node2d
---@param self T | Node2d
---@param vector Vec2
---@return T
function Node2d:setScaleVector(vector)
	self._scale:iCopyVector(vector)
	self:_onLocalTransformUpdated()
	return self
end

---Rotates this Node2d, in radians
---@generic T: Node2d
---@param self T | Node2d
---@param angle number
---@return T
function Node2d:rotate(angle)
	self._rotation = (self._rotation + angle) % PI2
	self:_onLocalTransformUpdated()
	return self
end

---Sets the local rotation of this Node2d, in radians
---@generic T: Node2d
---@param self T | Node2d
---@param angle number
---@return T
function Node2d:setRotation(angle)
	self._rotation = angle % PI2
	self:_onLocalTransformUpdated()
	return self
end

---Sets the global rotation of this Node2d, in radians
---@generic T: Node2d
---@param self T | Node2d
---@param angle number
---@return T
function Node2d:setWorldRotation(angle)
	return self:setRotation(angle - self._ancestorRotation)
end

---Gets the local rotation of this Node2d
---@return number angle
function Node2d:getRotation()
	return self._rotation
end

---Gets the world rotation of this Node2d
---@return number worldAngle
function Node2d:getWorldRotation()
	return (self._rotation + self._ancestorRotation) % PI2
end

---Gets the difference between this Node2d's +X axis towards the world point
---@param gx number
---@param gy number
---@return number angle
function Node2d:getAngleTo(gx, gy)
	local lx, ly = self:toLocal(gx, gy)
	return atan2(ly, lx)
end

---Makes this Node2d point its +X axis towards the world point
---@param gx number
---@param gy number
function Node2d:lookAt(gx, gy)
	self:rotate(self:getAngleTo(gx, gy))
end

---Converts world coordinates to the local space
---@param gx number
---@param gy number
---@return number lx
---@return number ly
function Node2d:toLocal(gx, gy)
	return self._globalTransform:inverseTransformPoint(gx, gy)
end

---Converts local coordinates to the world space
---@param lx number
---@param ly number
---@return number gx
---@return number gy
function Node2d:toGlobal(lx, ly)
	return self._globalTransform:transformPoint(lx, ly)
end

---Sets whether this Node2d will transform relative to the parent
---@generic T: Node2d
---@param self T | Node2d
---@param relative boolean
---@return T
function Node2d:setRelativeTransform(relative)
	if self._transformRelativeToParent == relative then return self end
	self._transformRelativeToParent = relative
	self:_eParentGlobalTransformUpdated(self:getParentGlobalTransform())
	return self
end

---Returns `true` if the given world point overlaps with this Node2d
---@param worldX number
---@param worldY number
---@return boolean
function Node2d:doesPointOverlap(worldX, worldY)
	if self._globalContentRect:containsPoint(worldX, worldY) then
		local localX, localY = self._globalTransform:inverseTransformPoint(worldX, worldY)
		return self._localContentRect:containsPoint(localX, localY)
	end
	return false
end

---Sets the albedo of this Node2d
---@generic T: Node2d
---@param self T | Node2d
---@param r number?
---@param g number?
---@param b number?
---@param a number?
---@return T
function Node2d:setAlbedo(r, g, b, a)
	local albedo = rawget(self, "albedo")
	if albedo then
		-- Overwrite the table
		if r then albedo[1] = r end
		if g then albedo[2] = g end
		if b then albedo[3] = b end
		if a then albedo[4] = a end
	else
		-- Table doesn't exist, create it
		self.albedo = {
			r or 1,
			g or 1,
			b or 1,
			a or 1
		}
	end
	return self
end

-- local appleCakeProfileNode2dDraw
-- local appleCakeArgs = {class = ""}

if ADORE_NODE2D_CULL then
	function Node2d:_intDraw()
		self:_beforeDraw()
		if self._globalContentRect:overlapping(self._parentViewport._boundingBox) then
			-- appleCakeArgs.class = self.CLASS_NAME
			-- appleCakeProfileNode2dDraw = AppleCake.profile("Node2d:draw", appleCakeArgs, appleCakeProfileNode2dDraw)
			self:draw()
			-- appleCakeProfileNode2dDraw:stop()
		end
		self:_drawChildren()
		self:_afterDraw()
	end
else
	function Node2d:_intDraw()
		self:_beforeDraw()
		-- appleCakeArgs.class = self.CLASS_NAME
		-- appleCakeProfileNode2dDraw = AppleCake.profile("Node2d:draw", appleCakeArgs, appleCakeProfileNode2dDraw)
		self:draw()
		-- appleCakeProfileNode2dDraw:stop()
		self:_drawChildren()
		self:_afterDraw()
	end
end

function Node2d:_beforeDraw()
	love.graphics.push("all")
	love.graphics.setBlendMode(self._blendMode)
	love.graphics.setColor(self.albedo)
	love.graphics.applyTransform(self._localTransform)
end

function Node2d:draw()
end

function Node2d:_afterDraw()
	love.graphics.pop()
end

function Node2d:onAddedToParent(parent)
	Node2d.super.onAddedToParent(self, parent)
	self:_eParentGlobalTransformUpdated(self:getParentGlobalTransform())
end

function Node2d._addDefinition(entry)
	entry:newVec2("_position", Vec2(0, 0), "setPositionVector")
	entry:newVec2("_scale", Vec2(1, 1), "setScaleVector")
	entry:newNumber("_rotation", 0, nil, nil, nil, "setRotation")
	entry:newBoolean("_transformRelativeToParent", true, "setRelativeTransform")
	entry:newColor("albedo")

	local blendModeMap = {
		alpha = true,
		replace = true,
		screen = true,
		add = true,
		subtract = true,
	}
	entry:newEnum("_blendMode", blendModeMap, "alpha")

	-- Virtual
	entry:newNumber("worldRotation", 0, nil, nil, nil, "setWorldRotation")
		:withGetter("getWorldRotation")
		:disableSerialization()
	entry:newVec2("worldPosition", Vec2(0, 0), "setWorldPositionVector")
		:withGetter("getWorldPositionVector")
		:disableSerialization()
end

return Node2d
