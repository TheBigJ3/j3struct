--!strict
local Signal = require(script.Parent.Signal)

export type StateDefinition = {
	timeout: number?,
	timeoutTo: string?,
	onEnter: ((previous: string?) -> ())?,
	onExit: ((next: string) -> ())?,
}

export type Transition = {
	from: { string },
	to: string,
}

export type Definition = {
	initial: string,
	states: { [string]: StateDefinition },
	transitions: { [string]: Transition },
}

export type StateMachine = {
	definition: Definition,
	state: string,
	enteredAt: number,
	clock: () -> number,
	changed: Signal.Signal,
}

local StateMachine = {}

local function stateValidateDefinition(definition: Definition)
	assert(definition.states[definition.initial], `unknown initial state {definition.initial}`)
	for name, state in definition.states do
		assert((state.timeout == nil) == (state.timeoutTo == nil), `state {name} needs both timeout and timeoutTo`)
		assert(state.timeoutTo == nil or definition.states[state.timeoutTo], `state {name} times out to unknown state`)
	end
	for input, transition in definition.transitions do
		assert(definition.states[transition.to], `transition {input} targets unknown state {transition.to}`)
		for _, from in transition.from do
			assert(definition.states[from], `transition {input} starts from unknown state {from}`)
		end
	end
end

local function stateEnter(machine: StateMachine, nextState: string)
	local previous = machine.state
	local states = machine.definition.states
	local exitHook = states[previous].onExit
	if exitHook then
		exitHook(nextState)
	end
	machine.state = nextState
	machine.enteredAt = machine.clock()
	local enterHook = states[nextState].onEnter
	if enterHook then
		enterHook(previous)
	end
	Signal.signalFire(machine.changed, nextState, previous)
end

function StateMachine.stateCreate(definition: Definition, clock: (() -> number)?): StateMachine
	stateValidateDefinition(definition)
	local now = clock or os.clock
	return {
		definition = definition,
		state = definition.initial,
		enteredAt = now(),
		clock = now,
		changed = Signal.signalCreate(),
	}
end

function StateMachine.stateGet(machine: StateMachine): string
	return machine.state
end

function StateMachine.stateGetElapsed(machine: StateMachine): number
	return machine.clock() - machine.enteredAt
end

function StateMachine.stateCanFire(machine: StateMachine, input: string): boolean
	local transition = machine.definition.transitions[input]
	return transition ~= nil and table.find(transition.from, machine.state) ~= nil
end

function StateMachine.stateFireInput(machine: StateMachine, input: string): boolean
	if not StateMachine.stateCanFire(machine, input) then
		return false
	end
	stateEnter(machine, machine.definition.transitions[input].to)
	return true
end

function StateMachine.stateStep(machine: StateMachine)
	local state = machine.definition.states[machine.state]
	if state.timeout and state.timeoutTo and StateMachine.stateGetElapsed(machine) >= state.timeout then
		stateEnter(machine, state.timeoutTo)
	end
end

return StateMachine
