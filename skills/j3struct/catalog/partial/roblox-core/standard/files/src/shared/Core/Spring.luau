--!strict
export type Spring<T> = {
	origin: T,
	velocity: T,
	target: T,
	speed: number,
	damping: number,
	time0: number,
	clock: () -> number,
}

local Spring = {}

local function springEvaluate(spring: Spring<any>, elapsed: number): (any, any)
	local y0 = spring.origin - spring.target
	local v0 = spring.velocity
	local s, d = spring.speed, spring.damping
	if elapsed <= 0 or s <= 0 then
		return spring.origin, v0
	end
	local y, v
	if d < 1 then
		local w = s * math.sqrt(1 - d * d)
		local decay = math.exp(-d * s * elapsed)
		local c, sn = math.cos(w * elapsed), math.sin(w * elapsed)
		local b = (v0 + y0 * (d * s)) / w
		y = (y0 * c + b * sn) * decay
		v = ((b * w - y0 * (d * s)) * c - (y0 * w + b * (d * s)) * sn) * decay
	elseif d == 1 then
		local decay = math.exp(-s * elapsed)
		local b = v0 + y0 * s
		y = (y0 + b * elapsed) * decay
		v = (v0 - b * (s * elapsed)) * decay
	else
		local root = math.sqrt(d * d - 1)
		local r1, r2 = -s * (d - root), -s * (d + root)
		local c1 = (v0 - y0 * r2) / (r1 - r2)
		local c2 = y0 - c1
		local e1, e2 = math.exp(r1 * elapsed), math.exp(r2 * elapsed)
		y = c1 * e1 + c2 * e2
		v = c1 * (r1 * e1) + c2 * (r2 * e2)
	end
	return spring.target + y, v
end

local function springRebaseAt(spring: Spring<any>, time: number)
	local at = math.max(time, spring.time0)
	spring.origin, spring.velocity = springEvaluate(spring, at - spring.time0)
	spring.time0 = at
end

local function springRebase(spring: Spring<any>)
	springRebaseAt(spring, spring.clock())
end

function Spring.springCreate<T>(initial: T, speed: number, damping: number, clock: (() -> number)?, startTime: number?): Spring<T>
	local zero = (initial :: any) * 0
	local now = clock or os.clock
	return {
		origin = initial,
		velocity = zero,
		target = initial,
		speed = speed,
		damping = damping,
		time0 = startTime or now(),
		clock = now,
	}
end

function Spring.springGetPosition<T>(spring: Spring<T>): T
	local position = springEvaluate(spring :: any, spring.clock() - spring.time0)
	return position
end

function Spring.springGetPositionAt<T>(spring: Spring<T>, time: number): T
	local position = springEvaluate(spring :: any, time - spring.time0)
	return position
end

function Spring.springGetVelocity<T>(spring: Spring<T>): T
	local _, velocity = springEvaluate(spring :: any, spring.clock() - spring.time0)
	return velocity
end

function Spring.springSetTarget<T>(spring: Spring<T>, target: T)
	springRebase(spring :: any)
	spring.target = target
end

function Spring.springSetPosition<T>(spring: Spring<T>, position: T)
	springRebase(spring :: any)
	spring.origin = position
end

function Spring.springSetVelocity<T>(spring: Spring<T>, velocity: T)
	springRebase(spring :: any)
	spring.velocity = velocity
end

function Spring.springImpulse<T>(spring: Spring<T>, impulse: T)
	springRebase(spring :: any)
	spring.velocity = (spring.velocity :: any) + impulse
end

function Spring.springImpulseAt<T>(spring: Spring<T>, impulse: T, time: number)
	springRebaseAt(spring :: any, time)
	spring.velocity = (spring.velocity :: any) + impulse
end

function Spring.springSetTargetAt<T>(spring: Spring<T>, target: T, time: number)
	springRebaseAt(spring :: any, time)
	spring.target = target
end

function Spring.springSetParametersAt<T>(spring: Spring<T>, speed: number, damping: number, time: number)
	springRebaseAt(spring :: any, time)
	spring.speed = speed
	spring.damping = damping
end

function Spring.springGetFrameEquivalent(speed: number, damping: number, frameRate: number): (number, number, number)
	local dt = 1 / frameRate
	local a = 1 - speed * speed * dt * dt
	local b = dt * (1 - 2 * damping * speed * dt)
	local c = -speed * speed * dt
	local d = 1 - 2 * damping * speed * dt
	local trace, determinant = a + d, a * d - b * c
	local discriminant = trace * trace - 4 * determinant
	if discriminant >= 0 or determinant <= 0 then
		return speed, damping, 1
	end
	local imaginary = math.sqrt(-discriminant) / 2
	local angle = math.atan2(imaginary, trace / 2)
	local decay = math.log(math.sqrt(determinant)) / dt
	local ringing = angle / dt
	local exactSpeed = math.sqrt(decay * decay + ringing * ringing)
	return exactSpeed, -decay / exactSpeed, b * ringing / imaginary
end

function Spring.springSnap<T>(spring: Spring<T>, position: T)
	springRebase(spring :: any)
	spring.origin = position
	spring.target = position
	spring.velocity = (position :: any) * 0
end

function Spring.springSetSpeed<T>(spring: Spring<T>, speed: number)
	springRebase(spring :: any)
	spring.speed = speed
end

function Spring.springSetDamping<T>(spring: Spring<T>, damping: number)
	springRebase(spring :: any)
	spring.damping = damping
end

function Spring.springGetPeakPerImpulse(speed: number, damping: number): number
	local s, d = speed, damping
	if s <= 0 then
		return 0
	end
	if d < 1 then
		local w = s * math.sqrt(1 - d * d)
		local peakTime = math.atan2(w, d * s) / w
		return math.exp(-d * s * peakTime) * math.sin(w * peakTime) / w
	elseif d == 1 then
		return 1 / (s * math.exp(1))
	end
	local root = math.sqrt(d * d - 1)
	local r1, r2 = -s * (d - root), -s * (d + root)
	local peakTime = math.log(r2 / r1) / (r1 - r2)
	return (math.exp(r1 * peakTime) - math.exp(r2 * peakTime)) / (r1 - r2)
end

return Spring
