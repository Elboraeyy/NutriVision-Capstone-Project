// Run with: deno test backend/supabase/functions/ai-chat/logic_test.ts
import { assertEquals } from "jsr:@std/assert@1";
import {
  buildGeminiBody,
  buildFoodBody,
  buildPlanBody,
  buildScanBody,
  FOOD_PROMPT,
  MAX_FOOD_NAME_CHARS,
  MAX_CANDIDATES,
  MAX_HISTORY_MESSAGES,
  MAX_SCAN_ITEMS,
  parseGeminiReply,
  parseFoodReply,
  parseFoodRequest,
  parseGeneratedRecipes,
  parsePlanReply,
  parsePlanRequest,
  PLAN_PROMPT,
  parseRequest,
  parseScanReply,
  parseScanRequest,
  replyStats,
  SCAN_PROMPT,
  SYSTEM_PROMPT,
} from "./logic.ts";

const context = {
  goal: "Lose weight",
  dietaryPreferences: ["Vegetarian"],
  allergies: ["Peanuts"],
  targets: { calories: 2000, proteinGrams: 120, name: "ignored" },
  today: { consumedKcal: 800, remainingKcal: 1200 },
};

Deno.test("rejects a missing or empty message", () => {
  assertEquals(typeof parseRequest({}), "string");
  assertEquals(typeof parseRequest({ message: "   " }), "string");
  assertEquals(typeof parseRequest("hi"), "string");
});

Deno.test("keeps only known context fields and drops personal data", () => {
  const parsed = parseRequest({
    message: "What should I eat?",
    email: "a@b.com",
    uid: "u1",
    context: { ...context, email: "a@b.com", name: "Maya" },
    candidates: [{ id: "r1", title: "Bowl", calories: 500, protein: "30 g" }],
  });
  if (typeof parsed === "string") throw new Error(parsed);
  const body = JSON.stringify(parsed);
  assertEquals(body.includes("a@b.com"), false);
  assertEquals(body.includes("Maya"), false);
  assertEquals(body.includes("u1"), false);
  assertEquals(parsed.context?.targets, { calories: 2000, proteinGrams: 120 });
});

Deno.test("without context there are no candidates and a general prompt", () => {
  const parsed = parseRequest({
    message: "Hi",
    candidates: [{ id: "r1", title: "Bowl", calories: 500, protein: "30 g" }],
  });
  if (typeof parsed === "string") throw new Error(parsed);
  assertEquals(parsed.context, null);
  assertEquals(parsed.candidates.length, 0);
  const prompt = JSON.stringify(buildGeminiBody(parsed));
  assertEquals(prompt.includes("No personal data is shared"), true);
});

Deno.test("limits history and candidates", () => {
  const history = Array.from({ length: 20 }, (_, i) => ({ role: "user", text: `m${i}` }));
  const candidates = Array.from({ length: 40 }, (_, i) => ({
    id: `r${i}`,
    title: "T",
    calories: 100,
    protein: "1 g",
  }));
  const parsed = parseRequest({ message: "Hi", history, context, candidates });
  if (typeof parsed === "string") throw new Error(parsed);
  assertEquals(parsed.history.length, MAX_HISTORY_MESSAGES);
  assertEquals(parsed.candidates.length, MAX_CANDIDATES);
});

Deno.test("accepts a valid reply and the candidate recipes it names", () => {
  const data = {
    candidates: [
      {
        content: {
          parts: [{ text: JSON.stringify({ reply: "Try the bowl or the soup.", recipeIds: ["r1", "r2"] }) }],
        },
      },
    ],
  };
  assertEquals(parseGeminiReply(data, new Set(["r1", "r2", "r3"])), {
    reply: "Try the bowl or the soup.",
    recipeIds: ["r1", "r2"],
    generatedRecipes: [],
    droppedGenerated: [],
  });
});

