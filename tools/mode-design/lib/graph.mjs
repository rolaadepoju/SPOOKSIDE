// PLANNING ONLY. Route-graph helpers for the conceptual map archetypes in ../maps.mjs.
// A map concept is a small undirected graph: nodes are places (rooms, yards, junctions) with
// stud coordinates, edges are walkable connections. This is a pacing abstraction, not geometry:
// it answers "how long is the carrier route" and "how many independent routes exist", never
// "where is the wall".

export function nodeDistance(a, b) {
	const dx = a[0] - b[0];
	const dz = a[1] - b[1];
	const dy = (a[2] ?? 0) - (b[2] ?? 0);
	return Math.hypot(dx, dz, dy);
}

// Builds adjacency with edge lengths. An edge is [from, to, { factor?, kind?, width? }]; its
// length is the straight distance times `factor` (paths bend; 1.15 is a typical street).
export function buildGraph(map) {
	const adjacency = new Map();
	for (const id of Object.keys(map.nodes)) {
		adjacency.set(id, []);
	}
	const edges = [];
	for (const [from, to, info = {}] of map.edges) {
		if (!map.nodes[from] || !map.nodes[to]) {
			throw new Error(`${map.id}: edge ${from}-${to} names a missing node`);
		}
		const length = nodeDistance(map.nodes[from], map.nodes[to]) * (info.factor ?? 1.1);
		const edge = { from, to, length, kind: info.kind ?? "path", width: info.width ?? 14 };
		edges.push(edge);
		adjacency.get(from).push({ to, length, edge });
		adjacency.get(to).push({ to: from, length, edge });
	}
	return { adjacency, edges, nodes: map.nodes };
}

// Dijkstra. `blocked` is an optional set of node ids the path may not pass through.
export function shortestPath(graph, source, target, blocked = new Set()) {
	const dist = new Map([[source, 0]]);
	const prev = new Map();
	const done = new Set();
	while (true) {
		let best = null;
		for (const [id, d] of dist) {
			if (!done.has(id) && (best === null || d < dist.get(best) || (d === dist.get(best) && id < best))) {
				best = id;
			}
		}
		if (best === null) {
			return null;
		}
		if (best === target) {
			break;
		}
		done.add(best);
		for (const { to, length } of graph.adjacency.get(best)) {
			if (blocked.has(to) && to !== target) {
				continue;
			}
			const next = dist.get(best) + length;
			if (!dist.has(to) || next < dist.get(to)) {
				dist.set(to, next);
				prev.set(to, best);
			}
		}
	}
	const path = [target];
	while (path[0] !== source) {
		path.unshift(prev.get(path[0]));
	}
	return { length: dist.get(target), path };
}

// Unit-capacity max flow (Edmonds-Karp) on a directed arc list.
function maxFlow(arcs, source, sink) {
	const residual = new Map();
	const add = (u, v, c) => {
		if (!residual.has(u)) residual.set(u, new Map());
		if (!residual.has(v)) residual.set(v, new Map());
		residual.get(u).set(v, (residual.get(u).get(v) ?? 0) + c);
		if (!residual.get(v).has(u)) residual.get(v).set(u, 0);
	};
	for (const [u, v, c] of arcs) add(u, v, c);
	let flow = 0;
	while (true) {
		const parent = new Map([[source, null]]);
		const queue = [source];
		while (queue.length > 0 && !parent.has(sink)) {
			const u = queue.shift();
			const neighbours = [...(residual.get(u) ?? new Map()).entries()].sort();
			for (const [v, c] of neighbours) {
				if (c > 0 && !parent.has(v)) {
					parent.set(v, u);
					queue.push(v);
				}
			}
		}
		if (!parent.has(sink)) return flow;
		let v = sink;
		while (parent.get(v) !== null) {
			const u = parent.get(v);
			residual.get(u).set(v, residual.get(u).get(v) - 1);
			residual.get(v).set(u, residual.get(v).get(u) + 1);
			v = u;
		}
		flow += 1;
	}
}

// Number of routes from source to target that share no intermediate node: the "no single
// mandatory choke" measure. Two routes that meet in one junction count once.
export function nodeDisjointRoutes(graph, source, target) {
	const BIG = 1000;
	const arcs = [];
	for (const id of graph.adjacency.keys()) {
		arcs.push([`${id}:in`, `${id}:out`, id === source || id === target ? BIG : 1]);
	}
	for (const edge of graph.edges) {
		arcs.push([`${edge.from}:out`, `${edge.to}:in`, 1]);
		arcs.push([`${edge.to}:out`, `${edge.from}:in`, 1]);
	}
	return maxFlow(arcs, `${source}:out`, `${target}:in`);
}

