--!strict
export type Follower<T> = {
	position: T,
	velocity: T,
	acceleration: T,
	jerk: T,
	target: T,
	pole: number,
	time0: number,
	clock: () -> number,
}

local Follower = {}

local function followerEvaluate(follower: Follower<any>, elapsed: number): (any, any, any, any)
	local r = follower.pole
	local y0 = follower.position - follower.target
	local y1, y2, y3 = follower.velocity, follower.acceleration, follower.jerk
	if elapsed <= 0 or r <= 0 then
		return follower.position, y1, y2, y3
	end
	local c0 = y0
	local c1 = y1 + y0 * r
	local c2 = (y2 + y1 * (2 * r) + y0 * (r * r)) * 0.5
	local c3 = (y3 + y2 * (3 * r) + y1 * (3 * r * r) + y0 * (r * r * r)) / 6
	local t = elapsed
	local z = c0 + c1 * t + c2 * (t * t) + c3 * (t * t * t)
	local z1 = c1 + c2 * (2 * t) + c3 * (3 * t * t)
	local z2 = c2 * 2 + c3 * (6 * t)
	local z3 = c3 * 6
	local decay = math.exp(-r * t)
	local position = follower.target + z * decay
	local velocity = (z1 - z * r) * decay
	local acceleration = (z2 - z1 * (2 * r) + z * (r * r)) * decay
	local jerk = (z3 - z2 * (3 * r) + z1 * (3 * r * r) - z * (r * r * r)) * decay
	return position, velocity, acceleration, jerk
end

local function followerRebase(follower: Follower<any>)
	local now = follower.clock()
	follower.position, follower.velocity, follower.acceleration, follower.jerk = followerEvaluate(follower, now - follower.time0)
	follower.time0 = now
end

function Follower.followerCreate<T>(initial: T, pole: number, clock: (() -> number)?): Follower<T>
	local zero = (initial :: any) * 0
	local now = clock or os.clock
	return {
		position = initial,
		velocity = zero,
		acceleration = zero,
		jerk = zero,
		target = initial,
		pole = pole,
		time0 = now(),
		clock = now,
	}
end

function Follower.followerGetPosition<T>(follower: Follower<T>): T
	local position = followerEvaluate(follower :: any, follower.clock() - follower.time0)
	return position
end

function Follower.followerGetVelocity<T>(follower: Follower<T>): T
	local _, velocity = followerEvaluate(follower :: any, follower.clock() - follower.time0)
	return velocity
end

function Follower.followerSetTarget<T>(follower: Follower<T>, target: T)
	followerRebase(follower :: any)
	follower.target = target
end

function Follower.followerSnap<T>(follower: Follower<T>, position: T)
	local zero = (position :: any) * 0
	follower.position, follower.target = position, position
	follower.velocity, follower.acceleration, follower.jerk = zero, zero, zero
	follower.time0 = follower.clock()
end

return Follower