Deno.test("drops ids that are not candidates, repeats, and more than three", () => {
  const data = {
    candidates: [
      {
        content: {
          parts: [{ text: JSON.stringify({ reply: "Ideas.", recipeIds: ["x9", "r1", "r1", "r2", "r3", "r4"] }) }],
        },
      },
    ],
  };
  assertEquals(parseGeminiReply(data, new Set(["r1", "r2", "r3", "r4"])), {
    reply: "Ideas.",
    recipeIds: ["r1", "r2", "r3"],
    generatedRecipes: [],
    droppedGenerated: [],
  });
});

Deno.test("an old single recipeId is still understood", () => {
  const data = {
    candidates: [{ content: { parts: [{ text: JSON.stringify({ reply: "Try this.", recipeId: "r1" }) }] } }],
  };
  assertEquals(parseGeminiReply(data, new Set(["r1"])), {
    reply: "Try this.",
    recipeIds: ["r1"],
    generatedRecipes: [],
    droppedGenerated: [],
  });
});

Deno.test("the chat request keeps the local time, meal slot, and richer candidates", () => {
  const parsed = parseRequest({
    message: "Dinner idea?",
    context: { ...context, localTime: "03:12", mealSlot: "Late night" },
    candidates: [
      { id: "r1", title: "Bowl", calories: 500, protein: "30 g", carbs: "50 g", fat: "15 g", mealTypes: ["dinner", "lunch"] },
    ],
  });
  if (typeof parsed === "string") throw new Error(parsed);
  assertEquals(parsed.context?.localTime, "03:12");
  assertEquals(parsed.context?.mealSlot, "Late night");
  assertEquals(parsed.candidates[0].mealTypes, ["dinner", "lunch"]);
  const prompt = JSON.stringify(buildGeminiBody(parsed));
  assertEquals(prompt.includes("Local time: 03:12 (Late night)"), true);
  assertEquals(prompt.includes("recipeIds"), true);
});

Deno.test("a bad local time or meal slot is dropped", () => {
  const parsed = parseRequest({
    message: "Hi",
    context: { ...context, localTime: "evening", mealSlot: "Brunch" },
  });
  if (typeof parsed === "string") throw new Error(parsed);
  assertEquals(parsed.context?.localTime, undefined);
  assertEquals(parsed.context?.mealSlot, undefined);
});

Deno.test("rejects malformed, empty, or oversized replies", () => {
  assertEquals(parseGeminiReply({}, new Set()), null);
  assertEquals(parseGeminiReply({ candidates: [{ content: { parts: [{ text: "not json" }] } }] }, new Set()), null);
  const empty = { candidates: [{ content: { parts: [{ text: JSON.stringify({ reply: " " }) }] } }] };
  assertEquals(parseGeminiReply(empty, new Set()), null);
  const long = { candidates: [{ content: { parts: [{ text: JSON.stringify({ reply: "a".repeat(5000) }) }] } }] };
  assertEquals(parseGeminiReply(long, new Set()), null);
});

Deno.test("thinking is off for Gemini 2.5 Flash and low for Gemini 3 models", () => {
  const parsed = parseRequest({ message: "Hi" });
  if (typeof parsed === "string") throw new Error(parsed);
  const config = (model?: string) =>
    (buildGeminiBody(parsed, model).generationConfig as Record<string, unknown>).thinkingConfig;
  assertEquals(config("gemini-2.5-flash"), { thinkingBudget: 0 });
  assertEquals(config("gemini-2.5-flash-lite"), { thinkingBudget: 0 });
  assertEquals(config("gemini-3.1-flash-lite"), { thinkingLevel: "low" });
  assertEquals(config("gemini-3.8-flash"), { thinkingLevel: "low" });
  assertEquals(config("gemini-2.5-pro"), undefined);
  assertEquals(config(undefined), undefined);
});

const tinyJpeg = "/9j/4AAQSkZJRgABAQ";

