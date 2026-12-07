class_name Research
extends RefCounted
## Engineering programmes. Knowledge (a researched tech) and materials
## (stockpiles to build what it unlocks) are separate prerequisites.
## Research runs at the army's Research Institutes; costs drain while it
## progresses and it stalls when materials are missing.


## Can `tech` be queued now (prerequisites researched or queued before it)?
static func available(army: Army, tech: String) -> bool:
	if army.techs.has(tech) or army.research_queue.has(tech):
		return false
	for r in Defs.TECHS[tech].requires:
		if not army.techs.has(r) and not army.research_queue.has(r):
			return false
	return true


static func enqueue(army: Army, tech: String) -> bool:
	if not Defs.TECHS.has(tech) or not available(army, tech):
		return false
	army.research_queue.append(tech)
	return true


static func cancel(army: Army, tech: String) -> void:
	var i := army.research_queue.find(tech)
	if i < 0:
		return
	if i == 0:
		army.research_progress = 0.0 # spent materials are not refunded
	army.research_queue.remove_at(i)
	# Remove anything that depended on it.
	for t in army.research_queue.duplicate():
		for r in Defs.TECHS[t].requires:
			if r == tech:
				cancel(army, t)


## Combined research rate of the army's institutes (diminishing returns).
static func rate(world: SimWorld, army: Army) -> float:
	var s := 0.0
	for b in world.army_buildings(army.index, "research"):
		s += b.efficiency()
	return pow(s, 0.85) if s > 0.0 else 0.0


static func update(world: SimWorld, army: Army, dt: float) -> void:
	army.research_stalled = ""
	if army.research_queue.is_empty():
		return
	var tech: String = army.research_queue[0]
	var d: Dictionary = Defs.TECHS[tech]
	for r in d.requires:
		if not army.techs.has(r):
			army.research_stalled = "Awaiting %s" % Defs.TECHS[r].name
			return
	var rt := rate(world, army)
	if rt <= 0.0:
		army.research_stalled = "No operational Research Institute"
		return
	var dp := minf(dt / float(d.time) * rt, 1.0 - army.research_progress)
	var why := army.try_spend(d.cost, dp)
	if why != "":
		army.research_stalled = why
		return
	army.research_progress += dp
	for b in world.army_buildings(army.index, "research"):
		if b.efficiency() > 0.0:
			b.operating = true
	if army.research_progress >= 0.9999:
		army.techs[tech] = true
		army.research_queue.pop_front()
		army.research_progress = 0.0
		world.notify(army.index, "Engineering complete: %s" % d.name, Vector2.INF, "research")
		world.emit("tech", {"army": army.index, "tech": tech})
