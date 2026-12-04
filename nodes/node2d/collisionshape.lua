---@type AdoreInit
local Adore = require ""
local Nodes = Adore.Nodes
local Node2d = Nodes("Node2d")
local Physical2d = Nodes("Physical2d")
local Vec2 = Adore.Common("Vec2")
local min = math.min

---`CollisionShape` nodes add a `love.Shape` to a parent `Physical2d` node.
---Any changes to the local transform will not be reflected; you must
---create a new `love.Shape` with the desired transform and set it.
---@class CollisionShape: Node2d
---@field super Node2d
---@overload fun(shape: love.Shape, density: number?): CollisionShape
local CollisionShape = Node2d:extend()
CollisionShape.CLASS_NAME = "CollisionShape"

---@type integer
CollisionShape._category = 1
---@type integer
CollisionShape._mask = 1
---@type number
CollisionShape._groupIndex = 0
---@type number # The density of the shape
CollisionShape._density = 1
---@type number # How much this fixture will slow down when dragged on another fixture
CollisionShape._friction = 0
---@type number # Bounciness of this ficture
CollisionShape._restitution = 0

---@type Vec2 # The "up" direction used for one-way collisions; anything moving "down" will be blocked
CollisionShape.upDirection = Vec2(0, -1)

---@param shape love.Shape?
---@param density number
function CollisionShape:new(shape, density)
	CollisionShape.super.new(self)

	self._density = density
	---@type boolean # Whether physics objects can only collide with objects above this
	self.oneWayCollision = false

	---@type love.Shape? # The default shape of this CollisionShape
	self._shape = shape
	---@type love.Shape? # The transformed shape
	self._transformedShape = nil

	---@type love.Fixture? # The created fixture
	self._fixture = nil
end

function CollisionShape:_transformShape()
	local shape = self._shape
	if self._transformedShape then
		-- Remove the old shape
		if self._transformedShape ~= shape then
			self._transformedShape:release()
		end
		self._transformedShape = nil
	end
	if not shape then return end

	local shapeType = shape:getType()
	local finalShape

	if shapeType == "polygon" then
		-- Transform every point
		---@cast shape love.PolygonShape
		local transform = self._localTransform
		local newPoints = {}
		local oldPoints = {shape:getPoints()}

		for i = 1, #oldPoints, 2 do
			local ox, oy = oldPoints[i], oldPoints[i+1]
			newPoints[i], newPoints[i+1]
				= transform:transformPoint(ox, oy)
		end

		finalShape = love.physics.newPolygonShape(newPoints)
	elseif shapeType == "circle" then
		-- Transform only the position
		---@cast shape love.CircleShape
		local x, y = self:getPosition()
		finalShape = love.physics.newCircleShape(x, y,
			shape:getRadius() * min(self._scale.x, self._scale.y))
	else
		finalShape = shape
	end
	self._transformedShape = finalShape
end

---Sets the `love.Shape` this `CollisionShape` will use
---@param shape love.Shape
function CollisionShape:setShape(shape)
	self._shape = shape
	self:_addFixture()
end

---Sets the category this CollisionShape belongs to
---@param category integer # [0..65535]
function CollisionShape:setCategory(category)
	if self._category ~= category then
		self._category = category
		local fixture = self._fixture
		if fixture then
			fixture:setFilterData(category, self._mask, self._groupIndex)
		end
	end
end

---What categories this CollisionShape will collide with
---@param mask integer # [0..65535]
function CollisionShape:setMask(mask)
	if self._mask ~= mask then
		self._mask = mask
		local fixture = self._fixture
		if fixture then
			fixture:setFilterData(self._category, mask, self._groupIndex)
		end
	end
end

---CollisionShapes will always collide if they have the same positive group
---index, or never will if they have the same negative group index
---@param groupIndex integer # [-32768..32767]
function CollisionShape:setGroupIndex(groupIndex)
	if self._groupIndex ~= groupIndex then
		self._groupIndex = groupIndex
		local fixture = self._fixture
		if fixture then
			fixture:setGroupIndex(groupIndex)
		end
	end
end