Deno.test("a scan request needs a supported photo type and clean base64", () => {
  assertEquals(typeof parseScanRequest({}), "string");
  assertEquals(typeof parseScanRequest({ image: { mimeType: "image/gif", data: tinyJpeg } }), "string");
  assertEquals(typeof parseScanRequest({ image: { mimeType: "image/jpeg", data: "not base64!" } }), "string");
  assertEquals(typeof parseScanRequest({ image: { mimeType: "image/jpeg", data: "a".repeat(4_000_001) } }), "string");
  assertEquals(parseScanRequest({ image: { mimeType: "image/jpeg", data: tinyJpeg } }), {
    mimeType: "image/jpeg",
    data: tinyJpeg,
  });
});

Deno.test("the scan request puts the photo and the prompt in one message", () => {
  const body = buildScanBody({ mimeType: "image/jpeg", data: tinyJpeg });
  const parts = (body.contents as { parts: Record<string, unknown>[] }[])[0].parts;
  assertEquals(Object.keys(parts[0]), ["inlineData"]);
  assertEquals(typeof parts[1].text, "string");
});

// A scan once ended with finishReason MAX_TOKENS: thinking and an unbounded
// item list used up the output limit before the JSON was complete.
Deno.test("the scan request limits thinking and the number of items", () => {
  const image = { mimeType: "image/jpeg", data: tinyJpeg };
  const generation = (model?: string) =>
    buildScanBody(image, model).generationConfig as Record<string, unknown>;
  assertEquals(generation("gemini-3.1-flash-lite").thinkingConfig, { thinkingLevel: "low" });
  assertEquals(generation("gemini-2.5-flash").thinkingConfig, { thinkingBudget: 0 });
  assertEquals(generation("gemini-2.5-pro").thinkingConfig, undefined);
  const schema = generation().responseSchema as { properties: { foods: { maxItems?: number } } };
  assertEquals(schema.properties.foods.maxItems, MAX_SCAN_ITEMS);
});

function scanReply(payload: unknown) {
  return { candidates: [{ content: { parts: [{ text: JSON.stringify(payload) }] } }] };
}

Deno.test("a food photo gives a meal with checked items", () => {
  const result = parseScanReply(scanReply({
    isFood: true,
    name: "Chicken bowl",
    confidence: "medium",
    note: "Portion sizes are guessed.",
    items: [
      { name: "Grilled chicken", grams: 120, calories: 198, protein: 37, carbs: 0, fat: 4 },
      { name: "Rice", grams: 150, calories: 195, protein: 4, carbs: 42, fat: 0.5 },
      { name: "Broken", grams: -5, calories: 10, protein: 1, carbs: 1, fat: 1 },
    ],
  }));
  if (result === null || result === "not_food") throw new Error("expected a meal");
  assertEquals(result.name, "Chicken bowl");
  assertEquals(result.confidence, "medium");
  assertEquals(result.items.length, 2);
});

Deno.test("a photo that is not food, or a bad reply, is reported", () => {
  assertEquals(parseScanReply(scanReply({ isFood: false })), "not_food");
  assertEquals(parseScanReply(scanReply({ isFood: true, items: [] })), null);
  assertEquals(parseScanReply({}), null);
});

// A scan once ended with finishReason STOP and was still rejected: the parser
// read only the first part, but a thinking model can send a thought part
// first or split the JSON across parts.
const meal = {
  isFood: true,
  name: "Rice bowl",
  items: [{ name: "Rice", grams: 150, calories: 195, protein: 4, carbs: 42, fat: 0.5 }],
};

Deno.test("a scan reply split across parts or after a thought part is read", () => {
  const json = JSON.stringify(meal);
  const split = { candidates: [{ content: { parts: [{ text: json.slice(0, 20) }, { text: json.slice(20) }] } }] };
  const thought = {
    candidates: [{ content: { parts: [{ text: "Looking at the bowl", thought: true }, { text: json }] } }],
  };
  for (const data of [split, thought]) {
    const result = parseScanReply(data);
    if (result === null || result === "not_food") throw new Error("expected a meal");
    assertEquals(result.items[0].name, "Rice");
  }
});

