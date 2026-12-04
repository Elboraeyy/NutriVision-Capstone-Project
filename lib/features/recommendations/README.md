# Recommendations feature

Owns healthy alternatives, recipes, and personalized suggestions. It consumes
normalized nutrition data and user preferences through domain contracts. It
must not duplicate profile or meal state locally.

## Data sources

- **Production:** `SupabaseRecommendationsRepository` reads the Supabase meal
  catalog (`meals`, `ingredients`, `preparation_steps`, `tags`, `meal_tags`)
  through `MealCatalogRemoteDataSource` →
  `SupabaseMealCatalogRemoteDataSource`. The catalog is fetched once per
  session and is the only recipe source. Saved recipes stay local per user.
- **Tests:** `InMemoryRecommendationsRepository` with its sample recipes is
  selected when `NutriVisionApp` gets no `mealCatalogDataSource`.

```text
Supabase rows → MealDto (+ IngredientDto, PreparationStepDto, MealTagDto,
TagDto) → MealRecipeMapper → Recipe
```

## Mapping rules

- `meals.id` is kept as the recipe id; `image_url` is used directly (never
  built from `image_path`).
- Ingredient `name` is shown as stored. `quantity` is shown only when it is a
  real value, never the `as listed` placeholder.
- Steps are ordered by `step_number`; the catalog has no step titles.
- `category` → `categories`, `cuisine` → `cuisine`, tag names → `tags`
  (and lower-case, hyphenated `dietaryTags` for the diet filters). They are
  never merged.
- `mealTypes` are set only when the category or a tag is exactly
  Breakfast, Lunch, Dinner, or Snack.
- Not in the catalog and left empty: prep/cook/total time, difficulty, and
  allergens.
