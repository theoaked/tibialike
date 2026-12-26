extends RefCounted
## Regras comuns às árvores de habilidades físicas e mágicas.

static func problems(ps: Node, tree: String) -> Array[String]:
	var bad: Array[String] = []
	var nodes: Dictionary = ps.get_nodes(tree)
	for id in nodes:
		var n: Dictionary = nodes[id]
		var reqs: Array = n.get("requires", [])
		if n.type == "active":
			var leaves := nodes.values().filter(func(p): return p.type == "passive" and id in p.get("requires", []))
			if int(n.get("col", -1)) != 2 or leaves.size() < 2:
				bad.append("%s precisa estar no centro e ter pelo menos duas passivas" % id)
			for req in reqs:
				var parent: Dictionary = nodes.get(req, {})
				if int(parent.get("row", -1)) != 0 or parent.get("type") != "passive":
					bad.append("%s exige outra especialização (%s)" % [id, req])
		elif int(n.row) > 0 and int(n.col) != 2 and reqs.is_empty():
			bad.append("%s sem ligação no ramo" % id)

	# Alcançabilidade sem depender da ordem no JSON. Só os nós já liberados
	# podem contribuir pontos para destravar novas camadas.
	var have := {}
	var points := 0
	while have.size() < nodes.size():
		var count := have.size()
		for id in nodes:
			if have.has(id):
				continue
			var node: Dictionary = nodes[id]
			var gate: Dictionary = ps.gate_for_row(tree, int(node.row))
			if points < int(gate.points) or not node.get("requires", []).all(func(req): return have.has(req)):
				continue
			have[id] = true
			points += ps.max_rank(id) * ps.perk_cost(id)
		if count == have.size():
			bad.append("nós inalcançáveis %s" % [nodes.keys().filter(func(id): return not have.has(id))])
			break
	return bad