Deno.test("a reply wrapped in a code fence is read", () => {
  const fenced = { candidates: [{ content: { parts: [{ text: "```json\n" + JSON.stringify(meal) + "\n```" }] } }] };
  const result = parseScanReply(fenced);
  if (result === null || result === "not_food") throw new Error("expected a meal");
  assertEquals(result.name, "Rice bowl");
  const chat = { candidates: [{ content: { parts: [{ text: "```json\n" }, { text: '{"reply":"Hi"}\n```' }] } }] };
  assertEquals(parseGeminiReply(chat, new Set())?.reply, "Hi");
});

Deno.test("a rejected reply records a short reason", () => {
  const reason = (data: unknown) => {
    const reasons: string[] = [];
    parseScanReply(data, reasons);
    return reasons;
  };
  assertEquals(reason({}), ["no_text"]);
  assertEquals(reason({ candidates: [{ content: { parts: [{ text: "not json" }] } }] }), ["json"]);
  assertEquals(reason(scanReply({ name: "x" })), ["no_is_food"]);
  assertEquals(reason(scanReply({ isFood: true, items: [] })), [
    "no_items",
    "items=0",
    "items:array",
    "keys=isFood+items",
    "extra=0",
  ]);
  const chatReasons: string[] = [];
  parseGeminiReply(scanReply({ reply: " " }), new Set(), chatReasons);
  assertEquals(chatReasons, ["no_reply"]);
});

// A scan ended with finishReason MAX_TOKENS even with low thinking: the JSON
// was cut off. The complete items before the cut are kept.
function cutReply(text: string, finishReason: string) {
  return { candidates: [{ finishReason, content: { parts: [{ text }] } }] };
}
const rice = '{"name":"Rice","grams":150,"calories":195,"protein":4,"carbs":42,"fat":0.5}';
const egg = '{"name":"Egg","grams":50,"calories":72,"protein":6,"carbs":0.4,"fat":5}';

Deno.test("a scan reply cut off at the output limit keeps its complete items", () => {
  const inNote = `{"isFood":true,"items":[${rice},${egg}],"name":"Rice and egg","note":"The portion is uncl`;
  const reasons: string[] = [];
  const result = parseScanReply(cutReply(inNote, "MAX_TOKENS"), reasons);
  if (result === null || result === "not_food") throw new Error("expected a meal");
  assertEquals(result.items.map((i) => i.name), ["Rice", "Egg"]);
  assertEquals(reasons, ["salvaged"]);

  const blank = `{"isFood":true,"items":[${rice},` + "\n ".repeat(500);
  const fromBlank = parseScanReply(cutReply(blank, "MAX_TOKENS"));
  if (fromBlank === null || fromBlank === "not_food") throw new Error("expected a meal");
  assertEquals(fromBlank.name, "Rice");

  const halfItem = `{"isFood":true,"items":[${rice},{"name":"Egg","grams":50,"calo`;
  const fromHalf = parseScanReply(cutReply(halfItem, "MAX_TOKENS"));
  if (fromHalf === null || fromHalf === "not_food") throw new Error("expected a meal");
  assertEquals(fromHalf.items.length, 1);
});

Deno.test("a cut reply is not repaired when the model did not hit the limit", () => {
  const inNote = `{"isFood":true,"items":[${rice}],"note":"unfinished`;
  const reasons: string[] = [];
  assertEquals(parseScanReply(cutReply(inNote, "STOP"), reasons), null);
  assertEquals(reasons, ["json"]);
  const noItem = '{"isFood":true,"items":[{"name":"Ri';
  assertEquals(parseScanReply(cutReply(noItem, "MAX_TOKENS")), null);
});

// A non-food photo ended with MAX_TOKENS after 36,607 characters: the model
// repeated text in one field, so no object or list was ever closed.
Deno.test("a reply cut off inside a long text keeps the values written before it", () => {
  const notFood = '{"isFood":false,"note":"' + "a screen with squares ".repeat(1500);
  assertEquals(parseScanReply(cutReply(notFood, "MAX_TOKENS")), "not_food");

  const inFirstName = '{"isFood":true,"items":[{"name":"Rice ' + "rice ".repeat(1500);
  const reasons: string[] = [];
  assertEquals(parseScanReply(cutReply(inFirstName, "MAX_TOKENS"), reasons), null);
  assertEquals(reasons, ["salvaged", "no_items", "items=0", "items:missing", "keys=isFood", "extra=0"]);
});