// Rotates a team-local map half (or quarter) around the origin to build a symmetric map, so
// every team gets identical route timings by construction. `prefixes` are the team prefixes in
// rotation order ("A_", "B_" for 180°; "T1_".."T4_" for 90°). Shared nodes (no team prefix)
// map through `shared` (a list of orbits, e.g. [["Cn","Cs"]] or [["B12","B23","B34","B41"]]).
export function rotateTemplate(template) {
	const { prefixes, nodes, edges, shared = [] } = template;
	const steps = prefixes.length;
	const angle = (2 * Math.PI) / steps;
	const orbitOf = new Map();
	for (const orbit of shared) {
		orbit.forEach((id, index) => orbitOf.set(id, { orbit, index }));
	}
	const rename = (id, step) => {
		if (id.startsWith(prefixes[0])) {
			return prefixes[step] + id.slice(prefixes[0].length);
		}
		const entry = orbitOf.get(id);
		if (entry) {
			return entry.orbit[(entry.index + step) % entry.orbit.length];
		}
		return id;
	};
	const outNodes = {};
	const outEdges = [];
	const seen = new Set();
	for (let step = 0; step < steps; step++) {
		const c = Math.cos(angle * step);
		const s = Math.sin(angle * step);
		for (const [id, [x, z, y = 0]] of Object.entries(nodes)) {
			const name = rename(id, step);
			if (!(name in outNodes)) {
				outNodes[name] = [x * c - z * s, x * s + z * c, y];
			}
		}
		for (const [from, to, info] of edges) {
			const a = rename(from, step);
			const b = rename(to, step);
			const key = a < b ? `${a}|${b}` : `${b}|${a}`;
			if (!seen.has(key)) {
				seen.add(key);
				outEdges.push([a, b, info]);
			}
		}
	}
	return { nodes: outNodes, edges: outEdges };
}

// The `k` node-disjoint routes with the smallest total length (min-cost flow with node
// splitting, Bellman-Ford augmentation; fine for concept graphs of a few dozen nodes). Returns
// the routes sorted shortest first; fewer than `k` when the graph has fewer independent routes.
export function disjointRoutes(graph, source, target, k) {
	const arcs = [];
	const out = new Map();
	const addArc = (u, v, cap, cost) => {
		const forward = { u, v, cap, cost, flow: 0 };
		const backward = { u: v, v: u, cap: 0, cost: -cost, flow: 0 };
		forward.rev = backward;
		backward.rev = forward;
		for (const arc of [forward, backward]) {
			if (!out.has(arc.u)) out.set(arc.u, []);
			out.get(arc.u).push(arc);
			arcs.push(arc);
		}
	};
	for (const id of graph.adjacency.keys()) {
		addArc(`${id}:in`, `${id}:out`, id === source || id === target ? k : 1, 0);
	}
	for (const edge of graph.edges) {
		addArc(`${edge.from}:out`, `${edge.to}:in`, 1, edge.length);
		addArc(`${edge.to}:out`, `${edge.from}:in`, 1, edge.length);
	}
	const start = `${source}:out`;
	const sink = `${target}:in`;
	for (let unit = 0; unit < k; unit++) {
		const dist = new Map([[start, 0]]);
		const via = new Map();
		for (let pass = 0; pass < out.size; pass++) {
			let changed = false;
			for (const arc of arcs) {
				if (arc.cap - arc.flow > 0 && dist.has(arc.u)) {
					const next = dist.get(arc.u) + arc.cost;
					if (!dist.has(arc.v) || next < dist.get(arc.v) - 1e-9) {
						dist.set(arc.v, next);
						via.set(arc.v, arc);
						changed = true;
					}
				}
			}
			if (!changed) break;
		}
		if (!dist.has(sink)) break;
		let node = sink;
		while (node !== start) {
			const arc = via.get(node);
			arc.flow += 1;
			arc.rev.flow -= 1;
			node = arc.u;
		}
	}
	// Decompose the flow into routes.
	const routes = [];
	const used = new Set();
	while (true) {
		const path = [source];
		let length = 0;
		let node = start;
		let ok = false;
		while (true) {
			const next = (out.get(node) ?? []).find((arc) => arc.flow > 0 && !used.has(arc) && arc.cost >= 0);
			if (!next) break;
			used.add(next);
			length += next.cost;
			node = next.v;
			if (node === sink) {
				path.push(target);
				ok = true;
				break;
			}
			const [id, side] = node.split(":");
			if (side === "in") {
				path.push(id);
				node = `${id}:out`;
			}
		}
		if (!ok) break;
		routes.push({ length, path });
	}
	return routes.sort((a, b) => a.length - b.length);
}