---Sets the category, mask, and group index at once
---* If a parameter is `nil`, it keeps its existing value
---@param mask integer? # [0..65535]
---@param category integer? # [0..65535]
---@param groupIndex integer? # [-32768..32767]
function CollisionShape:setFilterData(mask, category, groupIndex)
	if mask then
		self._mask = mask
	end
	if category then
		self._category = category
	end
	if groupIndex then
		self._groupIndex = groupIndex
	end
	local fixture = self._fixture
	if fixture then
		fixture:setFilterData(category or self._category, mask or self._mask, groupIndex or self._groupIndex)
	end
end

---Sets the density the `love.Shape` will have
---@param density number?
function CollisionShape:setDensity(density)
	density = density or 1
	if self._density ~= density then
		self._density = density
		local fixture = self._fixture
		if fixture then
			fixture:setDensity(density)
			fixture:getBody():resetMassData()
		end
	end
end

---How much this CollisionShape will slow down during contact
---@param friction number
function CollisionShape:setFriction(friction)
	if self._friction ~= friction then
		self._friction = friction
		local fixture = self._fixture
		if fixture then
			fixture:setFriction(friction)
		end
	end
end

---How bouncy this CollisionShape is
---@param restitution number
function CollisionShape:setRestitution(restitution)
	if self._restitution ~= restitution then
		self._restitution = restitution
		local fixture = self._fixture
		if fixture then
			fixture:setRestitution(restitution)
		end
	end
end

---Creates a new `love.Fixture` with its contained shape onto the parent
---@private
function CollisionShape:_addFixture()
	local parent = self.parent
	if parent and parent:is(Physical2d) then
		---@cast parent Physical2d
		self:_destroyFixture()
		local pBody = parent.body
		if pBody and not pBody:isDestroyed() then
			self:_transformShape()
			local shape = self._transformedShape
			if shape then
				local fixture = parent:_addShape(shape, self._density)
				self._fixture = fixture
				fixture:setUserData(self)
				fixture:setFriction(self._friction)
				fixture:setRestitution(self._restitution)
				fixture:setFilterData(self._category, self._mask, self._groupIndex)
				self:_updateGlobalBounds()
			end
		end
	end
end

function CollisionShape:_onLocalTransformUpdated()
	CollisionShape.super._onLocalTransformUpdated(self)
	if self._fixture then
		self:_addFixture()
	end
end

function CollisionShape:_updateGlobalBounds()
	local fixture = self._fixture
	if fixture then
		local parent = self.parent
		---@cast parent Physical2d
		if parent.body:isActive() then
			self._globalContentRect:iSetFromPoints(fixture:getBoundingBox())
		end
	end
end

---Destroys a `love.Fixture` created by this CollisionShape, if it exists
---@private
function CollisionShape:_destroyFixture()
	local oldFixture = self._fixture
	if oldFixture then
		if not oldFixture:isDestroyed() then
			oldFixture:destroy()
		end
		self._fixture = nil
		oldFixture:release()
	end
end

function CollisionShape:onViewportAdded(newViewport)
	CollisionShape.super.onViewportAdded(self, newViewport)
	self:_addFixture()
end

function CollisionShape:onViewportRemoved(oldViewport)
	CollisionShape.super.onViewportRemoved(self, oldViewport)
	self:_destroyFixture()
end

function CollisionShape:doesPointOverlap(worldX, worldY)
	local fixture = self._fixture
	if fixture then
		return fixture:testPoint(worldX, worldY)
	end
	return false
end

function CollisionShape._addDefinition(entry)
	entry:newLoveObject("_shape", "Shape", "setShape")
	entry:newInteger("_category", 1, 0, 65535, nil, "setCategory")
	entry:newInteger("_mask", 1, 0, 65535, nil, "setMask")
	entry:newInteger("_groupIndex", 1, -32768, 32767, nil, "setGroupIndex")
	entry:newNumber("_density", 1, 0, nil, nil, "setDensity")
	entry:newNumber("_friction", 1, 0, nil, nil, "setFriction")
	entry:newNumber("_restitution", 1, 0, nil, nil, "setRestitution")
	entry:newBoolean("oneWayCollision", false)
	entry:newVec2("upDirection", CollisionShape.upDirection)
end

return CollisionShape