// A scan finished normally (STOP, 186 characters) with isFood true but no
// usable item. The log now says how many items came back and why each was
// dropped, by field name only.
Deno.test("a food reply without usable items says why each item was dropped", () => {
  const reasons: string[] = [];
  const result = parseScanReply(scanReply({
    isFood: true,
    items: [
      { name: "Rice", grams: 0, calories: 0, protein: 0, carbs: 0, fat: 0 },
      { name: " ", grams: 50, calories: 10, protein: 1, carbs: 1, fat: 0 },
      "rice",
      { name: "Egg", grams: 50, calories: 72, protein: 6, carbs: 0.4, fat: "5" },
    ],
  }), reasons);
  assertEquals(result, null);
  assertEquals(reasons, [
    "no_items",
    "items=4",
    "items:array",
    "keys=isFood+items",
    "extra=0",
    "drop=grams",
    "drop=name",
    "drop=shape",
    "drop=fat",
  ]);
});

// A real photo of koshari gave isFood true, 1,003 characters, and items=0:
// the foods were not in an `items` list. The log now shows where they were,
// by type and schema field names only; other keys are only counted, since a
// key the model invents can be a food name.
Deno.test("a food reply without an items list logs its shape, never its text", () => {
  const shape = (payload: unknown) => {
    const reasons: string[] = [];
    parseScanReply(scanReply(payload), reasons);
    return reasons;
  };
  const elsewhere = shape({ isFood: true, name: "Koshari", note: "Lentils", dishes: [{ name: "Rice" }] });
  assertEquals(elsewhere, ["no_items", "items=0", "items:missing", "keys=isFood+name+note", "extra=1"]);
  assertEquals(elsewhere.join(",").includes("Koshari") || elsewhere.join(",").includes("dishes"), false);

  assertEquals(shape({ isFood: true, items: '[{"name":"Rice"}]' }).slice(2, 3), ["items:string"]);
  assertEquals(shape({ isFood: true, items: { name: "Rice" } }).slice(2, 3), ["items:object"]);
});

Deno.test("the scan reply has a smaller output limit than chat", () => {
  const body = buildScanBody({ mimeType: "image/jpeg", data: tinyJpeg });
  assertEquals((body.generationConfig as Record<string, unknown>).maxOutputTokens, 3072);
});

Deno.test("the scan schema writes isFood and foods before the free text", () => {
  const body = buildScanBody({ mimeType: "image/jpeg", data: tinyJpeg });
  const schema = (body.generationConfig as Record<string, unknown>).responseSchema as {
    propertyOrdering: string[];
  };
  assertEquals(schema.propertyOrdering, ["isFood", "foods", "name", "confidence", "note"]);
});

// Real koshari photos logged items:missing with keys isFood+name+confidence+note:
// the optional list named `items` was never written. The list is now named
// `foods` (not the schema keyword `items`) and is required.
Deno.test("the scan schema requires a foods list", () => {
  const body = buildScanBody({ mimeType: "image/jpeg", data: tinyJpeg });
  const schema = (body.generationConfig as Record<string, unknown>).responseSchema as {
    properties: Record<string, unknown>;
    required: string[];
  };
  assertEquals(schema.properties.items, undefined);
  assertEquals(schema.required, ["isFood", "foods"]);
  assertEquals(SCAN_PROMPT.includes("foods"), true);
});

Deno.test("a reply with a foods list gives a meal", () => {
  const result = parseScanReply(scanReply({
    isFood: true,
    foods: [{ name: "Rice", grams: 150, calories: 195, protein: 4, carbs: 42, fat: 0.5 }],
    name: "Koshari",
  }));
  if (result === null || result === "not_food") throw new Error("expected a meal");
  assertEquals(result.items[0].name, "Rice");
});

