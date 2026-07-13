import assert from "node:assert/strict";

import { summarizeOrders } from "../src/index.js";

const result = summarizeOrders([
  { id: "A100", status: "complete", total: 10 },
  { id: "A101", status: "pending", total: 5.5 },
]);

assert.deepEqual(result, {
  count: 2,
  pending: 1,
  total: 15.5,
  average: 7.75,
});

const empty = summarizeOrders([]);
assert.deepEqual(empty, {
  count: 0,
  pending: 0,
  total: 0,
  average: 0,
});

const rounded = summarizeOrders([
  { id: "B1", status: "complete", total: 10 },
  { id: "B2", status: "complete", total: 20 },
  { id: "B3", status: "complete", total: 25 },
]);
assert.equal(rounded.average, 18.33);

console.log("summary.test.js passed");
