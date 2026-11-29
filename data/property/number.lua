local Property = require "data.property"
local mathMin, mathMax = math.min, math.max

---@class Property.Number: Property
local Number = Property:extend()
Number.TYPE = "number"

local HUGE = math.huge
---@type number # The lowest value allowed, inclusive
Number.min = -HUGE
---@type number # The highest value allowed, inclusive (if the step allows it)
Number.max = HUGE
---@type number # Valid values are increments from `min` plus `step`
Number.step = 0

function Number:new(class, property, defaultValue, min, max, step, setter)
	Number.super.new(self, class, property, defaultValue or 0)
	self.min = min
	self.max = max
	self.step = step

	if setter then self:withSetter(setter) end
end

function Number:add(a, b)
	return a + b
end

function Number:sanitize(num)
	num = num or self.defaultValue
	local min, max, step =
		self.min, self.max, self.step

	local final = mathMax(min, mathMin(num, max))
	if min ~= -HUGE and step > 0 then
		final = final - ((final - min) % step)
	elseif max ~= HUGE and step > 0 then
		final = final - ((final - max) % step)
	elseif step > 0 then
		final = num - num % step
	end
	return final
end

function Number:shouldSanitize(num)
	return num == self:sanitize(num)
end

function Number:isValid(val)
	return type(val) == "number"
end

function Number:stepTowards(from, to, amount)
	if to > from then
		-- Increasing
		self:sanitize(mathMin(from + amount, to))
	else
		-- Decreasing
		self:sanitize(mathMax(from - amount, to))
	end
end

function Number:lerp(from, to, percent)
	local diff = to - from
	return self:sanitize(from + diff * percent)
end

return Number