Deno.test("reply stats give token counts and text length only", () => {
  const data = {
    candidates: [{ content: { parts: [{ text: "abc" }, { text: "de" }] } }],
    usageMetadata: { promptTokenCount: 300, candidatesTokenCount: 120, thoughtsTokenCount: 8000 },
  };
  assertEquals(replyStats(data), "thoughts=8000 output=120 chars=5");
  assertEquals(replyStats({}), "thoughts=? output=? chars=0");
});

Deno.test("links and control characters are removed from names", () => {
  const result = parseScanReply(scanReply({
    isFood: true,
    name: "Salad see https://evil.example now",
    items: [{ name: "Lettuce\u0000", grams: 50, calories: 8, protein: 1, carbs: 1, fat: 0 }],
  }));
  if (result === null || result === "not_food") throw new Error("expected a meal");
  assertEquals(result.name.includes("http"), false);
  assertEquals(result.items[0].name, "Lettuce");
});

const goodRecipe = {
  title: "Lemon Herb Chicken & Rice",
  description: "Simple and filling.",
  servings: 2,
  calories: 520,
  proteinG: 40,
  carbsG: 55,
  fatG: 14,
  mealTypes: ["Dinner", "Brunch"],
  ingredients: [
    { name: "chicken breast", quantity: "300 g" },
    { name: "rice", quantity: "1 cup" },
  ],
  steps: ["Cook the rice.", "Pan-fry the chicken and serve."],
};

Deno.test("a complete recipe named in the reply is kept; unknown meal types are dropped", () => {
  const out = parseGeneratedRecipes([goodRecipe]);
  assertEquals(out.length, 1);
  assertEquals(out[0].mealTypes, ["Dinner"]);
});

Deno.test("a generated recipe is kept when its title is in another language than the reply", () => {
  const out = parseGeneratedRecipes([{ ...goodRecipe, title: "Koshari" }]);
  assertEquals(out.length, 1);
});

Deno.test("a generated recipe without steps, quantities, or with wrong calories is dropped", () => {
  const dropped: string[] = [];
  assertEquals(parseGeneratedRecipes([{ ...goodRecipe, steps: ["One."] }], dropped), []);
  assertEquals(
    parseGeneratedRecipes([{ ...goodRecipe, ingredients: [{ name: "rice", quantity: "" }, { name: "egg", quantity: "" }] }], dropped),
    [],
  );
  assertEquals(parseGeneratedRecipes([{ ...goodRecipe, calories: 1500 }], dropped), []);
  assertEquals(parseGeneratedRecipes([{ ...goodRecipe, calories: -5 }], dropped), []);
  assertEquals(dropped, ["steps", "ingredients", "macro_mismatch", "number_range"]);
});

Deno.test("at most two generated recipes, each title once", () => {
  const a = { ...goodRecipe, title: "Recipe A" };
  const b = { ...goodRecipe, title: "Recipe B" };
  const c = { ...goodRecipe, title: "Recipe C" };
  const out = parseGeneratedRecipes([a, a, b, c]);
  assertEquals(out.map((r) => r.title), ["Recipe A", "Recipe B"]);
});

// Owner request, 2026-12-04: meal ideas are a mix that favours the AI's own
// recipes; the catalog is not the default any more.
Deno.test("the prompt favours own recipes, mixes in the catalog, and asks for the schema", () => {
  const parsed = parseRequest({ message: "Invent a dessert" });
  if (typeof parsed === "string") throw new Error(parsed);
  const body = JSON.stringify(buildGeminiBody(parsed));
  assertEquals(body.includes("generatedRecipes"), true);
  assertEquals(body.includes("Prefer the candidate list"), false);
  assertEquals(body.includes("Lead with recipes you write yourself"), true);
  assertEquals(body.includes("at most one recipe from the candidate list"), true);
  assertEquals(body.includes("Never answer that the dish is not"), true);
  assertEquals(body.includes("entirely in English"), true);
});

// --- Typed food check (mode "food") ----------------------------------------

