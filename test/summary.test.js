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

const emptyResult = summarizeOrders([]);

assert.deepEqual(emptyResult, {
  count: 0,
  pending: 0,
  total: 0,
  average: 0,
});

const roundingResult = summarizeOrders([
  { id: "A100", status: "complete", total: 10 },
  { id: "A101", status: "complete", total: 10 },
  { id: "A102", status: "complete", total: 10 },
]);

assert.equal(roundingResult.average, 10);

const roundingResult2 = summarizeOrders([
  { id: "A100", status: "complete", total: 1 },
  { id: "A101", status: "complete", total: 2 },
]);

assert.equal(roundingResult2.average, 1.5);

console.log("summary.test.js passed");
