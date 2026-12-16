import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
const dir = process.argv[2];
const manifest = JSON.parse(readFileSync(dir + "/.manifest.json"));
const read = name => readFileSync(dir + "/" + manifest[name], "utf8");
const moduleURL = source => "data:text/javascript;base64," + Buffer.from(source).toString("base64");
const zoom = moduleURL(read("utils/sankey_zoom.mjs"));
const { zoomSankeyData } = await import(zoom);
const { withoutSankeySubcategories } = await import(moduleURL(
  read("utils/sankey_subcategories.mjs").replace('"utils/sankey_zoom"', JSON.stringify(zoom))
));
const graph = {
  nodes: ["income_1","cash_flow_node","expense_1","expense_invested_2","expense_invested_3","expense_sub_4","expense_sub_5"].map(id => ({ id })),
  links: [[0,1,13],[1,2,12],[2,3,7],[2,4,4],[2,5,1],[1,6,1]]
    .map(([source,target,value]) => ({source,target,value}))
};
const compact = withoutSankeySubcategories(graph);
assert.deepEqual(compact.nodes.map(n => n.id), ["income_1","cash_flow_node","expense_1","expense_sub_5"]);
assert.deepEqual(compact.links.map(l => [l.source,l.target,l.value]), [[0,1,13],[1,2,12],[1,3,1]]);
const focus = zoomSankeyData(graph,"expense_1");
assert.equal(withoutSankeySubcategories(focus).nodes.length,4);
assert.equal(graph.nodes.length,7);
assert.equal(graph.links.length,6);
assert.match(read("controllers/sankey_chart_controller.js"), /toggleSimple\(\)/);