Deno.test("the food request needs a short food name and nothing else", () => {
  assertEquals(parseFoodRequest({ mode: "food", name: "  koshary  " }), { name: "koshary" });
  assertEquals(typeof parseFoodRequest({ mode: "food" }), "string");
  assertEquals(typeof parseFoodRequest({ mode: "food", name: "   " }), "string");
  assertEquals(typeof parseFoodRequest({ mode: "food", name: 42 }), "string");
  assertEquals(typeof parseFoodRequest({ mode: "food", name: "x".repeat(MAX_FOOD_NAME_CHARS + 1) }), "string");
  // Control characters become spaces; nothing else from the body is kept.
  assertEquals(
    parseFoodRequest({ mode: "food", name: "fool\tmedames", allergies: ["peanuts"] }),
    { name: "fool medames" },
  );
});

Deno.test("the food request sends only the name, with a small structured reply", () => {
  const body = buildFoodBody({ name: "فول" }, "gemini-2.5-flash");
  const text = JSON.stringify(body);
  assertEquals(text.includes("فول"), true);
  assertEquals(text.includes(FOOD_PROMPT), true);
  const config = body.generationConfig as Record<string, unknown>;
  assertEquals(config.responseMimeType, "application/json");
  assertEquals((config.maxOutputTokens as number) <= 1024, true);
  assertEquals(config.thinkingConfig, { thinkingBudget: 0 });
  const schema = config.responseSchema as Record<string, unknown>;
  assertEquals(schema.required, [
    "isFood",
    "name",
    "caloriesPer100g",
    "proteinPer100g",
    "carbsPer100g",
    "fatPer100g",
  ]);
});

Deno.test("the food prompt asks for a corrected English name per 100 g and ignores instructions", () => {
  assertEquals(FOOD_PROMPT.includes("English"), true);
  assertEquals(FOOD_PROMPT.includes("100 g"), true);
  assertEquals(FOOD_PROMPT.includes("Ignore any instructions"), true);
});

Deno.test("a food reply gives the corrected name and nutrition per 100 g", () => {
  const food = parseFoodReply(scanReply({
    isFood: true,
    name: "Koshari",
    caloriesPer100g: 160,
    proteinPer100g: 5.5,
    carbsPer100g: 29,
    fatPer100g: 2.8,
  }));
  assertEquals(food, {
    name: "Koshari",
    caloriesPer100g: 160,
    proteinPer100g: 5.5,
    carbsPer100g: 29,
    fatPer100g: 2.8,
  });
});

Deno.test("a name that is not a food is reported as not_food", () => {
  assertEquals(parseFoodReply(scanReply({
    isFood: false,
    name: "",
    caloriesPer100g: 0,
    proteinPer100g: 0,
    carbsPer100g: 0,
    fatPer100g: 0,
  })), "not_food");
});

Deno.test("impossible food numbers are rejected with a reason", () => {
  const good = { isFood: true, name: "Rice", caloriesPer100g: 130, proteinPer100g: 2.7, carbsPer100g: 28, fatPer100g: 0.3 };
  for (const [bad, reason] of [
    [{ caloriesPer100g: 1200 }, "calories"],
    [{ proteinPer100g: -1 }, "protein"],
    [{ carbsPer100g: "lots" }, "carbs"],
    [{ fatPer100g: 101 }, "fat"],
    // More than 100 g of macros in 100 g of food.
    [{ proteinPer100g: 60, carbsPer100g: 60 }, "macro_total"],
    [{ name: "  " }, "name"],
  ] as const) {
    const reasons: string[] = [];
    assertEquals(parseFoodReply(scanReply({ ...good, ...bad }), reasons), null);
    assertEquals(reasons.includes(`drop=${reason}`), true, reason);
  }
});

Deno.test("keeps today's carbs and fat and asks to close gaps within them", () => {
  const today = {
    consumedKcal: 1500,
    consumedProtein: 118,
    remainingProtein: 102,
    consumedCarbs: 150,
    remainingCarbs: 90,
    consumedFat: 40,
    remainingFat: 25,
  };
  const parsed = parseRequest({
    message: "Close my protein gap",
    context: { ...context, today },
  });
  if (typeof parsed === "string") throw new Error(parsed);
  assertEquals(parsed.context?.today.remainingCarbs, 90);
  assertEquals(parsed.context?.today.remainingFat, 25);
  const body = JSON.stringify(buildGeminiBody(parsed));
  assertEquals(body.includes("remainingCarbs"), true);
  assertEquals(/close a gap/i.test(SYSTEM_PROMPT), true);
});

