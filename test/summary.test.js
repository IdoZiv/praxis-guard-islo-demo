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

const rounded = summarizeOrders([
  { id: "B100", status: "complete", total: 10 },
  { id: "B101", status: "complete", total: 10 },
  { id: "B102", status: "complete", total: 11 },
]);

assert.equal(rounded.average, 10.33);

const empty = summarizeOrders([]);
assert.deepEqual(empty, {
  count: 0,
  pending: 0,
  total: 0,
  average: 0,
});

console.log("summary.test.js passed");