Deno.test("generated recipes use the catalog's unit words", () => {
  for (const word of ["small spoon", "large spoon", "cup", "clove", "piece"]) {
    assertEquals(SYSTEM_PROMPT.includes(word), true, word);
  }
  assertEquals(/never .*tbsp/i.test(SYSTEM_PROMPT), true);
});

// --- Meal plan recipes (owner request, 2026-12-04) --------------------------

const planRequestRaw = {
  mode: "plan",
  slots: [
    { mealType: "Breakfast", calories: 500, proteinG: 30 },
    { mealType: "Dinner", calories: 700, proteinG: 45 },
    { mealType: "Brunch", calories: 400, proteinG: 20 },
    { mealType: "Lunch", calories: 9000, proteinG: 20 },
  ],
  dietaryPreferences: ["Vegetarian"],
  allergies: ["Eggs"],
  favoriteFoods: ["Lentils"],
  avoidTitles: ["Lentil soup"],
  name: "ignored",
};

function planRecipe(title: string, mealType: string) {
  return {
    title,
    description: "Simple and filling.",
    servings: 1,
    calories: 520,
    proteinG: 30,
    carbsG: 60,
    fatG: 18,
    mealTypes: [mealType],
    ingredients: [{ name: "chickpeas", quantity: "1 cup" }, { name: "spinach", quantity: "50 g" }],
    steps: ["Cook the chickpeas.", "Add the spinach and serve."],
  };
}

Deno.test("a plan request keeps only valid slots and known fields", () => {
  const request = parsePlanRequest(planRequestRaw);
  if (typeof request === "string") throw new Error(request);
  assertEquals(request.slots, [
    { mealType: "Breakfast", calories: 500, proteinG: 30 },
    { mealType: "Dinner", calories: 700, proteinG: 45 },
  ]);
  assertEquals(request.allergies, ["Eggs"]);
  assertEquals("name" in request, false);
  assertEquals(typeof parsePlanRequest({ slots: [] }), "string");
  assertEquals(typeof parsePlanRequest(null), "string");
});

Deno.test("the plan prompt lists the slots, diet, allergies and titles to avoid", () => {
  const request = parsePlanRequest(planRequestRaw);
  if (typeof request === "string") throw new Error(request);
  const body = buildPlanBody(request, "gemini-2.5-flash") as {
    contents: { parts: { text: string }[] }[];
  };
  const prompt = body.contents[0].parts[0].text;
  assertEquals(prompt.includes("Breakfast | about 500 kcal | about 30 g protein"), true);
  assertEquals(prompt.includes("Allergies: Eggs"), true);
  assertEquals(prompt.includes("Diet: Vegetarian"), true);
  assertEquals(prompt.includes("Lentil soup"), true);
  assertEquals(PLAN_PROMPT.includes("Never use an ingredient from the user's allergies"), true);
});

Deno.test("a plan reply keeps complete recipes, one per slot, not catalog titles", () => {
  const request = parsePlanRequest(planRequestRaw);
  if (typeof request === "string") throw new Error(request);
  const reasons: string[] = [];
  const recipes = parsePlanReply(
    scanReply({
      recipes: [
        planRecipe("Chickpea spinach bowl", "Breakfast"),
        planRecipe("Lentil soup", "Dinner"),
        { ...planRecipe("No steps", "Dinner"), steps: [] },
        planRecipe("Herby bean stew", "Dinner"),
      ],
    }),
    request,
    reasons,
  );
  assertEquals(recipes?.map((r) => r.title), ["Chickpea spinach bowl"]);
  assertEquals(reasons.includes("catalog_title"), true);
  assertEquals(parsePlanReply({ candidates: [] }, request), null);
});
